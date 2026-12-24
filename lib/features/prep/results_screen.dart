import 'package:flutter/material.dart';

import 'models.dart';
import 'prep_controller.dart';
import 'test_engine.dart';
import 'test_screens.dart';
import 'theme.dart';
import 'widgets.dart';

class ResultsScreen extends StatelessWidget {
  const ResultsScreen({
    super.key,
    required this.controller,
    required this.config,
    required this.answers,
    required this.score,
    required this.timeUsed,
  });

  final PrepController controller;
  final TestConfig config;
  final Map<int, int> answers;
  final TestScore score;
  final Duration timeUsed;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final wrong = score.answered - score.correct;
    final skipped = score.total - score.answered;
    final pct = (score.netPercent * 100).round();
    final weakest = score.weakestSubjectId == null
        ? null
        : c.data.subjectById[score.weakestSubjectId!];

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    c.s.resultTitle,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () =>
                      Navigator.of(context).popUntil((r) => r.isFirst),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Column(
                  children: [
                    SizedBox(
                      width: 150,
                      height: 150,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 150,
                            height: 150,
                            child: CircularProgressIndicator(
                              value: score.accuracy == 0
                                  ? 0.001
                                  : score.accuracy,
                              strokeWidth: 13,
                              backgroundColor: PrepColors.creamDark,
                              color: PrepColors.greenBright,
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${score.correct} / ${score.total}',
                                style: const TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w900,
                                  color: PrepColors.green,
                                ),
                              ),
                              Text(
                                c.s.correctPercent(pct),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: PrepColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      c.s.encouragementGood,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      c.s.encouragementNote,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: PrepColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _stat(
                  '${score.correct}',
                  c.s.correct,
                  PrepColors.greenSoft,
                  PrepColors.green,
                ),
                _stat('$wrong', c.s.wrong, PrepColors.redSoft, PrepColors.red),
                _stat(
                  '$skipped',
                  c.s.skipped,
                  PrepColors.creamDark,
                  PrepColors.ink,
                ),
                _stat(
                  formatDuration(timeUsed),
                  c.s.timeUsed,
                  const Color(0xFFE3EAF7),
                  PrepColors.navy,
                ),
              ],
            ),
            if (score.negativeDeduction > 0) ...[
              const SizedBox(height: 12),
              Card(
                key: const Key('negative-marking-result'),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${c.s.grossMarks}: ${c.s.formatMarks(score.grossMarks)}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${c.s.deducted}: ${c.s.formatMarks(score.deductedMarks)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: PrepColors.red,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${c.s.netMarks}: ${c.s.formatMarks(score.netMarks)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            color: PrepColors.green,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            SectionTitle(text: c.s.bySubject),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    for (final ss in score.subjectScores.reversed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    c.data.subjectById[ss.subjectId] == null
                                        ? ss.subjectId
                                        : c.s.subjectName(
                                            c.data.subjectById[ss.subjectId]!,
                                          ),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${ss.correct} / ${ss.total}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: PrepColors.muted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            LinearProgressIndicator(
                              value: ss.percent == 0 ? 0.001 : ss.percent,
                              minHeight: 7,
                              borderRadius: BorderRadius.circular(999),
                              backgroundColor: PrepColors.creamDark,
                              color: PrepColors.navy,
                            ),
                          ],
                        ),
                      ),
                    if (weakest != null)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          c.s.weakestSubject(c.s.subjectName(weakest)),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: PrepColors.red,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Big next-step buttons (v1.3.2): Dobara Test +
            // Ghalat Sawal Practice (wrong + skipped, instant).
            FilledButton.icon(
              key: const Key('result-dobara'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 54),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => TestScreen(controller: c, config: config),
                ),
              ),
              icon: const Icon(Icons.replay),
              label: Text(c.s.dobaraTest),
            ),
            const SizedBox(height: 9),
            Builder(
              builder: (context) {
                final wrongQuestions = [
                  for (var i = 0; i < config.questions.length; i++)
                    if (answers[i] != config.questions[i].correctIndex)
                      config.questions[i],
                ];
                return FilledButton.icon(
                  key: const Key('result-ghalat'),
                  style: FilledButton.styleFrom(
                    backgroundColor: PrepColors.red,
                    minimumSize: const Size(0, 54),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  onPressed: wrongQuestions.isEmpty
                      ? null
                      : () => Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => TestScreen(
                              controller: c,
                              config: TestConfig(
                                title: c.s.wrongPractice,
                                subtitle: config.title,
                                questions: wrongQuestions,
                                style: TestStyle.instant,
                                sourceType: ContentSourceType.wrongAnswers,
                                duration: Duration.zero,
                                settings: config.settings,
                              ),
                            ),
                          ),
                        ),
                  icon: const Icon(Icons.fitness_center),
                  label: Text(
                    '${c.s.wrongPractice} (${wrongQuestions.length})',
                  ),
                );
              },
            ),
            const SizedBox(height: 9),
            OutlinedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => WrongAnswersScreen(
                    controller: c,
                    questions: config.questions,
                    answers: answers,
                    sourceLabel: config.title,
                  ),
                ),
              ),
              child: Text(c.s.seeWrong),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: Text(c.s.backToPreps),
            ),
            TextButton.icon(
              onPressed: () => copyText(
                context,
                c,
                '${config.title}\n'
                '${c.s.correct}: ${score.correct} · ${c.s.wrong}: $wrong · '
                '${c.s.skipped}: $skipped\n'
                '${c.s.grossMarks}: ${c.s.formatMarks(score.grossMarks)}'
                '${score.negativeDeduction > 0 ? ' · ${c.s.deducted}: ${c.s.formatMarks(score.deductedMarks)} · ${c.s.netMarks}: ${c.s.formatMarks(score.netMarks)}' : ''}'
                ' (${c.s.correctPercent(pct)}) — Afzal Academy',
              ),
              icon: const Icon(Icons.share_outlined, size: 18),
              label: Text(c.s.shareResult),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(String value, String label, Color bg, Color fg) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: fg,
              ),
            ),
            Text(label, style: const TextStyle(fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}

/// غلط جوابات list (design p23). With [questions]/[answers] it shows one
/// test's mistakes; without them it shows the collected wrong answers.
class WrongAnswersScreen extends StatelessWidget {
  const WrongAnswersScreen({
    super.key,
    required this.controller,
    this.questions,
    this.answers,
    this.sourceLabel,
  });

  final PrepController controller;
  final List<PrepQuestion>? questions;
  final Map<int, int>? answers;
  final String? sourceLabel;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final items = <(PrepQuestion, int?, String)>[];
    if (questions != null && answers != null) {
      for (var i = 0; i < questions!.length; i++) {
        if (answers![i] != questions![i].correctIndex) {
          items.add((questions![i], answers![i], sourceLabel ?? ''));
        }
      }
    } else {
      for (final w in c.wrongAnswers) {
        final q = c.data.questionById[w.questionId];
        if (q != null) items.add((q, w.chosenIndex, w.sourceLabel));
      }
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: PrepHeader(
                controller: c,
                title: c.s.wrongAnswers,
                subtitle: c.s.questionsTotal(items.length),
                showToggle: false,
                onBack: () => Navigator.of(context).maybePop(),
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? EmptyState(
                      icon: Icons.celebration_outlined,
                      title: c.s.noWrongAnswers,
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      itemCount: items.length,
                      itemBuilder: (context, i) {
                        final (q, chosen, source) = items[i];
                        final subject = c.data.subjectById[q.subjectId];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    if (subject != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: PrepColors.creamDark,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          c.s.subjectName(subject),
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        source,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: PrepColors.muted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                BidiText(
                                  q.text,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1.55,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: PrepColors.redSoft,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: BidiText(
                                    '✕ ${labelledAnswer(c.s.yourAnswer, chosen == null || chosen < 0 ? c.s.notAnswered : q.options[chosen])}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: PrepColors.red,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: PrepColors.greenSoft,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: BidiText(
                                    '✓ ${labelledAnswer(c.s.correctAnswer, q.correctAnswer)}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: PrepColors.green,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            if (items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => startTest(
                      context,
                      c,
                      TestConfig(
                        title: c.s.wrongAnswers,
                        subtitle: c.s.wrongSub,
                        questions: items.map((e) => e.$1).toList(),
                        style: TestStyle.instant,
                        sourceType: ContentSourceType.wrongAnswers,
                        duration: durationForQuestionCount(items.length),
                      ),
                    ),
                    child: Text(c.s.repracticeThese),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
