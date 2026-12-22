import 'dart:convert';
import 'dart:io';

import 'package:afzal_prep/features/prep/models.dart';
import 'package:afzal_prep/features/prep/practice_screen.dart';
import 'package:afzal_prep/features/prep/prep_controller.dart';
import 'package:afzal_prep/features/prep/preps_screen.dart';
import 'package:afzal_prep/features/prep/results_screen.dart';
import 'package:afzal_prep/features/prep/strings.dart';
import 'package:afzal_prep/features/prep/test_engine.dart';
import 'package:afzal_prep/features/prep/test_screens.dart';
import 'package:afzal_prep/features/prep/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

List<PrepQuestion> _questions(int n) => [
  for (var i = 0; i < n; i++) fixtureQuestion('q$i', correctIndex: i % 4),
];

Widget _testApp(PrepController c, TestStyle style, {int n = 40}) {
  return MaterialApp(
    theme: prepTheme(),
    home: TestScreen(
      controller: c,
      config: TestConfig(
        title: 'Test',
        subtitle: 'ETEA',
        questions: _questions(n),
        style: style,
        sourceType: ContentSourceType.topic,
        duration: const Duration(minutes: 40),
      ),
    ),
  );
}

void main() {
  test('english default first launch; saved urdu honoured', () async {
    final fresh = await PrepController.load(
      data: fixtureData(),
      store: InMemoryPrepStore(),
    );
    expect(fresh.language, AppLanguage.english);
    final store = InMemoryPrepStore()
      ..strings[PrepController.languageKey] = 'urdu';
    final saved = await PrepController.load(data: fixtureData(), store: store);
    expect(saved.language, AppLanguage.urdu);
    expect(AppLanguageX.fromStorage(null), AppLanguage.english);
  });

  test('papers/questions grammar: 1 paper, 1 question', () {
    const s = S(AppLanguage.english);
    expect(s.papersCount(1), '1 paper');
    expect(s.papersCount(2), '2 papers');
    expect(s.questionsCount(1), '1 question');
  });

  test('syllabus data: counts, no URLs, totals, popular order', () {
    final raw = File('assets/data/syllabus.json').readAsStringSync();
    final remote = File('docs/packs/syllabus.json').readAsStringSync();
    expect(remote, raw, reason: 'remote syllabus copy must match bundled');
    expect(raw.contains('http://'), isFalse);
    expect(raw.contains('https://'), isFalse);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final entries = [
      for (final e in json['syllabus'] as List)
        SyllabusEntry.fromJson(e as Map<String, dynamic>),
    ];
    final counts = json['counts'] as Map<String, dynamic>;
    expect(entries.length, counts['published']);
    expect(entries.length, greaterThan(1000));
    expect(counts['curated'], 4);
    expect(counts['teachingCurated'], 8);
    expect(counts['projectsScanned'], 783);
    for (final e in entries) {
      expect(e.sourceLabel.contains('http'), isFalse, reason: e.id);
      if (e.totalMarks > 0) {
        expect(e.totalQuestions, e.totalMarks, reason: e.id);
      }
      expect(e.departmentId.isNotEmpty, isTrue, reason: e.id);
    }
    // Popular departments in the exact user order, all present.
    expect(json['popularDepartments'], [
      'police',
      'education',
      'health',
      'judiciary',
      'revenue',
      'bise',
      'universities',
      'agriculture',
      'cw',
      'local_govt',
      'excise',
      'prisons',
      'rescue1122',
      'forest',
    ]);
    for (final (id, _, _) in popularSyllabusDepartments) {
      expect(
        entries.any((e) => e.departmentId == id),
        isTrue,
        reason: 'popular department $id has syllabi',
      );
    }
    // Curated entries kept, links stripped.
    expect(
      entries.any((e) => e.id == 'etea-police-constable-upcoming'),
      isTrue,
    );
    expect(entries.where((e) => e.upcoming), isNotEmpty);
  });

  testWidgets('OMR grid paging: 15/page, swipe pages, 2/3 indicator', (
    tester,
  ) async {
    _size(tester, const Size(390, 800));
    final c = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(_testApp(c, TestStyle.omr));
    await tester.pump();
    expect(find.text('1/3'), findsOneWidget);
    expect(find.byKey(const Key('omr-bubble-14-0')), findsOneWidget);
    // Swipe the grid left -> page 2 (questions 16-30).
    await tester.drag(
      find.byKey(const Key('omr-grid-pages')),
      const Offset(-320, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
    expect(find.byKey(const Key('omr-bubble-15-0')), findsOneWidget);
    expect(find.byKey(const Key('omr-bubble-29-3')), findsOneWidget);
    // Swipe right -> back to page 1.
    await tester.drag(
      find.byKey(const Key('omr-grid-pages')),
      const Offset(320, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('1/3'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('OMR one-screen fit at 360x740: all chrome visible', (
    tester,
  ) async {
    _size(tester, const Size(360, 740));
    final c = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(_testApp(c, TestStyle.omr, n: 50));
    await tester.pump();
    expect(tester.takeException(), isNull);
    for (final key in [
      'test-timer',
      'test-flag',
      'test-pause',
      'test-grid-toggle',
      'test-submit',
      'test-close',
      'test-font-minus',
      'test-font-plus',
      'omr-option-0',
      'omr-option-3',
      'omr-grid',
      'omr-next',
      'omr-prev',
    ]) {
      final finder = find.byKey(Key(key));
      expect(finder, findsOneWidget, reason: key);
      final rect = tester.getRect(finder);
      expect(rect.bottom, lessThanOrEqualTo(740), reason: '$key fits');
      expect(rect.top, greaterThanOrEqualTo(0), reason: key);
    }
    // No bottom tabs in full-screen test.
    expect(find.byType(NavigationBar), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('question swipe next/prev, auto-next, A+ font', (tester) async {
    _size(tester, const Size(390, 800));
    final c = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(_testApp(c, TestStyle.omr, n: 10));
    await tester.pump();
    // Swipe left on question area -> next.
    await tester.fling(
      find.byKey(const Key('omr-question-area')),
      const Offset(-300, 0),
      900,
    );
    await tester.pumpAndSettle();
    expect(find.text('2/10'), findsOneWidget);
    await tester.fling(
      find.byKey(const Key('omr-question-area')),
      const Offset(300, 0),
      900,
    );
    await tester.pumpAndSettle();
    expect(find.text('1/10'), findsOneWidget);
    // Auto-next on: answering moves forward.
    await tester.tap(find.byKey(const Key('test-auto-next')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('omr-option-0')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('2/10'), findsOneWidget);
    // A+ grows question text.
    final before = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.style?.fontSize ?? 0)
        .reduce((a, b) => a > b ? a : b);
    await tester.tap(find.byKey(const Key('test-font-plus')));
    await tester.pump();
    final after = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.style?.fontSize ?? 0)
        .reduce((a, b) => a > b ? a : b);
    expect(after, greaterThan(before));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('full-screen icon bar in instant and paper modes', (
    tester,
  ) async {
    _size(tester, const Size(390, 800));
    final c = fixtureController(language: AppLanguage.english);
    for (final style in [TestStyle.instant, TestStyle.fullPaper]) {
      await tester.pumpWidget(_testApp(c, style, n: 5));
      await tester.pump();
      expect(find.byType(NavigationBar), findsNothing, reason: '$style');
      // Instant auto-timer is off by design; paper shows the timer.
      if (style == TestStyle.fullPaper) {
        expect(find.byKey(const Key('test-timer')), findsOneWidget);
      }
      for (final key in [
        'test-flag',
        'test-pause',
        'test-submit',
        'test-close',
      ]) {
        expect(find.byKey(Key(key)), findsOneWidget, reason: '$style $key');
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('method chooser: settings compact, 3 cards one screen', (
    tester,
  ) async {
    _size(tester, const Size(390, 800));
    final c = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: MethodChooserScreen(
          controller: c,
          title: 'Topic',
          questions: _questions(50),
          sourceType: ContentSourceType.topic,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final name in ['ETEA-style OMR', 'Instant Practice', 'Paper Sheet']) {
      final finder = find.textContaining(name);
      expect(finder, findsOneWidget, reason: name);
      expect(
        tester.getRect(finder).bottom,
        lessThanOrEqualTo(800),
        reason: '$name card visible without scrolling',
      );
    }
    expect(find.textContaining('Auto-next'), findsOneWidget);
  });

  testWidgets('by post: positions list + dept/service filters', (
    tester,
  ) async {
    _size(tester, const Size(390, 800));
    final c = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: Scaffold(body: PrepsTab(controller: c, initialTab: 2)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('position-police-constable')), findsOneWidget);
    expect(find.byKey(const Key('position-sst')), findsOneWidget);
    expect(find.byKey(const Key('department-police')), findsNothing);
    // Service filter KPPSC: only the SST KPPSC position remains.
    await tester.tap(find.text('KPPSC').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('position-sst')), findsOneWidget);
    expect(find.byKey(const Key('position-police-constable')), findsNothing);
  });

  testWidgets('past papers: filter chips, year groups, Study/Test cards', (
    tester,
  ) async {
    _size(tester, const Size(390, 900));
    final c = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: Scaffold(body: PrepsTab(controller: c, initialTab: 3)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Find a paper'), findsOneWidget);
    expect(find.text('2023'), findsWidgets); // year chip + group heading
    expect(find.byKey(const Key('paper-study-paper-1')), findsOneWidget);
    expect(find.byKey(const Key('paper-test-paper-1')), findsOneWidget);
    // Filter by service ETEA hides the KPPSC paper.
    await tester.tap(find.text('ETEA').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('paper-study-paper-1')), findsNothing);
  });

  testWidgets('result: Dobara + Ghalat big buttons', (tester) async {
    _size(tester, const Size(390, 900));
    final c = fixtureController(language: AppLanguage.english);
    final questions = _questions(4);
    final answers = {0: questions[0].correctIndex, 1: 0};
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: ResultsScreen(
          controller: c,
          config: TestConfig(
            title: 'Test',
            subtitle: 'ETEA',
            questions: questions,
            style: TestStyle.omr,
            sourceType: ContentSourceType.topic,
            duration: const Duration(minutes: 4),
          ),
          answers: answers,
          score: scoreTest(questions, answers),
          timeUsed: const Duration(minutes: 2),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('result-dobara')),
      200,
    );
    expect(find.text('Dobara Test'), findsOneWidget);
    expect(find.textContaining('Ghalat Sawal Practice'), findsOneWidget);
    final dobaraHeight = tester
        .getRect(find.byKey(const Key('result-dobara')))
        .height;
    expect(dobaraHeight, greaterThanOrEqualTo(50));
  });
}
