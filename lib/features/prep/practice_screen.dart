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
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(c.s.noResults)));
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

/// Create Custom Test (kept from v1): subject/topic + count.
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

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final pool = customTestPool(
      c.data,
      subjectIds: subjectIds,
      topicIds: topicIds,
    );
    final topics = subjectIds.isEmpty
        ? const <TopicRef>[]
        : c.data.allTopics
              .where((ref) => subjectIds.contains(ref.subject.id))
              .take(80)
              .toList();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    c.s.customTest,
                    style: const TextStyle(
                      fontSize: 20,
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
            const SizedBox(height: 8),
            Text(
              c.s.chooseSubjects,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final subject in c.data.subjects)
                  FilterChip(
                    label: Text(
                      c.s.subjectName(subject),
                      style: const TextStyle(
                        color: PrepColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    backgroundColor: Colors.white,
                    selectedColor: PrepColors.greenSoft,
                    checkmarkColor: PrepColors.green,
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
              ],
            ),
            const SizedBox(height: 16),
            Text(
              c.s.chooseTopics,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ref in topics)
                  FilterChip(
                    label: Text(
                      c.s.topicName(ref.topic),
                      style: const TextStyle(
                        color: PrepColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    backgroundColor: Colors.white,
                    selectedColor: PrepColors.greenSoft,
                    checkmarkColor: PrepColors.green,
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
            const SizedBox(height: 16),
            Text(
              c.s.questionCount,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final n in [10, 25, 50, 100])
                  PrepChoiceChip(
                    label: '$n',
                    selected: count == n,
                    onSelected: (_) => setState(() => count = n),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              c.s.availableQuestions(
                subjectIds.isEmpty
                    ? pool.length
                    : c.data.subjects
                          .where((x) => subjectIds.contains(x.id))
                          .fold(0, (sum, x) => sum + x.questionCount),
              ),
              style: const TextStyle(fontSize: 12.5, color: PrepColors.muted),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                for (final subject in c.data.subjects.where(
                  (x) => subjectIds.contains(x.id),
                )) {
                  if (!await ensurePackUi(context, c, subject.packId)) {
                    return;
                  }
                }
                if (!context.mounted) return;
                final freshPool = customTestPool(
                  c.data,
                  subjectIds: subjectIds,
                  topicIds: topicIds,
                );
                if (freshPool.isEmpty) return;
                await c.setTestSettings(
                  c.testSettings.copyWith(questionCount: count),
                );
                if (!context.mounted) return;
                showMethodChooser(
                  context,
                  c,
                  title: c.s.customTest,
                  questions: freshPool,
                  sourceType: ContentSourceType.custom,
                );
              },
              child: Text(c.s.createTest),
            ),
          ],
        ),
      ),
    );
  }
}
