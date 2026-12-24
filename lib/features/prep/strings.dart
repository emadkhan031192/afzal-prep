import 'models.dart';

/// All UI strings in Urdu (default) and English. The language toggle flips
/// the whole UI including direction, per the user's designs (p26 = English).
class S {
  const S(this.lang);
  final AppLanguage lang;
  bool get ur => lang.isUrdu;
  String t(String urdu, String english) => ur ? urdu : english;

  String get appTitle => t('افضل اکیڈمی', 'Afzal Academy');
  String get disclaimer => t(
    'صرف مشق کے لیے مواد — کسی ٹیسٹنگ ادارے کی سرکاری ایپ نہیں',
    'Practice material only — not an official app of any testing body',
  );
  String get home => t('ہوم', 'Home');
  String get preps => t('تیاری', 'Preps');
  String get practice => t('پریکٹس', 'Practice');
  String get saved => t('محفوظ', 'Saved');
  String get account => t('اکاؤنٹ', 'Account');

  String get continueLabel => t('جاری رکھیں', 'Continue');
  String get checkSyllabus => t('سلیبس دیکھیں', 'Check Syllabus');
  String syllabusSub(int upcoming) => t(
    '$upcoming آنے والے ٹیسٹ · پچھلے ٹیسٹ بھی',
    '$upcoming upcoming tests · previous too',
  );
  String get dailyMock => t('آج کا ماک ٹیسٹ', "Today's mock test");
  String mockSub(int q, int min) =>
      t('$q سوالات · $min منٹ', '$q questions · $min min');
  String get calculators => t('کیلکولیٹرز', 'Calculators');
  String get calculatorsSub =>
      t('ایگریگیٹ · فیصد · عمر', 'Aggregate · Percentage · Age');
  String get recentPapers => t('حالیہ پرچے', 'Recent papers');
  String questionsCount(int n) =>
      t('$n سوال', n == 1 ? '1 question' : '$n questions');
  String get searchHint => t(
    'پرچہ، پوسٹ، مضمون یا سال تلاش کریں',
    'Search paper, post, subject or year',
  );
  String get searchPapers => t('پرچہ تلاش کریں', 'Search papers');
  String get noResults => t('کوئی نتیجہ نہیں ملا', 'No results found');

  String get subjectTab => t('زمرے', 'Categories');
  String get topicsTab => t('موضوعات', 'Topics');
  String get popularTopics => t('مقبول موضوعات', 'Popular topics');
  String get study => t('مطالعہ', 'Study');
  String get test => t('ٹیسٹ', 'Test');
  String get studySub =>
      t('جوابات سمیت پڑھیں، دہرائیں', 'Read with answers, revise');
  String get testSub =>
      t('OMR، فوری مشق یا کاغذی شیٹ', 'OMR, instant or paper sheet');
  String get detail => t('تفصیل', 'Detail');
  String get brandLine => 'An app by Afzal E Services';
  String get download => t('ڈاؤن لوڈ کریں', 'Download');
  String get downloaded => t('ڈاؤن لوڈ شدہ', 'Downloaded');
  String get downloading => t('ڈاؤن لوڈ ہو رہا ہے…', 'Downloading…');
  String get downloadFailed => t(
    'ڈاؤن لوڈ ناکام — انٹرنیٹ چیک کر کے دوبارہ کوشش کریں',
    'Download failed — check internet and try again',
  );
  String get deletePack => t('پیک حذف کریں', 'Delete pack');
  String get contentPacks => t('مواد کے پیک', 'Content packs');
  String get contentPacksSub =>
      t('ایک بار ڈاؤن لوڈ، پھر آف لائن', 'Download once, then offline');
  String get departments => t('محکمے', 'Departments');
  String get questionSet => t('سوالات کا سیٹ', 'Question set');
  String totalQuestionsLabel(int n) =>
      t('کل $n سوالات', '$n questions in total');
  String get pastPapersTab => t('پرانے پرچے', 'Past Papers');
  String get byPostTab => t('پوسٹ', 'By Post');
  String get seeAll => t('سب دیکھیں', 'See all');
  String get start => t('شروع', 'Start');
  String get service => t('خدمت', 'Service');
  String get year => t('سال', 'Year');
  String get post => t('پوسٹ', 'Post');
  String get subject => t('مضمون', 'Subject');
  String get testTypes => t('ٹیسٹ کی اقسام', 'Test types');
  String papersCount(int n) =>
      t(n == 1 ? '1 پرچہ' : '$n پرچے', n == 1 ? '1 paper' : '$n papers');
  String get showMore20 => t('مزید 20 پرچے دکھائیں', 'Show 20 more papers');
  String get findPaper => t('پرچہ تلاش کریں', 'Find a paper');
  String get choosePost => t('پوسٹ چنیں', 'Choose post');
  String get chooseYear => t('سال چنیں', 'Choose year');
  String get change => t('تبدیل کریں', 'Change');
  String get openPaper => t('پرچہ کھولیں', 'Open paper');

