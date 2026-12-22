import 'dart:convert';

enum AppLanguage { urdu, english }

extension AppLanguageX on AppLanguage {
  bool get isUrdu => this == AppLanguage.urdu;
  String get storageValue => name;
  static AppLanguage fromStorage(String? value) =>
      value == 'english' ? AppLanguage.english : AppLanguage.urdu;
}

/// The 3 test methods from the user's designs.
enum TestStyle { omr, instant, fullPaper }

enum ContentSourceType {
  topic,
  postPaper,
  pastPaper,
  custom,
  saved,
  dailyMock,
  wrongAnswers,
}

class PrepQuestion {
  const PrepQuestion({
    required this.id,
    required this.subjectId,
    required this.topicId,
    required this.text,
    required this.options,
    required this.correctIndex,
    this.urduText,
    this.info = const [],
  });

  /// Pack/starter record: {i,q,u,o,a,info,s,t}
  factory PrepQuestion.fromPackJson(Map<String, dynamic> json) {
    return PrepQuestion(
      id: '${json['i']}',
      subjectId: json['s'] as String? ?? 'general',
      topicId: json['t'] as String? ?? '',
      text: json['q'] as String? ?? '',
      urduText: json['u'] as String?,
      options: ((json['o'] as List<dynamic>?) ?? const []).cast<String>(),
      correctIndex: json['a'] as int? ?? 0,
      info: ((json['info'] as List<dynamic>?) ?? const []).cast<String>(),
    );
  }

  final String id;
  final String subjectId;
  final String topicId;
  final String text;
  final String? urduText;
  final List<String> options;
  final int correctIndex;

  /// تفصیل bullets (reworded/reformatted at conversion, not verbatim).
  final List<String> info;

  PrepQuestion copyWithOptions(List<String> newOptions, int newCorrectIndex) =>
      PrepQuestion(
        id: id,
        subjectId: subjectId,
        topicId: topicId,
        text: text,
        urduText: urduText,
        options: newOptions,
        correctIndex: newCorrectIndex,
        info: info,
      );

  Map<String, dynamic> toStoredJson() => {
    'i': id,
    's': subjectId,
    't': topicId,
    'q': text,
    'u': urduText,
    'o': options,
    'a': correctIndex,
    'info': info,
  };

  String get correctAnswer =>
      options.isEmpty ? '' : options[correctIndex.clamp(0, options.length - 1)];
  String get hint => info.isEmpty ? '' : info.first;
  bool get isUrdu => containsUrdu(text);
}

class PrepTopic {
  PrepTopic({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    required this.questionCount,
    required this.packId,
    this.facts = const [],
    this.subtopics = const [],
    this.parentTopicId,
    List<String>? questionIds,
  }) : questionIds = questionIds ?? <String>[];

  final String id;
  final String titleEn;
  final String titleUr;
  final int questionCount;
  final String packId;
  final List<String> facts;
  final List<PrepTopic> subtopics;
  final String? parentTopicId;

  /// Filled when the owning pack is loaded.
  List<String> questionIds;
}

class PrepSubject {
  const PrepSubject({
    required this.id,
    required this.code,
    required this.nameEn,
    required this.nameUr,
    required this.colorHex,
    required this.questionCount,
    required this.packId,
    required this.topics,
  });

  final String id;
  final String code;
  final String nameEn;
  final String nameUr;
  final String colorHex;
  final int questionCount;
  final String packId;
  final List<PrepTopic> topics;
}

class TopicRef {
  const TopicRef({required this.subject, required this.topic});
  final PrepSubject subject;
  final PrepTopic topic;
}

/// A dated past paper OR an honestly-labelled compilation set.
class PrepPaper {
  PrepPaper({
    required this.id,
    required this.title,
    required this.service,
    required this.post,
    required this.departmentId,
    required this.year,
    required this.questionCount,
    required this.packId,
    required this.isSet,
    this.date,
    this.postId,
    this.isDatedPaper = false,
    this.titleUr,
    List<String>? questionIds,
  }) : questionIds = questionIds ?? <String>[];

