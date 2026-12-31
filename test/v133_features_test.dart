import 'dart:convert';
import 'dart:io';

import 'package:afzal_prep/features/prep/calc_logic.dart';
import 'package:afzal_prep/features/prep/home_screen.dart';
import 'package:afzal_prep/features/prep/models.dart';
import 'package:afzal_prep/features/prep/most_repeated_screen.dart';
import 'package:afzal_prep/features/prep/preps_screen.dart';
import 'package:afzal_prep/features/prep/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  group('smart calculators', () {
    test('teaching BA/MA + ADE/MEd route exact /100 and /200', () {
      final r = teachingAcademic(
        sscPercent: 80,
        hsscPercent: 70,
        degreeRoute: TeachingDegreeRoute.baMa,
        baPercent: 60,
        maPercent: 70,
        profRoute: TeachingProfRoute.adeMed,
        profPercent: 80,
        medPercent: 90,
        msPercent: 0,
        testMarks: 60,
      );
      // 12 + 14 + 12 + 10.5 + 12 + 4.5 = 65
      expect(r.academic, closeTo(65, 0.001));
      expect(r.total200, closeTo(125, 0.001));
    });

    test('teaching BS + BS Education route max 100', () {
      final r = teachingAcademic(
        sscPercent: 100,
        hsscPercent: 100,
        degreeRoute: TeachingDegreeRoute.bs4,
        bsPercent: 100,
        profRoute: TeachingProfRoute.bsEducation,
        bsEducationPercent: 100,
        msPercent: 100,
        phdPercent: 100,
      );
      expect(r.academic, closeTo(100, 0.001));
    });

    test('percentInput direct percent wins over obtained/total', () {
      expect(percentInput(obtained: 500, total: 1100, directPercent: 80), 80);
      expect(percentInput(obtained: 550, total: 1100), 50);
    });

    test('kppsc /20 exact, rounded, estimate labelled value', () {
      final r = kppscAcademic([80, 70, 60, 90]);
      expect(r.exact, closeTo(15, 0.001));
      expect(r.rounded, 15);
      expect(r.estimate100, isNull);
      final e = kppscAcademic(
        [80, 70, 60, 90],
        hifzMarks: 5,
        screeningPercent: 50,
      );
      expect(e.estimate100, closeTo(15 + 5 + 40, 0.001));
    });

    test('mdcat aggregate and reverse needed marks', () {
      expect(
        mdcatAggregate(matricPercent: 90, fscPercent: 90, mdcatPercent: 90),
        closeTo(90, 0.001),
      );
      final need = mdcatMarksNeeded(
        targetAggregate: 90,
        matricPercent: 90,
        fscPercent: 90,
      );
      expect(need.feasible, isTrue);
      expect(need.neededMarks, closeTo(180, 0.001));
      final impossible = mdcatMarksNeeded(
        targetAggregate: 99,
        matricPercent: 50,
        fscPercent: 50,
      );
      expect(impossible.feasible, isFalse);
    });

    test('age min and max eligibility', () {
      final young = ageOnClosingDate(
        dateOfBirth: DateTime(2010, 1, 1),
        closingDate: DateTime(2027, 1, 1),
        maxAgeYears: 25,
        minAgeYears: 18,
      );
      expect(young.tooYoung, isTrue);
      expect(young.eligible, isFalse);
      final ok = ageOnClosingDate(
        dateOfBirth: DateTime(2005, 1, 1),
        closingDate: DateTime(2027, 1, 1),
        maxAgeYears: 25,
        minAgeYears: 18,
      );
      expect(ok.eligible, isTrue);
    });
  });

  testWidgets('home compact: tools, today practice, recent papers order', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final c = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: Scaffold(
          body: HomeTab(controller: c, goToTab: (_) {}),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('home-syllabus')), findsOneWidget);
    expect(find.byKey(const Key('home-calculators')), findsOneWidget);
    expect(find.byKey(const Key('home-today-practice')), findsOneWidget);
    final syllabusY = tester
        .getTopLeft(find.byKey(const Key('home-syllabus')))
        .dy;
    final todayY = tester
        .getTopLeft(find.byKey(const Key('home-today-practice')))
        .dy;
    expect(syllabusY, lessThan(todayY));
  });

  testWidgets('by post: positions list, dept filter, syllabus button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final c = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: Scaffold(body: PrepsTab(controller: c, initialTab: 2)),
      ),
    );
    await tester.pump();
    // Positions, not department grid cards.
    expect(find.byKey(const Key('position-police-constable')), findsOneWidget);
    expect(find.byKey(const Key('position-sst')), findsOneWidget);
    expect(find.byKey(const Key('department-police')), findsNothing);
    expect(
      find.byKey(const Key('position-syllabus-police-constable')),
      findsOneWidget,
    );
    // Popular first: Constable above SST.
    final constableY = tester
        .getTopLeft(find.byKey(const Key('position-police-constable')))
        .dy;
    final sstY = tester.getTopLeft(find.byKey(const Key('position-sst'))).dy;
    expect(constableY, lessThan(sstY));
    // Department filter chip narrows to Education positions.
    await tester.tap(find.text('Education').first);
    await tester.pump();
    expect(find.byKey(const Key('position-sst')), findsOneWidget);
    expect(find.byKey(const Key('position-police-constable')), findsNothing);
  });

  test('syllabus.json deduped, teaching 8 exact, no links, dept hint', () {
    final payload =
        jsonDecode(File('assets/data/syllabus.json').readAsStringSync())
            as Map<String, dynamic>;
    final entries = (payload['syllabus'] as List).cast<Map<String, dynamic>>();
    final counts = payload['counts'] as Map<String, dynamic>;
    expect(entries.length, counts['published']);
    expect(counts['dedupeRemoved'], greaterThan(0));
    expect(
      counts['beforeDedupe'] - counts['dedupeRemoved'],
      counts['published'],
    );
    final blob = jsonEncode(entries);
    expect(blob.contains('http://'), isFalse);
    expect(blob.contains('https://'), isFalse);
    expect(
      entries.every((e) => (e['department'] as String).isNotEmpty),
      isTrue,
    );
    // No repeated post+dept+composition.
    final seen = <String>{};
    for (final e in entries) {
      final post = (e['post'] as String)
          .toLowerCase()
          .replaceAll(RegExp(r'\(bps[-\s]?\d+\)'), '')
          .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final subjects =
          (e['subjects'] as List)
              .map((s) => '${s['nameEn']}:${s['questions']}')
              .toList()
            ..sort();
      final sig = '${e['departmentId']}|$post|${subjects.join(',')}';
      expect(seen.add(sig), isTrue, reason: 'duplicate syllabus $sig');
    }
    final teaching = entries
        .where((e) => (e['id'] as String).startsWith('etea-teaching-'))
        .toList();
    expect(teaching.length, 8);
    for (final e in teaching) {
      final total = (e['subjects'] as List).fold<num>(
        0,
        (s, x) => s + (x['questions'] as num),
      );
      expect(total, 100, reason: e['post'] as String);
      expect(e['departmentId'], 'education');
    }
    final pst = teaching.firstWhere((e) => e['id'] == 'etea-teaching-pst');
    expect(pst['post'], contains('BPS-12'));
    final qari = teaching.firstWhere((e) => e['id'] == 'etea-teaching-qari');
    expect(
      (qari['subjects'] as List).first['nameEn'],
      'Tajveed / Hifz, Islamiyat',
    );
  });

  test('most_repeated.json: top 1000 sorted, honest counts', () {
    final payload =
        jsonDecode(File('assets/data/most_repeated.json').readAsStringSync())
            as Map<String, dynamic>;
    final items = (payload['items'] as List).cast<Map<String, dynamic>>();
    expect(items.length, 1000);
    expect(payload['topCount'], 1000);
    expect(payload['collectionsCounted'], 934);
    expect(payload['uniqueQuestions'], 99396);
    var prev = 1 << 30;
    final ids = <String>{};
    for (final item in items) {
      final repeats = item['repeats'] as int;
      expect(repeats, lessThanOrEqualTo(prev));
      prev = repeats;
      expect(ids.add('${(item['question'] as Map)['i']}'), isTrue);
    }
    expect(items.first['repeats'], payload['maxRepeats']);
  });

  testWidgets('most repeated screen: badge, filter, study/test doors', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final c = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: MostRepeatedScreen(controller: c),
      ),
    );
    await tester.pump();
    expect(find.text('Most Repeated MCQs'), findsWidgets);
    expect(find.text('Repeated 40 times'), findsOneWidget);
    expect(find.byKey(const Key('most-repeated-study')), findsOneWidget);
    expect(find.byKey(const Key('most-repeated-test')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('most-repeated-filter-english')),
    );
    await tester.tap(find.byKey(const Key('most-repeated-filter-english')));
    await tester.pump();
    expect(find.text('Repeated 40 times'), findsNothing);
    expect(find.text('Repeated 25 times'), findsOneWidget);
  });
}