  String topicsCount(int n) => t('$n موضوعات', '$n topics');
  String doneOf(int done, int total) =>
      t('$done / $total سوال مکمل', '$done / $total questions done');
  String get newBadge => t('نیا', 'New');
  String nextTopic(String name, int count) =>
      t('اگلا: $name · $count سوال', 'Next: $name · $count questions');
  String get topicQuiz => t('اس موضوع کا کوئز', 'Quiz on this topic');
  String get remember => t('یاد رکھیں', 'Remember');
  String get facts => t('حقائق', 'Facts');
  String get questions => t('سوالات', 'Questions');

  String get source => t('ماخذ', 'Source');
  String get mockTestBtn => t('مشق ٹیسٹ', 'Mock test');
  String get shareText => t('ٹیکسٹ شیئر کریں', 'Share as text');
  String get copied => t('کاپی ہو گیا', 'Copied');
  String get studyHint => t(
    'کارڈ پر ٹیپ کریں — صحیح جواب سبز ہو جائے گا، دوبارہ ٹیپ پر تفصیل',
    'Tap a card — the correct answer turns green; tap again for Detail',
  );
  String get hideAll => t('سب چھپائیں', 'Hide all');
  String get showAll => t('سب دکھائیں', 'Show all');
  String seenOf(int seen, int total) =>
      t('دیکھ لیے $seen / $total', 'Seen $seen / $total');
  String get answer => t('جواب', 'Answer');

  String get syllabus => t('سلیبس', 'Syllabus');
  String get syllabusTextForm => t('تحریری شکل میں', 'In text form');
  String get upcoming => t('آنے والے', 'Upcoming');
  String get previous => t('پچھلے', 'Previous');
  String get upcomingBadge => t('آنے والا', 'Upcoming');
  String get syllabusSummary => t('نصاب کا خلاصہ', 'Syllabus summary');
  String get verifyDates => t(
    'تاریخیں اشتہار سے خود تصدیق کریں۔ ماخذ: ادارے کا شائع شدہ اشتہار',
    'Verify dates from the advertisement yourself. Source: published advertisement',
  );
  String get sampleLabel => t('نمونہ', 'Sample');
  String testDate(String d) => t('ٹیسٹ: $d', 'Test: $d');
  String lastDate(String d) => t('درخواست کی آخری تاریخ: $d', 'Last date: $d');

