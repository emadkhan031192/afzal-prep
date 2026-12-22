import 'dart:convert';

import 'package:flutter/services.dart';

import 'models.dart';

class PrepDataRepository {
  const PrepDataRepository({
    this.catalogPath = 'assets/data/catalog.json',
    this.starterPath = 'assets/data/starter.json',
    this.syllabusPath = 'assets/data/syllabus.json',
    this.pinsPath = 'assets/data/pins.json',
  });

  final String catalogPath;
  final String starterPath;
  final String syllabusPath;
  final String pinsPath;

  Future<PrepData> load() async {
    final catalogSource = await rootBundle.loadString(catalogPath);
    var syllabus = const <SyllabusEntry>[];
    try {
      final raw = await rootBundle.loadString(syllabusPath);
      syllabus = parseSyllabusJson(raw);
    } catch (_) {
      syllabus = const [];
    }
    final data = PrepData.fromCatalogJson(catalogSource, syllabus: syllabus);
    try {
      final raw = await rootBundle.loadString(pinsPath);
      data.pins = PinsConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {}
    final starterSource = await rootBundle.loadString(starterPath);
    data.ingestPackJson(jsonDecode(starterSource) as Map<String, dynamic>);
    return data;
  }

  static List<SyllabusEntry> parseSyllabusJson(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return ((json['syllabus'] as List<dynamic>?) ?? const [])
        .map((e) => SyllabusEntry.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }
}
