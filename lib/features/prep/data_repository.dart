import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'models.dart';

class PrepDataRepository {
  const PrepDataRepository({
    this.catalogPath = 'assets/data/catalog.json',
    this.starterPath = 'assets/data/starter.json',
    this.syllabusPath = 'assets/data/syllabus.json',
    this.pinsPath = 'assets/data/pins.json',
    this.mostRepeatedPath = 'assets/data/most_repeated.json',
    this.mostRepeatedSubjectsPath =
        'assets/data/most_repeated_subjects.json.gz',
  });

  final String catalogPath;
  final String starterPath;
  final String syllabusPath;
  final String pinsPath;
  final String mostRepeatedPath;
  final String mostRepeatedSubjectsPath;

  Future<PrepData> load() async {
    final catalogSource = await rootBundle.loadString(catalogPath);
    var syllabus = const <SyllabusEntry>[];
    try {
      final raw = await rootBundle.loadString(syllabusPath);
      syllabus = parseSyllabusJson(raw);
    } catch (_) {
      syllabus = const [];
    }
    var mostRepeated = const <MostRepeatedItem>[];
    var mostRepeatedCollections = 0;
    try {
      final raw = await rootBundle.loadString(mostRepeatedPath);
      final json = jsonDecode(raw) as Map<String, dynamic>;
      mostRepeatedCollections = json['collectionsCounted'] as int? ?? 0;
      mostRepeated = [
        for (final item in (json['items'] as List<dynamic>? ?? const []))
          MostRepeatedItem(
            repeats: (item as Map<String, dynamic>)['repeats'] as int? ?? 0,
            question: PrepQuestion.fromPackJson(
              item['question'] as Map<String, dynamic>,
            ),
          ),
      ];
    } catch (_) {}
    var subjectSets = const <SubjectRepeatedSet>[];
    try {
      final bytes = await rootBundle.load(mostRepeatedSubjectsPath);
      final raw = utf8.decode(gzip.decode(bytes.buffer.asUint8List()));
      final json = jsonDecode(raw) as Map<String, dynamic>;
      subjectSets = [
        for (final item in (json['sets'] as List<dynamic>? ?? const []))
          SubjectRepeatedSet.fromJson(item as Map<String, dynamic>),
      ];
    } catch (_) {}
    final data = PrepData.fromCatalogJson(
      catalogSource,
      syllabus: syllabus,
      mostRepeated: mostRepeated,
      mostRepeatedCollections: mostRepeatedCollections,
      mostRepeatedSubjectSets: subjectSets,
    );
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
