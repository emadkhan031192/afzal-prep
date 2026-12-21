import 'dart:convert';

import 'package:flutter/services.dart';

import 'models.dart';

class PrepDataRepository {
  const PrepDataRepository({
    this.catalogPath = 'assets/data/catalog.json',
    this.starterPath = 'assets/data/starter.json',
    this.syllabusPath = 'assets/data/syllabus_sample.json',
  });

  final String catalogPath;
  final String starterPath;
  final String syllabusPath;

  Future<PrepData> load() async {
    final catalogSource = await rootBundle.loadString(catalogPath);
    var syllabus = const <SyllabusEntry>[];
    try {
      final raw = await rootBundle.loadString(syllabusPath);
      final json = jsonDecode(raw) as Map<String, dynamic>;
      syllabus = ((json['syllabus'] as List<dynamic>?) ?? const [])
          .map((e) => SyllabusEntry.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);
    } catch (_) {
      syllabus = const [];
    }
    final data = PrepData.fromCatalogJson(catalogSource, syllabus: syllabus);
    final starterSource = await rootBundle.loadString(starterPath);
    data.ingestPackJson(jsonDecode(starterSource) as Map<String, dynamic>);
    return data;
  }
}
