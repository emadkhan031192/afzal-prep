import 'dart:convert';
import 'dart:io';

import 'package:afzal_prep/features/prep/models.dart';
import 'package:afzal_prep/features/prep/prep_app.dart';
import 'package:afzal_prep/features/prep/tabs_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void _phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  test('pins parse, expiry and countdown are honest', () {
    final pins = PinsConfig.fromJson(
      jsonDecode(File('docs/packs/pins.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    expect(pins.upcoming, isNotEmpty);
    final police = pins.upcoming.first;
    expect(police.applyLastDate, '2027-01-03');
    // Test date is never invented.
    expect(police.testDate, isNull);
    expect(police.daysToApplyLastDate(DateTime(2026, 12, 22)), 12);
    expect(police.daysToApplyLastDate(DateTime(2027, 1, 3)), 0);
    expect(police.daysToApplyLastDate(DateTime(2027, 1, 4)), -1);
    // Expired pins hide; undated pins stay.
    final live = pins.livePins(DateTime(2027, 2, 1));
    expect(live.where((p) => p.expires != null), isEmpty);
    expect(live, isNotEmpty);
  });

  test('syllabus entries: no links, totals validate, none sample', () {
    final json =
        jsonDecode(File('docs/packs/syllabus.json').readAsStringSync())
            as Map<String, dynamic>;
    final entries = [
      for (final raw in json['syllabus'] as List)
        SyllabusEntry.fromJson(raw as Map<String, dynamic>),
    ];
    expect(entries.length, greaterThanOrEqualTo(5));
    for (final e in entries) {
      expect(e.sample, isFalse, reason: e.id);
      expect(e.sourceLabel.isNotEmpty, isTrue, reason: e.id);
      expect(e.sourceLabel.contains('http'), isFalse, reason: e.id);
      if (e.totalMarks > 0) {
        expect(e.totalQuestions, e.totalMarks, reason: e.id);
      }
      expect(e.subjects, isNotEmpty, reason: e.id);
    }
    final posts = entries.map((e) => e.post).join(' ');
    for (final post in ['Constable', 'PST', 'CT', 'SST', 'Junior Clerk']) {
      expect(posts.contains(post), isTrue, reason: post);
    }
  });

  test('complete data: arranged total, no repeats inside a list', () {
    final catalog =
        jsonDecode(File('assets/data/catalog.json').readAsStringSync())
            as Map<String, dynamic>;
    expect(catalog['arrangedQuestions'], 412133);
    final breakdown = catalog['arrangedBreakdown'] as Map;
    expect(
      (breakdown['departmentAndPaperSets'] as int) +
          (breakdown['topicCollections'] as int),
      412133,
    );
    // Every pack set list is repeat-free and matches catalog counts.
    final manifest =
        jsonDecode(File('docs/packs/manifest.json').readAsStringSync())
            as Map<String, dynamic>;
    expect(manifest['version'], 4);
    var checkedSets = 0;
    for (final raw in manifest['packs'] as List) {
      final pack = raw as Map;
      final file = File('docs/${pack['file']}');
      expect(file.existsSync(), isTrue, reason: '${pack['id']}');
      final decoded =
          jsonDecode(utf8.decode(gzip.decode(file.readAsBytesSync())))
              as Map<String, dynamic>;
      expect(decoded['version'], 4);
      for (final s in decoded['sets'] as List) {
        final ids = (s as Map)['q'] as List;
        expect(ids.toSet().length, ids.length, reason: '${s['id']}');
        checkedSets++;
      }
    }
    expect(checkedSets, greaterThan(800));
  });

  testWidgets('topics tab: search, filter chips, sort, popular first', (
    tester,
  ) async {
    _phoneSize(tester);
    await tester.pumpWidget(AfzalPrepApp(controller: fixtureController()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تیاری'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('موضوعات'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('topics-search')), findsOneWidget);
    expect(find.byKey(const Key('topic-filter-pakistan')), findsOneWidget);
    expect(find.byKey(const Key('topic-filter-medical')), findsOneWidget);
    expect(find.byKey(const Key('topic-sort-more')), findsOneWidget);
    expect(find.byKey(const Key('topic-sort-az')), findsOneWidget);
    expect(find.text('⭐ مقبول موضوعات'), findsOneWidget);
    expect(find.text('Mountains & Peaks'), findsOneWidget);
    expect(find.text('Synonyms'), findsOneWidget);

    // Filter to English hides the Pakistan topic.
    await tester.tap(find.byKey(const Key('topic-filter-english')));
    await tester.pumpAndSettle();
    expect(find.text('Mountains & Peaks'), findsNothing);
    expect(find.text('Synonyms'), findsOneWidget);

    // Search narrows further.
    await tester.enterText(find.byKey(const Key('topics-search')), 'mountain');
    await tester.pumpAndSettle();
    expect(find.text('Synonyms'), findsNothing);
  });

  testWidgets('search and progress tabs; settings via gear', (tester) async {
    _phoneSize(tester);
    final controller = fixtureController();
    await tester.pumpWidget(AfzalPrepApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('تلاش'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('search-tab-field')), findsOneWidget);
    expect(find.byKey(const Key('search-type-topics')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('search-tab-field')),
      'Synonyms',
    );
    await tester.pumpAndSettle();
    expect(find.text('Synonyms'), findsWidgets);

    await tester.tap(find.text('میرا ریکارڈ'));
    await tester.pumpAndSettle();
    expect(find.text('میرا ریکارڈ'), findsWidgets);
    expect(find.text('درستگی'), findsOneWidget);
    expect(find.text('محفوظ سوالات'), findsOneWidget);

    await tester.tap(find.text('ہوم'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-settings-gear')));
    await tester.pumpAndSettle();
    expect(find.text('ترتیبات'), findsOneWidget);
    expect(find.text('زبان'), findsOneWidget);
  });

  testWidgets('home shows pinned upcoming test with countdown', (tester) async {
    _phoneSize(tester);
    final controller = fixtureController();
    controller.data.pins = PinsConfig.fromJson(
      jsonDecode(File('docs/packs/pins.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    await tester.pumpWidget(AfzalPrepApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.text('حالیہ و آنے والے ٹیسٹ'), findsOneWidget);
    expect(
      find.byKey(const Key('upcoming-upcoming-kpk-police-constable-2026')),
      findsOneWidget,
    );
    expect(find.textContaining('2027-01-03'), findsWidgets);
    expect(
      find.textContaining('ٹیسٹ کی تاریخ ابھی اعلان نہیں ہوئی'),
      findsOneWidget,
    );
  });

  test('progress stats: accuracy, streak, weak topics', () async {
    final controller = fixtureController();
    expect(controller.accuracy, 0);
    expect(controller.streakDays, 0);
    await controller.recordResult(
      ResultRecord(
        title: 'T',
        correct: 8,
        total: 10,
        atMillis: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    expect(controller.accuracy, 0.8);
    expect(controller.streakDays, 1);
  });

  testWidgets('topic card shows badge, EN+UR, count and progress', (
    tester,
  ) async {
    _phoneSize(tester);
    final controller = fixtureController();
    final ref = controller.data.allTopics.first;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TopicCard(controller: controller, ref: ref),
        ),
      ),
    );
    expect(find.text(ref.subject.code), findsOneWidget);
    expect(find.text(ref.topic.titleEn), findsOneWidget);
    expect(find.text(ref.topic.titleUr), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });
}