  final String id;
  final String title;
  final String service; // '' when unknown
  final String post;
  final String departmentId;
  final int? year; // null for compilations — never invented
  final int questionCount;
  final String packId;
  final bool isSet;
  final String? date; // ISO yyyy-mm-dd, only when real
  final String? postId;
  final bool isDatedPaper;
  final String? titleUr;
  List<String> questionIds;

  String displayTitle(bool urdu) =>
      urdu && (titleUr?.isNotEmpty ?? false) ? titleUr! : title;

  DateTime? get dateValue => date == null ? null : DateTime.tryParse(date!);

  String get sourceLabel =>
      [if (service.isNotEmpty) service, if (year != null) '$year'].join(' · ');
}

class PrepPost {
  const PrepPost({
    required this.id,
    required this.titleEn,
    this.titleUr,
    required this.questionCount,
    required this.sets,
    this.paperCount,
    this.services = const [],
  });
  final String id;
  final String titleEn;
  final String? titleUr;
  final int questionCount;
  final List<PrepPaper> sets;
  final int? paperCount;
  final List<String> services;

  int get papersAndSets => sets.length; // actual papers+sets shown
  String title(bool urdu) =>
      urdu && (titleUr?.isNotEmpty ?? false) ? titleUr! : titleEn;
}

class PrepDepartment {
  const PrepDepartment({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    required this.questionCount,
    required this.packId,
    required this.posts,
    this.practiceSets = const [],
  });
  final String id;
  final String titleEn;
  final String titleUr;
  final int questionCount;
  final String packId;
  final List<PrepPost> posts;

  /// Department-level practice compilations. These are deliberately not
  /// positions and are shown separately below offered positions.
  final List<PrepPaper> practiceSets;
}

class PackInfo {
  const PackInfo({
    required this.id,
    required this.kind,
    required this.titleEn,
    required this.titleUr,
    required this.questionCount,
    required this.file,
    required this.gzipBytes,
    required this.sha256,
    this.version = 1,
  });

  factory PackInfo.fromJson(Map<String, dynamic> json) => PackInfo(
    id: json['id'] as String,
    kind: json['kind'] as String? ?? '',
    titleEn: json['titleEn'] as String? ?? '',
    titleUr: json['titleUr'] as String? ?? '',
    questionCount: json['questionCount'] as int? ?? 0,
    file: json['file'] as String? ?? '',
    gzipBytes: json['gzipBytes'] as int? ?? 0,
    sha256: json['sha256'] as String? ?? '',
    version: json['version'] as int? ?? 1,
  );

  final String id;
  final String kind;
  final String titleEn;
  final String titleUr;
  final int questionCount;
  final String file;
  final int gzipBytes;
  final String sha256;
  final int version;

  String get sizeLabel {
    if (gzipBytes >= 1024 * 1024) {
      return '${(gzipBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(gzipBytes / 1024).ceil()} KB';
  }
}

class SyllabusSubject {
  const SyllabusSubject({
    required this.subjectId,
    required this.nameEn,
    required this.nameUr,
    required this.questions,
  });

  factory SyllabusSubject.fromJson(Map<String, dynamic> json) {
    return SyllabusSubject(
      subjectId: json['subjectId'] as String? ?? '',
      nameEn: json['nameEn'] as String? ?? '',
      nameUr: json['nameUr'] as String? ?? '',
      questions: json['questions'] as int? ?? 0,
    );
  }

  final String subjectId;
  final String nameEn;
  final String nameUr;
  final int questions;
}

class SyllabusEntry {
  const SyllabusEntry({
    required this.id,
    required this.title,
    required this.service,
    required this.post,
    required this.upcoming,
    required this.testDateLabel,
    required this.lastDateLabel,
    required this.sourceLabel,
    required this.website,
    required this.subjects,
  });

