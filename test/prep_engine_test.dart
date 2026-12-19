import 'package:afzal_prep/features/prep/models.dart';
import 'package:afzal_prep/features/prep/test_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  group('createTestQuestions', () {
    test('creates a unique test from a topic pool', () {
      final data = fixtureData();
      final topic = data.subjects.first.topics.first;
      final pool = data.questionsByIds(topic.questionIds);

      final test = createTestQuestions(pool, 10, seed: 42);

      expect(test, hasLength(2));
      expect(test.map((q) => q.id).toSet(), hasLength(2));
      expect(test.every((q) => q.topicId == 'mountains'), isTrue);
    });

    test('custom pool filters by subject and topic', () {
      final data = fixtureData();

      final pool = customTestPool(
        data,
        subjectIds: {'english'},
        topicIds: {'synonyms'},
      );

      expect(pool.map((q) => q.id), ['synonyms-01']);
    });
  });

  group('scoreTest', () {
    test('scores answers and finds the weakest subject', () {
      final questions = [
        fixtureQuestion('q1', subjectId: 'gk', correctIndex: 0),
        fixtureQuestion('q2', subjectId: 'gk', correctIndex: 1),
        fixtureQuestion(
          'q3',
          subjectId: 'english',
          topicId: 'synonyms',
          correctIndex: 1,
        ),
      ];

      final score = scoreTest(questions, {0: 0, 1: 0, 2: 1});

      expect(score.total, 3);
      expect(score.correct, 2);
      expect(score.answered, 3);
      expect(score.accuracy, closeTo(2 / 3, 0.001));
      expect(score.weakestSubjectId, 'gk');
      expect(
        score.subjectScores.firstWhere((s) => s.subjectId == 'english').correct,
        1,
      );
    });
  });

  test('parses bundled JSON shape', () {
    final data = PrepData.fromJsonString('''
      {
        "sampleData": true,
        "sampleNoticeEn": "Sample",
        "sampleNoticeUr": "نمونہ",
        "subjects": [],
        "questions": [],
        "papers": []
      }
    ''');

    expect(data.sampleData, isTrue);
    expect(data.subjects, isEmpty);
  });
}
