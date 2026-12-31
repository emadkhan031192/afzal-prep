import 'dart:convert';
import 'dart:io';

import 'package:afzal_prep/features/prep/home_screen.dart';
import 'package:afzal_prep/features/prep/models.dart';
import 'package:afzal_prep/features/prep/most_repeated_screen.dart';
import 'package:afzal_prep/features/prep/practice_screen.dart';
import 'package:afzal_prep/features/prep/syllabus_screen.dart';
import 'package:afzal_prep/features/prep/test_engine.dart';
import 'package:afzal_prep/features/prep/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void _phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(Widget home) => MaterialApp(theme: prepTheme(), home: home);

void main() {
  test('weighted preset: syllabus proportion, unique, deterministic', () {
    final pool = [
      for (var i = 0; i < 100; i++)
        fixtureQuestion('e$i', subjectId: 'english_language'),
      for (var i = 0; i < 100; i++)
        fixtureQuestion('m$i', subjectId: 'mathematics'),
      for (var i = 0; i < 100; i++)
        fixtureQuestion('p$i', subjectId: 'education_teaching'),
    ];
    final picked = weightedPresetQuestions(
      pool,
      weights: const {
        'english_language': 25,
        'mathematics': 25,
        'education_teaching': 10,
      },
      total: 60,
      seed: 7,
    );
    expect(picked.length, 60);
    expect(picked.map((q) => q.id).toSet().length, 60);
    int count(String s) => picked.where((q) => q.subjectId == s).length;
    expect(count('english_language'), 25);
    expect(count('mathematics'), 25);
    expect(count('education_teaching'), 10);
    final again = weightedPresetQuestions(
      pool,
      weights: const {
        'english_language': 25,
        'mathematics': 25,
        'education_teaching': 10,
      },
      total: 60,
      seed: 7,
    );
    expect(again.map((q) => q.id), picked.map((q) => q.id));
    // Shortfall redistributes, never invents.
    final short = weightedPresetQuestions(
      pool.take(30).toList(),
      weights: const {'english_language': 50, 'mathematics': 50},
      total: 50,
      seed: 1,
    );
    expect(short.length, 30);
  });

  testWidgets('custom test B+D: presets, compact chips, sticky summary', (
    tester,
  ) async {
    _phoneSize(tester);
    final controller = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(_app(CustomTestScreen(controller: controller)));
    await tester.pumpAndSettle();
    for (final key in [
      'preset-police',
      'preset-pst',
      'preset-gk',
      'preset-english',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    expect(find.byKey(const Key('custom-category-search')), findsOneWidget);
    expect(find.byKey(const Key('custom-create-button')), findsOneWidget);
    expect(find.textContaining('Create Test · 25 questions'), findsOneWidget);
    // No chip wall: only popular/selected categories initially.
    expect(find.byType(FilterChip).evaluate().length, lessThanOrEqualTo(8));
    // Select a category -> summary names it.
    await tester.tap(find.byKey(const Key('custom-category-english')));
    await tester.pumpAndSettle();
    expect(find.textContaining('English'), findsWidgets);
    expect(
      find.textContaining('Create Test · 25 questions · English'),
      findsOneWidget,
    );
  });

  testWidgets('home: arranged/unique counts line is gone', (tester) async {
    _phoneSize(tester);
    final controller = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: HomeTab(controller: controller, goToTab: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-arranged-count')), findsNothing);
    expect(find.textContaining('Arranged questions'), findsNothing);
    expect(find.textContaining('Unique questions'), findsNothing);
  });

  testWidgets('most repeated: subject-wise tiles tab + set doors', (
    tester,
  ) async {
    _phoneSize(tester);
    final controller = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(_app(MostRepeatedScreen(controller: controller)));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('most-repeated-tab-frequency')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('most-repeated-tab-subjects')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('subject-repeated-tile-english')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('subject-repeated-tile-gk')), findsOneWidget);
    expect(find.textContaining('1 English'), findsOneWidget);
    await tester.tap(find.byKey(const Key('subject-repeated-tile-english')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('subject-repeated-study')), findsOneWidget);
    expect(find.byKey(const Key('subject-repeated-test')), findsOneWidget);
  });

  test('subject sets data: honest counts, deduped, no invented tiles', () {
    final raw = gzip.decode(
      File('assets/data/most_repeated_subjects.json.gz').readAsBytesSync(),
    );
    final remote = File(
      'docs/packs/most_repeated_subjects.json.gz',
    ).readAsBytesSync();
    expect(
      remote,
      File('assets/data/most_repeated_subjects.json.gz').readAsBytesSync(),
    );
    final payload = jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;
    final sets = (payload['sets'] as List).cast<Map<String, dynamic>>();
    expect(sets.length, 9);
    final counts = {
      for (final s in sets) s['subjectId'] as String: s['questionCount'],
    };
    expect(counts['english_language'], 1000);
    expect(counts['islamic_studies'], 1000);
    expect(counts['pakistan_studies'], 1000);
    expect(counts['world_knowledge'], 1000);
    expect(counts['mathematics'], 1000);
    expect(counts['computer_it'], 1000);
    expect(counts['general_everyday_science'], 1000);
    expect(counts['urdu_language'], 851);
    expect(counts['current_affairs'], 503);
    for (final s in sets) {
      final questions = (s['questions'] as List).cast<Map<String, dynamic>>();
      expect(questions.length, s['questionCount']);
      expect(
        questions.map((q) => q['i']).toSet().length,
        questions.length,
        reason: 'duplicate inside ${s['subjectId']}',
      );
    }
  });

  testWidgets('syllabus: department label on every row, grouped search', (
    tester,
  ) async {
    _phoneSize(tester);
    final controller = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(_app(SyllabusScreen(controller: controller)));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('syllabus-search')),
      'Assistant',
    );
    await tester.pumpAndSettle();
    // Grouped by department with headers.
    expect(
      find.byKey(const Key('syllabus-search-group-health')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('syllabus-search-group-revenue')),
      findsOneWidget,
    );
    // Every row carries a clear department label.
    expect(find.textContaining('Department: Health'), findsWidgets);
    expect(find.textContaining('Department: Revenue'), findsWidgets);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Department not named in advertisement'),
      findsWidgets,
    );
    expect(find.textContaining('ETEA Project 726'), findsWidgets);
    // Detail header: Post — Department.
    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('syllabus-assistant-health')));
    await tester.pumpAndSettle();
    expect(find.text('Assistant — Health'), findsOneWidget);
  });

  test('syllabus data audit: department present or honestly unknown', () {
    final payload =
        jsonDecode(File('assets/data/syllabus.json').readAsStringSync())
            as Map<String, dynamic>;
    final entries = (payload['syllabus'] as List).cast<Map<String, dynamic>>();
    expect(entries.length, 1055);
    var unknown = 0;
    for (final e in entries) {
      final dept = (e['department'] as String? ?? '').trim();
      expect(dept, isNotEmpty, reason: 'blank department ${e['id']}');
      final lower = dept.toLowerCase();
      if (lower == 'other departments' || lower.startsWith('public sector')) {
        unknown++;
        expect(
          e['projectCode'],
          isNotEmpty,
          reason: 'unknown dept needs project code ${e['id']}',
        );
      }
    }
    // 76 vague (after v1.3.6 repair+merge) labels are shown honestly as not-named + project code.
    expect(unknown, 76);
  });
}
