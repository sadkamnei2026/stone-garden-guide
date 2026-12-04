import 'package:flutter/material.dart';

import '../models/stone.dart';
import '../widgets/garden_map.dart';
import '../widgets/stone_card.dart';

typedef _CatalogData = ({List<Stone> stones, List<GardenZone> zones});

class GardenScreen extends StatefulWidget {
  const GardenScreen({super.key});

  @override
  State<GardenScreen> createState() => _GardenScreenState();
}

class _GardenScreenState extends State<GardenScreen> {
  final _catalogKey = GlobalKey();
  final _scroll = ScrollController();
  Future<_CatalogData>? _data;
  String _activeCollection = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _data ??= _load(DefaultAssetBundle.of(context));
  }

  Future<_CatalogData> _load(AssetBundle bundle) async {
    final (stones, zones) = await (
      Stone.load(bundle),
      GardenZone.load(bundle),
    ).wait;
    return (stones: stones, zones: zones);
  }

  Future<void> _open(Stone stone) => showDialog<void>(
    context: context,
    builder: (context) => StoneCard(stone: stone),
  );

  void _showCatalog([String? collection]) {
    if (collection != null) setState(() => _activeCollection = collection);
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
            return SingleChildScrollView(
              controller: _scroll,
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
                          final plan = _Plan(
                            stones: data.stones,
                            zones: data.zones
                                .where(
                                  (zone) =>
                                      groups.containsKey(zone.collectionId),
                                )
                                .toList(),
                            onOpen: _open,
                            onZone: (zone) => _showCatalog(zone.collectionId),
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
                              _Catalog(
                                key: _catalogKey,
                                groups: groups,
                                collections: keys,
                                total: data.stones.length,
                                selected: selected,
                                onSelect: (id) =>
                                    setState(() => _activeCollection = id),
                                onOpen: _open,
                                onMap: () => _scroll.animateTo(
                                  0,
                                  duration: const Duration(milliseconds: 280),
                                  curve: Curves.easeOut,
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
    required this.stones,
    required this.zones,
    required this.onOpen,
    required this.onZone,
  });

  final List<Stone> stones;
  final List<GardenZone> zones;
  final ValueChanged<Stone> onOpen;
  final ValueChanged<GardenZone> onZone;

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
              stones: stones,
              zones: zones,
              onOpen: onOpen,
              onZone: onZone,
            ),
            if (zones.isNotEmpty)
              Wrap(
                spacing: 8,
                children: [
                  for (final zone in zones)
                    TextButton.icon(
                      onPressed: () => onZone(zone),
                      icon: MapBadge(
                        number: collectionNumber(zone.collectionId),
                        size: 25,
                      ),
                      label: Text(zone.label),
                    ),
                ],
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
              child: Text(
                'Номера обозначают площадки с коллекциями. Остальные коллекции открываются в каталоге.',
                style: theme.textTheme.bodyMedium!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Catalog extends StatelessWidget {
  const _Catalog({
    super.key,
    required this.groups,
    required this.collections,
    required this.total,
    required this.selected,
    required this.onSelect,
    required this.onOpen,
    required this.onMap,
  });

  final Map<String, List<Stone>> groups;
  final List<String> collections;
  final int total;
  final String? selected;
  final ValueChanged<String> onSelect;
  final ValueChanged<Stone> onOpen;
  final VoidCallback onMap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visible = groups[selected] ?? const <Stone>[];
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
            TextButton(onPressed: onMap, child: const Text('К схеме')),
          ],
        ),
        if (total > 0)
          Text(
            'Всего карточек — $total',
            style: theme.textTheme.bodyMedium!.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        const SizedBox(height: 6),
        if (collections.isEmpty)
          const Text('В путеводителе пока нет экспонатов.'),
        Wrap(
          spacing: 7,
          runSpacing: 2,
          children: [
            for (final id in collections)
              ChoiceChip(
                key: ValueKey('catalog-$id'),
                label: Text(collectionLabel(id)),
                selected: id == selected,
                onSelected: (_) => onSelect(id),
              ),
          ],
        ),
        const SizedBox(height: 10),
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
                      onTap: () => onOpen(stone),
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
