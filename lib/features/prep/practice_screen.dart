import 'package:flutter/material.dart';

import 'content_screens.dart';
import 'models.dart';
import 'most_repeated_screen.dart';
import 'prep_controller.dart';
import 'results_screen.dart';
import 'test_engine.dart';
import 'test_screens.dart';
import 'theme.dart';
import 'widgets.dart';

/// Opens the method chooser (ٹیسٹ کا طریقہ چنیں, design p18) for a question set.
void showMethodChooser(
  BuildContext context,
  PrepController controller, {
  required String title,
  required List<PrepQuestion> questions,
  required ContentSourceType sourceType,
}) {
  if (questions.isEmpty) return;
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => MethodChooserScreen(
        controller: controller,
        title: title,
        questions: questions,
        sourceType: sourceType,
      ),
    ),
  );
}

TestConfig configFor(
  PrepController c, {
  required String title,
  required List<PrepQuestion> questions,
  required TestStyle style,
  required ContentSourceType sourceType,
  TestSettings? settings,
}) {
  final effective = settings ?? c.testSettings;
  final prepared = prepareTestQuestions(
    questions,
    style: style,
    settings: effective,
    seed: DateTime.now().millisecondsSinceEpoch,
  );
  return TestConfig(
    title: title,
    subtitle: title,
    questions: prepared,
    style: style,
    sourceType: sourceType,
    duration: durationForQuestionCount(
      prepared.length,
      secondsPerQuestion: effective.secondsPerQuestion,
    ),
    settings: effective,
  );
}

class MethodChooserScreen extends StatefulWidget {
  const MethodChooserScreen({
    super.key,
    required this.controller,
    required this.title,
    required this.questions,
    required this.sourceType,
  });

  final PrepController controller;
  final String title;
  final List<PrepQuestion> questions;
  final ContentSourceType sourceType;

  @override
  State<MethodChooserScreen> createState() => _MethodChooserScreenState();
}

class _MethodChooserScreenState extends State<MethodChooserScreen> {
  late TestSettings settings = widget.controller.testSettings;

  PrepController get controller => widget.controller;
  String get title => widget.title;
  List<PrepQuestion> get questions => widget.questions;
  ContentSourceType get sourceType => widget.sourceType;

  Future<void> _update(TestSettings value) async {
    setState(() => settings = value);
    await controller.setTestSettings(value);
  }

  int _availableFor(TestStyle style) => style == TestStyle.omr
      ? questions.where((q) => q.options.length == 4).length
      : questions.length;

