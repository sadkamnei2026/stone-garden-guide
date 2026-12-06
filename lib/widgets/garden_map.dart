import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/stone.dart';

class GardenMapDrag extends Notification {
  const GardenMapDrag(this.active);

  final bool active;
}

class GardenMap extends StatefulWidget {
  const GardenMap({
    super.key,
    required this.stones,
    required this.zones,
    required this.onOpen,
    required this.onCatalog,
  });

  static const image = 'assets/map/garden_plan.webp';

  final List<Stone> stones;
  final List<GardenZone> zones;
  final ValueChanged<Stone> onOpen;
  final ValueChanged<String> onCatalog;

  @override
  GardenMapState createState() => GardenMapState();
}

class _MapSelection {
  const _MapSelection({this.zone, this.stone});

  final GardenZone? zone;
  final Stone? stone;
}

class GardenMapState extends State<GardenMap> {
  final _selected = ValueNotifier(const _MapSelection());

  void showStone(Stone stone) {
    if (stone.x == null || stone.y == null) return;
    final zone = widget.zones
        .where((zone) => zone.collectionId == stone.collectionId)
        .firstOrNull;
    _selected.value = _MapSelection(zone: zone, stone: stone);
  }

  Future<void> _expand() async {
    final collection = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Закрыть полноэкранную карту',
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: const Text('Схема сада'),
          ),
          body: SafeArea(
            minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: _pane(
              fullscreen: true,
              onCatalog: Navigator.of(context).pop,
            ),
          ),
        ),
      ),
    );
    if (mounted && collection != null) widget.onCatalog(collection);
  }

  Widget _pane({
    required ValueChanged<String> onCatalog,
    bool fullscreen = false,
  }) {
    return ValueListenableBuilder(
      valueListenable: _selected,
      builder: (context, selected, _) => _MapPane(
        zones: widget.zones,
        stones: widget.stones,
        selection: selected,
        onZone: (zone) => _selected.value = _MapSelection(zone: zone),
        onOpen: widget.onOpen,
        onCatalog: onCatalog,
        onExpand: fullscreen ? null : _expand,
      ),
    );
  }

  @override
  void dispose() {
    _selected.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _pane(onCatalog: widget.onCatalog);
}

class _MapPane extends StatefulWidget {
  const _MapPane({
    required this.zones,
    required this.stones,
    required this.selection,
    required this.onZone,
    required this.onOpen,
    required this.onCatalog,
    this.onExpand,
  });

  final List<GardenZone> zones;
  final List<Stone> stones;
  final _MapSelection selection;
  GardenZone? get zone => selection.zone;
  Stone? get target => selection.stone;
  final ValueChanged<GardenZone?> onZone;
  final ValueChanged<Stone> onOpen;
  final ValueChanged<String> onCatalog;
  final VoidCallback? onExpand;

  @override
  State<_MapPane> createState() => _MapPaneState();
}

