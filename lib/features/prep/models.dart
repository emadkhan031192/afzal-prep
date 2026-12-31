import 'dart:convert';

enum AppLanguage { urdu, english }

extension AppLanguageX on AppLanguage {
  bool get isUrdu => this == AppLanguage.urdu;
  String get storageValue => name;

  /// English is the first-launch default (user decision 2026-12-22);
  /// a previously saved language is always honoured.
  static AppLanguage fromStorage(String? value) =>
      value == 'urdu' ? AppLanguage.urdu : AppLanguage.english;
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

  /// ETEA/English papers use English option labels (A B C D) even when
  /// the app UI is Urdu (user note 2026-12-24). Urdu-script questions
  /// (Urdu/Islamiat) keep الف ب ج د. Decided by the question script,
  /// falling back to the options' script.
  bool get englishOptionLabels {
    if (containsUrdu(text)) return false;
    final urduOptions = options.where(containsUrdu).length;
    return urduOptions * 2 <= options.length;
  }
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
    this.group = '',
    this.popular = false,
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

  /// Topics-tab filter group: pakistan/islamic/english/science/
  /// maths_iq/computer/medical/world/urdu.
  final String group;
  final bool popular;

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
    this.group = '',
    this.section = 'general',
  });

  final String id;
  final String code;
  final String nameEn;
  final String nameUr;
  final String colorHex;
  final int questionCount;
  final String packId;
  final List<PrepTopic> topics;

  /// Own-category metadata (v4): filter group + general/medical/suggested.
  final String group;
  final String section;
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

