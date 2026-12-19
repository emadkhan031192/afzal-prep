import 'package:afzal_prep/features/prep/models.dart';
import 'package:afzal_prep/features/prep/prep_app.dart';
import 'package:afzal_prep/features/prep/test_screens.dart';
import 'package:afzal_prep/features/prep/theme.dart';
import 'package:afzal_prep/features/prep/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  testWidgets('home shows mode switch and the three Prep sections', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(AfzalPrepApp(controller: fixtureController()));
    await tester.pumpAndSettle();

    expect(find.text('Subject · مضمون'), findsOneWidget);
    expect(find.text('By Post · پوسٹ'), findsOneWidget);
    expect(find.text('Past Papers · پرچے'), findsOneWidget);
    expect(find.text('Preparation'), findsOneWidget);
    expect(find.text('Assessment'), findsOneWidget);
    expect(
      find.textContaining('not an official government app'),
      findsOneWidget,
    );
  });

  testWidgets('cover sheet hides the answer until the strip is tapped', (
    tester,
  ) async {
    var revealed = false;
    final question = fixtureQuestion('mountains-01');

    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: Scaffold(
          body: CoverSheetQuestionCard(
            question: question,
            index: 0,
            onReveal: () => revealed = true,
          ),
        ),
      ),
    );

    expect(find.textContaining('جواب: کے ٹو'), findsNothing);
    await tester.tap(find.byKey(const Key('cover-strip-mountains-01')));
    await tester.pumpAndSettle();

    expect(revealed, isTrue);
    expect(find.textContaining('جواب: کے ٹو'), findsOneWidget);
  });

  testWidgets('OMR option selection fills the matching bubble', (tester) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = fixtureController(mode: PrepMode.assessment);
    final questions = [
      fixtureQuestion('mountains-01'),
      fixtureQuestion('mountains-02', correctIndex: 1),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: prepTheme(),
        home: TestScreen(
          controller: controller,
          config: TestConfig(
            title: 'Sample OMR Test',
            subtitle: 'Sample data',
            questions: questions,
            style: TestStyle.omr,
            sourceType: ContentSourceType.topic,
            duration: const Duration(minutes: 10),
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
      find.descendant(
        of: find.byKey(const Key('omr-bubble-0-1')),
        matching: find.byType(Container),
      ),
    );
    final decoration = bubble.decoration! as BoxDecoration;
    expect(decoration.color, const Color(0xFF1E3A8A));

    await tester.tap(find.byKey(const Key('omr-next')));
    await tester.pump();
    expect(find.text('2/2'), findsOneWidget);

    // Dispose the test screen so its periodic timer is cancelled.
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