  String get calculatorsTitle => t('کیلکولیٹرز', 'Calculators');
  String get calculatorsSubTitle =>
      t('نوکری کے لیے حساب', 'For job calculations');
  String get aggregate => t('تعلیمی ایگریگیٹ', 'Academic Aggregate');
  String get aggregateSub => t(
    'میٹرک، ایف ایس سی، بی اے کے نمبروں سے میرٹ ایگریگیٹ',
    'Merit aggregate from Matric, FSc, BA marks',
  );
  String get percentage => t('فیصد', 'Percentage');
  String get percentageSub => t(
    'نمبروں سے فیصد، یا ہدف کے لیے درکار نمبر',
    'Percentage from marks, or marks needed for a target',
  );
  String get ageForPost => t('پوسٹ کے لیے عمر', 'Age for a Post');
  String get ageSub => t(
    'آخری تاریخ پر آپ کی عمر اور حد',
    'Your age on the closing date and the limit',
  );
  String get estimateNote => t(
    'اندازہ ہے، حتمی فیصلہ اشتہار کے مطابق ہوگا',
    'Estimate only — final decision is per the advertisement',
  );
  String get obtained => t('حاصل', 'Obtained');
  String get total => t('کل', 'Total');
  String get weight => t('وزن %', 'Weight %');
  String get yourAggregate => t('آپ کا ایگریگیٹ', 'Your aggregate');
  String totalWeight(double w) => t(
    'وزن کا کل ${w.toStringAsFixed(0)}%',
    'Total weight ${w.toStringAsFixed(0)}%',
  );
  String get adjustWeight =>
      t('وزن اشتہار کے مطابق بدلیں', 'Adjust weights per advertisement');
  String get matric => t('میٹرک', 'Matric');
  String get inter => t('ایف اے / ایف ایس سی', 'FA / FSc');
  String get bachelor => t('بی اے / بی ایس سی', 'BA / BSc');
  String get calcPercentage => t('فیصد نکالیں', 'Calculate %');
  String get targetMarks => t('ہدف کے نمبر', 'Target marks');
  String get obtainedMarks => t('حاصل کردہ نمبر', 'Obtained marks');
  String get totalMarks => t('کل نمبر', 'Total marks');
  String get yourPercentage => t('آپ کا فیصد', 'Your percentage');
  String get targetPercent => t('ہدف فیصد', 'Target percentage');
  String get marksNeeded => t('درکار نمبر', 'Marks needed');
  String get dob => t('تاریخِ پیدائش', 'Date of birth');
  String get closingDate => t('درخواست کی آخری تاریخ', 'Closing date');
  String get day => t('دن', 'Day');
  String get month => t('ماہ', 'Month');
  String get yearLabel => t('سال', 'Year');
  String get ageLimit =>
      t('عمر کی حد (اشتہار سے)', 'Age limit (from advertisement)');
  String get maxAge => t('زیادہ سے زیادہ سال', 'Maximum years');
  String get relaxation => t('رعایت (سال)', 'Relaxation (years)');
  String get ageOnClosing =>
      t('آخری تاریخ پر آپ کی عمر', 'Your age on the closing date');
  String ageText(int y, int m, int d) =>
      t('$y سال، $m ماہ، $d دن', '$y years, $m months, $d days');
  String get overLimit => t('حد سے زیادہ', 'Over the limit');
  String get withinLimit => t('حد کے اندر — اہل', 'Within limit — eligible');
  String limitText(int years) => t('حد: $years سال', 'Limit: $years years');
  String get shareResult => t('نتیجہ شیئر / کاپی کریں', 'Share / copy result');
  String get checkAgeForPost =>
      t('اس پوسٹ کے لیے عمر چیک کریں', 'Check your age for this post');
  String get calcMerit =>
      t('اپنا تعلیمی ایگریگیٹ نکالیں', 'Calculate your academic aggregate');
  String get createTest => t('ٹیسٹ بنائیں', 'Create test');
  // Smart calculators (v1.3.3)
  String get teachingCalc => t('ٹیچنگ اکیڈمک /100', 'Teaching Academic /100');
  String get teachingCalcSub => t(
    'SSC، HSSC، ڈگری اور پروفیشنل کے وزن سے',
    'SSC, HSSC, degree and professional weights',
  );
  String get kppscCalc => t('KPPSC اکیڈمک /20', 'KPPSC Academic /20');
  String get kppscCalcSub =>
      t('آخری 4 امتحانات کے فیصد سے', 'From your last 4 exams percentages');
  String get mdcatCalc => t('MDCAT ایگریگیٹ', 'MDCAT / KMU Aggregate');
  String get mdcatCalcSub =>
      t('میٹرک 10 + FSc 40 + MDCAT 50', 'Matric 10 + FSc 40 + MDCAT 50');
  String get orPercent => t('یا %', 'or %');
  String get degreeRoute => t('ڈگری کا راستہ', 'Degree route');
  String get profRoute => t('پروفیشنل راستہ', 'Professional route');
  String get routeNone => t('کوئی نہیں', 'None');
  String get testMarksOptional =>
      t('ٹیسٹ کے نمبر (اختیاری، /100)', 'Test marks (optional, /100)');
  String get academicOf100 => t('اکیڈمک /100', 'Academic /100');
  String get totalOf200 => t('کل /200', 'Total /200');
  String get lastFourExams =>
      t('آخری 4 امتحانات کے فیصد', 'Last 4 exams percentages');
  String get hifzMarks => t('حفظ کے نمبر (اختیاری)', 'Hifz marks (optional)');
  String get distinctionMarks =>
      t('ڈسٹنکشن نمبر (اختیاری)', 'Distinction marks (optional)');
  String get screeningPercent =>
      t('اسکریننگ ٹیسٹ % (اختیاری)', 'Screening test % (optional)');
  String get academicOf20 => t('اکیڈمک /20', 'Academic /20');
  String get estimateOf100 => t('اندازہ /100', 'Estimate /100');
  String get exactLabel => t('درست', 'Exact');
  String get mdcatMarks => t('MDCAT نمبر (/200)', 'MDCAT marks (/200)');
  String get targetAggregate => t('ہدف ایگریگیٹ', 'Target aggregate');
  String get mdcatNeeded => t('درکار MDCAT نمبر', 'MDCAT marks needed');
  String get notPossible =>
      t('یہ ہدف ممکن نہیں', 'This target is not possible');
  String get minAge => t('کم سے کم سال', 'Minimum years');
  String get tooYoungLabel => t('حد سے کم عمر', 'Below the minimum age');
  String get todayPractice => t('آج کی مشق', "Today's practice");
  String todayPracticeSub(int n, int streak) =>
      t('$n سوال · $streak دن کا سلسلہ', '$n questions · $streak-day streak');
  String get popularPosts => t('مقبول پوسٹیں', 'Popular Posts');
  String get mostRepeated =>
      t('سب سے زیادہ دہرائے گئے سوالات', 'Most Repeated MCQs');
  String mostRepeatedSub(int n, int collections) => t(
    'ٹاپ $n سوال · $collections پرچوں/سیٹوں میں تکرار کے حساب سے',
    'Top $n questions · by repeats across $collections papers/sets',
  );
  String repeatsBadge(int n) => t('$n دفعہ آیا', 'Repeated $n times');
  String get practiceEntries =>
      t('مشقی سیٹ (پوسٹ نہیں)', 'Practice sets (not positions)');
  String get positionsLabel => t('پوسٹیں', 'Positions');

