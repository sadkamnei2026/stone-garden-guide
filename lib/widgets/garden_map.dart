import 'package:flutter/material.dart';

import '../models/stone.dart';

class GardenMap extends StatelessWidget {
  const GardenMap({
    super.key,
    required this.stones,
    required this.zones,
    required this.onOpen,
    required this.onZone,
  });

  static const image = 'assets/map/garden_plan.webp';
  static const markerSize = 48.0;

  final List<Stone> stones;
  final List<GardenZone> zones;
  final ValueChanged<Stone> onOpen;
  final ValueChanged<GardenZone> onZone;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1200 / 740,
      child: LayoutBuilder(
        builder: (context, bounds) {
          return Stack(
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: Image.asset(
                    image,
                    fit: BoxFit.fill,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const ColoredBox(
                      color: Color(0xffdce1c4),
                      child: Center(child: Text('Схема недоступна')),
                    ),
                  ),
                ),
              ),
              for (final zone in zones)
                _pin(
                  bounds,
                  zone.x,
                  zone.y,
                  key: ValueKey('map-zone-${zone.collectionId}'),
                  label:
                      '${zone.label} · ${collectionLabel(zone.collectionId)}',
                  onPressed: () => onZone(zone),
                  badge: MapBadge(number: collectionNumber(zone.collectionId)),
                ),
              for (final stone in stones)
                if (stone.x != null && stone.y != null)
                  _pin(
                    bounds,
                    stone.x!,
                    stone.y!,
                    key: ValueKey('map-${stone.id}'),
                    label: '${stone.title} на схеме',
                    onPressed: () => onOpen(stone),
                    badge: MapBadge(
                      icon: Icons.place_outlined,
                      approximate: stone.locationApproximate,
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }

  Widget _pin(
    BoxConstraints bounds,
    double x,
    double y, {
    required Key key,
    required String label,
    required VoidCallback onPressed,
    required MapBadge badge,
  }) {
    return Positioned(
      left: (x * bounds.maxWidth - markerSize / 2).clamp(
        0.0,
        (bounds.maxWidth - markerSize).clamp(0.0, double.infinity),
      ),
      top: (y * bounds.maxHeight - markerSize / 2).clamp(
        0.0,
        (bounds.maxHeight - markerSize).clamp(0.0, double.infinity),
      ),
      width: markerSize,
      height: markerSize,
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
          child: Semantics(label: label, excludeSemantics: true, child: badge),
        ),
      ),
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
