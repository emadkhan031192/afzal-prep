import 'dart:convert';

import 'package:afzal_prep/features/prep/content_screens.dart';
import 'package:afzal_prep/features/prep/models.dart';
import 'package:afzal_prep/features/prep/practice_screen.dart';
import 'package:afzal_prep/features/prep/prep_app.dart';
import 'package:afzal_prep/features/prep/syllabus_screen.dart';
import 'package:afzal_prep/features/prep/test_screens.dart';
import 'package:afzal_prep/features/prep/theme.dart';
import 'package:afzal_prep/features/prep/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void _phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('home shows 5 tabs and design cards in Urdu', (tester) async {
    _phoneSize(tester);
    await tester.pumpWidget(AfzalPrepApp(controller: fixtureController()));
    await tester.pumpAndSettle();

    expect(find.text('افضل تیاری'), findsOneWidget);
    expect(find.byKey(const Key('home-brand')), findsOneWidget);
    expect(find.text('An app by Afzal E Services'), findsWidgets);
    expect(find.text('سلیبس دیکھیں'), findsOneWidget);
    expect(find.text('آج کا ماک ٹیسٹ'), findsOneWidget);
    expect(find.text('کیلکولیٹرز'), findsOneWidget);
    expect(find.text('حالیہ پرچے'), findsOneWidget);
    // Bottom tabs.
    expect(find.text('ہوم'), findsOneWidget);
    expect(find.text('تیاری'), findsOneWidget);
    expect(find.text('پریکٹس'), findsOneWidget);
    expect(find.text('تلاش'), findsOneWidget);
    expect(find.text('میرا ریکارڈ'), findsOneWidget);
    expect(find.byKey(const Key('home-settings-gear')), findsOneWidget);
    // No mode switch anymore.
    expect(find.text('Preparation'), findsNothing);
    expect(find.text('Assessment'), findsNothing);
  });

  testWidgets('language toggle flips UI to English', (tester) async {
    _phoneSize(tester);
    final controller = fixtureController();
    await tester.pumpWidget(AfzalPrepApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('EN').first);
    await tester.pumpAndSettle();

    expect(controller.language, AppLanguage.english);
    expect(find.text('Afzal Preps'), findsOneWidget);
    expect(find.text('Check Syllabus'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Preps'), findsOneWidget);
    expect(find.text('Practice'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Progress'), findsOneWidget);
  });

  testWidgets('preps tab shows the four sections', (tester) async {
    _phoneSize(tester);
    await tester.pumpWidget(AfzalPrepApp(controller: fixtureController()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('تیاری'));
    await tester.pumpAndSettle();

    expect(find.text('زمرے'), findsOneWidget);
    expect(find.text('موضوعات'), findsOneWidget);
    expect(find.text('پرانے پرچے'), findsOneWidget);
    expect(find.text('پوسٹ'), findsOneWidget);
    expect(find.text('GK'), findsOneWidget);
    expect(find.text('ENG'), findsOneWidget);
  });

  testWidgets('syllabus: popular departments, dept list, detail', (
    tester,
  ) async {
    _phoneSize(tester);
    final controller = fixtureController();
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: SyllabusScreen(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('سلیبس'), findsOneWidget);
    expect(find.text('مقبول محکمے'), findsOneWidget);
    // Popular order: Police first, then Education.
    final policeY = tester
        .getTopLeft(find.byKey(const Key('syllabus-dept-police')))
        .dy;
    final educationY = tester
        .getTopLeft(find.byKey(const Key('syllabus-dept-education')))
        .dy;
    expect(policeY, lessThanOrEqualTo(educationY));
    await tester.tap(find.byKey(const Key('syllabus-dept-education')));
    await tester.pumpAndSettle();
    expect(find.text('SST'), findsOneWidget);
    await tester.tap(find.byKey(const Key('syllabus-sample-syllabus')));
    await tester.pumpAndSettle();
    expect(find.text('نصاب کا خلاصہ'), findsOneWidget);
    expect(find.text('عام معلومات'), findsOneWidget);
  });

  testWidgets('study card reveals green answer, then تفصیل on second tap', (
    tester,
  ) async {
    _phoneSize(tester);
    final controller = fixtureController();
    final questions = [fixtureQuestion('1'), fixtureQuestion('2')];

    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: StudyQuestionList(
              controller: controller,
              questions: questions,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Paper sheet: all options visible, no answer revealed yet, no
    // cover-sheet strip, سب دکھائیں/سب چھپائیں present.
    expect(find.text('نانگا پربت'), findsWidgets);
    expect(find.textContaining('جواب:'), findsNothing);
    expect(find.text('سب دکھائیں'), findsOneWidget);
    expect(find.text('سب چھپائیں'), findsOneWidget);
    expect(find.text('تفصیل'), findsNothing);

    // First tap: correct answer reveals + تفصیل button appears.
    await tester.tap(find.byKey(const Key('study-card-1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('جواب:'), findsOneWidget);
    expect(find.byKey(const Key('detail-btn-1')), findsOneWidget);
    expect(controller.studiedQuestionIds, contains('1'));

    // Second tap on card: تفصیل card expands (button + header = 2).
    await tester.tap(find.byKey(const Key('study-card-1')));
    await tester.pumpAndSettle();
    expect(find.text('تفصیل'), findsNWidgets(2));
    expect(find.textContaining('بلند ترین چوٹی'), findsOneWidget);
    expect(find.text('اضافی معلومات'), findsNothing);

    // سب چھپائیں hides everything again; سب دکھائیں reveals all.
    await tester.tap(find.byKey(const Key('study-hide-all')));
    await tester.pumpAndSettle();
    expect(find.textContaining('جواب:'), findsNothing);
    await tester.tap(find.byKey(const Key('study-show-all')));
    await tester.pumpAndSettle();
    expect(find.textContaining('جواب:'), findsNWidgets(2));
  });

  testWidgets('OMR fixed bubble grid always visible; option fills bubble', (
    tester,
  ) async {
    _phoneSize(tester);
    final controller = fixtureController();
    final questions = [
      fixtureQuestion('1'),
      fixtureQuestion('2', correctIndex: 1),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: TestScreen(
            controller: controller,
            config: TestConfig(
              title: 'Sample OMR Test',
              subtitle: 'Sample',
              questions: questions,
              style: TestStyle.omr,
              sourceType: ContentSourceType.topic,
              duration: const Duration(minutes: 10),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Fixed grid (NOT slide-up): visible immediately with question.
    expect(find.byKey(const Key('omr-grid')), findsOneWidget);
    expect(find.byKey(const Key('omr-bubble-0-1')), findsOneWidget);
    expect(find.byKey(const Key('omr-option-1')), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.byKey(const Key('disclaimer-full')), findsOneWidget);

    await tester.tap(find.byKey(const Key('omr-option-1')));
    await tester.pump();
    final bubble = tester.widget<Container>(
      find.byKey(const Key('omr-bubble-0-1')),
    );
    expect((bubble.decoration! as BoxDecoration).color, PrepColors.omrNavy);

    // Filling a bubble sets that question's answer.
    await tester.tap(find.byKey(const Key('omr-bubble-1-2')));
    await tester.pump();
    final bubble2 = tester.widget<Container>(
      find.byKey(const Key('omr-bubble-1-2')),
    );
    expect((bubble2.decoration! as BoxDecoration).color, PrepColors.omrNavy);

    // Grid toggle hides and re-shows the fixed grid.
    await tester.tap(find.byKey(const Key('test-grid-toggle')));
    await tester.pump();
    expect(find.byKey(const Key('omr-grid')), findsNothing);
    await tester.tap(find.byKey(const Key('test-grid-toggle')));
    await tester.pump();
    expect(find.byKey(const Key('omr-grid')), findsOneWidget);

    await tester.tap(find.byKey(const Key('omr-next')));
    await tester.pump();
    expect(find.text('2/2'), findsOneWidget);
    // Disclaimer is one-line after the first question.
    expect(find.byKey(const Key('disclaimer-compact')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('topic tap shows Study/Test doors, study opens paper sheet', (
    tester,
  ) async {
    _phoneSize(tester);
    await tester.pumpWidget(AfzalPrepApp(controller: fixtureController()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('تیاری'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('موضوعات'));
    await tester.pumpAndSettle();
    expect(find.text('⭐ مقبول موضوعات'), findsOneWidget);
    await tester.tap(find.text('پہاڑ'));
    await tester.pumpAndSettle();

    // Two doors popup.
    expect(find.text('مطالعہ'), findsOneWidget);
    expect(find.text('ٹیسٹ'), findsOneWidget);
    await tester.tap(find.text('مطالعہ'));
    await tester.pumpAndSettle();

    // Paper sheet: options visible, answer hidden until card tapped.
    expect(find.text('نانگا پربت'), findsWidgets);
    expect(find.textContaining('جواب:'), findsNothing);
    await tester.tap(find.byKey(const Key('study-card-1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('جواب:'), findsOneWidget);
    await tester.tap(find.byKey(const Key('detail-btn-1')));
    await tester.pumpAndSettle();
    expect(find.text('تفصیل'), findsNWidgets(2));
    expect(find.text('اضافی معلومات'), findsNothing);
  });

  testWidgets('by post shows departments', (tester) async {
    _phoneSize(tester);
    await tester.pumpWidget(AfzalPrepApp(controller: fixtureController()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('تیاری'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('پوسٹ'));
    await tester.pumpAndSettle();

    expect(find.text('محکمے'), findsOneWidget);
    expect(find.text('پولیس'), findsOneWidget);
    expect(find.text('تعلیم'), findsOneWidget);
  });

  testWidgets('Urdu mixed text renders RTL, English LTR', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              BidiText('پاکستان کا دارالحکومت Islamabad ہے، آبادی 2,000,000'),
              BidiText('Capital of Pakistan is Islamabad (1947)'),
            ],
          ),
        ),
      ),
    );
    final dirs = tester
        .widgetList<Directionality>(find.byType(Directionality))
        .map((d) => d.textDirection)
        .toList();
    expect(dirs, contains(TextDirection.rtl));
    expect(dirs, contains(TextDirection.ltr));
    expect(find.textContaining('Islamabad'), findsNWidgets(2));
  });

  testWidgets('method chooser has exactly 3 methods, no swipe cards', (
    tester,
  ) async {
    _phoneSize(tester);
    final controller = fixtureController();
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MethodChooserScreen(
            controller: controller,
            title: 'Test',
            questions: [fixtureQuestion('1')],
            sourceType: ContentSourceType.topic,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('OMR'), findsOneWidget);
    expect(find.text('فوری مشق'), findsOneWidget);
    expect(find.text('کاغذی شیٹ'), findsOneWidget);
    expect(find.textContaining('سوائپ'), findsNothing);
    expect(find.textContaining('Swipe'), findsNothing);
  });

  test('bidi: English answer punctuation stays at its own end', () {
    final labelled = labelledAnswer('جواب', 'By whom are you laughed at?');
    // Answer is FSI/PDI-isolated inside the Urdu label, so the trailing
    // ? cannot jump to the front in RTL rendering.
    expect(labelled, contains('\u2068By whom are you laughed at?\u2069'));
    expect(textDirectionFor('By whom are you laughed at?'), TextDirection.ltr);
    expect(textDirectionFor('یہ جواب ہے'), TextDirection.rtl);
    // Mixed تفصیل lines follow their first strong character.
    expect(textDirectionFor('Islamabad is دارالحکومت'), TextDirection.ltr);
    expect(textDirectionFor('دارالحکومت Islamabad ہے'), TextDirection.rtl);
  });

  testWidgets('تفصیل bullets: per-line direction, Detail label in English', (
    tester,
  ) async {
    final controller = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: Scaffold(
          body: InfoBullets(
            controller: controller,
            info: const [
              'Islamabad is the capital city.',
              'اسلام آباد دارالحکومت ہے۔',
            ],
          ),
        ),
      ),
    );
    expect(find.text('Detail'), findsOneWidget);
    expect(find.text('Additional Info'), findsNothing);
    final rows = tester
        .widgetList<Row>(find.byType(Row))
        .where((r) => r.textDirection != null)
        .map((r) => r.textDirection)
        .toList();
    expect(rows, contains(TextDirection.ltr));
    expect(rows, contains(TextDirection.rtl));
  });

  testWidgets('By Post: departments to positions only, papers before tools', (
    tester,
  ) async {
    _phoneSize(tester);
    await tester.pumpWidget(AfzalPrepApp(controller: fixtureController()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تیاری'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('پوسٹ'));
    await tester.pumpAndSettle();

    // Departments only; no topics, no syllabus/recent cards in By Post.
    expect(find.byKey(const Key('department-police')), findsOneWidget);
    expect(find.text('پہاڑ'), findsNothing);
    expect(find.text('سلیبس دیکھیں'), findsNothing);

    await tester.tap(find.byKey(const Key('department-police')));
    await tester.pumpAndSettle();
    expect(find.text('پیش کردہ آسامیاں'), findsOneWidget);
    expect(find.byKey(const Key('position-police-constable')), findsOneWidget);
    expect(find.text('پولیس کانسٹیبل'), findsWidgets);
    // Practice sets are separate, never shown as a position.
    expect(find.text('مشقی سیٹ'), findsOneWidget);
    expect(find.text('پہاڑ'), findsNothing);

    await tester.tap(find.byKey(const Key('position-police-constable')));
    await tester.pumpAndSettle();
    expect(find.text('پرچے اور سیٹ'), findsOneWidget);
    final paperY = tester.getTopLeft(find.textContaining('مشقی سیٹ').first).dy;
    final toolsY = tester.getTopLeft(find.text('سلیبس دیکھیں')).dy;
    expect(paperY, lessThan(toolsY));
  });

  testWidgets('By Post search never returns topics', (tester) async {
    _phoneSize(tester);
    final controller = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: Scaffold(
          body: SearchResults(
            controller: controller,
            query: 'Police',
            scope: SearchScope.byPost,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Offered positions'), findsOneWidget);
    expect(
      find.byKey(const Key('search-position-police-constable')),
      findsOneWidget,
    );
    expect(find.text('Mountains & Peaks'), findsNothing);
    expect(find.text('Topics'), findsNothing);
  });

  testWidgets('custom test chips have readable contrast', (tester) async {
    _phoneSize(tester);
    final controller = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: CustomTestScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    final chips = tester.widgetList<FilterChip>(find.byType(FilterChip));
    expect(chips, isNotEmpty);
    for (final chip in chips) {
      final label = chip.label as Text;
      expect(label.style?.color, PrepColors.ink);
      expect(chip.backgroundColor, Colors.white);
      expect(chip.selectedColor, PrepColors.greenSoft);
    }
    final choice = tester.widget<ChoiceChip>(find.byType(ChoiceChip).first);
    expect(choice.labelStyle?.color, isNot(Colors.white));
  });

  testWidgets('OMR reference elements: letters, circles, strip, buttons', (
    tester,
  ) async {
    _phoneSize(tester);
    final controller = fixtureController();
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: TestScreen(
            controller: controller,
            config: TestConfig(
              title: 'OMR',
              subtitle: 'ETEA',
              questions: [fixtureQuestion('1'), fixtureQuestion('2')],
              style: TestStyle.omr,
              sourceType: ContentSourceType.postPaper,
              duration: const Duration(minutes: 2),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('omr-counter')), findsOneWidget);
    // Letters appear on options AND in the fixed grid bubbles.
    expect(find.text('الف'), findsWidgets);
    expect(find.text('ب'), findsWidgets);
    expect(find.text('ج'), findsWidgets);
    expect(find.text('د'), findsWidgets);
    expect(find.text('اگلا'), findsOneWidget);
    expect(find.text('پچھلا'), findsOneWidget);
    expect(find.byKey(const Key('omr-option-circle-0')), findsOneWidget);
    await tester.tap(find.byKey(const Key('omr-option-0')));
    await tester.pump();
    final circle = tester.widget<Container>(
      find.byKey(const Key('omr-option-circle-0')),
    );
    expect((circle.decoration! as BoxDecoration).color, PrepColors.omrNavy);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('instant wrong answer auto-opens تفصیل', (tester) async {
    _phoneSize(tester);
    final controller = fixtureController();
    await controller.setHintsEnabled(false);
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: TestScreen(
            controller: controller,
            config: TestConfig(
              title: 'Instant',
              subtitle: 'Topic',
              questions: [fixtureQuestion('1')],
              style: TestStyle.instant,
              sourceType: ContentSourceType.topic,
              duration: Duration.zero,
              settings: const TestSettings(timerMode: TimerMode.off),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('تفصیل'), findsNothing);
    await tester.tap(find.text('نانگا پربت'));
    await tester.pumpAndSettle();
    expect(find.text('تفصیل'), findsOneWidget);
    expect(find.textContaining('بلند ترین چوٹی'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('flagged review lists and jumps before submit', (tester) async {
    _phoneSize(tester);
    final controller = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: TestScreen(
          controller: controller,
          config: TestConfig(
            title: 'Paper',
            subtitle: 'ETEA',
            questions: [fixtureQuestion('1'), fixtureQuestion('2')],
            style: TestStyle.omr,
            sourceType: ContentSourceType.postPaper,
            duration: const Duration(minutes: 2),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('test-flag')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('omr-next')));
    await tester.pump();
    expect(find.text('2/2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('test-submit')));
    await tester.pumpAndSettle();
    expect(find.textContaining('remaining'), findsOneWidget);
    await tester.tap(find.textContaining('Review flagged'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('flagged-0')), findsOneWidget);
    await tester.tap(find.byKey(const Key('flagged-0')));
    await tester.pumpAndSettle();
    expect(find.text('1/2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('method chooser test options persist', (tester) async {
    _phoneSize(tester);
    final controller = fixtureController(language: AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: MethodChooserScreen(
          controller: controller,
          title: 'Test',
          questions: [fixtureQuestion('1')],
          sourceType: ContentSourceType.topic,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('test-options')), findsOneWidget);
    expect(find.text('Number of questions'), findsOneWidget);
    expect(find.text('Negative marking'), findsOneWidget);
    expect(find.text('Shuffle questions'), findsOneWidget);
    await tester.tap(find.text('50'));
    await tester.pumpAndSettle();
    expect(controller.testSettings.questionCount, 50);
  });

  test('bundled catalog v4: own categories, complete arranged data', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final raw = await rootBundle.loadString('assets/data/catalog.json');
    final catalog = jsonDecode(raw) as Map<String, dynamic>;
    expect(catalog['version'], 4);
    expect((catalog['subjects'] as List).length, 47);
    expect(catalog['totalQuestions'], 99396);
    expect(catalog['arrangedQuestions'], 412133);
    expect((catalog['departments'] as List).length, 8);
    expect((catalog['packs'] as List).length, greaterThan(23));

    var topicCount = 0;
    var subtopicCount = 0;
    final titles = <String>[];
    for (final s in catalog['subjects'] as List) {
      final subject = s as Map;
      final seenInSubject = <String>{};
      for (final t in subject['topics'] as List) {
        final topic = t as Map;
        topicCount++;
        titles.add(topic['titleEn'] as String);
        expect(
          seenInSubject.add((topic['titleEn'] as String).toLowerCase()),
          isTrue,
          reason: 'duplicate topic in ${subject['id']}',
        );
        for (final sub in (topic['subtopics'] as List? ?? const [])) {
          subtopicCount++;
          titles.add((sub as Map)['titleEn'] as String);
        }
      }
    }
    expect(topicCount, greaterThan(400));
    expect(subtopicCount, 0);
    expect(titles.where((t) => t.contains('(General)')), isEmpty);
    expect(titles.where((t) => t.contains('(Urdu)')), isEmpty);
    expect(titles.where((t) => t.endsWith(' Questions')), isEmpty);
    expect(titles.where((t) => t.contains(' for CSS')), isEmpty);
    expect(titles, isNot(contains('Vocabulary, Idioms & Phrases for CSS')));

    var practiceSets = 0;
    for (final d in catalog['departments'] as List) {
      final dept = d as Map;
      final seenPosts = <String>{};
      for (final p in dept['posts'] as List) {
        final post = p as Map;
        final title = post['titleEn'] as String;
        expect(title.contains('All Posts'), isFalse);
        expect(
          seenPosts.add(title.toLowerCase()),
          isTrue,
          reason: 'duplicate position $title in ${dept['id']}',
        );
        expect(post['titleUr'], isNotNull);
        expect((post['titleUr'] as String).contains(' and '), isFalse);
      }
      practiceSets += (dept['practiceSets'] as List? ?? const []).length;
    }
    expect(practiceSets, greaterThan(0));

    final packIds = [
      for (final pack in catalog['packs'] as List)
        (pack as Map)['id'] as String,
    ];
    expect(packIds, isNot(contains('dept-other')));
    expect(
      packIds.where((id) => id.startsWith('dept-other-')).length,
      greaterThan(5),
    );
    for (final pack in catalog['packs'] as List) {
      expect((pack as Map)['version'], 4);
    }
    // Every category non-empty with EN+UR name, badge and colour.
    for (final s in catalog['subjects'] as List) {
      final subject = s as Map;
      expect(subject['questionCount'] as int, greaterThan(0));
      expect((subject['titleUr'] as String).isNotEmpty, isTrue);
      expect((subject['code'] as String).isNotEmpty, isTrue);
      expect((subject['color'] as String).startsWith('#'), isTrue);
    }
  });
}