  String get practiceTitle => t('پریکٹس', 'Practice');
  String get practiceSub =>
      t('ٹیسٹ دیں، غلطیاں دہرائیں', 'Take tests, revise mistakes');
  String get wrongAnswers => t('غلط جوابات', 'Wrong answers');
  String get wrongSub => t('دوبارہ مشق کریں', 'Practice them again');
  String get testMethod => t('ٹیسٹ کا طریقہ', 'Test method');
  String get recentResults => t('حالیہ نتائج', 'Recent results');
  String get noResultsYet => t(
    'ابھی کوئی نتیجہ نہیں — پہلا ٹیسٹ دیں',
    'No results yet — take your first test',
  );
  String get chooseMethod => t('ٹیسٹ کا طریقہ چنیں', 'Choose test method');
  String get omrName => t('ETEA طرز OMR شیٹ ٹیسٹ', 'ETEA-style OMR Sheet Test');
  String get omrDesc => t(
    'کمپیوٹر ٹیسٹ جیسا: سوال، جوابی شیٹ اور وقت۔ نتیجہ آخر میں۔',
    'Like the computer test: question, answer sheet and timer. Result at the end.',
  );
  String omrMeta(int min) =>
      t('$min منٹ · نتیجہ آخر میں', '$min min · result at end');
  String get instantName => t('فوری مشق', 'Instant Practice');
  String get instantDesc => t(
    'ہر سوال کے فوراً بعد صحیح یا غلط۔ سیکھنے کے لیے بہترین۔',
    'Right or wrong after every question. Best for learning.',
  );
  String get noTimer => t('کوئی وقت نہیں', 'No timer');
  String get paperName => t('کاغذی شیٹ', 'Paper Sheet');
  String get paperDesc => t(
    'سارے سوال ایک صفحے پر، کاغذی پرچے کی طرح دائرے بھریں۔',
    'All questions on one page, fill circles like a paper test.',
  );
  String paperMeta(int min) =>
      t('$min منٹ · سب ایک ساتھ', '$min min · all together');
  String get customTest => t('اپنا ٹیسٹ بنائیں', 'Create Custom Test');
  String get customTestSub => t(
    'زمرہ / موضوع اور سوالات کی تعداد چنیں',
    'Choose category / topic and number of questions',
  );
  String get chooseSubjects => t('زمرے چنیں', 'Choose categories');
  String get chooseTopics => t('موضوعات چنیں', 'Choose topics');
  String get questionCount => t('سوالات کی تعداد', 'Number of questions');
  String availableQuestions(int n) =>
      t('دستیاب سوالات: $n', 'Available questions: $n');

