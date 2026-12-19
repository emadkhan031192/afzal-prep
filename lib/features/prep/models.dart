import 'dart:convert';

enum PrepMode { preparation, assessment }

extension PrepModeLabel on PrepMode {
  String get labelEn =>
      this == PrepMode.preparation ? 'Preparation' : 'Assessment';
  String get labelUr => this == PrepMode.preparation ? 'تیاری' : 'ٹیسٹ';
  String get storageValue => name;

  static PrepMode? fromStorage(String? value) {
    for (final mode in PrepMode.values) {
      if (mode.name == value) return mode;
    }
    return null;
  }
}

enum TestStyle { omr, oneQuestion, swipeCards, fullPaper }

extension TestStyleLabel on TestStyle {
  String get labelEn => switch (this) {
    TestStyle.omr => 'ETEA CBT OMR Sheet',
    TestStyle.oneQuestion => 'One Question at a Time',
    TestStyle.swipeCards => 'Swipe Cards',
    TestStyle.fullPaper => 'Full Paper (Scroll)',
  };

  String get labelUr => switch (this) {
    TestStyle.omr => 'جوابی شیٹ',
    TestStyle.oneQuestion => 'ایک سوال ایک وقت میں',
    TestStyle.swipeCards => 'سوائپ کارڈز',
    TestStyle.fullPaper => 'مکمل پرچہ',
  };

  String get description => switch (this) {
    TestStyle.omr => 'Exact OMR answer-sheet experience with bubble grid.',
    TestStyle.oneQuestion => 'Timer, palette, and mark-for-review.',
    TestStyle.swipeCards => 'Fast card-by-card answering.',
    TestStyle.fullPaper => 'Whole paper on one scrollable page.',
  };
}

enum ContentSourceType { topic, postPaper, pastPaper, custom, saved }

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

class PrepData {
  PrepData({
    required this.sampleData,
    required this.sampleNoticeEn,
    required this.sampleNoticeUr,
    required this.subjects,
    required this.questions,
    required this.papers,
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
    );
  }

  final bool sampleData;
  final String sampleNoticeEn;
  final String sampleNoticeUr;
  final List<PrepSubject> subjects;
  final List<PrepQuestion> questions;
  final List<PrepPaper> papers;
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

  String subjectName(String subjectId) =>
      subjectById[subjectId]?.nameEn ?? subjectId;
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
}

bool containsUrdu(String text) {
  return RegExp(r'[\u0600-\u06FF]').hasMatch(text);
}
