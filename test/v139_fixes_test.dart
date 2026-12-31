import 'dart:convert';
import 'dart:io';

import 'package:afzal_prep/features/prep/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('nested practice compilation sets resolve pack and questions', () {
    final data = PrepData.fromCatalogJson('''
      {
        "version": 4,
        "totalQuestions": 2,
        "subjects": [],
        "departments": [{
          "id": "other", "titleEn": "Other", "titleUr": "Other",
          "questionCount": 2, "packId": null, "posts": [],
          "practiceSets": [{
            "id": "other-service-practice-compilation",
            "titleEn": "Service Practice Compilation",
            "questionCount": 2, "services": ["SVC"],
            "sets": [{
              "id": "set-other-service-questions",
              "titleEn": "Service — Practice Compilation",
              "service": "SVC", "year": null, "questionCount": 2,
              "departmentId": "other", "postId": null,
              "postTitle": "Service Practice Compilation",
              "packId": "dept-other-service", "date": null,
              "isDatedPaper": false
            }]
          }]
        }],
        "papers": [], "popularTopics": [],
        "packs": [{"id": "dept-other-service", "kind": "department",
                   "titleEn": "Service", "titleUr": "Service",
                   "questionCount": 2,
                   "file": "packs/dept-other-service.json.gz",
                   "gzipBytes": 1024, "sha256": "abc"}]
      }
    ''');
    final set = data.departments.single.practiceSets.single;
    expect(set.id, 'set-other-service-questions');
    expect(set.packId, 'dept-other-service');
    expect(set.service, 'SVC');
    expect(data.paperById(set.id), same(set));

    data.ingestPackJson({
      'packId': 'dept-other-service',
      'questions': [
        {
          'i': 1,
          'q': 'One?',
          'o': ['A', 'B', 'C', 'D'],
          'a': 0,
          'info': <String>[],
          's': 'gk',
          't': 'topic',
        },
        {
          'i': 2,
          'q': 'Two?',
          'o': ['A', 'B', 'C', 'D'],
          'a': 1,
          'info': <String>[],
          's': 'gk',
          't': 'topic',
        },
      ],
      'sets': [
        {
          'id': 'set-other-service-questions',
          'q': [1, 2],
        },
      ],
    });
    expect(set.questionIds, ['1', '2']);
    expect(data.questionsByIds(set.questionIds), hasLength(2));
    expect(data.loadedPackIds, contains('dept-other-service'));
  });

  test('bundled catalog: every practice set has a real pack', () {
    final raw = File('assets/data/catalog.json').readAsStringSync();
    final data = PrepData.fromCatalogJson(raw);
    final sets = [
      for (final d in data.departments) ...d.practiceSets,
    ];
    // 172 compilations flatten to 196 nested sets in the shipped catalog.
    expect(sets.length, greaterThanOrEqualTo(172));
    for (final set in sets) {
      expect(set.packId, isNotEmpty, reason: set.id);
      expect(data.packById.containsKey(set.packId), isTrue, reason: set.id);
      expect(set.questionCount, greaterThan(0), reason: set.id);
    }
  });

  test('passed upcoming dates are no longer upcoming', () {
    final now = DateTime(2027, 1, 10);
    const passed = UpcomingTest(
      id: 'a',
      titleEn: 'Passed',
      titleUr: '',
      applyLastDate: '2027-01-03',
    );
    const future = UpcomingTest(
      id: 'b',
      titleEn: 'Future',
      titleUr: '',
      applyLastDate: '2027-01-03',
      testDate: '2027-02-01',
    );
    const dateless = UpcomingTest(id: 'c', titleEn: 'No date', titleUr: '');
    expect(passed.isUpcomingOn(now), isFalse);
    expect(future.isUpcomingOn(now), isTrue);
    expect(dateless.isUpcomingOn(now), isFalse);
    const pins = PinsConfig(upcoming: [passed, future, dateless]);
    expect(pins.liveUpcoming(now).map((u) => u.id), ['b']);

    SyllabusEntry entry(String lastDate) => SyllabusEntry(
      id: 's',
      title: 'S',
      service: '',
      post: 'P',
      upcoming: true,
      testDateLabel: '',
      lastDateLabel: '',
      sourceLabel: '',
      subjects: const [],
      lastDate: lastDate,
    );
    expect(entry('2027-01-08').isUpcomingOn(now), isFalse);
    expect(entry('2027-01-10').isUpcomingOn(now), isTrue);
    expect(entry('').isUpcomingOn(now), isTrue);
  });

  test('privacy policy matches no-network-on-launch behaviour', () {
    final html = File('docs/privacy.html').readAsStringSync();
    expect(html, contains('does not contact the internet when it starts'));
    expect(html, contains('Settings → Content packs'));
    expect(html, isNot(contains('ETEA,')));
    expect(html, isNot(contains('افضل تیاری')));
    final app = File('lib/features/prep/prep_app.dart').readAsStringSync();
    expect(app, contains('loadCachedRemoteConfig'));
    expect(app, isNot(contains('controller.refreshRemoteConfig()')));
    // Catalog JSON sanity for the counts used above.
    final catalog =
        jsonDecode(File('assets/data/catalog.json').readAsStringSync())
            as Map<String, dynamic>;
    expect(catalog['totalQuestions'], 99396);
  });
}
