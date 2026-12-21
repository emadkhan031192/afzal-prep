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

      expect(pool.map((q) => q.id), ['3']);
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

  test('parses catalog + pack shapes and wires sets', () {
    final data = PrepData.fromCatalogJson('''
      {
        "version": 1,
        "totalQuestions": 99419,
        "subjects": [{
          "id": "gk", "titleEn": "General Knowledge", "titleUr": "جنرل نالج",
          "code": "GK", "color": "#D97706", "questionCount": 2,
          "packId": "subject-gk",
          "topics": [{"id": "mountains", "titleEn": "Mountains",
                      "questionCount": 2}]
        }],
        "departments": [{
          "id": "police", "titleEn": "Police", "titleUr": "پولیس",
          "questionCount": 2, "packId": "dept-police",
          "posts": [{"id": "constable", "titleEn": "Police Constable",
                     "questionCount": 2,
                     "sets": [{"id": "set-1", "titleEn": "Constable Set",
                               "service": null, "year": null,
                               "questionCount": 2}]}]
        }],
        "papers": [{"id": "paper-1", "titleEn": "ETEA PST 2023",
                    "departmentId": "education", "postTitle": "PST",
                    "service": "ETEA", "year": 2023, "questionCount": 2,
                    "packId": "papers"}],
        "popularTopics": [{"topicId": "mountains", "subjectId": "gk",
                           "titleEn": "Mountains", "questionCount": 2}],
        "packs": [{"id": "subject-gk", "kind": "subject",
                   "titleEn": "General Knowledge", "titleUr": "جنرل نالج",
                   "questionCount": 2, "file": "packs/subject-gk.json.gz",
                   "gzipBytes": 1024, "sha256": "abc"}]
      }
    ''');
    expect(data.totalQuestions, 99419);
    expect(data.subjects.single.topics.single.questionCount, 2);
    expect(data.departments.single.posts.single.sets.single.isSet, isTrue);
    expect(data.departments.single.posts.single.sets.single.year, isNull);
    expect(data.datedPapers.single.year, 2023);
    expect(data.popularTopics.single.topic.id, 'mountains');
    expect(data.packs.single.sizeLabel, '1 KB');

    data.ingestPackJson({
      'packId': 'subject-gk',
      'questions': [
        {
          'i': 7,
          'q': 'Highest peak?',
          'u': 'بلند ترین چوٹی؟',
          'o': ['K2', 'Nanga Parbat', 'Tirich Mir', 'Rakaposhi', 'None'],
          'a': 0,
          'info': ['K2 is 8611 m.'],
          's': 'gk',
          't': 'mountains',
        },
      ],
      'sets': [
        {
          'id': 'mountains',
          'q': [7],
        },
      ],
    });
    final q = data.questionById['7']!;
    expect(q.options, hasLength(5));
    expect(q.info.single, contains('8611'));
    expect(data.subjects.single.topics.single.questionIds, ['7']);
    expect(data.loadedPackIds, contains('subject-gk'));
  });

  test('OMR pool keeps only 4-option questions', () {
    final pool = [
      fixtureQuestion('a'),
      fixtureQuestion('b', optionCount: 5),
      fixtureQuestion('c', optionCount: 3),
    ];
    final omrPool = pool.where((q) => q.options.length == 4).toList();
    expect(omrPool.map((q) => q.id), ['a']);
  });
}
