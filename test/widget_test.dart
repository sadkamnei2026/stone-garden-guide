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
      Stone.parse(catalog).firstWhere((stone) => stone.id == 'coral-slab').x,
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

  testWidgets('Площадка открывает коллекцию, карточки доступны и без маркера', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 670);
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

    await tester.tap(find.byKey(const ValueKey('map-millstone')));
    await tester.pumpAndSettle();
    expect(find.byType(StoneCard), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(StoneCard),
        matching: find.text('Зерно между жерновами'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Закрыть карточку'));
    await tester.pumpAndSettle();

    for (final number in ['01', '04', '05', '03', '02']) {
      final collection = 'collection_$number';
      final marker = find.byKey(ValueKey('map-zone-$collection'));
      await tester.ensureVisible(marker);
      await tester.tap(marker);
      await tester.pumpAndSettle();
      final chip = find.byKey(ValueKey('catalog-$collection'));
      expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
    }
    expect(find.byKey(const ValueKey('list-sample-20')), findsOneWidget);
    final coral = find.byKey(const ValueKey('catalog-collection_03'));
    await tester.ensureVisible(coral);
    await tester.tap(coral);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-coral-slab')), findsNothing);
    final tile = find.byKey(const ValueKey('list-coral-slab'));
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(StoneCard),
        matching: find.text('Прибой и пузырьки'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('жили одиночные кораллы'), findsOneWidget);
    expect(find.byKey(const ValueKey('audio-toggle')), findsOneWidget);
    expect(find.textContaining('Каталог, с.'), findsNothing);
    expect(find.textContaining('Точное расположение'), findsNothing);
    expect(find.textContaining('художественная интерпретация'), findsNothing);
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
}
