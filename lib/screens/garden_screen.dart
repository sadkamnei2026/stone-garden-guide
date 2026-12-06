import 'package:flutter/material.dart';

import '../models/stone.dart';
import '../widgets/garden_map.dart';
import '../widgets/stone_card.dart';

typedef _CatalogData = ({List<Stone> stones, List<GardenZone> zones});

class GardenScreen extends StatefulWidget {
  const GardenScreen({super.key, this.initialStoneId});

  final String? initialStoneId;

  @override
  State<GardenScreen> createState() => _GardenScreenState();
}

class _GardenScreenState extends State<GardenScreen> {
  final _catalogKey = GlobalKey<_CatalogState>();
  final _mapKey = GlobalKey<GardenMapState>();
  final _scroll = ScrollController();
  Future<_CatalogData>? _data;
  String _activeCollection = '';
  bool _mapDragging = false;
  bool _handledLink = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _data ??= _load(DefaultAssetBundle.of(context));
  }

  Future<_CatalogData> _load(AssetBundle bundle) async {
    final linkedId = widget.initialStoneId;
    final (stones, zones) = await (
      Stone.load(bundle),
      GardenZone.load(bundle),
    ).wait;
    if (mounted && !_handledLink && linkedId != null && linkedId.isNotEmpty) {
      _handledLink = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final linked = stones
            .where((stone) => stone.id == linkedId)
            .firstOrNull;
        if (linked == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Экспонат по ссылке не найден.')),
          );
          return;
        }
        _open(
          linked,
          stones
              .where((stone) => stone.collectionId == linked.collectionId)
              .toList(),
        );
      });
    }
    return (stones: stones, zones: zones);
  }

  Future<void> _open(Stone stone, List<Stone> collection) async {
    var index = collection.indexOf(stone);
    final count = collection.length;
    final route = DialogRoute<Stone>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final current = collection[index];
          return StoneCard(
            key: ValueKey(current.id),
            stone: current,
            shareUrl: Uri.https(
              'sadkamnei2026.github.io',
              '/stone-garden-guide/',
              {'stone': current.id},
            ),
            onShowOnMap: current.x != null && current.y != null
                ? () => Navigator.of(context).pop(current)
                : null,
            onPrevious: index > 0 ? () => update(() => index--) : null,
            onNext: index + 1 < count ? () => update(() => index++) : null,
          );
        },
      ),
    );
    final target = await Navigator.of(context, rootNavigator: true).push(route);
    if (target == null) return;
    // Дождаться завершения диалога и восстановления фокуса страницы.
    await route.completed;
    if (!mounted) return;
    _mapKey.currentState?.showStone(target);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !_scroll.hasClients) return;
    final map = _mapKey.currentContext?.findRenderObject();
    if (map != null && map.attached) {
      _scroll.position.ensureVisible(map);
    }
  }

  void _showCatalog([String? collection]) {
    if (collection != null) {
      _catalogKey.currentState?.clearSearch();
      setState(() => _activeCollection = collection);
    }
    final catalog = _catalogKey.currentContext;
    if (catalog != null) {
      Scrollable.ensureVisible(
        catalog,
        duration: const Duration(milliseconds: 280),
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            final page = SingleChildScrollView(
              controller: _scroll,
              physics: _mapDragging
                  ? const NeverScrollableScrollPhysics()
                  : null,
              padding: EdgeInsets.fromLTRB(
                wide ? 40 : 18,
                wide ? 28 : 12,
                wide ? 40 : 18,
                36,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1140),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.landscape_outlined, size: 24),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Путеводитель по саду',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Divider(height: 1),
                      SizedBox(height: wide ? 36 : 22),
                      FutureBuilder<_CatalogData>(
                        future: _data,
                        builder: (context, snapshot) {
                          final data = snapshot.data;
                          if (data == null) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _Intro(wide: wide),
                                const SizedBox(height: 18),
                                if (snapshot.hasError) ...[
                                  const Text(
                                    'Не удалось загрузить путеводитель.',
                                  ),
                                  TextButton(
                                    onPressed: () => setState(() {
                                      final bundle = DefaultAssetBundle.of(
                                        context,
                                      );
                                      bundle.evict('assets/data/stones.json');
                                      bundle.evict(
                                        'assets/data/map_zones.json',
                                      );
                                      _data = _load(bundle);
                                    }),
                                    child: const Text('Повторить'),
                                  ),
                                ] else
                                  const LinearProgressIndicator(
                                    semanticsLabel: 'Загрузка экспонатов',
                                  ),
                              ],
                            );
                          }

                          final groups = <String, List<Stone>>{};
                          for (final stone in data.stones) {
                            (groups[stone.collectionId ?? 'other'] ??= []).add(
                              stone,
                            );
                          }
                          final keys = groups.keys.toList()..sort();
                          final selected = groups.containsKey(_activeCollection)
                              ? _activeCollection
                              : keys.firstOrNull;
                          void openStone(Stone stone) {
                            _open(
                              stone,
                              groups[stone.collectionId ?? 'other']!,
                            );
                          }

                          final plan = _Plan(
                            mapKey: _mapKey,
                            stones: data.stones,
                            zones: data.zones
                                .where(
                                  (zone) =>
                                      groups.containsKey(zone.collectionId),
                                )
                                .toList(),
                            onOpen: openStone,
                            onCatalog: _showCatalog,
                          );
                          final intro = _Intro(
                            wide: wide,
                            onCatalog: _showCatalog,
                          );

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (wide)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Flexible(flex: 4, child: intro),
                                    const SizedBox(width: 36),
                                    Expanded(flex: 7, child: plan),
                                  ],
                                )
                              else ...[
                                intro,
                                const SizedBox(height: 20),
                                plan,
                              ],
                              SizedBox(height: wide ? 40 : 24),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: (constraints.maxHeight - 52).clamp(
                                    0.0,
                                    double.infinity,
                                  ),
                                ),
                                child: _Catalog(
                                  key: _catalogKey,
                                  groups: groups,
                                  collections: keys,
                                  stones: data.stones,
                                  selected: selected,
                                  onSelect: (id) =>
                                      setState(() => _activeCollection = id),
                                  onOpen: openStone,
                                  onMap: () => _scroll.animateTo(
                                    0,
                                    duration: const Duration(milliseconds: 280),
                                    curve: Curves.easeOut,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
            return NotificationListener<GardenMapDrag>(
              onNotification: (drag) {
                setState(() => _mapDragging = drag.active);
                return true;
              },
              child: page,
            );
          },
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.wide, this.onCatalog});

  final bool wide;
  final VoidCallback? onCatalog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Сад камней',
            style: theme.textTheme.displayMedium!.copyWith(
              fontFamily: 'PT Serif',
              fontSize: wide ? 64 : 46,
              height: 1.07,
              letterSpacing: -1,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Выберите площадку на схеме или найдите камень в каталоге. В карточке можно рассмотреть фото и послушать звуковой образ.',
          style: theme.textTheme.bodyLarge!.copyWith(
            fontSize: wide ? 20 : 17,
            height: 1.35,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (onCatalog != null) ...[
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onCatalog,
            icon: const Icon(Icons.collections_bookmark_outlined),
            label: const Text('Открыть каталог'),
          ),
        ],
      ],
    );
  }
}

