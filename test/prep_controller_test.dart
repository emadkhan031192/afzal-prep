import 'package:afzal_prep/features/prep/models.dart';
import 'package:afzal_prep/features/prep/prep_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  test(
    'language, text size, hints, progress and saved items persist',
    () async {
      final store = InMemoryPrepStore();
      final controller = fixtureController(store: store);

      await controller.setLanguage(AppLanguage.english);
      await controller.setTextSize(TextSizeChoice.large);
      await controller.setHintsEnabled(false);
      await controller.markStudied(['1']);
      await controller.toggleSaved('2');
      await controller.toggleSavedPaper('paper-1');

      final restored = await PrepController.load(
        data: fixtureData(),
        store: store,
      );

      expect(restored.language, AppLanguage.english);
      expect(restored.textSize, TextSizeChoice.large);
      expect(restored.hintsEnabled, isFalse);
      expect(restored.studiedQuestionIds, contains('1'));
      expect(restored.savedQuestionIds, contains('2'));
      expect(restored.savedPaperIds, contains('paper-1'));
      expect(
        restored.studiedCountForTopic(
          restored.data.subjects.first.topics.first,
        ),
        1,
      );
    },
  );

  test('small text size is the default; stored choice is honoured', () async {
    final fresh = await PrepController.load(
      data: fixtureData(),
      store: InMemoryPrepStore(),
    );
    expect(fresh.textSize, TextSizeChoice.small);
    expect(TextSizeChoiceX.fromStorage(null), TextSizeChoice.small);
    expect(TextSizeChoiceX.fromStorage('medium'), TextSizeChoice.medium);
    expect(TextSizeChoiceX.fromStorage('large'), TextSizeChoice.large);
  });

  test('wrong answers collect, then clear when answered correctly', () async {
    final store = InMemoryPrepStore();
    final controller = fixtureController(store: store);
    final questions = controller.data.questions;

    // mountains-01 correctIndex 0, mountains-02 correctIndex 1.
    await controller.recordAnswers(
      questions: questions,
      answers: {0: 2, 1: 1},
      sourceLabel: 'KPPSC SST 2023',
    );
    expect(controller.wrongAnswers, hasLength(1));
    expect(controller.wrongAnswers.first.questionId, '1');
    expect(controller.wrongAnswers.first.chosenIndex, 2);

    // Re-practice and get it right: entry clears.
    await controller.recordAnswers(
      questions: questions,
      answers: {0: 0},
      sourceLabel: 'Wrong answers',
    );
    expect(controller.wrongAnswers, isEmpty);

    // Persisted across reload.
    await controller.recordAnswers(
      questions: questions,
      answers: {1: 0},
      sourceLabel: 'KPPSC SST 2023',
    );
    final restored = await PrepController.load(
      data: fixtureData(),
      store: store,
    );
    expect(restored.wrongAnswers.single.questionId, '2');
  });

  test('old v1 prefs (incl. prep_mode) load without crashing', () async {
    final store = InMemoryPrepStore()
      ..strings['prep_mode'] = 'assessment'
      ..sets['prep_studied_question_ids'] = {'1'}
      ..bools['prep_hints_enabled'] = false;
    final restored = await PrepController.load(
      data: fixtureData(),
      store: store,
    );
    // No saved language -> English first-launch default (v1.3.2).
    expect(restored.language, AppLanguage.english);
    expect(restored.hintsEnabled, isFalse);
    expect(restored.studiedQuestionIds, contains('1'));
  });
  test('test settings and paused test persist and clear', () async {
    final store = InMemoryPrepStore();
    final controller = fixtureController(store: store);
    const settings = TestSettings(
      questionCount: 50,
      timerMode: TimerMode.off,
      secondsPerQuestion: 45,
      negativeMarking: true,
      negativeDeduction: 0.5,
      shuffleQuestions: true,
      shuffleOptions: true,
    );
    await controller.setTestSettings(settings);
    final paused = InProgressTest(
      title: 'Police Constable',
      subtitle: 'ETEA',
      style: TestStyle.omr,
      sourceType: ContentSourceType.postPaper,
      settings: settings,
      questions: [fixtureQuestion('1'), fixtureQuestion('2')],
      answers: {0: 1},
      marked: {1},
      current: 1,
      remainingSeconds: 300,
      elapsedSeconds: 42,
      savedAtMillis: DateTime(2026, 12, 22).millisecondsSinceEpoch,
    );
    await controller.saveInProgressTest(paused);

    final restored = await PrepController.load(
      data: fixtureData(),
      store: store,
    );
    expect(restored.testSettings.questionCount, 50);
    expect(restored.testSettings.timerMode, TimerMode.off);
    expect(restored.testSettings.negativeDeduction, 0.5);
    expect(restored.testSettings.shuffleOptions, isTrue);
    expect(restored.inProgressTest!.answers[0], 1);
    expect(restored.inProgressTest!.marked, {1});
    expect(restored.inProgressTest!.current, 1);
    expect(restored.inProgressTest!.elapsedSeconds, 42);

    await restored.clearInProgressTest();
    final cleared = await PrepController.load(
      data: fixtureData(),
      store: store,
    );
    expect(cleared.inProgressTest, isNull);
  });
}
