import 'package:afzal_prep/features/prep/models.dart';
import 'package:afzal_prep/features/prep/prep_app.dart';
import 'package:afzal_prep/features/prep/syllabus_screen.dart';
import 'package:afzal_prep/features/prep/test_screens.dart';
import 'package:afzal_prep/features/prep/theme.dart';
import 'package:afzal_prep/features/prep/widgets.dart';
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
  testWidgets('home shows 5 tabs and design cards in Urdu', (tester) async {
    _phoneSize(tester);
    await tester.pumpWidget(AfzalPrepApp(controller: fixtureController()));
    await tester.pumpAndSettle();

    expect(find.text('افضل تیاری'), findsOneWidget);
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

  testWidgets('cover sheet hides the answer until the strip is tapped', (
    tester,
  ) async {
    var revealed = false;
    final controller = fixtureController();
    final question = fixtureQuestion('1');

    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: CoverSheetQuestionCard(
              controller: controller,
              question: question,
              index: 0,
              onReveal: () => revealed = true,
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('جواب: کے ٹو'), findsNothing);
    await tester.tap(find.byKey(const Key('cover-strip-1')));
    await tester.pumpAndSettle();

    expect(revealed, isTrue);
    expect(find.textContaining('جواب: کے ٹو'), findsOneWidget);
  });

  testWidgets('OMR option selection fills the matching bubble', (tester) async {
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

    expect(find.text('جوابی شیٹ'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('omr-option-1')));
    await tester.pump();

    final bubble = tester.widget<Container>(
      find.byKey(const Key('omr-bubble-0-1')),
    );
    final decoration = bubble.decoration! as BoxDecoration;
    expect(decoration.color, const Color(0xFF21356B));

    await tester.tap(find.byKey(const Key('omr-next')));
    await tester.pump();
    expect(find.text('2/2'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('topic tap shows Study/Test doors, study opens tap-expand', (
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

    // Answer visible, options collapsed until answer tapped.
    expect(find.textContaining('جواب: کے ٹو'), findsWidgets);
    expect(find.text('نانگا پربت'), findsNothing);
    await tester.tap(find.byKey(const Key('answer-expand-1')));
    await tester.pumpAndSettle();
    expect(find.text('نانگا پربت'), findsOneWidget);
    expect(find.text('اضافی معلومات'), findsOneWidget);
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
}