class SyllabusAppearance {
  const SyllabusAppearance({
    this.department = '',
    this.departmentId = '',
    this.year,
    this.projectCode = '',
  });
  factory SyllabusAppearance.fromJson(Map<String, dynamic> json) =>
      SyllabusAppearance(
        department: json['department'] as String? ?? '',
        departmentId: json['departmentId'] as String? ?? '',
        year: (json['year'] as num?)?.toInt(),
        projectCode: json['projectCode'] as String? ?? '',
      );
  final String department;
  final String departmentId;
  final int? year;
  final String projectCode;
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
    required this.subjects,
    this.note = '',
    this.sample = false,
    this.departmentId = '',
    this.department = '',
    this.year,
    this.projectCode = '',
    this.lastDate = '',
    this.totalMarks = 0,
    this.unit = '',
    this.appearances = const [],
    this.mergedCount = 1,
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
      // No official links in the app (user rule 2026-12-22): any
      // website/sourceUrl in old remote data is ignored, and URLs
      // are stripped from labels.
      sourceLabel: stripUrls(json['sourceLabel'] as String? ?? ''),
      subjects: ((json['subjects'] as List<dynamic>?) ?? const [])
          .map((e) => SyllabusSubject.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      note: stripUrls(json['note'] as String? ?? ''),
      sample: json['sample'] as bool? ?? false,
      departmentId: json['departmentId'] as String? ?? '',
      department: json['department'] as String? ?? '',
      year: (json['year'] as num?)?.toInt(),
      projectCode: json['projectCode'] as String? ?? '',
      lastDate: json['lastDate'] as String? ?? '',
      totalMarks: (json['totalMarks'] as num?)?.toInt() ?? 0,
      unit: json['unit'] as String? ?? '',
      appearances: ((json['appearances'] as List<dynamic>?) ?? const [])
          .map((e) => SyllabusAppearance.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      mergedCount: (json['mergedCount'] as num?)?.toInt() ?? 1,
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
  final List<SyllabusSubject> subjects;
  final String note;

  /// True only for clearly-labelled sample entries (none shipped).
  final bool sample;
  final String departmentId;
  final String department;
  final int? year;
  final String projectCode;

  /// ISO yyyy-mm-dd apply last date when known; '' otherwise.
  final String lastDate;

  /// Validated subject total (100 for OCR syllabi; 0 = split unknown).
  final int totalMarks;

  /// '%' or 'marks' or '' when the split is unknown.
  final String unit;

  /// Departments/years this same syllabus appeared in (v1.3.5 merge).
  final List<SyllabusAppearance> appearances;
  final int mergedCount;

  /// True only while this entry is still upcoming on [now]: a passed
  /// apply last date means it must no longer be shown as upcoming.
  bool isUpcomingOn(DateTime now) {
    if (!upcoming) return false;
    if (lastDate.isEmpty) return true;
    final end = DateTime.tryParse(lastDate);
    if (end == null) return true;
    final today = DateTime(now.year, now.month, now.day);
    return !DateTime(end.year, end.month, end.day).isBefore(today);
  }

  String get appearancesLabel => appearances
      .map(
        (a) => [
          if (a.department.isNotEmpty) a.department,
          if (a.year != null) '${a.year}',
        ].join(' '),
      )
      .where((e) => e.isNotEmpty)
      .join(' · ');

  int get totalQuestions => subjects.fold(0, (s, e) => s + e.questions);

  /// True when the advertisement/OCR did not name a real department
  /// (v1.3.4 clarity: never show a vague label as if it were one).
  bool get departmentUnknown {
    final d = department.trim().toLowerCase();
    return d.isEmpty ||
        d == 'other departments' ||
        d.startsWith('public sector');
  }

  /// Compact subject split, e.g. "Computer / IT 70 · GK 10 · …" —
  /// distinguishes same-post/same-department rows whose OCR post
  /// names were truncated identically.
  String get subjectSplitSummary => subjects
      .where((s) => s.questions > 0)
      .take(4)
      .map((s) => '${s.nameEn} ${s.questions}${unit == '%' ? '%' : ''}')
      .join(' · ');
}

/// Removes URLs from display text (no official links in the app).
String stripUrls(String text) =>
    text.replaceAll(RegExp(r'https?://\S+|www\.\S+'), '').trim();

/// Popular syllabus departments, exact user order (2026-12-22).
const popularSyllabusDepartments = <(String, String, String)>[
  ('police', 'Police', 'پولیس'),
  ('education', 'Education / Teaching', 'تعلیم / تدریس'),
  ('health', 'Health', 'صحت'),
  ('judiciary', 'Judiciary / Courts', 'عدلیہ / عدالتیں'),
  ('revenue', 'Revenue', 'محکمہ مال'),
  ('bise', 'BISE / Boards', 'تعلیمی بورڈز'),
  ('universities', 'Universities & Colleges', 'جامعات و کالجز'),
  ('agriculture', 'Agriculture & Livestock', 'زراعت و مویشی'),
  ('cw', 'C&W / Roads', 'مواصلات و تعمیرات'),
  ('local_govt', 'Local Government', 'بلدیات'),
  ('excise', 'Excise & Taxation', 'ایکسائز و ٹیکسیشن'),
  ('prisons', 'Prisons', 'جیل خانہ جات'),
  ('rescue1122', 'Rescue 1122', 'ریسکیو 1122'),
  ('forest', 'Forest & Wildlife', 'جنگلات و جنگلی حیات'),
];

/// One Most Repeated MCQ: unique question + how many arranged
/// collections (papers/sets) it appears in.
class MostRepeatedItem {
  const MostRepeatedItem({required this.question, required this.repeats});
  final PrepQuestion question;
  final int repeats;
}

/// Subject-wise Most Repeated set (v1.3.4): built from the subject
/// most-repeated source files, matched to the shipped bank, deduped
/// within the set, capped at 1000. Counts are honest shipped counts.
class SubjectRepeatedSet {
  const SubjectRepeatedSet({
    required this.id,
    required this.subjectId,
    required this.titleEn,
    required this.titleUr,
    required this.questions,
  });

  factory SubjectRepeatedSet.fromJson(Map<String, dynamic> json) {
    return SubjectRepeatedSet(
      id: json['id'] as String? ?? '',
      subjectId: json['subjectId'] as String? ?? '',
      titleEn: json['titleEn'] as String? ?? '',
      titleUr: json['titleUr'] as String? ?? '',
      questions: [
        for (final raw in (json['questions'] as List<dynamic>? ?? const []))
          PrepQuestion.fromPackJson(raw as Map<String, dynamic>),
      ],
    );
  }

  final String id;
  final String subjectId;
  final String titleEn;
  final String titleUr;
  final List<PrepQuestion> questions;

  String title(bool urdu) => urdu && titleUr.isNotEmpty ? titleUr : titleEn;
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
    this.arrangedQuestions = 0,
    this.pins = const PinsConfig(),
    this.mostRepeated = const [],
    this.mostRepeatedCollections = 0,
    this.mostRepeatedSubjectSets = const [],
  }) : subjectById = {for (final s in subjects) s.id: s},
       packById = {for (final p in packs) p.id: p};