class _MapPaneState extends State<_MapPane>
    with SingleTickerProviderStateMixin {
  static const _maxZoom = 7.0;
  static const _artSize = Size(1200, 740);
  static const _overviewMarkerSize = 48.0;
  static const _stoneTargetSize = 40.0;

  final _camera = TransformationController();
  final _dragPointers = <int>{};
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  )..addListener(() => _camera.value = _transition.transform(_motion.value));
  late Animatable<Matrix4> _transition;
  Size _viewport = Size.zero;

  bool get _fullscreen => widget.onExpand == null;
  bool get _overview => widget.zone == null && widget.target == null;

  List<Stone> get _visibleStones => [
    for (final stone in widget.stones)
      if (stone.x != null && stone.y != null && stone.id != widget.target?.id)
        if (_overview
            ? !stone.locationApproximate
            : stone.collectionId == widget.zone?.collectionId &&
                  widget.zone != null)
          stone,
    ?widget.target,
  ];

  Rect get _art => Alignment.center.inscribe(
    applyBoxFit(BoxFit.contain, _artSize, _viewport).destination,
    Offset.zero & _viewport,
  );

  Offset _point(double x, double y) =>
      Offset(_art.left + _art.width * x, _art.top + _art.height * y);

  Matrix4 _view(Offset center, double zoom) {
    final x = (_viewport.width / 2 - center.dx * zoom).clamp(
      _viewport.width * (1 - zoom),
      0.0,
    );
    final y = (_viewport.height / 2 - center.dy * zoom).clamp(
      _viewport.height * (1 - zoom),
      0.0,
    );
    return Matrix4.diagonal3Values(zoom, zoom, 1)..setTranslationRaw(x, y, 0);
  }

  void _move(Matrix4 target, {bool animate = true}) {
    _motion.stop();
    if (!animate || MediaQuery.disableAnimationsOf(context)) {
      _camera.value = target;
      return;
    }
    _transition = Matrix4Tween(
      begin: _camera.value,
      end: target,
    ).chain(CurveTween(curve: Curves.easeOutCubic));
    _motion.forward(from: 0);
  }

  void _focus({bool animate = true}) {
    if (_viewport.isEmpty) return;
    if (widget.target case final target?) {
      _move(_view(_point(target.x!, target.y!), 4.5), animate: animate);
      return;
    }
    final zone = widget.zone;
    if (zone == null) {
      _move(Matrix4.identity(), animate: animate);
      return;
    }
    final anchor = _point(zone.x, zone.y);
    var extent = Rect.fromCenter(
      center: anchor,
      width: _art.width * 0.15,
      height: _art.height * 0.15,
    );
    for (final stone in _visibleStones) {
      final point = _point(stone.x!, stone.y!);
      extent = extent.expandToInclude(Rect.fromPoints(point, point));
    }
    final zoom = math
        .min(
          (_viewport.width - 48) / extent.width,
          (_viewport.height - 48) / extent.height,
        )
        .clamp(1.0, 5.0);
    _move(_view(extent.center, zoom), animate: animate);
  }

  void _select(GardenZone? zone) {
    if (zone == widget.zone && widget.target == null) {
      _focus();
    } else {
      widget.onZone(zone);
    }
  }

  void _zoom(double factor) {
    if (_viewport.isEmpty) return;
    final current = _camera.value.getMaxScaleOnAxis();
    final zoom = (current * factor).clamp(1.0, _maxZoom);
    _move(_view(_camera.toScene(_viewport.center(Offset.zero)), zoom));
  }

  @override
  void didUpdateWidget(covariant _MapPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selection != widget.selection) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus();
      });
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final zone = widget.zone;
    final target = widget.target;
    final map = ClipRRect(
      borderRadius: BorderRadius.circular(13),
      child: LayoutBuilder(builder: _buildViewport),
    );
    final controls = _controls();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: _fullscreen ? MainAxisSize.max : MainAxisSize.min,
      children: [
        controls,
        const SizedBox(height: 6),
        if (_fullscreen)
          Expanded(child: map)
        else
          LayoutBuilder(
            builder: (context, bounds) => AspectRatio(
              aspectRatio: bounds.maxWidth < 430 ? 1.35 : _artSize.aspectRatio,
              child: map,
            ),
          ),
        if (!_overview)
          Row(
            children: [
              Expanded(
                child: Text(
                  target?.title ??
                      '${zone!.label} · ${collectionLabel(zone.collectionId)}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (zone != null)
                TextButton(
                  onPressed: () => widget.onCatalog(zone.collectionId),
                  child: const Text('Список экспонатов'),
                ),
            ],
          )
        else
          Wrap(
            spacing: 4,
            children: [
              for (final zone in widget.zones)
                TextButton.icon(
                  onPressed: () => _select(zone),
                  icon: MapBadge(
                    number: collectionNumber(zone.collectionId),
                    size: 24,
                  ),
                  label: Text(zone.label),
                ),
            ],
          ),
        if (widget.zones.isNotEmpty || target != null)
          Text(
            _overview
                ? 'Выберите площадку, чтобы увидеть её экспонаты.'
                : 'Точки с обводкой показывают примерное расположение.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
      ],
    );
  }

  Widget _controls() {
    return AnimatedBuilder(
      animation: _camera,
      builder: (context, _) {
        final zoom = _camera.value.getMaxScaleOnAxis();
        return Row(
          children: [
            TextButton(
              key: const ValueKey('map-reset'),
              onPressed: !_overview || zoom > 1.001
                  ? () => _select(null)
                  : null,
              child: const Text('Весь сад'),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Уменьшить карту',
              onPressed: zoom > 1.001 ? () => _zoom(1 / 1.45) : null,
              icon: const Icon(Icons.remove),
            ),
            IconButton(
              tooltip: 'Приблизить карту',
              onPressed: zoom < _maxZoom - 0.001 ? () => _zoom(1.45) : null,
              icon: const Icon(Icons.add),
            ),
            if (widget.onExpand case final expand?)
              IconButton(
                tooltip: 'Полноэкранная карта',
                onPressed: expand,
                icon: const Icon(Icons.fullscreen),
              ),
          ],
        );
      },
    );
  }

  Widget _buildViewport(BuildContext context, BoxConstraints bounds) {
    final size = bounds.biggest;
    if (_viewport != size) {
      _viewport = size;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _viewport == size) _focus(animate: false);
      });
    }
    final art = _art;
    final overview = _overview;
    final stones = _visibleStones;
    final viewer = InteractiveViewer(
      transformationController: _camera,
      minScale: 1,
      maxScale: _maxZoom,
      // На странице колесо прокручивает страницу. Жест щипка и кнопки масштабируют карту.
      scaleFactor: _fullscreen ? 200 : double.infinity,
      onInteractionStart: (_) => _motion.stop(),
      child: ColoredBox(
        color: const Color(0xffe0e7cc),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fromRect(
              rect: art,
              child: Image.asset(
                GardenMap.image,
                fit: BoxFit.fill,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) =>
                    const Center(child: Text('Схема недоступна')),
              ),
            ),
            AnimatedBuilder(
              animation: _camera,
              builder: (context, _) => Stack(
                children: [
                  if (overview)
                    for (final item in widget.zones)
                      _pin(
                        _point(item.x, item.y),
                        key: ValueKey('map-zone-${item.collectionId}'),
                        label:
                            '${item.label} · ${collectionLabel(item.collectionId)}',
                        onPressed: () => _select(item),
                        child: MapBadge(
                          number: collectionNumber(item.collectionId),
                        ),
                      ),
                  for (final stone in stones)
                    _pin(
                      _point(stone.x!, stone.y!),
                      key: ValueKey('map-${stone.id}'),
                      label: '${stone.title} на схеме',
                      onPressed: () => widget.onOpen(stone),
                      targetSize: overview
                          ? _overviewMarkerSize
                          : _stoneTargetSize,
                      selected: stone.id == widget.target?.id,
                      child: overview
                          ? const MapBadge(
                              icon: Icons.place_outlined,
                              approximate: false,
                            )
                          : _StoneDot(
                              approximate: stone.locationApproximate,
                              highlighted: stone.id == widget.target?.id,
                            ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (_fullscreen) return viewer;

    void releasePointer(PointerEvent event) {
      if (_dragPointers.remove(event.pointer) && _dragPointers.isEmpty) {
        const GardenMapDrag(false).dispatch(context);
      }
    }

    return Listener(
      onPointerDown: (event) {
        if (_dragPointers.isNotEmpty ||
            _camera.value.getMaxScaleOnAxis() > 1.001) {
          final first = _dragPointers.isEmpty;
          _dragPointers.add(event.pointer);
          if (first) const GardenMapDrag(true).dispatch(context);
        }
      },
      onPointerUp: releasePointer,
      onPointerCancel: releasePointer,
      child: viewer,
    );
  }

  Widget _pin(
    Offset center, {
    required Key key,
    required String label,
    required VoidCallback onPressed,
    required Widget child,
    double targetSize = _overviewMarkerSize,
    bool selected = false,
  }) {
    final size = targetSize / _camera.value.getMaxScaleOnAxis();
    return Positioned(
      left: center.dx - size / 2,
      top: center.dy - size / 2,
      width: size,
      height: size,
      child: FittedBox(
        child: SizedBox.square(
          dimension: targetSize,
          child: Tooltip(
            message: label,
            excludeFromSemantics: true,
            child: TextButton(
              key: key,
              onPressed: onPressed,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                shape: const CircleBorder(),
              ),
              child: Semantics(
                label: label,
                selected: selected ? true : null,
                excludeSemantics: true,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StoneDot extends StatelessWidget {
  const _StoneDot({required this.approximate, required this.highlighted});

  final bool approximate;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    const cream = Color(0xfffff7e4);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: approximate ? cream : const Color(0xff234832),
        border: Border.all(
          color: approximate ? const Color(0xff833d2a) : cream,
          width: 2.5,
        ),
        shape: BoxShape.circle,
        boxShadow: [
          const BoxShadow(color: Color(0x50102112), blurRadius: 4),
          if (highlighted)
            const BoxShadow(color: Color(0xff234832), spreadRadius: 3),
        ],
      ),
      child: SizedBox.square(dimension: highlighted ? 23 : 16),
    );
  }
}

class MapBadge extends StatelessWidget {
  const MapBadge({
    super.key,
    this.number,
    this.icon,
    this.approximate = true,
    this.size = 38,
  });

  final int? number;
  final IconData? icon;
  final bool approximate;
  final double size;

  @override
  Widget build(BuildContext context) {
    const cream = Color(0xfffff7e4);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: approximate ? const Color(0xff833d2a) : const Color(0xff234832),
        shape: BoxShape.circle,
        border: Border.all(color: cream, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x350f2718),
            blurRadius: 5,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: number == null
          ? Icon(
              icon ?? Icons.collections_bookmark_outlined,
              color: cream,
              size: size * 0.55,
            )
          : Text(
              '$number',
              style: TextStyle(
                color: cream,
                fontSize: size * 0.43,
                fontWeight: FontWeight.bold,
              ),
            ),
    );
  }
}
