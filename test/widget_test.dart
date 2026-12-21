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
    expect(find.text('محفوظ'), findsOneWidget);
    expect(find.text('اکاؤنٹ'), findsOneWidget);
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
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
  });

  testWidgets('preps tab shows the four sections', (tester) async {
    _phoneSize(tester);
    await tester.pumpWidget(AfzalPrepApp(controller: fixtureController()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('تیاری'));
    await tester.pumpAndSettle();

    expect(find.text('موضوع'), findsOneWidget);
    expect(find.text('موضوعات'), findsOneWidget);
    expect(find.text('پرانے پرچے'), findsOneWidget);
    expect(find.text('پوسٹ'), findsOneWidget);
    expect(find.text('GK'), findsOneWidget);
    expect(find.text('ENG'), findsOneWidget);
  });

  testWidgets('syllabus screen renders upcoming entry', (tester) async {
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
    expect(find.text('KPPSC SST'), findsOneWidget);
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

  testWidgets('OMR bubble grid is a slide-up panel; option fills bubble', (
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

    expect(find.text('جوابی شیٹ'), findsWidgets);
    expect(find.text('1/2'), findsOneWidget);
    // Panel collapsed: handle visible, bubble grid hidden, question and
    // options visible.
    expect(find.byKey(const Key('omr-panel-handle')), findsOneWidget);
    expect(find.byKey(const Key('omr-bubble-0-1')), findsNothing);
    expect(find.byKey(const Key('omr-option-1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('omr-option-1')));
    await tester.pump();

    // Tap handle: panel slides up, grid appears, bubble is filled, and
    // the question/options are still visible above the panel.
    await tester.tap(find.byKey(const Key('omr-panel-handle')));
    await tester.pumpAndSettle();
    final bubble = tester.widget<Container>(
      find.byKey(const Key('omr-bubble-0-1')),
    );
    final decoration = bubble.decoration! as BoxDecoration;
    expect(decoration.color, const Color(0xFF21356B));
    expect(find.byKey(const Key('omr-option-1')), findsOneWidget);

    // Filling a bubble in the panel sets that question's answer.
    await tester.tap(find.byKey(const Key('omr-bubble-1-2')));
    await tester.pump();
    final bubble2 = tester.widget<Container>(
      find.byKey(const Key('omr-bubble-1-2')),
    );
    expect(
      (bubble2.decoration! as BoxDecoration).color,
      const Color(0xFF21356B),
    );

    // Drag handle down: panel hides again.
    await tester.drag(
      find.byKey(const Key('omr-panel-handle')),
      const Offset(0, 700),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('omr-bubble-0-1')), findsNothing);

    await tester.tap(find.byKey(const Key('omr-next')));
    await tester.pump();
    expect(find.text('2/2'), findsOneWidget);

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
    expect(find.text('مقبول موضوعات'), findsOneWidget);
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

  test('bundled catalog: renamed titles, pack version 2', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final raw = await rootBundle.loadString('assets/data/catalog.json');
    final catalog = jsonDecode(raw) as Map<String, dynamic>;
    expect(catalog['version'], 2);
    final titles = <String>[
      for (final s in catalog['subjects'] as List)
        for (final t in (s as Map)['topics'] as List)
          (t as Map)['titleEn'] as String,
      for (final d in catalog['departments'] as List)
        for (final p in (d as Map)['posts'] as List)
          for (final s in (p as Map)['sets'] as List)
            (s as Map)['titleEn'] as String,
    ];
    // Source-style titles are gone; own-words titles are in.
    expect(titles, contains('CSS: Vocabulary, Idioms & Phrases'));
    expect(titles, isNot(contains('Vocabulary, Idioms & Phrases for CSS')));
    expect(titles.where((t) => t.endsWith(' Questions')), isEmpty);
    expect(titles.where((t) => t.contains(' for CSS')), isEmpty);
    for (final pack in catalog['packs'] as List) {
      expect((pack as Map)['version'], 2);
    }
  });
}
