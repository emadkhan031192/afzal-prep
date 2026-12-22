import 'dart:math';

import 'models.dart';

class SubjectScore {
  const SubjectScore({
    required this.subjectId,
    required this.total,
    required this.correct,
  });

  final String subjectId;
  final int total;
  final int correct;

  double get percent => total == 0 ? 0 : correct / total;
}

class TestScore {
  const TestScore({
    required this.total,
    required this.correct,
    required this.answered,
    required this.subjectScores,
    required this.weakestSubjectId,
    this.negativeDeduction = 0,
  });

  final int total;
  final int correct;
  final int answered;
  final List<SubjectScore> subjectScores;
  final String? weakestSubjectId;
  final double negativeDeduction;

  int get wrong => answered - correct;
  int get skipped => total - answered;
  double get grossMarks => correct.toDouble();
  double get deductedMarks => wrong * negativeDeduction;
  double get netMarks => grossMarks - deductedMarks;
  double get accuracy => total == 0 ? 0 : correct / total;
  double get netPercent => total == 0 ? 0 : netMarks / total;
}

/// Creates a unique-question test from [pool].
///
/// The same seed always produces the same order, which keeps the logic easy
/// to test. The app passes the current time as the seed.
List<PrepQuestion> createTestQuestions(
  List<PrepQuestion> pool,
  int requestedCount, {
  int? seed,
}) {
  if (pool.isEmpty || requestedCount <= 0) return const [];
  final unique = <String, PrepQuestion>{};
  for (final question in pool) {
    unique[question.id] = question;
  }
  final shuffled = unique.values.toList()..shuffle(Random(seed));
  return shuffled.take(min(requestedCount, shuffled.length)).toList();
}

/// Applies approved test options in TEST mode only. The stored paper/topic
/// order and question objects are never mutated: shuffling works on copies.
/// OMR is filtered to 4-option questions before the count cap is applied.
List<PrepQuestion> prepareTestQuestions(
  List<PrepQuestion> pool, {
  required TestStyle style,
  required TestSettings settings,
  int? seed,
}) {
  final unique = <String, PrepQuestion>{};
  for (final q in pool) {
    unique[q.id] = q;
  }
  var questions = unique.values
      .where((q) => style != TestStyle.omr || q.options.length == 4)
      .toList();
  final random = Random(seed);
  if (settings.shuffleQuestions) questions.shuffle(random);
  if (settings.questionCount > 0) {
    questions = questions.take(settings.questionCount).toList();
  }
  if (!settings.shuffleOptions) return questions;
  return [
    for (final q in questions)
      () {
        final order = List<int>.generate(q.options.length, (i) => i)
          ..shuffle(random);
        return q.copyWithOptions([
          for (final i in order) q.options[i],
        ], order.indexOf(q.correctIndex));
      }(),
  ];
}

int cappedQuestionCount(int available, int requested) =>
    requested <= 0 ? available : min(available, requested);

List<PrepQuestion> customTestPool(
  PrepData data, {
  required Set<String> subjectIds,
  required Set<String> topicIds,
}) {
  return data.questions.where((question) {
    final subjectMatches =
        subjectIds.isEmpty || subjectIds.contains(question.subjectId);
    final topicMatches =
        topicIds.isEmpty || topicIds.contains(question.topicId);
    return subjectMatches && topicMatches;
  }).toList();
}

TestScore scoreTest(
  List<PrepQuestion> questions,
  Map<int, int> answers, {
  double negativeDeduction = 0,
}) {
  var correct = 0;
  final totals = <String, int>{};
  final correctBySubject = <String, int>{};

  for (var i = 0; i < questions.length; i++) {
    final question = questions[i];
    totals.update(question.subjectId, (value) => value + 1, ifAbsent: () => 1);
    if (answers[i] == question.correctIndex) {
      correct++;
      correctBySubject.update(
        question.subjectId,
        (value) => value + 1,
        ifAbsent: () => 1,
      );
    }
  }

  final subjectScores =
      totals.entries
          .map(
            (entry) => SubjectScore(
              subjectId: entry.key,
              total: entry.value,
              correct: correctBySubject[entry.key] ?? 0,
            ),
          )
          .toList()
        ..sort((a, b) => a.percent.compareTo(b.percent));

  return TestScore(
    total: questions.length,
    correct: correct,
    answered: answers.length,
    subjectScores: subjectScores,
    weakestSubjectId: subjectScores.isEmpty
        ? null
        : subjectScores.first.subjectId,
    negativeDeduction: negativeDeduction,
  );
}

Duration durationForQuestionCount(int count, {int secondsPerQuestion = 60}) {
  return Duration(seconds: max(1, count) * max(1, secondsPerQuestion));
}

String formatDuration(Duration duration) {
  final totalSeconds = duration.inSeconds.clamp(0, 359999);
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:'
      '${seconds.toString().padLeft(2, '0')}';
}

/// Deterministic daily mock: same 25 questions all day, new set tomorrow.
List<PrepQuestion> dailyMockQuestions(PrepData data, DateTime day) {
  final seed = day.year * 10000 + day.month * 100 + day.day;
  return createTestQuestions(data.questions, 25, seed: seed);
}
