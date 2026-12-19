import 'package:afzal_prep/features/prep/models.dart';
import 'package:afzal_prep/features/prep/prep_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  test('mode, hints, progress, and saved questions persist', () async {
    final store = InMemoryPrepStore();
    final controller = fixtureController(mode: null, store: store);

    await controller.setMode(PrepMode.assessment);
    await controller.setHintsEnabled(false);
    await controller.markStudied(['mountains-01']);
    await controller.toggleSaved('mountains-02');

    final restored = await PrepController.load(
      data: fixtureData(),
      store: store,
    );

    expect(restored.mode, PrepMode.assessment);
    expect(restored.hintsEnabled, isFalse);
    expect(restored.studiedQuestionIds, contains('mountains-01'));
    expect(restored.savedQuestionIds, contains('mountains-02'));
    expect(
      restored.studiedCountForTopic(restored.data.subjects.first.topics.first),
      1,
    );
  });
}