class _Plan extends StatelessWidget {
  const _Plan({
    required this.mapKey,
    required this.stones,
    required this.zones,
    required this.onOpen,
    required this.onCatalog,
  });

  final GlobalKey<GardenMapState> mapKey;
  final List<Stone> stones;
  final List<GardenZone> zones;
  final ValueChanged<Stone> onOpen;
  final ValueChanged<String> onCatalog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(3, 0, 3, 10),
              child: Semantics(
                header: true,
                child: Text(
                  'Приблизительная схема сада',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ),
            GardenMap(
              key: mapKey,
              stones: stones,
              zones: zones,
              onOpen: onOpen,
              onCatalog: onCatalog,
            ),
          ],
        ),
      ),
    );
  }
}

class _Catalog extends StatefulWidget {
  const _Catalog({
    super.key,
    required this.groups,
    required this.collections,
    required this.stones,
    required this.selected,
    required this.onSelect,
    required this.onOpen,
    required this.onMap,
  });

  final Map<String, List<Stone>> groups;
  final List<String> collections;
  final List<Stone> stones;
  final String? selected;
  final ValueChanged<String> onSelect;
  final ValueChanged<Stone> onOpen;
  final VoidCallback onMap;

  @override
  State<_Catalog> createState() => _CatalogState();
}