  String get answerSheet => t('جوابی شیٹ', 'Answer Sheet');
  String get next => t('اگلا', 'Next');
  String get previousBtn => t('پچھلا', 'Previous');
  String get submit => t('جمع کرائیں', 'Submit');
  String get chooseAnswerFirst => t('پہلے جواب چنیں', 'Choose an answer first');
  String get markReview => t('جائزے کے لیے نشان', 'Mark for review');
  String answersOf(int done, int total) =>
      t('جوابات: $done/$total', 'Answers: $done/$total');
  String get submitConfirmTitle => t('ٹیسٹ جمع کرائیں؟', 'Submit test?');
  String submitConfirmBody(int answered, int total) => t(
    '$answered / $total سوالات کے جواب دیے گئے ہیں · ${total - answered} باقی ہیں۔',
    '$answered of $total questions answered · ${total - answered} remaining.',
  );
  String get cancel => t('منسوخ', 'Cancel');
  String get hint => t('اشارہ', 'Hint');
  String get tryAgain => t('دوبارہ کوشش کریں', 'Try again');
  String get showAnswer => t('جواب دکھائیں', 'Show answer');
  String get correct => t('درست', 'Correct');
  String get wrong => t('غلط', 'Wrong');
  String get skipped => t('چھوڑے', 'Skipped');
  String get timeUsed => t('وقت', 'Time');

  String get resultTitle => t('ٹیسٹ کا نتیجہ', 'Test Result');
  String correctPercent(int p) => t('$p% درست', '$p% correct');
  String get encouragementGood => t('اچھی کوشش!', 'Good effort!');
  String get encouragementNote => t(
    'غلط جوابات دیکھ کر اگلی بار اسکور بہتر کریں۔',
    'Review wrong answers to improve next time.',
  );
  String get bySubject => t('زمرے کے مطابق', 'By category');
  String weakestSubject(String name) =>
      t('سب سے کمزور زمرہ: $name', 'Weakest category: $name');
  String get seeWrong => t('غلط جوابات دیکھیں', 'See wrong answers');
  String get retry => t('دوبارہ کوشش کریں', 'Try again');
  String get backToPreps => t('تیاری پر واپس', 'Back to Preps');
  String get yourAnswer => t('آپ کا جواب', 'Your answer');
  String get correctAnswer => t('صحیح جواب', 'Correct answer');
  String get notAnswered => t('جواب نہیں دیا', 'Not answered');
  String questionsTotal(int n) => questionsCount(n);
  String get repracticeThese =>
      t('ان کی دوبارہ مشق کریں', 'Practice these again');
  String get noWrongAnswers =>
      t('کوئی غلط جواب نہیں — شاباش!', 'No wrong answers — well done!');

  String get savedTitle => t('محفوظ', 'Saved');
  String get savedSub =>
      t('آپ کے ستارہ لگے سوال اور پرچے', 'Your starred questions and papers');
  String get savedQuestions => t('محفوظ سوالات', 'Saved questions');
  String get savedPapers => t('محفوظ پرچے', 'Saved papers');
  String get noSavedQuestions =>
      t('ابھی کوئی سوال محفوظ نہیں', 'No saved questions yet');
  String get noSavedPapers =>
      t('ابھی کوئی پرچہ محفوظ نہیں', 'No saved papers yet');

