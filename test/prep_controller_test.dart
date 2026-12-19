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
      await controller.markStudied(['mountains-01']);
      await controller.toggleSaved('mountains-02');
      await controller.toggleSavedPaper('sample-paper');

      final restored = await PrepController.load(
        data: fixtureData(),
        store: store,
      );

      expect(restored.language, AppLanguage.english);
      expect(restored.textSize, TextSizeChoice.large);
      expect(restored.hintsEnabled, isFalse);
      expect(restored.studiedQuestionIds, contains('mountains-01'));
      expect(restored.savedQuestionIds, contains('mountains-02'));
      expect(restored.savedPaperIds, contains('sample-paper'));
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
    expect(controller.wrongAnswers.first.questionId, 'mountains-01');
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
    expect(restored.wrongAnswers.single.questionId, 'mountains-02');
  });

  test('old v1 prefs (incl. prep_mode) load without crashing', () async {
    final store = InMemoryPrepStore()
      ..strings['prep_mode'] = 'assessment'
      ..sets['prep_studied_question_ids'] = {'mountains-01'}
      ..bools['prep_hints_enabled'] = false;
    final restored = await PrepController.load(
      data: fixtureData(),
      store: store,
    );
    expect(restored.language, AppLanguage.urdu);
    expect(restored.hintsEnabled, isFalse);
    expect(restored.studiedQuestionIds, contains('mountains-01'));
  });
}