  factory PrepData.fromCatalogJson(
    String catalogSource, {
    List<SyllabusEntry> syllabus = const [],
    List<MostRepeatedItem> mostRepeated = const [],
    int mostRepeatedCollections = 0,
    List<SubjectRepeatedSet> mostRepeatedSubjectSets = const [],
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
        group: t['group'] as String? ?? '',
        popular: t['popular'] as bool? ?? false,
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
          group: s['group'] as String? ?? '',
          section: s['section'] as String? ?? 'general',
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
        final compilation = sraw as Map<String, dynamic>;
        // Catalog practice compilations nest their real sets under
        // practiceSets[].sets[]; flatten them so each set keeps its own
        // id, service and packId (otherwise compilations open empty and
        // no pack download is triggered). Flat entries still work.
        final nested = compilation['sets'] as List<dynamic>?;
        final entries = (nested == null || nested.isEmpty)
            ? [compilation]
            : nested.cast<Map<String, dynamic>>();
        for (final entry in entries) {
          final setMap = Map<String, dynamic>.from(entry);
          setMap['departmentId'] ??= d['id'];
          setMap['postTitle'] ??= compilation['titleEn'];
          setMap['packId'] ??= d['packId'];
          final set = paperFrom(
            setMap,
            isSet: !(setMap['isDatedPaper'] as bool? ?? false),
          );
          practiceSets.add(set);
          allSets.add(set);
        }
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
      mostRepeated: mostRepeated,
      mostRepeatedCollections: mostRepeatedCollections,
      mostRepeatedSubjectSets: mostRepeatedSubjectSets,
      arrangedQuestions: json['arrangedQuestions'] as int? ?? 0,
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

  /// Replaced when the remote syllabus.json loads (admin-updatable).
  List<SyllabusEntry> syllabus;

  /// Honest arranged total: sum of every shipped collection list
  /// (department/paper sets + topic collections), each counted once.
  final int arrangedQuestions;

  /// Remote pins/upcoming config (admin-updatable, cached offline).
  PinsConfig pins;
  final List<MostRepeatedItem> mostRepeated;
  final int mostRepeatedCollections;
  final List<SubjectRepeatedSet> mostRepeatedSubjectSets;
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
      // Complete original list, but never a repeat inside one list.
      final seen = <String>{};
      setIds[set['id'] as String] = [
        for (final id in (set['q'] as List<dynamic>? ?? const []))
          if (seen.add('$id')) '$id',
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
    final seen = <String>{};
    return [
      for (final id in ids)
        if (seen.add(id) && questionById[id] != null) questionById[id]!,
    ];
  }

  /// Own categories (v4 name for the subject list).
  List<PrepSubject> get categories => subjects;

  (PrepDepartment, PrepPost)? postById(String postId) {
    for (final dept in departments) {
      for (final post in dept.posts) {
        if (post.id == postId) return (dept, post);
      }
    }
    return null;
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

/// Remote pins config (docs/packs/pins.json on Pages, admin page edits
/// it). Cached on device; bundled fallback ships in assets.
class PinItem {
  const PinItem({
    required this.id,
    required this.kind,
    required this.refId,
    required this.titleEn,
    required this.titleUr,
    this.order = 0,
    this.expires,
  });

  factory PinItem.fromJson(Map<String, dynamic> json) => PinItem(
    id: json['id'] as String? ?? '',
    kind: json['kind'] as String? ?? '',
    refId: json['refId'] as String? ?? '',
    titleEn: json['titleEn'] as String? ?? '',
    titleUr: json['titleUr'] as String? ?? '',
    order: json['order'] as int? ?? 0,
    expires: json['expires'] as String?,
  );

  final String id;

  /// paper | topic | post | category
  final String kind;
  final String refId;
  final String titleEn;
  final String titleUr;
  final int order;
  final String? expires;

  bool isLive(DateTime now) {
    if (expires == null || expires!.isEmpty) return true;
    final end = DateTime.tryParse(expires!);
    if (end == null) return true;
    return !now.isAfter(DateTime(end.year, end.month, end.day, 23, 59, 59));
  }

  String title(bool urdu) => urdu && titleUr.isNotEmpty ? titleUr : titleEn;
}

class UpcomingTest {
  const UpcomingTest({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    this.applyLastDate,
    this.testDate,
    this.linkKind = '',
    this.linkRefId = '',
    this.syllabusId = '',
    this.noteEn = '',
    this.noteUr = '',
  });

  factory UpcomingTest.fromJson(Map<String, dynamic> json) => UpcomingTest(
    id: json['id'] as String? ?? '',
    titleEn: json['titleEn'] as String? ?? '',
    titleUr: json['titleUr'] as String? ?? '',
    applyLastDate: json['applyLastDate'] as String?,
    testDate: json['testDate'] as String?,
    linkKind: json['linkKind'] as String? ?? '',
    linkRefId: json['linkRefId'] as String? ?? '',
    syllabusId: json['syllabusId'] as String? ?? '',
    noteEn: json['noteEn'] as String? ?? '',
    noteUr: json['noteUr'] as String? ?? '',
  );

  final String id;
  final String titleEn;
  final String titleUr;

  /// ISO yyyy-mm-dd. Labelled apply-last-date, never a test date.
  final String? applyLastDate;

  /// ISO yyyy-mm-dd, only when officially announced; null otherwise.
  final String? testDate;
  final String linkKind;
  final String linkRefId;
  final String syllabusId;
  final String noteEn;
  final String noteUr;

  String title(bool urdu) => urdu && titleUr.isNotEmpty ? titleUr : titleEn;
  String note(bool urdu) => urdu && noteUr.isNotEmpty ? noteUr : noteEn;

  /// Whole days from [now]'s date to the apply last date (negative =
  /// passed). Null when no date is set.
  /// True only while a future date remains: passed apply/test dates
  /// must not be shown as upcoming, and dateless entries never claim it.
  bool isUpcomingOn(DateTime now) {
    final apply = daysToApplyLastDate(now);
    final test = daysToTest(now);
    if (apply == null && test == null) return false;
    return (apply ?? -1) >= 0 || (test ?? -1) >= 0;
  }

  int? daysToApplyLastDate(DateTime now) => _daysTo(applyLastDate, now);
  int? daysToTest(DateTime now) => _daysTo(testDate, now);

  int? _daysTo(String? iso, DateTime now) {
    if (iso == null || iso.isEmpty) return null;
    final target = DateTime.tryParse(iso);
    if (target == null) return null;
    final today = DateTime(now.year, now.month, now.day);
    return DateTime(
      target.year,
      target.month,
      target.day,
    ).difference(today).inDays;
  }
}

class PinsConfig {
  const PinsConfig({this.pins = const [], this.upcoming = const []});

  factory PinsConfig.fromJson(Map<String, dynamic> json) => PinsConfig(
    pins: [
      for (final raw in (json['pins'] as List<dynamic>? ?? const []))
        PinItem.fromJson(raw as Map<String, dynamic>),
    ]..sort((a, b) => a.order.compareTo(b.order)),
    upcoming: [
      for (final raw in (json['upcoming'] as List<dynamic>? ?? const []))
        UpcomingTest.fromJson(raw as Map<String, dynamic>),
    ],
  );

  final List<PinItem> pins;
  final List<UpcomingTest> upcoming;

  List<PinItem> livePins(DateTime now) =>
      pins.where((p) => p.isLive(now)).toList(growable: false);

  List<UpcomingTest> liveUpcoming(DateTime now) =>
      upcoming.where((u) => u.isUpcomingOn(now)).toList(growable: false);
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
    this.autoNext = false,
    this.testFontScale = 1.0,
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
    autoNext: json['autoNext'] as bool? ?? false,
    testFontScale: (json['testFontScale'] as num?)?.toDouble() ?? 1.0,
  );

  final int questionCount;
  final TimerMode timerMode;
  final int secondsPerQuestion;
  final bool negativeMarking;
  final double negativeDeduction;
  final bool shuffleQuestions;
  final bool shuffleOptions;

  /// Move to the next question automatically after answering.
  final bool autoNext;

  /// A-/A+ question text scale inside tests (0.85–1.3).
  final double testFontScale;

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
    bool? autoNext,
    double? testFontScale,
  }) => TestSettings(
    questionCount: questionCount ?? this.questionCount,
    timerMode: timerMode ?? this.timerMode,
    secondsPerQuestion: secondsPerQuestion ?? this.secondsPerQuestion,
    negativeMarking: negativeMarking ?? this.negativeMarking,
    negativeDeduction: negativeDeduction ?? this.negativeDeduction,
    shuffleQuestions: shuffleQuestions ?? this.shuffleQuestions,
    shuffleOptions: shuffleOptions ?? this.shuffleOptions,
    autoNext: autoNext ?? this.autoNext,
    testFontScale: testFontScale ?? this.testFontScale,
  );

  Map<String, dynamic> toJson() => {
    'count': questionCount,
    'timerMode': timerMode.name,
    'secondsPerQuestion': secondsPerQuestion,
    'negative': negativeMarking,
    'deduction': negativeDeduction,
    'shuffleQuestions': shuffleQuestions,
    'shuffleOptions': shuffleOptions,
    'autoNext': autoNext,
    'testFontScale': testFontScale,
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