  String get accountTitle => t('اکاؤنٹ', 'Account');
  String get language => t('زبان', 'Language');
  String get textSize => t('متن کا سائز', 'Text size');
  String get small => t('چھوٹا', 'Small');
  String get medium => t('درمیانہ', 'Medium');
  String get large => t('بڑا', 'Large');
  String get hintsSetting => t('اشارے (فوری مشق)', 'Hints (Instant Practice)');
  String get hintsSub => t(
    'غلط جواب پر پہلے اشارہ دکھائیں',
    'Show a hint first on a wrong answer',
  );
  String get offline => t('آف لائن', 'Offline');
  String get offlineNote => t(
    'اسٹارٹر سوالات ایپ میں شامل ہیں۔ مضمون/محکمہ پیک ایک بار ڈاؤن لوڈ ہو کر فون میں محفوظ ہو جاتا ہے، پھر آف لائن چلتا ہے۔ سائن اِن کی ضرورت نہیں، کوئی ذاتی ڈیٹا جمع نہیں ہوتا۔',
    'Starter questions are built in. Subject/department packs download once, stay on the phone, then work offline. No sign-in, no personal data collected.',
  );
  String get important => t('اہم بات', 'Important');
  String get importantNote => t(
    'صرف مشق کے لیے مواد — کسی ٹیسٹنگ ادارے کی سرکاری ایپ نہیں۔ ہر پرچے پر ماخذ درج ہے۔ تفصیل ہمیشہ اشتہار سے تصدیق کریں۔',
    'Practice material only — not an official app of any testing body. Every paper names its source. Always verify details from the advertisement.',
  );
  String get feedback =>
      t('رائے یا غلطی کی اطلاع', 'Feedback or report a mistake');
  String get feedbackNote =>
      t('افضل ای سروسز — 03161185662', 'Afzal E Services — 03161185662');

  String get offeredPositions => t('پیش کردہ آسامیاں', 'Offered positions');
  String get practiceSets => t('مشقی سیٹ', 'Practice sets');
  String get papersAndSets => t('پرچے اور سیٹ', 'Papers and sets');
  String papersSetsCount(int n) => t('$n پرچے/سیٹ', '$n papers/sets');
  String get subtopics => t('ذیلی موضوعات', 'Subtopics');
  String subtopicsCount(int n) => t('$n ذیلی موضوعات', '$n subtopics');
  String get allTopicQuestions =>
      t('موضوع کے تمام سوالات', 'All topic questions');
  String get department => t('محکمہ', 'Department');
  String get all => t('تمام', 'All');
  String get filters => t('فلٹرز', 'Filters');
  String get testOptions => t('ٹیسٹ کے اختیارات', 'Test options');
  String get fullPaper => t('مکمل پرچہ', 'Full paper');
  String get timer => t('ٹائمر', 'Timer');
  String get timerAuto => t('خودکار', 'Auto');
  String get on => t('آن', 'On');
  String get off => t('آف', 'Off');
  String get secondsPerQuestion =>
      t('فی سوال وقت (سیکنڈ)', 'Time per question (seconds)');
  String get negativeMarking => t('منفی نمبر', 'Negative marking');
  String get deductionPerWrong =>
      t('فی غلط جواب کٹوتی', 'Deduction per wrong answer');
  String get shuffleQuestions =>
      t('سوالات کی ترتیب بدلیں', 'Shuffle questions');
  String get shuffleOptions => t('اختیارات کی ترتیب بدلیں', 'Shuffle options');
  String get pauseTest => t('ٹیسٹ روکیں', 'Pause test');
  String get resumeTest => t('ٹیسٹ جاری رکھیں', 'Resume test');
  String get pausedTest => t('رکا ہوا ٹیسٹ', 'Paused test');
  String pausedSub(int answered, int total) =>
      t('$answered / $total جواب دیے گئے', '$answered / $total answered');
  String get discardTest => t('ٹیسٹ ختم کریں', 'Discard test');
  String get leaveTestTitle => t('ٹیسٹ چھوڑیں؟', 'Leave test?');
  String get leaveTestBody => t(
    'آپ بعد میں یہیں سے جاری رکھ سکتے ہیں۔',
    'You can resume from exactly here later.',
  );
  String get reviewFlagged => t('نشان زدہ دیکھیں', 'Review flagged');
  String flaggedCount(int n) => t('$n نشان زدہ', '$n flagged');
  String get noFlagged => t('کوئی نشان زدہ سوال نہیں', 'No flagged questions');
  String get grossMarks => t('کل نمبر', 'Gross marks');
  String get netMarks => t('خالص نمبر', 'Net marks');
  String get deducted => t('کٹوتی', 'Deducted');
  String formatMarks(double value) => value == value.roundToDouble()
      ? '${value.toInt()}'
      : value.toStringAsFixed(2);

