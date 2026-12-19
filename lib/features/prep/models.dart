import 'dart:convert';

enum AppLanguage { urdu, english }

extension AppLanguageX on AppLanguage {
  bool get isUrdu => this == AppLanguage.urdu;
  String get storageValue => name;
  static AppLanguage fromStorage(String? value) =>
      value == 'english' ? AppLanguage.english : AppLanguage.urdu;
}

/// Test methods from the user's designs, plus Swipe Cards kept from v1.
enum TestStyle { omr, instant, fullPaper, swipeCards }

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
    required this.explanation,
    required this.hint,
  });

  factory PrepQuestion.fromJson(Map<String, dynamic> json) {
    return PrepQuestion(
      id: json['id'] as String,
      subjectId: json['subjectId'] as String,
      topicId: json['topicId'] as String,
      text: json['text'] as String,
      options: (json['options'] as List<dynamic>).cast<String>(),
      correctIndex: json['correctIndex'] as int,
      explanation: json['explanation'] as String? ?? '',
      hint: json['hint'] as String? ?? '',
    );
  }

  final String id;
  final String subjectId;
  final String topicId;
  final String text;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final String hint;

  String get correctAnswer => options[correctIndex];
  bool get isUrdu => containsUrdu(text);
}

class PrepTopic {
  const PrepTopic({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    required this.facts,
    required this.questionIds,
  });

  factory PrepTopic.fromJson(Map<String, dynamic> json) {
    return PrepTopic(
      id: json['id'] as String,
      titleEn: json['titleEn'] as String,
      titleUr: json['titleUr'] as String,
      facts: (json['facts'] as List<dynamic>).cast<String>(),
      questionIds: (json['questionIds'] as List<dynamic>).cast<String>(),
    );
  }

  final String id;
  final String titleEn;
  final String titleUr;
  final List<String> facts;
  final List<String> questionIds;
}

class PrepSubject {
  const PrepSubject({
    required this.id,
    required this.code,
    required this.nameEn,
    required this.nameUr,
    required this.colorHex,
    required this.topics,
  });

  factory PrepSubject.fromJson(Map<String, dynamic> json) {
    return PrepSubject(
      id: json['id'] as String,
      code: json['code'] as String,
      nameEn: json['nameEn'] as String,
      nameUr: json['nameUr'] as String,
      colorHex: json['color'] as String,
      topics: (json['topics'] as List<dynamic>)
          .map((item) => PrepTopic.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  final String id;
  final String code;
  final String nameEn;
  final String nameUr;
  final String colorHex;
  final List<PrepTopic> topics;

  int get questionCount =>
      topics.fold(0, (sum, topic) => sum + topic.questionIds.length);
}

class TopicRef {
  const TopicRef({required this.subject, required this.topic});
  final PrepSubject subject;
  final PrepTopic topic;
}

class PrepPaper {
  const PrepPaper({
    required this.id,
    required this.title,
    required this.service,
    required this.post,
    required this.postType,
    required this.year,
    required this.sourceLabel,
    required this.questionIds,
  });

  factory PrepPaper.fromJson(Map<String, dynamic> json) {
    return PrepPaper(
      id: json['id'] as String,
      title: json['title'] as String,
      service: json['service'] as String,
      post: json['post'] as String,
      postType: json['postType'] as String,
      year: json['year'] as int,
      sourceLabel: json['sourceLabel'] as String,
      questionIds: (json['questionIds'] as List<dynamic>).cast<String>(),
    );
  }

  final String id;
  final String title;
  final String service;
  final String post;
  final String postType;
  final int year;
  final String sourceLabel;
  final List<String> questionIds;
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

class PrepData {
  PrepData({
    required this.sampleData,
    required this.sampleNoticeEn,
    required this.sampleNoticeUr,
    required this.subjects,
    required this.questions,
    required this.papers,
    this.syllabus = const [],
  }) : questionById = {for (final q in questions) q.id: q},
       subjectById = {for (final s in subjects) s.id: s};

  factory PrepData.fromJsonString(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    return PrepData(
      sampleData: json['sampleData'] as bool? ?? false,
      sampleNoticeEn: json['sampleNoticeEn'] as String? ?? '',
      sampleNoticeUr: json['sampleNoticeUr'] as String? ?? '',
      subjects: (json['subjects'] as List<dynamic>)
          .map((item) => PrepSubject.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      questions: (json['questions'] as List<dynamic>)
          .map((item) => PrepQuestion.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      papers: (json['papers'] as List<dynamic>)
          .map((item) => PrepPaper.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      syllabus: ((json['syllabus'] as List<dynamic>?) ?? const [])
          .map((item) => SyllabusEntry.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  final bool sampleData;
  final String sampleNoticeEn;
  final String sampleNoticeUr;
  final List<PrepSubject> subjects;
  final List<PrepQuestion> questions;
  final List<PrepPaper> papers;
  final List<SyllabusEntry> syllabus;
  final Map<String, PrepQuestion> questionById;
  final Map<String, PrepSubject> subjectById;

  List<PrepQuestion> questionsByIds(Iterable<String> ids) {
    return ids
        .map((id) => questionById[id])
        .whereType<PrepQuestion>()
        .toList(growable: false);
  }

  List<TopicRef> get allTopics => [
    for (final subject in subjects)
      for (final topic in subject.topics)
        TopicRef(subject: subject, topic: topic),
  ];

  TopicRef? topicRefById(String topicId) {
    for (final ref in allTopics) {
      if (ref.topic.id == topicId) return ref;
    }
    return null;
  }

  PrepPaper? paperById(String id) {
    for (final p in papers) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<String> get services {
    final seen = <String>{};
    return [
      for (final p in papers)
        if (seen.add(p.service)) p.service,
    ];
  }
}

class TestConfig {
  const TestConfig({
    required this.title,
    required this.subtitle,
    required this.questions,
    required this.style,
    required this.sourceType,
    required this.duration,
  });

  final String title;
  final String subtitle;
  final List<PrepQuestion> questions;
  final TestStyle style;
  final ContentSourceType sourceType;
  final Duration duration;

  bool get isAssessment =>
      style == TestStyle.omr || style == TestStyle.fullPaper;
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
