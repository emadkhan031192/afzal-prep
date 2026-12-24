import 'dart:convert';
import 'dart:io';

import 'package:afzal_prep/features/prep/models.dart';
import 'package:afzal_prep/features/prep/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

PrepQuestion q(String text, List<String> options) => PrepQuestion(
  id: 'x',
  subjectId: 's',
  topicId: 't',
  text: text,
  options: options,
  correctIndex: 0,
);

void main() {
  test('v1.3.6 ETEA English options get A B C D labels', () {
    final en = q('Who is the founder of Pakistan?', ['A', 'B', 'C', 'D']);
    expect(en.englishOptionLabels, isTrue);
    expect(optionLetterFor(en, 0), 'A');
    expect(optionLetterFor(en, 3), 'D');
    final ur = q('پاکستان کے بانی کون ہیں؟', ['الف', 'ب', 'ج', 'د']);
    expect(ur.englishOptionLabels, isFalse);
    expect(optionLetterFor(ur, 0), 'الف');
  });

  test('v1.3.6 syllabus post names repaired, no generic titles', () {
    final raw = File('assets/data/syllabus.json').readAsStringSync();
    expect(raw.contains('http://') || raw.contains('https://'), isFalse);
    final payload = jsonDecode(raw) as Map<String, dynamic>;
    final entries = (payload['syllabus'] as List).cast<Map<String, dynamic>>();
    expect(entries.length, (payload['counts'] as Map)['published']);
    for (final e in entries) {
      final post = e['post'] as String;
      expect(post, isNot('Various Posts'), reason: e['id'] as String);
      expect(post.startsWith('Advertisement'), isFalse, reason: post);
      expect(post.startsWith('Course Content'), isFalse, reason: post);
    }
    final p761 = entries.where((e) => e['projectCode'] == '761').toList();
    expect(p761.where((e) => e['post'] == 'Accounts Officer').length, 1);
    final repair = (payload['counts'] as Map)['postNameRepair'] as Map;
    expect(repair['renamed_generic'], greaterThan(0));
    final teaching = entries.where(
      (e) => (e['id'] as String).startsWith('etea-teaching-'),
    );
    expect(teaching.length, 8);
  });

  test('v1.3.6 icon mark is large in 512 icon', () {
    final bytes = File('assets/branding/icon-512.png').readAsBytesSync();
    expect(bytes.length, greaterThan(5000));
    // PNG IHDR width/height
    expect(bytes.sublist(16, 20), [0, 0, 2, 0]); // 512
  });
}