  String get searchTab => t('تلاش', 'Search');
  String get progressTab => t('میرا ریکارڈ', 'Progress');
  String get settings => t('ترتیبات', 'Settings');
  String get categories => t('زمرے', 'Categories');
  String get generalCategories => t('عام زمرے', 'General');
  String get medicalCategories => t('میڈیکل زمرے', 'Medical');
  String get suggestedCategories => t('مزید زمرے', 'More categories');
  String get recentUpcoming =>
      t('حالیہ و آنے والے ٹیسٹ', 'Recent & Upcoming Tests');
  String get pinned => t('نمایاں', 'Pinned');
  String get applyLastDate => t('درخواست کی آخری تاریخ', 'Apply last date');
  String get testDateNotAnnounced =>
      t('ٹیسٹ کی تاریخ ابھی اعلان نہیں ہوئی', 'Test date not announced yet');
  String daysLeft(int n) => n < 0
      ? t('تاریخ گزر چکی', 'Date passed')
      : n == 0
      ? t('آج آخری دن ہے', 'Last day today')
      : t('$n دن باقی', '$n days left');
  String get searchTopicsHint => t('موضوع تلاش کریں', 'Search topics');
  String get sortMoreQuestions => t('زیادہ سوالات', 'More questions');
  String get sortAZ => t('A–Z', 'A–Z');
  String get popularStar => t('⭐ مقبول موضوعات', '⭐ Popular Topics');
  String get allTopics => t('تمام موضوعات', 'All topics');
  String get accuracy => t('درستگی', 'Accuracy');
  String get resultsHistory => t('نتائج کی تاریخ', 'Results history');
  String get weakTopics => t('کمزور موضوعات', 'Weak topics');
  String get studiedTotal => t('مطالعہ شدہ سوالات', 'Studied questions');
  String get streak => t('مسلسل دن', 'Day streak');
  String streakDays(int n) => t('$n دن', '$n days');
  String get progressSub =>
      t('نتائج، غلطیاں اور محفوظ مواد', 'Results, mistakes and saved material');
  String get searchAllHint => t(
    'پرچہ، پوسٹ، موضوع یا سوال تلاش کریں',
    'Search papers, posts, topics or questions',
  );
  String get filterAll => t('سب', 'Sab');