class _CatalogState extends State<_Catalog> {
  static final _words = RegExp(r'[a-zа-я0-9]+');
  static final _digits = RegExp(r'[0-9]+');
  static final _range = RegExp(r'^([0-9]+)\s*[-–—]\s*([0-9]+)$');
  final _search = TextEditingController();

  static String _normalize(String value) =>
      value.toLowerCase().replaceAll('ё', 'е');

  bool _matches(Stone stone, List<String> query) {
    final description = _normalize('${stone.title} ${stone.description}');
    final number = _normalize(stone.catalogNumber ?? '');
    final range = _range.firstMatch(number);
    final first = int.tryParse(range?[1] ?? '');
    final last = int.tryParse(range?[2] ?? '');
    final numbers = _digits
        .allMatches(number)
        .map((match) => int.tryParse(match[0]!))
        .toSet();
    return query.every((term) {
      final target = int.tryParse(term, radix: 10);
      if (target == null) {
        return description.contains(term) ||
            _words.allMatches(number).any((part) => part[0] == term);
      }
      return numbers.contains(target) ||
          (first != null && last != null && target >= first && target <= last);
    });
  }

  void clearSearch() {
    if (_search.text.isEmpty) return;
    _search.clear();
    setState(() {});
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _words
        .allMatches(_normalize(_search.text))
        .map((part) => part[0]!)
        .toList();
    final searching = query.isNotEmpty;
    final visible = searching
        ? widget.stones.where((stone) => _matches(stone, query)).toList()
        : widget.groups[widget.selected] ?? const <Stone>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'Каталог экспонатов',
                  style: theme.textTheme.headlineSmall!.copyWith(
                    fontFamily: 'PT Serif',
                  ),
                ),
              ),
            ),
            TextButton(onPressed: widget.onMap, child: const Text('К схеме')),
          ],
        ),
        if (widget.stones.isNotEmpty) ...[
          TextField(
            key: const ValueKey('catalog-search'),
            controller: _search,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Название, порода или номер',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
              ),
              filled: true,
              fillColor: theme.colorScheme.surface,
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Очистить поиск',
                      onPressed: clearSearch,
                      icon: const Icon(Icons.close),
                    ),
            ),
          ),
          const SizedBox(height: 9),
          Text(
            searching
                ? 'Найдено карточек — ${visible.length}'
                : 'Всего карточек — ${widget.stones.length}',
            style: theme.textTheme.bodyMedium!.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (widget.collections.isEmpty)
          const Text('В путеводителе пока нет экспонатов.'),
        if (!searching)
          Wrap(
            spacing: 7,
            runSpacing: 2,
            children: [
              for (final id in widget.collections)
                ChoiceChip(
                  key: ValueKey('catalog-$id'),
                  label: Text(collectionLabel(id)),
                  selected: id == widget.selected,
                  onSelected: (_) => widget.onSelect(id),
                ),
            ],
          ),
        const SizedBox(height: 10),
        if (searching && visible.isEmpty)
          const Text('Ничего не найдено. Попробуйте изменить запрос.'),
        LayoutBuilder(
          builder: (context, bounds) {
            final columns = bounds.maxWidth >= 1020
                ? 3
                : (bounds.maxWidth >= 620 ? 2 : 1);
            const spacing = 10.0;
            final itemWidth =
                (bounds.maxWidth - spacing * (columns - 1)) / columns;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final stone in visible)
                  SizedBox(
                    width: itemWidth,
                    child: _CatalogTile(
                      stone: stone,
                      onTap: () {
                        FocusScope.of(context).unfocus();
                        widget.onOpen(stone);
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _CatalogTile extends StatelessWidget {
  const _CatalogTile({required this.stone, required this.onTap});

  final Stone stone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final image = stone.image;
    const placeholder = Center(child: Icon(Icons.image_outlined));
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('list-${stone.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: ColoredBox(
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: SizedBox(
                    width: 74,
                    height: 64,
                    child: image == null
                        ? placeholder
                        : Image.asset(
                            image,
                            fit: BoxFit.cover,
                            excludeFromSemantics: true,
                            errorBuilder: (_, _, _) => placeholder,
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(stone.title, style: theme.textTheme.titleMedium),
                    if (stone.soundTitle case final title?)
                      Text(
                        title,
                        style: theme.textTheme.bodyMedium!.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              if (stone.audio != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 3, 0),
                  child: Icon(
                    Icons.headphones_outlined,
                    size: 19,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