  int _countFor(TestStyle style) =>
      cappedQuestionCount(_availableFor(style), settings.questionCount);

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final minutes = durationForQuestionCount(
      _countFor(TestStyle.omr),
      secondsPerQuestion: settings.secondsPerQuestion,
    ).inMinutes;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.s.chooseMethod,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        '$title · ${c.s.questionsCount(questions.length)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: PrepColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _optionsCard(c),
            const SizedBox(height: 8),
            _methodCard(
              context,
              number: 1,
              color: PrepColors.navyBright,
              name: c.s.omrName,
              desc: c.s.omrDesc,
              meta: settings.timerFor(TestStyle.omr)
                  ? c.s.omrMeta(minutes)
                  : c.s.noTimer,
              style: TestStyle.omr,
            ),
            _methodCard(
              context,
              number: 2,
              color: PrepColors.greenBright,
              name: c.s.instantName,
              desc: c.s.instantDesc,
              meta: settings.timerFor(TestStyle.instant)
                  ? c.s.omrMeta(
                      durationForQuestionCount(
                        _countFor(TestStyle.instant),
                        secondsPerQuestion: settings.secondsPerQuestion,
                      ).inMinutes,
                    )
                  : c.s.noTimer,
              style: TestStyle.instant,
            ),
            _methodCard(
              context,
              number: 3,
              color: PrepColors.purple,
              name: c.s.paperName,
              desc: c.s.paperDesc,
              meta: settings.timerFor(TestStyle.fullPaper)
                  ? c.s.paperMeta(
                      durationForQuestionCount(
                        _countFor(TestStyle.fullPaper),
                        secondsPerQuestion: settings.secondsPerQuestion,
                      ).inMinutes,
                    )
                  : c.s.noTimer,
              style: TestStyle.fullPaper,
            ),
          ],
        ),
      ),
    );
  }

  Widget _methodCard(
    BuildContext context, {
    required int number,
    required Color color,
    required String name,
    required String desc,
    required String meta,
    required TestStyle style,
  }) {
    final c = controller;
    return Card(
      margin: const EdgeInsets.only(bottom: 7),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          if (_availableFor(style) == 0) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(c.s.noResults)));
            return;
          }
          startTest(
            context,
            c,
            configFor(
              c,
              title: title,
              questions: questions,
              style: style,
              sourceType: sourceType,
              settings: settings,
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$number',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      desc,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: PrepColors.muted,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      meta,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left, color: PrepColors.muted),
            ],
          ),
        ),
      ),
    );
  }

  /// Compact settings (v1.3.2): label + chips on one row each,
  /// switches in a 2-column grid, so all 3 method cards stay
  /// fully visible on one screen.
  Widget _optionsCard(PrepController c) {
    Widget row(String label, List<Widget> chips) => Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 108,
            child: Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          Expanded(child: Wrap(spacing: 6, runSpacing: 6, children: chips)),
        ],
      ),
    );
    Widget toggle(String label, bool value, ValueChanged<bool> onChanged) {
      return Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                height: 1.25,
              ),
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      );
    }

    return Card(
      key: const Key('test-options'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              c.s.testOptions,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
              ),
            ),
            row(c.s.questionCount, [
              for (final n in [25, 50, 100, 0])
                PrepChoiceChip(
                  label: n == 0 ? c.s.fullPaper : '$n',
                  selected: settings.questionCount == n,
                  onSelected: (_) =>
                      _update(settings.copyWith(questionCount: n)),
                ),
            ]),
            row(c.s.timer, [
              for (final mode in TimerMode.values)
                PrepChoiceChip(
                  label: switch (mode) {
                    TimerMode.auto => c.s.timerAuto,
                    TimerMode.on => c.s.on,
                    TimerMode.off => c.s.off,
                  },
                  selected: settings.timerMode == mode,
                  onSelected: (_) =>
                      _update(settings.copyWith(timerMode: mode)),
                ),
            ]),
            row(c.s.secondsPerQuestion, [
              for (final sec in [30, 45, 60, 90])
                PrepChoiceChip(
                  label: '$sec',
                  selected: settings.secondsPerQuestion == sec,
                  onSelected: (_) =>
                      _update(settings.copyWith(secondsPerQuestion: sec)),
                ),
            ]),
            if (settings.negativeMarking)
              row(c.s.deductionPerWrong, [
                for (final d in [0.25, 0.5, 1.0])
                  PrepChoiceChip(
                    label: '$d',
                    selected: settings.negativeDeduction == d,
                    onSelected: (_) =>
                        _update(settings.copyWith(negativeDeduction: d)),
                  ),
              ]),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: toggle(
                    c.s.negativeMarking,
                    settings.negativeMarking,
                    (v) => _update(settings.copyWith(negativeMarking: v)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: toggle(
                    c.s.autoNext,
                    settings.autoNext,
                    (v) => _update(settings.copyWith(autoNext: v)),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: toggle(
                    c.s.shuffleQuestions,
                    settings.shuffleQuestions,
                    (v) => _update(settings.copyWith(shuffleQuestions: v)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: toggle(
                    c.s.shuffleOptions,
                    settings.shuffleOptions,
                    (v) => _update(settings.copyWith(shuffleOptions: v)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// پریکٹس tab (design p17).
class PracticeTab extends StatelessWidget {
  const PracticeTab({super.key, required this.controller});
  final PrepController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final daily = dailyMockQuestions(c.data, DateTime.now());
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            Text(
              c.s.practiceTitle,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            Text(
              c.s.practiceSub,
              style: const TextStyle(fontSize: 12, color: PrepColors.muted),
            ),
            const SizedBox(height: 14),
            MostRepeatedCard(controller: c),
            const SizedBox(height: 12),
            if (c.inProgressTest != null) ...[
              Card(
                key: const Key('resume-test-card'),
                color: PrepColors.goldSoft,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: PrepColors.navy,
                    child: Icon(Icons.play_arrow, color: Colors.white),
                  ),
                  title: Text(
                    '${c.s.pausedTest}: ${c.inProgressTest!.title}',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  subtitle: Text(
                    c.s.pausedSub(
                      c.inProgressTest!.answers.length,
                      c.inProgressTest!.questions.length,
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: c.s.discardTest,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => c.clearInProgressTest(),
                  ),
                  onTap: () => startTest(
                    context,
                    c,
                    c.inProgressTest!.toConfig(),
                    resume: c.inProgressTest,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => WrongAnswersScreen(controller: c),
                ),
              ),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: PrepColors.redSoft,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: PrepColors.red.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: PrepColors.red,
                      child: Text(
                        '${c.wrongAnswers.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.s.wrongAnswers,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              color: PrepColors.red,
                            ),
                          ),
                          Text(
                            c.s.wrongSub,
                            style: const TextStyle(
                              fontSize: 12,
                              color: PrepColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_left, color: PrepColors.red),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            // Daily mock entry.
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => showMethodChooser(
                context,
                c,
                title: c.s.dailyMock,
                questions: daily,
                sourceType: ContentSourceType.dailyMock,
              ),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: PrepColors.green,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.s.dailyMock,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            c.s.mockSub(daily.length, 25),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: PrepColors.gold,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        c.s.start,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: PrepColors.teal,
                  child: Icon(Icons.tune, color: Colors.white, size: 20),
                ),
                title: Text(
                  c.s.customTest,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                subtitle: Text(
                  c.s.customTestSub,
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CustomTestScreen(controller: c),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 8),
              child: Text(
                c.s.recentResults,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            if (c.results.isEmpty)
              Text(
                c.s.noResultsYet,
                style: const TextStyle(fontSize: 12.5, color: PrepColors.muted),
              )
            else
              for (final r in c.results.take(10))
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: PrepColors.creamDark.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          r.title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${r.correct}/${r.total}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: PrepColors.green,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        );
      },
    );
  }
}

/// Create Custom Test (v1.3.4, Layout B+D merged): ready preset
/// tiles on top (one tap starts), below a one-screen compact custom
/// builder — search, popular category chips + expand, topics, count,
/// method, timer, sticky Create button with summary. No chip wall.
class CustomTestScreen extends StatefulWidget {
  const CustomTestScreen({super.key, required this.controller});
  final PrepController controller;

  @override
  State<CustomTestScreen> createState() => _CustomTestScreenState();
}

class _CustomTestScreenState extends State<CustomTestScreen> {
  final Set<String> subjectIds = {};
  final Set<String> topicIds = {};
  int count = 25;
  TestStyle method = TestStyle.omr;
  bool timer = true;
  bool expanded = false;
  String query = '';

  static const _popularIds = [
    'english_language',
    'pakistan_studies',
    'islamic_studies',
    'mathematics',
    'computer_it',
    'world_knowledge',
    'urdu_language',
    'general_everyday_science',
  ];

  PrepController get c => widget.controller;

  /// Loaded pool + embedded Most Repeated questions (offline).
  List<PrepQuestion> get _pool => [
    ...c.data.questions,
    for (final item in c.data.mostRepeated) item.question,
    for (final set in c.data.mostRepeatedSubjectSets) ...set.questions,
  ];

  Future<void> _startPreset({
    required String title,
    required List<PrepQuestion> questions,
    required TestStyle style,
    required bool withTimer,
  }) async {
    if (questions.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(c.s.noResults)));
      return;
    }
    final settings = c.testSettings.copyWith(
      questionCount: questions.length,
      timerMode: withTimer ? TimerMode.on : TimerMode.off,
      shuffleQuestions: true,
    );
    await c.setTestSettings(settings);
    if (!mounted) return;
    startTest(
      context,
      c,
      configFor(
        c,
        title: title,
        questions: questions,
        style: style,
        sourceType: ContentSourceType.custom,
        settings: settings,
      ),
    );
  }

  List<PrepQuestion> _weighted(Map<String, int> weights, int total) =>
      weightedPresetQuestions(
        _pool,
        weights: weights,
        total: total,
        seed: DateTime.now().millisecondsSinceEpoch,
      );

  List<PrepQuestion> _englishMostRepeated() {
    for (final set in c.data.mostRepeatedSubjectSets) {
      if (set.subjectId == 'english_language' && set.questions.isNotEmpty) {
        return createTestQuestions(
          set.questions,
          50,
          seed: DateTime.now().millisecondsSinceEpoch,
        );
      }
    }
    final fromTop = [
      for (final item in c.data.mostRepeated)
        if (item.question.subjectId == 'english_language') item.question,
    ];
    if (fromTop.isNotEmpty) {
      return createTestQuestions(
        fromTop,
        50,
        seed: DateTime.now().millisecondsSinceEpoch,
      );
    }
    return _weighted(const {'english_language': 100}, 50);
  }

  @override
  Widget build(BuildContext context) {
    final subjects = c.data.subjects;
    final popular = [
      for (final id in _popularIds) ...subjects.where((s) => s.id == id),
    ];
    final popularShown = popular.length >= 4
        ? popular
        : ([...subjects]
                ..sort((a, b) => b.questionCount.compareTo(a.questionCount)))
              .take(8)
              .toList();
    final q = query.trim().toLowerCase();
    final List<PrepSubject> shownSubjects;
    if (q.isNotEmpty) {
      shownSubjects = subjects
          .where(
            (s) =>
                s.nameEn.toLowerCase().contains(q) ||
                s.nameUr.contains(query.trim()),
          )
          .toList();
    } else if (expanded) {
      shownSubjects = subjects;
    } else {
      final ids = {for (final s in popularShown) s.id, ...subjectIds};
      shownSubjects = subjects.where((s) => ids.contains(s.id)).toList();
    }
    final hiddenCount = subjects.length - popularShown.length;
    final topics = subjectIds.isEmpty
        ? const <TopicRef>[]
        : c.data.allTopics
              .where((ref) => subjectIds.contains(ref.subject.id))
              .take(40)
              .toList();
    final selectedNames = [
      for (final s in subjects.where((s) => subjectIds.contains(s.id)))
        c.s.subjectName(s),
    ];
    final summaryWhat = selectedNames.isEmpty
        ? c.s.allSyllabus
        : selectedNames.length <= 2
        ? selectedNames.join(' + ')
        : '${selectedNames.length} ${c.s.chooseSubjects}';

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          c.s.customTest,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  SectionTitle(text: c.s.readyPresets),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 9,
                    crossAxisSpacing: 9,
                    mainAxisExtent: 74,
                    children: [
                      _presetTile(
                        key: const Key('preset-police'),
                        color: PrepColors.omrNavy,
                        icon: Icons.local_police_outlined,
                        title: c.s.policePreset,
                        subtitle: c.s.policePresetSub(50),
                        onTap: () => _startPreset(
                          title: c.s.policePreset,
                          // Constable syllabus MCQ split: Eng 20, Urdu 15,
                          // Islamiyat 20, GK incl. Pak Studies 25.
                          questions: _weighted(const {
                            'english_language': 20,
                            'urdu_language': 15,
                            'islamic_studies': 20,
                            'pakistan_studies': 25,
                          }, 50),
                          style: TestStyle.omr,
                          withTimer: true,
                        ),
                      ),
                      _presetTile(
                        key: const Key('preset-pst'),
                        color: PrepColors.greenBright,
                        icon: Icons.school_outlined,
                        title: c.s.pstPreset,
                        subtitle: c.s.pstPresetSub,
                        onTap: () => _startPreset(
                          title: c.s.pstPreset,
                          // PST syllabus: Eng 25, Maths 25, Gen Science 20,
                          // Social 10 + GK 10, Pedagogy 10.
                          questions: _weighted(const {
                            'english_language': 25,
                            'mathematics': 25,
                            'general_everyday_science': 20,
                            'pakistan_studies': 20,
                            'education_teaching': 10,
                          }, 50),
                          style: TestStyle.omr,
                          withTimer: true,
                        ),
                      ),
                      _presetTile(
                        key: const Key('preset-gk'),
                        color: const Color(0xFFB45309),
                        icon: Icons.public_outlined,
                        title: c.s.gkPreset,
                        subtitle: c.s.gkPresetSub,
                        onTap: () => _startPreset(
                          title: c.s.gkPreset,
                          questions: _weighted(const {
                            'world_knowledge': 60,
                            'pakistan_studies': 25,
                            'current_affairs': 15,
                          }, 25),
                          style: TestStyle.instant,
                          withTimer: false,
                        ),
                      ),
                      _presetTile(
                        key: const Key('preset-english'),
                        color: PrepColors.purple,
                        icon: Icons.translate_outlined,
                        title: c.s.englishPreset,
                        subtitle: c.s.englishPresetSub,
                        onTap: () => _startPreset(
                          title: c.s.englishPreset,
                          questions: _englishMostRepeated(),
                          style: TestStyle.instant,
                          withTimer: false,
                        ),
                      ),
                    ],
                  ),
                  SectionTitle(text: c.s.ownTest),
                  SearchField(
                    key: const Key('custom-category-search'),
                    hint: c.s.searchCategoryHint,
                    onChanged: (v) => setState(() => query = v),
                  ),
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final subject in shownSubjects)
                        FilterChip(
                          key: Key('custom-category-${subject.id}'),
                          label: Text(
                            c.s.subjectName(subject),
                            style: const TextStyle(
                              color: PrepColors.ink,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                          backgroundColor: Colors.white,
                          selectedColor: PrepColors.greenSoft,
                          checkmarkColor: PrepColors.green,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          selected: subjectIds.contains(subject.id),
                          onSelected: (selected) => setState(() {
                            if (selected) {
                              subjectIds.add(subject.id);
                            } else {
                              subjectIds.remove(subject.id);
                              topicIds.removeWhere(
                                (id) => subject.topics.any((t) => t.id == id),
                              );
                            }
                          }),
                        ),
                      if (q.isEmpty && hiddenCount > 0)
                        ActionChip(
                          key: const Key('custom-categories-expand'),
                          label: Text(
                            expanded
                                ? c.s.fewerCategories
                                : c.s.moreCategories(hiddenCount),
                            style: const TextStyle(
                              color: PrepColors.green,
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                          ),
                          backgroundColor: PrepColors.greenSoft,
                          side: const BorderSide(color: PrepColors.green),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onPressed: () => setState(() => expanded = !expanded),
                        ),
                    ],
                  ),
                  if (topics.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      c.s.chooseTopics,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        PrepChoiceChip(
                          label: c.s.allTopicsShort,
                          selected: topicIds.isEmpty,
                          onSelected: (_) => setState(topicIds.clear),
                        ),
                        for (final ref in topics)
                          FilterChip(
                            label: Text(
                              c.s.topicName(ref.topic),
                              style: const TextStyle(
                                color: PrepColors.ink,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                            backgroundColor: Colors.white,
                            selectedColor: PrepColors.greenSoft,
                            checkmarkColor: PrepColors.green,
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            selected: topicIds.contains(ref.topic.id),
                            onSelected: (selected) => setState(() {
                              if (selected) {
                                topicIds.add(ref.topic.id);
                              } else {
                                topicIds.remove(ref.topic.id);
                              }
                            }),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _settingRow(c.s.questionCount, [
                            for (final n in [10, 25, 50, 100])
                              PrepChoiceChip(
                                label: '$n',
                                selected: count == n,
                                onSelected: (_) => setState(() => count = n),
                              ),
                          ]),
                          _settingRow(c.s.methodLabel, [
                            PrepChoiceChip(
                              label: c.s.omrShort,
                              selected: method == TestStyle.omr,
                              onSelected: (_) =>
                                  setState(() => method = TestStyle.omr),
                            ),
                            PrepChoiceChip(
                              label: c.s.instantShort,
                              selected: method == TestStyle.instant,
                              onSelected: (_) =>
                                  setState(() => method = TestStyle.instant),
                            ),
                            PrepChoiceChip(
                              label: c.s.paperShort,
                              selected: method == TestStyle.fullPaper,
                              onSelected: (_) =>
                                  setState(() => method = TestStyle.fullPaper),
                            ),
                          ]),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  c.s.timerLabel,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              Switch(
                                key: const Key('custom-timer-toggle'),
                                value: timer,
                                onChanged: (v) => setState(() => timer = v),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              child: FilledButton(
                key: const Key('custom-create-button'),
                onPressed: _createCustom,
                child: Text(c.s.createTestSummary(count, summaryWhat)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _settingRow(String label, List<Widget> chips) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          Expanded(child: Wrap(spacing: 6, runSpacing: 6, children: chips)),
        ],
      ),
    );
  }

  Widget _presetTile({
    required Key key,
    required Color color,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.white, size: 18),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createCustom() async {
    for (final subject in c.data.subjects.where(
      (x) => subjectIds.contains(x.id),
    )) {
      if (!await ensurePackUi(context, c, subject.packId)) return;
    }
    if (!mounted) return;
    var pool = customTestPool(
      c.data,
      subjectIds: subjectIds,
      topicIds: topicIds,
    );
    if (pool.isEmpty) {
      // Offline embedded questions still allow a test.
      pool = _pool.where((question) {
        final subjectMatches =
            subjectIds.isEmpty || subjectIds.contains(question.subjectId);
        final topicMatches =
            topicIds.isEmpty || topicIds.contains(question.topicId);
        return subjectMatches && topicMatches;
      }).toList();
    }
    if (pool.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(c.s.noResults)));
      return;
    }
    final settings = c.testSettings.copyWith(
      questionCount: count,
      timerMode: timer ? TimerMode.on : TimerMode.off,
      shuffleQuestions: true,
    );
    await c.setTestSettings(settings);
    if (!mounted) return;
    startTest(
      context,
      c,
      configFor(
        c,
        title: c.s.customTest,
        questions: pool,
        style: method,
        sourceType: ContentSourceType.custom,
        settings: settings,
      ),
    );
  }
}
