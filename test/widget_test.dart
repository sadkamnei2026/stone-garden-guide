import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stone_garden_guide/main.dart';
import 'package:stone_garden_guide/models/stone.dart';
import 'package:stone_garden_guide/widgets/garden_map.dart';
import 'package:stone_garden_guide/widgets/stone_card.dart';

const catalogPath = 'assets/data/stones.json';
const zonesPath = 'assets/data/map_zones.json';

class CatalogBundle extends CachingAssetBundle {
  CatalogBundle(this.catalog);

  final String catalog;

  @override
  Future<ByteData> load(String key) => rootBundle.load(key);

  @override
  Future<String> loadString(String key, {bool cache = true}) => switch (key) {
    catalogPath => Future.value(catalog),
    zonesPath => Future.value(File(zonesPath).readAsStringSync()),
    _ => rootBundle.loadString(key),
  };
}

void main() {
  final catalog = File(catalogPath).readAsStringSync();

  testWidgets('Прямая ссылка, копирование и переход к выделенному камню', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final messenger = tester.binding.defaultBinaryMessenger;
    String? clipboard;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = call.arguments['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: CatalogBundle(catalog),
        child: const GardenApp(initialStoneId: 'coral-slab'),
      ),
    );
    await tester.pumpAndSettle();
    final card = find.byType(StoneCard);
    expect(tester.widget<StoneCard>(card).stone.id, 'coral-slab');
    final share = find.text('Поделиться');
    await tester.ensureVisible(share);
    await tester.tap(share);
    await tester.pumpAndSettle();
    expect(
      clipboard,
      'https://sadkamnei2026.github.io/stone-garden-guide/?stone=coral-slab',
    );
    expect(find.text('Ссылка скопирована'), findsOneWidget);

    final locate = find.text('Показать на схеме');
    await tester.ensureVisible(locate);
    await tester.tap(locate);
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    final dot = find.byKey(const ValueKey('map-coral-slab'));
    expect(dot.hitTestable(), findsOneWidget);
    expect(
      find.descendant(
        of: dot,
        matching: find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.selected == true,
        ),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('map-zone-collection_03')), findsNothing);
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    expect(viewer.transformationController!.value.getMaxScaleOnAxis(), 4.5);
    await tester.tap(dot);
    await tester.pumpAndSettle();
    expect(tester.widget<StoneCard>(card).stone.id, 'coral-slab');
  });

  test(
    'Площадки, фотографии и звуки каталога указывают на реальные данные',
    () async {
      final bundle = CatalogBundle(catalog);
      final stones = await Stone.load(bundle);
      final zones = await GardenZone.load(bundle);
      final ids = stones.map((stone) => stone.id).toSet();
      final collections = stones.map((stone) => stone.collectionId).toSet();
      final sounds = stones.map((stone) => stone.audio).nonNulls.toList();
      final recipes = jsonDecode(
        File('source_art/sound_recipes.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      const featured = {'millstone', 'coral-slab', 'petrified-wood'};
      expect(ids, containsAll(featured));
      expect(ids, hasLength(stones.length));
      expect(sounds.toSet(), hasLength(sounds.length));
      expect(
        sounds.toSet(),
        recipes.keys.map((name) => 'assets/audio/$name.wav').toSet(),
      );
      expect(collections, containsAll(zones.map((zone) => zone.collectionId)));
      expect(zones.map((zone) => zone.collectionId), [
        'collection_01',
        'collection_02',
        'collection_03',
        'collection_04',
        'collection_05',
      ]);
      expect(File(GardenMap.image).lengthSync(), greaterThan(0));

      for (final stone in stones) {
        expect(stone.description.toLowerCase(), isNot(contains('каталог')));
        expect(stone.description.toLowerCase(), isNot(contains('не указана')));
        if (stone.audio != null) {
          expect(stone.soundTitle, isNotEmpty);
          expect(stone.soundNote, isNotEmpty);
        }
        if (featured.contains(stone.id)) {
          expect(stone.catalogPage, isNotEmpty);
          expect(stone.image, isNotNull);
          expect(stone.audio, isNotNull);
        }
        for (final path in [stone.image, stone.audio].nonNulls) {
          expect(File(path).lengthSync(), greaterThan(0), reason: path);
        }
        if (stone.x != null) {
          expect(stone.x, inInclusiveRange(0, 1));
          expect(stone.y, inInclusiveRange(0, 1));
        }
      }
    },
  );

  test('Пропущенные координаты допустимы, неполная пара отклоняется', () {
    final entries = jsonDecode(catalog) as List;
    expect(
      Stone.parse(catalog).firstWhere((stone) => stone.id == 'septarian-43').x,
      isNull,
    );
    expect(
      () => Stone.parse(jsonEncode([...entries, entries.first])),
      throwsFormatException,
    );
    entries.first['x'] = -0.01;
    expect(() => Stone.parse(jsonEncode(entries)), throwsFormatException);
    entries.first.remove('x');
    expect(() => Stone.parse(jsonEncode(entries)), throwsFormatException);
  });

  testWidgets('Карта приближает площадки и открывает карточки по точкам', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: CatalogBundle(catalog),
        child: const GardenApp(),
      ),
    );
    await tester.pumpAndSettle();

    final overview = find.byKey(const ValueKey('map-reset'));
    final millstone = find.byKey(const ValueKey('map-millstone'));
    final viewer = find.byType(InteractiveViewer);
    final add = find.byTooltip('Приблизить карту');
    final camera = tester
        .widget<InteractiveViewer>(viewer)
        .transformationController!;
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(camera.value.getMaxScaleOnAxis(), greaterThan(1));
    await tester.tap(overview);
    await tester.pumpAndSettle();
    expect(camera.value.getMaxScaleOnAxis(), 1);

    await tester.ensureVisible(viewer);
    final center = tester.getCenter(viewer);
    final first = await tester.startGesture(center - const Offset(30, 0));
    final second = await tester.startGesture(center + const Offset(30, 0));
    for (var step = 0; step < 6; step++) {
      await first.moveBy(const Offset(-10, 0));
      await second.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await first.up();
    await second.up();
    await tester.pumpAndSettle();
    expect(camera.value.getMaxScaleOnAxis(), greaterThan(1));
    final previous = camera.value.getTranslation().x;
    final drag = await tester.startGesture(center);
    for (var step = 0; step < 6; step++) {
      await drag.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(camera.value.getTranslation().x, greaterThan(previous));
    final previousY = camera.value.getTranslation().y;
    final verticalDrag = await tester.startGesture(center);
    for (var step = 0; step < 6; step++) {
      await verticalDrag.moveBy(const Offset(0, 10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await verticalDrag.up();
    await tester.pumpAndSettle();
    expect(camera.value.getTranslation().y, greaterThan(previousY));
    await tester.ensureVisible(overview);
    await tester.tap(overview);
    await tester.pumpAndSettle();
    final page = tester.state<ScrollableState>(find.byType(Scrollable).first);
    final pageBefore = page.position.pixels;
    await tester.ensureVisible(viewer);
    await tester.timedDragFrom(
      tester.getCenter(viewer),
      const Offset(0, -72),
      const Duration(milliseconds: 250),
    );
    await tester.pumpAndSettle();
    expect(page.position.pixels, greaterThan(pageBefore));
    expect(camera.value.getMaxScaleOnAxis(), 1);

    await tester.ensureVisible(millstone);
    await tester.tap(millstone);
    await tester.pumpAndSettle();
    final card = find.byType(StoneCard);
    expect(
      find.descendant(of: card, matching: find.text('Зерно между жерновами')),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Закрыть карточку'));
    await tester.pumpAndSettle();

    const examples = {
      '01': 'millstone-fragment',
      '02': 'sample-20',
      '03': 'coral-slab',
      '04': 'collection-four-stones',
      '05': 'petrified-wood',
    };
    for (final MapEntry(key: number, value: stone) in examples.entries) {
      final marker = find.byKey(ValueKey('map-zone-collection_$number'));
      await tester.ensureVisible(marker);
      await tester.tap(marker);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<InteractiveViewer>(viewer)
            .transformationController!
            .value
            .getMaxScaleOnAxis(),
        greaterThan(2),
      );
      expect(marker, findsNothing);
      final point = find.byKey(ValueKey('map-$stone'));
      expect(point, findsOneWidget);
      if (number == '02' || number == '03') {
        await tester.ensureVisible(point);
        await tester.tap(point);
        await tester.pumpAndSettle();
        expect(tester.widget<StoneCard>(card).stone.id, stone);
        if (number == '03') {
          expect(
            find.descendant(of: card, matching: find.text('Прибой и пузырьки')),
            findsOneWidget,
          );
          expect(find.textContaining('жили одиночные кораллы'), findsOneWidget);
          expect(find.byKey(const ValueKey('audio-toggle')), findsOneWidget);
          expect(
            find.textContaining('художественная интерпретация'),
            findsNothing,
          );
        }
        await tester.tap(find.byTooltip('Закрыть карточку'));
        await tester.pumpAndSettle();
      }
      if (number == '05') break;
      await tester.ensureVisible(overview);
      await tester.tap(overview);
      await tester.pumpAndSettle();
    }

    final expand = find.byTooltip('Полноэкранная карта');
    await tester.ensureVisible(expand);
    await tester.tap(expand);
    await tester.pumpAndSettle();
    expect(find.text('Схема сада'), findsOneWidget);
    expect(find.byKey(const ValueKey('map-petrified-wood')), findsOneWidget);
    await tester.tap(find.text('Список экспонатов'));
    await tester.pumpAndSettle();
    final chip = find.byKey(const ValueKey('catalog-collection_05'));
    expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
    expect(find.byKey(const ValueKey('list-petrified-wood')), findsOneWidget);
    expect(find.text('Схема сада'), findsNothing);
  });

  testWidgets('Новая коллекция появляется из JSON', (tester) async {
    final entry = {
      ...((jsonDecode(catalog) as List).first as Map<String, dynamic>),
      'id': 'temporary-fixture',
      'collectionId': 'collection_11',
      'title': 'Тестовый образец',
      'x': null,
      'y': null,
    };
    final bundle = CatalogBundle(jsonEncode([entry]));
    await tester.pumpWidget(
      DefaultAssetBundle(bundle: bundle, child: const GardenApp()),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('catalog-collection_11')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('list-temporary-fixture')),
      findsOneWidget,
    );
  });

  testWidgets('Поиск по каталогу, просмотр фото и переход по коллекции', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: CatalogBundle(catalog),
        child: const GardenApp(),
      ),
    );
    await tester.pumpAndSettle();

    final search = find.byKey(const ValueKey('catalog-search'));
    await tester.ensureVisible(search);
    await tester.enterText(search, 'габбро которого нет');
    await tester.pumpAndSettle();
    expect(
      find.text('Ничего не найдено. Попробуйте изменить запрос.'),
      findsOneWidget,
    );

    await tester.enterText(search, 'ГЛАУКОНИТОВЫЙ песчаник');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('list-glauconitic-sandstone-60')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('list-limestone-tooth-6')), findsNothing);

    await tester.enterText(search, '№ 8');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('list-sandstone-teeth-7-9')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('list-sample-28')), findsNothing);

    await tester.enterText(search, '№20');
    await tester.pumpAndSettle();
    final result = find.byKey(const ValueKey('list-sample-20'));
    expect(find.text('Найдено карточек — 1'), findsOneWidget);
    await tester.ensureVisible(result);
    final stone = Stone.parse(catalog)
        .firstWhere((stone) => stone.id == 'sample-20');
    await tester.runAsync(
      () => precacheImage(AssetImage(stone.image!), tester.element(result)),
    );
    await tester.tap(result);
    await tester.pumpAndSettle();

    final card = find.byType(StoneCard);
    expect(tester.widget<StoneCard>(card).stone.id, 'sample-20');
    final photo = find.byTooltip('Открыть фото на весь экран');
    await tester.ensureVisible(photo);
    await tester.tap(photo);
    await tester.pumpAndSettle();
    final viewer = find.byType(InteractiveViewer);
    final camera = tester
        .widget<InteractiveViewer>(viewer)
        .transformationController!;
    await tester.tap(find.byTooltip('Приблизить фото'));
    await tester.pumpAndSettle();
    expect(camera.value.getMaxScaleOnAxis(), greaterThan(1));
    await tester.tap(find.byTooltip('Закрыть фото'));
    await tester.pumpAndSettle();
    expect(tester.widget<StoneCard>(card).stone.id, 'sample-20');

    final previous = find.widgetWithText(TextButton, 'Предыдущий');
    final next = find.widgetWithText(TextButton, 'Следующий');
    expect(tester.widget<TextButton>(previous).onPressed, isNull);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(tester.widget<StoneCard>(card).stone.id, 'sample-21');
    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(tester.widget<StoneCard>(card).stone.id, 'sample-20');

    final locate = find.text('Показать на схеме');
    await tester.ensureVisible(locate);
    await tester.tap(locate);
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    expect(
      find.byKey(const ValueKey('map-sample-20')).hitTestable(),
      findsOneWidget,
    );

    final openCatalog = find.text('Открыть каталог');
    await tester.ensureVisible(openCatalog);
    await tester.tap(openCatalog);
    await tester.pumpAndSettle();
    expect(find.text('Найдено карточек — 1'), findsOneWidget);
    final clear = find.byTooltip('Очистить поиск');
    await tester.ensureVisible(clear);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('catalog-collection_01')), findsOneWidget);
  });
}
