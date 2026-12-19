import 'package:flutter/material.dart';

import 'models.dart';
import 'prep_controller.dart';
import 'test_engine.dart';
import 'theme.dart';
import 'widgets.dart';

class ResultsScreen extends StatelessWidget {
  const ResultsScreen({
    super.key,
    required this.controller,
    required this.config,
    required this.answers,
    required this.timeUsed,
    required this.onRetry,
  });

  final PrepController controller;
  final TestConfig config;
  final Map<int, int> answers;
  final Duration timeUsed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final score = scoreTest(config.questions, answers);
    final weakest = score.weakestSubjectId == null
        ? null
        : controller.data.subjectName(score.weakestSubjectId!);
    final mistakes = <int>[
      for (var i = 0; i < config.questions.length; i++)
        if (answers[i] != config.questions[i].correctIndex) i,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Result · نتیجہ')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [PrepColors.greenDark, PrepColors.green],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              children: [
                const Text('🎉', style: TextStyle(fontSize: 38)),
                const SizedBox(height: 8),
                Text(
                  '${score.correct} / ${score.total}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 46,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  config.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Accuracy ${(score.accuracy * 100).round()}% · '
                  'Answered ${score.answered}/${score.total} · '
                  'Time ${formatDuration(timeUsed)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(
            urdu: 'مضمون کے حساب سے',
            english: 'Subject-wise breakdown',
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  for (final item in score.subjectScores) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            controller.data.subjectName(item.subjectId),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Text(
                          '${item.correct} / ${item.total}',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    LinearProgressIndicator(
                      value: item.percent,
                      minHeight: 9,
                      borderRadius: BorderRadius.circular(999),
                      color: item.percent >= 0.7
                          ? PrepColors.green
                          : item.percent >= 0.45
                          ? PrepColors.amber
                          : PrepColors.red,
                      backgroundColor: PrepColors.creamDark,
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
              ),
            ),
          ),
          if (weakest != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: PrepColors.amberSoft,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: PrepColors.amber),
              ),
              child: Row(
                children: [
                  const Icon(Icons.trending_down, color: PrepColors.amber),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Weakest subject: $weakest. Prepare this subject next.',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.replay),
            label: const Text('Retry Test · دوبارہ ٹیسٹ'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () =>
                Navigator.of(context).popUntil((route) => route.isFirst),
            icon: const Icon(Icons.home_outlined),
            label: const Text('Back to Prep Home'),
          ),
          const SizedBox(height: 24),
          SectionHeader(
            urdu: 'غلطیوں کا جائزہ',
            english: 'Review mistakes (${mistakes.length})',
          ),
          const SizedBox(height: 12),
          if (mistakes.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Perfect score — no mistakes to review.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            )
          else
            for (final i in mistakes) ...[
              _MistakeCard(
                question: config.questions[i],
                index: i,
                selectedIndex: answers[i],
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _MistakeCard extends StatelessWidget {
  const _MistakeCard({
    required this.question,
    required this.index,
    required this.selectedIndex,
  });

  final PrepQuestion question;
  final int index;
  final int? selectedIndex;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SmartText(
              '${index + 1}. ${question.text}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Text(
              selectedIndex == null
                  ? 'Your answer: Not attempted'
                  : 'Your answer: ${question.options[selectedIndex!]}',
              style: const TextStyle(
                color: PrepColors.red,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            SmartText(
              'Correct: ${question.correctAnswer}',
              style: const TextStyle(
                color: PrepColors.green,
                fontWeight: FontWeight.w900,
              ),
            ),
            if (question.explanation.isNotEmpty) ...[
              const SizedBox(height: 7),
              SmartText(
                question.explanation,
                style: const TextStyle(color: PrepColors.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
