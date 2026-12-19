import 'package:afzal_prep/features/prep/models.dart';
import 'package:afzal_prep/features/prep/prep_controller.dart';

PrepQuestion fixtureQuestion(
  String id, {
  String subjectId = 'gk',
  String topicId = 'mountains',
  int correctIndex = 0,
}) {
  return PrepQuestion(
    id: id,
    subjectId: subjectId,
    topicId: topicId,
    text: 'پاکستان کی سب سے بلند چوٹی کون سی ہے؟',
    options: const ['کے ٹو', 'نانگا پربت', 'ترچ میر', 'راکاپوشی'],
    correctIndex: correctIndex,
    explanation: 'کے ٹو پاکستان کی بلند ترین چوٹی ہے۔',
    hint: 'یہ دنیا کی دوسری بلند ترین چوٹی ہے۔',
  );
}

PrepData fixtureData() {
  final questions = [
    fixtureQuestion('mountains-01'),
    fixtureQuestion('mountains-02', correctIndex: 1),
    fixtureQuestion(
      'synonyms-01',
      subjectId: 'english',
      topicId: 'synonyms',
      correctIndex: 1,
    ),
  ];
  return PrepData(
    sampleData: true,
    sampleNoticeEn: 'Sample data',
    sampleNoticeUr: 'نمونہ ڈیٹا',
    subjects: const [
      PrepSubject(
        id: 'gk',
        code: 'GK',
        nameEn: 'General Knowledge',
        nameUr: 'جنرل نالج',
        colorHex: '#D97706',
        topics: [
          PrepTopic(
            id: 'mountains',
            titleEn: 'Mountains',
            titleUr: 'پہاڑ',
            facts: ['کے ٹو کی بلندی 8,611 میٹر ہے۔'],
            questionIds: ['mountains-01', 'mountains-02'],
          ),
        ],
      ),
      PrepSubject(
        id: 'english',
        code: 'ENG',
        nameEn: 'English',
        nameUr: 'انگریزی',
        colorHex: '#2563EB',
        topics: [
          PrepTopic(
            id: 'synonyms',
            titleEn: 'Synonyms',
            titleUr: 'مترادف',
            facts: ['Synonyms have similar meanings.'],
            questionIds: ['synonyms-01'],
          ),
        ],
      ),
    ],
    questions: questions,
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
        website: 'https://kppsc.gov.pk',
        subjects: [
          SyllabusSubject(
            subjectId: 'gk',
            nameEn: 'General Knowledge',
            nameUr: 'عام معلومات',
            questions: 10,
          ),
        ],
      ),
    ],
    papers: const [
      PrepPaper(
        id: 'sample-paper',
        title: 'KPPSC SST 2023',
        service: 'KPPSC',
        post: 'SST',
        postType: 'Teaching',
        year: 2023,
        sourceLabel: 'Sample paper',
        questionIds: ['mountains-01', 'synonyms-01'],
      ),
    ],
  );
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