  // v1.3.2 additions.
  String get popularPositions => t('مقبول آسامیاں', 'Popular Positions');
  String get popularDepartments => t('مقبول محکمے', 'Popular Departments');
  String get allDepartments => t('تمام محکمے', 'All Departments');
  String syllabusCount(int n) =>
      t(n == 1 ? '1 سلیبس' : '$n سلیبس', n == 1 ? '1 syllabus' : '$n syllabi');
  String positionsCount(int n) => t(
    n == 1 ? '1 آسامی' : '$n آسامیاں',
    n == 1 ? '1 position' : '$n positions',
  );
  String get searchSyllabus =>
      t('پوسٹ یا محکمہ تلاش کریں', 'Search post or department');
  String get allSyllabus => t('تمام', 'All');
  String get autoNext =>
      t('جواب کے بعد اگلا سوال خودکار', 'Auto-next after answering');
  String get autoNextShort => t('خودکار اگلا', 'Auto-next');
  String get gridToggle =>
      t('جوابی شیٹ دکھائیں/چھپائیں', 'Show/hide answer grid');
  String get pause => t('روکیں', 'Pause');
  String get dobaraTest => t('دوبارہ ٹیسٹ', 'Dobara Test');
  String get wrongPractice => t('غلط سوال پریکٹس', 'Ghalat Sawal Practice');
  String remainingCount(int n) => t('$n باقی', '$n remaining');
  String get fontSmaller => t('متن چھوٹا', 'Smaller text');
  String get fontBigger => t('متن بڑا', 'Bigger text');
  String get totalMarksLabel => t('کل نمبر', 'Total');
  String get projectCodeLabel => t('پراجیکٹ کوڈ', 'Project code');
  String get marksUnit => t('نمبر', 'marks');
  String get practiceThisSubject =>
      t('اس مضمون کی مشق کریں', 'Practice this subject');
  String get noSyllabusForPost => t(
    'اس پوسٹ کا سلیبس ابھی شامل نہیں',
    'No syllabus added for this post yet',
  );
  String get yearWise => t('سال کے مطابق', 'Year-wise');

  // v1.3.4 additions.
  String get readyPresets => t('تیار ٹیسٹ', 'Ready tests');
  String get ownTest => t('اپنا ٹیسٹ بنائیں', 'Make your own test');
  String get policePreset => t('پولیس ٹیسٹ', 'Police Test');
  String policePresetSub(int n) =>
      t('$n سوال · OMR · ٹائمر', '$n questions · OMR · Timer');
  String get pstPreset => t('PST ٹیسٹ', 'PST Test');
  String get pstPresetSub =>
      t('سلیبس % کے مطابق · OMR · ٹائمر', 'Syllabus-% based · OMR · Timer');
  String get gkPreset => t('GK فوری 25', 'GK Quick 25');
  String get gkPresetSub => t('فوری مشق', 'Instant practice');
  String get englishPreset => t('English 50', 'English 50');
  String get englishPresetSub =>
      t('Most Repeated سے · فوری مشق', 'From Most Repeated · Instant');
  String moreCategories(int n) => t('+$n اور', '+$n more');
  String get fewerCategories => t('کم دکھائیں', 'Show less');
  String get allTopicsShort => t('تمام موضوعات', 'All topics');
  String get searchCategoryHint => t('زمرہ تلاش کریں', 'Search category');
  String createTestSummary(int n, String what) =>
      t('ٹیسٹ بنائیں · $n سوال · $what', 'Create Test · $n questions · $what');
  String get timerLabel => t('ٹائمر', 'Timer');
  String get methodLabel => t('طریقہ', 'Method');
  String get omrShort => t('OMR', 'OMR');
  String get instantShort => t('فوری', 'Instant');
  String get paperShort => t('کاغذی', 'Paper');
  String get mostRepeatedTabFrequency =>
      t('سب سے زیادہ تکرار', 'Most repeated');
  String get mostRepeatedTabSubjects => t('مضمون وار سیٹ', 'Subject-wise Sets');
  String subjectSetSub(int n) =>
      t('$n سب سے زیادہ دہرائے گئے سوال', '$n most repeated questions');
  String get departmentLabel => t('محکمہ', 'Department');
  String get alsoInLabel => t('ان میں بھی آیا', 'Also in');
  String departmentUnknownLabel(String projectCode) => projectCode.isEmpty
      ? t('محکمہ اشتہار میں درج نہیں', 'Department not named in advertisement')
      : t(
          'محکمہ اشتہار میں درج نہیں · ETEA پراجیکٹ $projectCode',
          'Department not named in advertisement · ETEA Project $projectCode',
        );
  String eteaProject(String code) =>
      t('ETEA پراجیکٹ $code', 'ETEA Project $code');

  String subjectName(PrepSubject s) => ur ? s.nameUr : s.nameEn;
  String topicName(PrepTopic topic) => ur ? topic.titleUr : topic.titleEn;
}
