import 'package:afzal_prep/features/prep/models.dart';
import 'package:afzal_prep/features/prep/prep_controller.dart';

PrepQuestion fixtureQuestion(
  String id, {
  String subjectId = 'gk',
  String topicId = 'mountains',
  int correctIndex = 0,
  int optionCount = 4,
}) {
  return PrepQuestion(
    id: id,
    subjectId: subjectId,
    topicId: topicId,
    text: 'پاکستان کی سب سے بلند چوٹی کون سی ہے؟',
    options: const [
      'کے ٹو',
      'نانگا پربت',
      'ترچ میر',
      'راکاپوشی',
      'ان میں سے کوئی نہیں',
    ].take(optionCount).toList(),
    correctIndex: correctIndex,
    info: const ['کے ٹو پاکستان کی بلند ترین چوٹی ہے۔'],
  );
}

PrepData fixtureData() {
  final peaks = PrepTopic(
    id: 'mountain-peaks',
    titleEn: 'Mountain Peaks of Pakistan',
    titleUr: 'پاکستان کی پہاڑی چوٹیاں',
    questionCount: 2,
    packId: 'subject-gk',
    questionIds: ['1', '2'],
    parentTopicId: 'mountains',
  );
  final mountains = PrepTopic(
    id: 'mountains',
    titleEn: 'Mountains & Peaks',
    titleUr: 'پہاڑ',
    questionCount: 2,
    packId: 'subject-gk',
    questionIds: ['1', '2'],
    subtopics: [peaks],
    group: 'pakistan',
    popular: true,
  );
  final synonyms = PrepTopic(
    id: 'synonyms',
    titleEn: 'Synonyms',
    titleUr: 'مترادف',
    questionCount: 1,
    packId: 'subject-english',
    questionIds: ['3'],
    group: 'english',
  );
  final gk = PrepSubject(
    id: 'gk',
    code: 'GK',
    nameEn: 'General Knowledge',
    nameUr: 'جنرل نالج',
    colorHex: '#D97706',
    questionCount: 2,
    packId: 'subject-gk',
    topics: [mountains],
  );
  final english = PrepSubject(
    id: 'english',
    code: 'ENG',
    nameEn: 'English',
    nameUr: 'انگریزی',
    colorHex: '#2563EB',
    questionCount: 1,
    packId: 'subject-english',
    topics: [synonyms],
  );
  final paper = PrepPaper(
    id: 'paper-1',
    title: 'SST (KPPSC) — 2023 Paper',
    titleUr: 'ایس ایس ٹی پرچہ 2023',
    service: 'KPPSC',
    post: 'SST',
    departmentId: 'education',
    postId: 'sst',
    year: 2023,
    date: '2023-06-15',
    isDatedPaper: true,
    questionCount: 2,
    packId: 'papers',
    isSet: false,
    questionIds: ['1', '3'],
  );
  final set = PrepPaper(
    id: 'set-1',
    title: 'Police Constable Practice Set',
    titleUr: 'پولیس کانسٹیبل مشقی سیٹ',
    service: '',
    post: 'Police Constable',
    departmentId: 'police',
    postId: 'police-constable',
    year: null,
    questionCount: 2,
    packId: 'dept-police',
    isSet: true,
    questionIds: ['1', '2'],
  );
  final practiceSet = PrepPaper(
    id: 'police-practice-1',
    title: 'Police Department Practice Set',
    titleUr: 'محکمہ پولیس مشقی سیٹ',
    service: 'ETEA',
    post: '',
    departmentId: 'police',
    year: null,
    questionCount: 2,
    packId: 'dept-police',
    isSet: true,
    questionIds: ['1', '2'],
  );
  final data = PrepData(
    totalQuestions: 3,
    subjects: [gk, english],
    departments: [
      PrepDepartment(
        id: 'police',
        titleEn: 'Police',
        titleUr: 'پولیس',
        questionCount: 2,
        packId: 'dept-police',
        posts: [
          PrepPost(
            id: 'police-constable',
            titleEn: 'Police Constable',
            titleUr: 'پولیس کانسٹیبل',
            questionCount: 2,
            paperCount: 1,
            services: ['ETEA'],
            sets: [set],
          ),
        ],
        practiceSets: [practiceSet],
      ),
      PrepDepartment(
        id: 'education',
        titleEn: 'Education',
        titleUr: 'تعلیم',
        questionCount: 2,
        packId: 'dept-education',
        posts: [
          PrepPost(
            id: 'sst',
            titleEn: 'Secondary School Teacher (SST)',
            titleUr: 'سیکنڈری اسکول ٹیچر',
            questionCount: 2,
            paperCount: 1,
            services: ['KPPSC'],
            sets: [paper],
          ),
        ],
      ),
    ],
    papers: [paper, set, practiceSet],
    popularTopics: [TopicRef(subject: gk, topic: mountains)],
    packs: const [
      PackInfo(
        id: 'subject-gk',
        kind: 'subject',
        titleEn: 'General Knowledge',
        titleUr: 'جنرل نالج',
        questionCount: 2,
        file: 'packs/subject-gk.json.gz',
        gzipBytes: 1024,
        sha256: 'abc',
      ),
      PackInfo(
        id: 'dept-police',
        kind: 'department',
        titleEn: 'Police',
        titleUr: 'پولیس',
        questionCount: 2,
        file: 'packs/dept-police.json.gz',
        gzipBytes: 2048,
        sha256: 'def',
      ),
    ],
    mostRepeated: [
      MostRepeatedItem(question: fixtureQuestion('1'), repeats: 40),
      MostRepeatedItem(
        question: fixtureQuestion(
          '3',
          subjectId: 'english',
          topicId: 'synonyms',
          correctIndex: 1,
        ),
        repeats: 25,
      ),
    ],
    mostRepeatedCollections: 934,
    mostRepeatedSubjectSets: [
      SubjectRepeatedSet(
        id: 'subject-repeated-english',
        subjectId: 'english',
        titleEn: 'English Most Repeated',
        titleUr: 'انگریزی',
        questions: [
          fixtureQuestion('3', subjectId: 'english', topicId: 'synonyms'),
        ],
      ),
      SubjectRepeatedSet(
        id: 'subject-repeated-gk',
        subjectId: 'gk',
        titleEn: 'General Knowledge Most Repeated',
        titleUr: 'عمومی معلومات',
        questions: [fixtureQuestion('1'), fixtureQuestion('2')],
      ),
    ],
    syllabus: const [
      SyllabusEntry(
        id: 'sample-syllabus',
        title: 'KPPSC SST',
        service: 'KPPSC',
        post: 'SST',
        upcoming: true,
        testDateLabel: '24 جنوری 2027 (نمونہ)',
        lastDateLabel: '10 جنوری 2027 (نمونہ)',
        sourceLabel: 'Sample syllabus',
        departmentId: 'education',
        department: 'Education / Teaching',
        year: 2027,
        totalMarks: 10,
        unit: '%',
        subjects: [
          SyllabusSubject(
            subjectId: 'gk',
            nameEn: 'General Knowledge',
            nameUr: 'عام معلومات',
            questions: 10,
          ),
        ],
      ),
      SyllabusEntry(
        id: 'assistant-health',
        title: 'Assistant — Health (2026)',
        service: 'ETEA',
        post: 'Assistant',
        upcoming: false,
        testDateLabel: '',
        lastDateLabel: '',
        sourceLabel: '',
        departmentId: 'health',
        department: 'Health',
        year: 2026,
        projectCode: '726',
        totalMarks: 100,
        unit: '%',
        subjects: [
          SyllabusSubject(
            subjectId: 'gk',
            nameEn: 'General Knowledge',
            nameUr: 'عام معلومات',
            questions: 100,
          ),
        ],
      ),
      SyllabusEntry(
        id: 'assistant-revenue',
        title: 'Assistant — Revenue (2025)',
        service: 'ETEA',
        post: 'Assistant',
        upcoming: false,
        testDateLabel: '',
        lastDateLabel: '',
        sourceLabel: '',
        departmentId: 'revenue',
        department: 'Revenue',
        year: 2025,
        projectCode: '459',
        totalMarks: 100,
        unit: '%',
        subjects: [
          SyllabusSubject(
            subjectId: 'gk',
            nameEn: 'Computer / IT',
            nameUr: 'کمپیوٹر',
            questions: 70,
          ),
          SyllabusSubject(
            subjectId: 'gk',
            nameEn: 'General Knowledge',
            nameUr: 'عام معلومات',
            questions: 30,
          ),
        ],
      ),
      SyllabusEntry(
        id: 'assistant-unknown',
        title: 'Assistant (2022)',
        service: 'ETEA',
        post: 'Assistant',
        upcoming: false,
        testDateLabel: '',
        lastDateLabel: '',
        sourceLabel: '',
        departmentId: 'dept-public-sector-organization',
        department: 'Public Sector Organization',
        year: 2022,
        projectCode: '317',
        totalMarks: 100,
        unit: '%',
        subjects: [
          SyllabusSubject(
            subjectId: 'gk',
            nameEn: 'English',
            nameUr: 'انگریزی',
            questions: 100,
          ),
        ],
      ),
    ],
  );
  for (final q in [
    fixtureQuestion('1'),
    fixtureQuestion('2', correctIndex: 1),
    fixtureQuestion(
      '3',
      subjectId: 'english',
      topicId: 'synonyms',
      correctIndex: 1,
    ),
  ]) {
    data.questionById[q.id] = q;
  }
  data.loadedPackIds.addAll(['starter', 'subject-gk', 'papers', 'dept-police']);
  return data;
}

PrepController fixtureController({
  AppLanguage language = AppLanguage.urdu,
  InMemoryPrepStore? store,
}) {
  return PrepController(
    data: fixtureData(),
    store: store ?? InMemoryPrepStore(),
    language: language,
  );
}