  factory SyllabusEntry.fromJson(Map<String, dynamic> json) {
    return SyllabusEntry(
      id: json['id'] as String,
      title: json['title'] as String,
      service: json['service'] as String? ?? '',
      post: json['post'] as String? ?? '',
      upcoming: json['upcoming'] as bool? ?? false,
      testDateLabel: json['testDateLabel'] as String? ?? '',
      lastDateLabel: json['lastDateLabel'] as String? ?? '',
      sourceLabel: json['sourceLabel'] as String? ?? '',
      website: json['website'] as String? ?? '',
      subjects: ((json['subjects'] as List<dynamic>?) ?? const [])
          .map((e) => SyllabusSubject.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  final String id;
  final String title;
  final String service;
  final String post;
  final bool upcoming;
  final String testDateLabel;
  final String lastDateLabel;
  final String sourceLabel;
  final String website;
  final List<SyllabusSubject> subjects;

  int get totalQuestions => subjects.fold(0, (s, e) => s + e.questions);
}

/// Catalog (bundled index) + loaded question pool (starter + packs).
class PrepData {
  PrepData({
    required this.totalQuestions,
    required this.subjects,
    required this.departments,
    required this.papers,
    required this.popularTopics,
    required this.packs,
    this.syllabus = const [],
    this.idMigration = const {},
  }) : subjectById = {for (final s in subjects) s.id: s},
       packById = {for (final p in packs) p.id: p};

  factory PrepData.fromCatalogJson(
    String catalogSource, {
    List<SyllabusEntry> syllabus = const [],
  }) {
    final json = jsonDecode(catalogSource) as Map<String, dynamic>;
    PrepTopic topicFrom(
      Map<String, dynamic> t,
      String subjectPackId, {
      String? parentTopicId,
    }) {
      final id = t['id'] as String;
      return PrepTopic(
        id: id,
        titleEn: t['titleEn'] as String? ?? '',
        titleUr: t['titleUr'] as String? ?? (t['titleEn'] as String? ?? ''),
        questionCount: t['questionCount'] as int? ?? 0,
        packId: t['packId'] as String? ?? subjectPackId,
        parentTopicId: parentTopicId,
        subtopics: [
          for (final raw in (t['subtopics'] as List<dynamic>? ?? const []))
            topicFrom(
              raw as Map<String, dynamic>,
              subjectPackId,
              parentTopicId: id,
            ),
        ],
      );
    }

    final subjects = <PrepSubject>[];
    for (final raw in (json['subjects'] as List<dynamic>? ?? const [])) {
      final s = raw as Map<String, dynamic>;
      subjects.add(
        PrepSubject(
          id: s['id'] as String,
          code: s['code'] as String? ?? '',
          nameEn: s['titleEn'] as String? ?? '',
          nameUr: s['titleUr'] as String? ?? (s['titleEn'] as String? ?? ''),
          colorHex: s['color'] as String? ?? '#1E7A46',
          questionCount: s['questionCount'] as int? ?? 0,
          packId: s['packId'] as String? ?? '',
          topics: [
            for (final traw in (s['topics'] as List<dynamic>? ?? const []))
              topicFrom(
                traw as Map<String, dynamic>,
                s['packId'] as String? ?? '',
              ),
          ],
        ),
      );
    }

    PrepPaper paperFrom(Map<String, dynamic> p, {required bool isSet}) {
      return PrepPaper(
        id: p['id'] as String,
        title: p['titleEn'] as String? ?? '',
        service: p['service'] as String? ?? '',
        post: p['postTitle'] as String? ?? (p['post'] as String? ?? ''),
        departmentId: p['departmentId'] as String? ?? 'other',
        year: p['year'] as int?,
        questionCount: p['questionCount'] as int? ?? 0,
        packId: p['packId'] as String? ?? '',
        isSet: isSet,
        date: p['date'] as String?,
        postId: p['postId'] as String?,
        isDatedPaper: p['isDatedPaper'] as bool? ?? !isSet,
        titleUr: p['titleUr'] as String?,
      );
    }

    final departments = <PrepDepartment>[];
    final allSets = <PrepPaper>[];
    for (final raw in (json['departments'] as List<dynamic>? ?? const [])) {
      final d = raw as Map<String, dynamic>;
      final posts = <PrepPost>[];
      for (final praw in (d['posts'] as List<dynamic>? ?? const [])) {
        final post = praw as Map<String, dynamic>;
        final sets = <PrepPaper>[];
        for (final sraw in (post['sets'] as List<dynamic>? ?? const [])) {
          final setMap = Map<String, dynamic>.from(
            sraw as Map<String, dynamic>,
          );
          setMap['departmentId'] ??= d['id'];
          setMap['postTitle'] ??= post['titleEn'];
          setMap['packId'] ??= d['packId'];
          final set = paperFrom(
            setMap,
            isSet: !(setMap['isDatedPaper'] as bool? ?? false),
          );
          sets.add(set);
          allSets.add(set);
        }
        posts.add(
          PrepPost(
            id: post['id'] as String,
            titleEn: post['titleEn'] as String? ?? '',
            titleUr: post['titleUr'] as String?,
            questionCount: post['questionCount'] as int? ?? 0,
            sets: sets,
            paperCount: post['paperCount'] as int?,
            services: ((post['services'] as List<dynamic>?) ?? const [])
                .cast<String>(),
          ),
        );
      }
      final practiceSets = <PrepPaper>[];
      for (final sraw in (d['practiceSets'] as List<dynamic>? ?? const [])) {
        final setMap = Map<String, dynamic>.from(sraw as Map<String, dynamic>);
        setMap['departmentId'] ??= d['id'];
        setMap['packId'] ??= d['packId'];
        final set = paperFrom(setMap, isSet: true);
        practiceSets.add(set);
        allSets.add(set);
      }
      departments.add(
        PrepDepartment(
          id: d['id'] as String,
          titleEn: d['titleEn'] as String? ?? '',
          titleUr: d['titleUr'] as String? ?? (d['titleEn'] as String? ?? ''),
          questionCount: d['questionCount'] as int? ?? 0,
          packId: d['packId'] as String? ?? '',
          posts: posts,
          practiceSets: practiceSets,
        ),
      );
    }

    final papers = <PrepPaper>[
      for (final raw in (json['papers'] as List<dynamic>? ?? const []))
        paperFrom(raw as Map<String, dynamic>, isSet: false),
    ];
    // Sets also reachable via paperById for saved/continue.
    final paperIds = papers.map((p) => p.id).toSet();
    for (final set in allSets) {
      if (paperIds.add(set.id)) papers.add(set);
    }

    final popular = <TopicRef>[];
    final subjectMap = {for (final s in subjects) s.id: s};
    for (final raw in (json['popularTopics'] as List<dynamic>? ?? const [])) {
      final p = raw as Map<String, dynamic>;
      final subject = subjectMap[p['subjectId']];
      if (subject == null) continue;
      PrepTopic? findTopic(List<PrepTopic> topics) {
        for (final topic in topics) {
          if (topic.id == p['topicId']) return topic;
          final nested = findTopic(topic.subtopics);
          if (nested != null) return nested;
        }
        return null;
      }

      final found = findTopic(subject.topics);
      if (found != null) popular.add(TopicRef(subject: subject, topic: found));
    }

    return PrepData(
      totalQuestions: json['totalQuestions'] as int? ?? 0,
      subjects: subjects,
      departments: departments,
      papers: papers,
      popularTopics: popular,
      packs: [
        for (final raw in (json['packs'] as List<dynamic>? ?? const []))
          PackInfo.fromJson(raw as Map<String, dynamic>),
      ],
      syllabus: syllabus,
      idMigration: ((json['idMigration'] as Map<String, dynamic>?) ?? const {})
          .map((k, v) => MapEntry(k, '$v')),
    );
  }

  final int totalQuestions;
  final List<PrepSubject> subjects;
  final List<PrepDepartment> departments;

  /// Dated papers first, then compilation sets.
  final List<PrepPaper> papers;
  final List<TopicRef> popularTopics;
  final List<PackInfo> packs;
  final List<SyllabusEntry> syllabus;
  final Map<String, String> idMigration;
  final Map<String, PrepSubject> subjectById;
  final Map<String, PackInfo> packById;

  /// Loaded questions (starter + downloaded packs), keyed by id.
  final Map<String, PrepQuestion> questionById = {};
  final Set<String> loadedPackIds = {};

  List<PrepQuestion> get questions => questionById.values.toList();

  /// Merges a pack/starter JSON payload into the pool and wires set ids.
  void ingestPackJson(Map<String, dynamic> json) {
    final packId = json['packId'] as String? ?? '';
    for (final raw in (json['questions'] as List<dynamic>? ?? const [])) {
      final q = PrepQuestion.fromPackJson(raw as Map<String, dynamic>);
      questionById[q.id] = q;
    }
    final setIds = <String, List<String>>{};
    for (final raw in (json['sets'] as List<dynamic>? ?? const [])) {
      final set = raw as Map<String, dynamic>;
      setIds[set['id'] as String] = [
        for (final id in (set['q'] as List<dynamic>? ?? const [])) '$id',
      ];
    }
    void wireTopics(List<PrepTopic> topics) {
      for (final topic in topics) {
        final ids = setIds[topic.id];
        if (ids != null) topic.questionIds = ids;
        wireTopics(topic.subtopics);
      }
    }

    for (final subject in subjects) {
      wireTopics(subject.topics);
    }
    for (final paper in papers) {
      final ids = setIds[paper.id];
      if (ids != null) paper.questionIds = ids;
    }
    if (packId.isNotEmpty) loadedPackIds.add(packId);
  }

  List<PrepQuestion> questionsByIds(Iterable<String> ids) {
    return ids
        .map((id) => questionById[id])
        .whereType<PrepQuestion>()
        .toList(growable: false);
  }

  List<TopicRef> get allTopics {
    final refs = <TopicRef>[];
    void add(PrepSubject subject, List<PrepTopic> topics) {
      for (final topic in topics) {
        refs.add(TopicRef(subject: subject, topic: topic));
        add(subject, topic.subtopics);
      }
    }

    for (final subject in subjects) {
      add(subject, subject.topics);
    }
    return refs;
  }

  String migrateId(String id) => idMigration[id] ?? id;

  List<PrepPaper> get recentPapers {
    final dated = datedPapers.toList()
      ..sort((a, b) {
        final byDate = (b.dateValue ?? DateTime(b.year ?? 0)).compareTo(
          a.dateValue ?? DateTime(a.year ?? 0),
        );
        return byDate != 0 ? byDate : a.title.compareTo(b.title);
      });
    return dated;
  }

  TopicRef? topicRefById(String topicId) {
    final migrated = migrateId(topicId);
    for (final ref in allTopics) {
      if (ref.topic.id == migrated) return ref;
    }
    return null;
  }

  PrepPaper? paperById(String id) {
    final migrated = migrateId(id);
    for (final p in papers) {
      if (p.id == migrated) return p;
    }
    return null;
  }

  PrepDepartment? departmentById(String id) {
    for (final d in departments) {
      if (d.id == id) return d;
    }
    return null;
  }

  List<String> get services {
    final seen = <String>{};
    return [
      for (final p in papers)
        if (p.service.isNotEmpty && seen.add(p.service)) p.service,
    ];
  }

  List<PrepPaper> get datedPapers =>
      papers.where((p) => p.isDatedPaper && p.year != null).toList();
}

enum TimerMode { auto, on, off }

/// User test options (approved 2026-12-22). Count 0 means full paper/set.
class TestSettings {
  const TestSettings({
    this.questionCount = 25,
    this.timerMode = TimerMode.auto,
    this.secondsPerQuestion = 60,
    this.negativeMarking = false,
    this.negativeDeduction = 0.25,
    this.shuffleQuestions = false,
    this.shuffleOptions = false,
  });

  factory TestSettings.fromJson(Map<String, dynamic> json) => TestSettings(
    questionCount: json['count'] as int? ?? 25,
    timerMode: TimerMode.values.firstWhere(
      (e) => e.name == json['timerMode'],
      orElse: () => TimerMode.auto,
    ),
    secondsPerQuestion: json['secondsPerQuestion'] as int? ?? 60,
    negativeMarking: json['negative'] as bool? ?? false,
    negativeDeduction: (json['deduction'] as num?)?.toDouble() ?? 0.25,
    shuffleQuestions: json['shuffleQuestions'] as bool? ?? false,
    shuffleOptions: json['shuffleOptions'] as bool? ?? false,
  );

  final int questionCount;
  final TimerMode timerMode;
  final int secondsPerQuestion;
  final bool negativeMarking;
  final double negativeDeduction;
  final bool shuffleQuestions;
  final bool shuffleOptions;

  bool timerFor(TestStyle style) => switch (timerMode) {
    TimerMode.on => true,
    TimerMode.off => false,
    TimerMode.auto => style != TestStyle.instant,
  };

  TestSettings copyWith({
    int? questionCount,
    TimerMode? timerMode,
    int? secondsPerQuestion,
    bool? negativeMarking,
    double? negativeDeduction,
    bool? shuffleQuestions,
    bool? shuffleOptions,
  }) => TestSettings(
    questionCount: questionCount ?? this.questionCount,
    timerMode: timerMode ?? this.timerMode,
    secondsPerQuestion: secondsPerQuestion ?? this.secondsPerQuestion,
    negativeMarking: negativeMarking ?? this.negativeMarking,
    negativeDeduction: negativeDeduction ?? this.negativeDeduction,
    shuffleQuestions: shuffleQuestions ?? this.shuffleQuestions,
    shuffleOptions: shuffleOptions ?? this.shuffleOptions,
  );

  Map<String, dynamic> toJson() => {
    'count': questionCount,
    'timerMode': timerMode.name,
    'secondsPerQuestion': secondsPerQuestion,
    'negative': negativeMarking,
    'deduction': negativeDeduction,
    'shuffleQuestions': shuffleQuestions,
    'shuffleOptions': shuffleOptions,
  };
}

class TestConfig {
  const TestConfig({
    required this.title,
    required this.subtitle,
    required this.questions,
    required this.style,
    required this.sourceType,
    required this.duration,
    this.settings = const TestSettings(),
  });

  final String title;
  final String subtitle;
  final List<PrepQuestion> questions;
  final TestStyle style;
  final ContentSourceType sourceType;
  final Duration duration;
  final TestSettings settings;

  bool get isAssessment =>
      style == TestStyle.omr || style == TestStyle.fullPaper;
  bool get timerEnabled => settings.timerFor(style);
}

/// Persisted pause/resume state. Questions are stored in full so resume
/// works after app restart even if their pack is not loaded yet.
class InProgressTest {
  const InProgressTest({
    required this.title,
    required this.subtitle,
    required this.style,
    required this.sourceType,
    required this.settings,
    required this.questions,
    required this.answers,
    required this.marked,
    required this.current,
    required this.remainingSeconds,
    required this.elapsedSeconds,
    required this.savedAtMillis,
    this.instantResults = const {},
  });

  factory InProgressTest.fromJson(Map<String, dynamic> json) {
    Map<int, int> intMap(dynamic raw) => {
      for (final e in ((raw as Map<String, dynamic>?) ?? const {}).entries)
        int.parse(e.key): e.value as int,
    };
    return InProgressTest(
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      style: TestStyle.values.firstWhere(
        (e) => e.name == json['style'],
        orElse: () => TestStyle.instant,
      ),
      sourceType: ContentSourceType.values.firstWhere(
        (e) => e.name == json['sourceType'],
        orElse: () => ContentSourceType.custom,
      ),
      settings: TestSettings.fromJson(
        (json['settings'] as Map<String, dynamic>?) ?? const {},
      ),
      questions: [
        for (final raw in (json['questions'] as List<dynamic>? ?? const []))
          PrepQuestion.fromPackJson(raw as Map<String, dynamic>),
      ],
      answers: intMap(json['answers']),
      marked: ((json['marked'] as List<dynamic>?) ?? const [])
          .map((e) => e as int)
          .toSet(),
      current: json['current'] as int? ?? 0,
      remainingSeconds: json['remainingSeconds'] as int? ?? 0,
      elapsedSeconds: json['elapsedSeconds'] as int? ?? 0,
      savedAtMillis: json['savedAtMillis'] as int? ?? 0,
      instantResults: {
        for (final e
            in ((json['instantResults'] as Map<String, dynamic>?) ?? const {})
                .entries)
          int.parse(e.key): e.value as bool,
      },
    );
  }

  final String title;
  final String subtitle;
  final TestStyle style;
  final ContentSourceType sourceType;
  final TestSettings settings;
  final List<PrepQuestion> questions;
  final Map<int, int> answers;
  final Set<int> marked;
  final int current;
  final int remainingSeconds;
  final int elapsedSeconds;
  final int savedAtMillis;
  final Map<int, bool> instantResults;

  TestConfig toConfig() => TestConfig(
    title: title,
    subtitle: subtitle,
    questions: questions,
    style: style,
    sourceType: sourceType,
    duration: Duration(seconds: remainingSeconds),
    settings: settings,
  );

  Map<String, dynamic> toJson() => {
    'title': title,
    'subtitle': subtitle,
    'style': style.name,
    'sourceType': sourceType.name,
    'settings': settings.toJson(),
    'questions': questions.map((q) => q.toStoredJson()).toList(),
    'answers': answers.map((k, v) => MapEntry('$k', v)),
    'marked': marked.toList()..sort(),
    'current': current,
    'remainingSeconds': remainingSeconds,
    'elapsedSeconds': elapsedSeconds,
    'savedAtMillis': savedAtMillis,
    'instantResults': instantResults.map((k, v) => MapEntry('$k', v)),
  };
}

class WrongAnswer {
  const WrongAnswer({
    required this.questionId,
    required this.chosenIndex,
    required this.sourceLabel,
  });

  factory WrongAnswer.fromJson(Map<String, dynamic> json) => WrongAnswer(
    questionId: json['q'] as String,
    chosenIndex: json['c'] as int? ?? -1,
    sourceLabel: json['s'] as String? ?? '',
  );

  final String questionId;
  final int chosenIndex;
  final String sourceLabel;

  Map<String, dynamic> toJson() => {
    'q': questionId,
    'c': chosenIndex,
    's': sourceLabel,
  };
}

class ResultRecord {
  const ResultRecord({
    required this.title,
    required this.correct,
    required this.total,
    required this.atMillis,
  });

  factory ResultRecord.fromJson(Map<String, dynamic> json) => ResultRecord(
    title: json['t'] as String? ?? '',
    correct: json['c'] as int? ?? 0,
    total: json['n'] as int? ?? 0,
    atMillis: json['at'] as int? ?? 0,
  );

  final String title;
  final int correct;
  final int total;
  final int atMillis;

  Map<String, dynamic> toJson() => {
    't': title,
    'c': correct,
    'n': total,
    'at': atMillis,
  };
}

/// Last opened paper/topic, shown in the Home Continue card.
class LastActivity {
  const LastActivity({
    required this.kind, // 'paper' or 'topic'
    required this.id,
    required this.title,
    required this.done,
    required this.total,
  });

  factory LastActivity.fromJson(Map<String, dynamic> json) => LastActivity(
    kind: json['k'] as String? ?? 'paper',
    id: json['id'] as String? ?? '',
    title: json['t'] as String? ?? '',
    done: json['d'] as int? ?? 0,
    total: json['n'] as int? ?? 0,
  );

  final String kind;
  final String id;
  final String title;
  final int done;
  final int total;

  Map<String, dynamic> toJson() => {
    'k': kind,
    'id': id,
    't': title,
    'd': done,
    'n': total,
  };
}

bool containsUrdu(String text) {
  return RegExp(r'[\u0600-\u06FF]').hasMatch(text);
}
