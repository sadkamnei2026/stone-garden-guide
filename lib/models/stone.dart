import 'dart:convert';

import 'package:flutter/services.dart';

class Stone {
  const Stone({
    required this.id,
    required this.title,
    required this.description,
    this.x,
    this.y,
    this.collectionId,
    this.catalogNumber,
    this.image,
    this.audio,
    this.soundTitle,
    this.soundNote,
    this.catalogPage,
    this.locationApproximate = true,
  });

  final String id;
  final String title;
  final String description;
  final double? x;
  final double? y;
  final String? collectionId;
  final String? catalogNumber;
  final String? image;
  final String? audio;
  final String? soundTitle;
  final String? soundNote;
  final String? catalogPage;
  final bool locationApproximate;

  static Future<List<Stone>> load(AssetBundle bundle) async =>
      parse(await bundle.loadString('assets/data/stones.json'));

  static List<Stone> parse(String source) {
    final data = jsonDecode(source);
    if (data is! List) throw const FormatException('Ожидается массив камней');

    final ids = <String>{};
    return [for (final entry in data) _parseEntry(entry, ids)];
  }

  static Stone _parseEntry(Object? entry, Set<String> ids) {
    if (entry is! Map<String, dynamic>) {
      throw const FormatException('Запись о камне должна быть объектом');
    }
    final id = _requiredText(entry, 'id');
    if (!ids.add(id)) throw FormatException('Повторяющийся ID: $id');
    final approximate = entry['locationApproximate'];
    if (approximate != null && approximate is! bool) {
      throw const FormatException(
        'locationApproximate должно быть true или false',
      );
    }
    if ((entry['x'] == null) != (entry['y'] == null)) {
      throw const FormatException('Задайте обе координаты или пропустите их');
    }
    return Stone(
      id: id,
      title: _requiredText(entry, 'title'),
      description: _requiredText(entry, 'description'),
      x: entry['x'] == null ? null : _coordinate(entry, 'x'),
      y: entry['y'] == null ? null : _coordinate(entry, 'y'),
      collectionId: _optionalText(entry, 'collectionId'),
      catalogNumber: _optionalText(entry, 'catalogNumber'),
      image: _optionalText(entry, 'image'),
      audio: _optionalText(entry, 'audio'),
      soundTitle: _optionalText(entry, 'soundTitle'),
      soundNote: _optionalText(entry, 'soundNote'),
      catalogPage: _optionalText(entry, 'catalogPage'),
      locationApproximate: entry['x'] == null || (approximate as bool? ?? true),
    );
  }

  static String _requiredText(Map<String, dynamic> entry, String key) =>
      _optionalText(entry, key) ?? (throw FormatException('Пустое поле $key'));

  static String? _optionalText(Map<String, dynamic> entry, String key) {
    final value = entry[key];
    if (value == null) return null;
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('$key должно быть непустой строкой');
    }
    return value.trim();
  }

  static double _coordinate(Map<String, dynamic> entry, String key) {
    final value = entry[key];
    if (value is! num || !value.isFinite || value < 0 || value > 1) {
      throw FormatException('$key должно быть числом от 0 до 1');
    }
    return value.toDouble();
  }
}

String collectionLabel(String? id) {
  final number = collectionNumber(id);
  return number == null ? 'Другие экспонаты' : 'Коллекция №$number';
}

int? collectionNumber(String? id) => id == null
    ? null
    : int.tryParse(id.replaceFirst(RegExp(r'^collection_'), ''));

class GardenZone {
  const GardenZone(this.collectionId, this.label, this.x, this.y);

  final String collectionId;
  final String label;
  final double x;
  final double y;

  static Future<List<GardenZone>> load(AssetBundle bundle) async {
    final data = jsonDecode(
      await bundle.loadString('assets/data/map_zones.json'),
    );
    if (data is! List) throw const FormatException('Ожидается массив площадок');
    final keys = <String>{};
    return data.map((entry) {
      if (entry is! Map<String, dynamic>) {
        throw const FormatException('Площадка должна быть объектом');
      }
      final id = Stone._requiredText(entry, 'collectionId');
      if (!keys.add(id)) throw FormatException('Повтор площадки: $id');
      return GardenZone(
        id,
        Stone._requiredText(entry, 'label'),
        Stone._coordinate(entry, 'x'),
        Stone._coordinate(entry, 'y'),
      );
    }).toList();
  }
}
