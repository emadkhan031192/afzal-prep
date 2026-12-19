import 'dart:async';

import 'package:flutter/material.dart';

import 'models.dart';
import 'prep_controller.dart';
import 'results_screen.dart';
import 'test_engine.dart';
import 'theme.dart';
import 'widgets.dart';

void startTest(
  BuildContext context,
  PrepController controller,
  TestConfig config,
) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => TestScreen(controller: controller, config: config),
    ),
  );
}

class TestScreen extends StatefulWidget {
  const TestScreen({super.key, required this.controller, required this.config});
  final PrepController controller;
  final TestConfig config;

  @override
  State<TestScreen> createState() => _TestScreenState();
}

class _TestScreenState extends State<TestScreen> {
  final Map<int, int> answers = {};
  final Set<int> marked = {};
  int current = 0;
  late Duration remaining;
  Timer? _timer;
  bool _finished = false;
  final DateTime _startedAt = DateTime.now();

  // Instant practice state.
  bool _instantLocked = false;
  bool _instantShowAnswer = false;
  int _instantWrongAttempts = 0;
  final Map<int, bool> _instantResults = {};

  PrepController get c => widget.controller;
  TestConfig get config => widget.config;
  List<PrepQuestion> get questions => config.questions;
  bool get timed =>
      config.style == TestStyle.omr || config.style == TestStyle.fullPaper;

  @override
  void initState() {
    super.initState();
    remaining = config.duration;
    if (timed) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {
          remaining -= const Duration(seconds: 1);
          if (remaining <= Duration.zero) {
            remaining = Duration.zero;
            _finish(auto: true);
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _confirmSubmit() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(c.s.submitConfirmTitle),
        content: Text(c.s.submitConfirmBody(answers.length, questions.length)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(c.s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(c.s.submit),
          ),
        ],
      ),
    );
    if (ok == true) _finish();
  }

  void _finish({bool auto = false}) {
    if (_finished) return;
    _finished = true;
    _timer?.cancel();
    final score = scoreTest(questions, answers);
    final used = DateTime.now().difference(_startedAt);
    c.recordAnswers(
      questions: questions,
      answers: answers,
      sourceLabel: config.title,
    );
    c.recordResult(
      ResultRecord(
        title: config.title,
        correct: score.correct,
        total: score.total,
        atMillis: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    c.markStudied(questions.map((q) => q.id));
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ResultsScreen(
          controller: c,
          config: config,
          answers: Map.of(answers),
          score: score,
          timeUsed: used,
        ),
      ),
    );
  }

  void _goTo(int index) {
    setState(() {
      current = index.clamp(0, questions.length - 1);
      _instantLocked = false;
      _instantShowAnswer = false;
      _instantWrongAttempts = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        return switch (config.style) {
          TestStyle.omr => _buildOmr(),
          TestStyle.instant => _buildInstant(),
          TestStyle.fullPaper => _buildPaper(),
          TestStyle.swipeCards => _buildSwipe(),
        };
      },
    );
  }

  Widget _timerChip() {
    final low = remaining.inMinutes < 2;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: low ? PrepColors.redSoft : PrepColors.goldSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        formatDuration(remaining),
        style: TextStyle(
          fontWeight: FontWeight.w900,
          fontSize: 13,
          color: low ? PrepColors.red : PrepColors.ink,
        ),
      ),
    );
  }

  // ---- ETEA OMR sheet (design p19) ----
  Widget _buildOmr() {
    final q = questions[current];
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          children: [
            Row(
              children: [
                Text(
                  '${current + 1}/${questions.length}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: PrepColors.navy,
                  ),
                ),
                const Spacer(),
                Text(
                  c.s.answerSheet,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: PrepColors.goldSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: PrepColors.gold.withValues(alpha: 0.55),
                ),
              ),
              child: Row(
                children: [
                  _timerChip(),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${c.s.disclaimer} · ${c.s.source}: ${config.subtitle}',
                      style: const TextStyle(fontSize: 11.5, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    q.text,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      height: 1.55,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: c.s.markReview,
                  onPressed: () => setState(() {
                    if (!marked.remove(current)) marked.add(current);
                  }),
                  icon: Icon(
                    marked.contains(current) ? Icons.flag : Icons.flag_outlined,
                    color: PrepColors.gold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < q.options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  key: Key('omr-option-$i'),
                  onTap: () => setState(() => answers[current] = i),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: answers[current] == i
                            ? PrepColors.navy
                            : PrepColors.border,
                        width: answers[current] == i ? 1.6 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            q.options[i],
                            style: const TextStyle(fontSize: 14.5),
                          ),
                        ),
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: answers[current] == i
                                ? PrepColors.navy
                                : Colors.white,
                            border: Border.all(color: PrepColors.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 6),
            _bubbleGrid(),
            const SizedBox(height: 10),
            _numberStrip(),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: current == 0 ? null : () => _goTo(current - 1),
                    child: Text(c.s.previousBtn),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    key: const Key('omr-next'),
                    style: FilledButton.styleFrom(
                      backgroundColor: PrepColors.navy,
                    ),
                    onPressed: current >= questions.length - 1
                        ? _confirmSubmit
                        : () => _goTo(current + 1),
                    child: Text(
                      current >= questions.length - 1 ? c.s.submit : c.s.next,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _bubbleGrid() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            for (var qi = 0; qi < questions.length; qi++)
              InkWell(
                onTap: () => _goTo(qi),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${qi + 1}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: qi == current
                            ? PrepColors.gold
                            : PrepColors.muted,
                      ),
                    ),
                    const SizedBox(width: 4),
                    for (var oi = 0; oi < questions[qi].options.length; oi++)
                      Container(
                        key: Key('omr-bubble-$qi-$oi'),
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        width: 15,
                        height: 15,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: answers[qi] == oi
                              ? PrepColors.navy
                              : Colors.white,
                          border: Border.all(color: PrepColors.muted),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _numberStrip() {
    return SizedBox(
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: questions.length,
        itemBuilder: (context, i) {
          final answered = answers.containsKey(i);
          final isCurrent = i == current;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              onTap: () => _goTo(i),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: answered ? PrepColors.navy : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isCurrent ? PrepColors.gold : PrepColors.border,
                    width: isCurrent ? 2 : 1,
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: answered ? Colors.white : PrepColors.ink,
                      ),
                    ),
                    if (marked.contains(i))
                      const Positioned(
                        top: 1,
                        right: 2,
                        child: Icon(
                          Icons.flag,
                          size: 10,
                          color: PrepColors.gold,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ---- فوری مشق Instant practice (design p20) ----
  Widget _buildInstant() {
    final q = questions[current];
    final chosen = answers[current];
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          children: [
            Row(
              children: [
                LangToggle(controller: c),
                const SizedBox(width: 10),
                Text(
                  '${current + 1} / ${questions.length}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            DisclaimerStrip(
              controller: c,
              text: '${c.s.disclaimer} · ${c.s.source}: ${config.subtitle}',
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 38,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: questions.length,
                itemBuilder: (context, i) {
                  final result = _instantResults[i];
                  final isCurrent = i == current;
                  final bg = isCurrent
                      ? PrepColors.navy
                      : result == true
                      ? PrepColors.greenSoft
                      : result == false
                      ? PrepColors.redSoft
                      : Colors.white;
                  final fg = isCurrent
                      ? Colors.white
                      : result == true
                      ? PrepColors.green
                      : result == false
                      ? PrepColors.red
                      : PrepColors.ink;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => _goTo(i),
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: bg,
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: fg,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            Text(
              q.text,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < q.options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  key: Key('instant-option-$i'),
                  onTap: _instantLocked ? null : () => _instantPick(i),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: _instantOptionColor(i, chosen),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: PrepColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: PrepColors.muted),
                            color: chosen == i ? PrepColors.navy : Colors.white,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          optionLetter(c, i),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            q.options[i],
                            style: const TextStyle(fontSize: 14.5),
                          ),
                        ),
                        if (_instantShowAnswer && i == q.correctIndex)
                          const Icon(
                            Icons.check,
                            color: PrepColors.greenBright,
                          ),
                        if (_instantShowAnswer &&
                            chosen == i &&
                            i != q.correctIndex)
                          const Icon(Icons.close, color: PrepColors.red),
                      ],
                    ),
                  ),
                ),
              ),
            if (_instantShowAnswer && q.explanation.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 8),
                child: Text(
                  q.explanation,
                  style: const TextStyle(
                    fontSize: 13,
                    color: PrepColors.muted,
                    height: 1.55,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: chosen == null && !_instantLocked
                  ? null
                  : () {
                      if (current >= questions.length - 1) {
                        _finish();
                      } else {
                        _goTo(current + 1);
                      }
                    },
              child: Text(
                chosen == null && !_instantLocked
                    ? c.s.chooseAnswerFirst
                    : current >= questions.length - 1
                    ? c.s.submit
                    : c.s.next,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _instantOptionColor(int i, int? chosen) {
    final q = questions[current];
    if (!_instantShowAnswer) return Colors.white;
    if (i == q.correctIndex) return PrepColors.greenSoft;
    if (chosen == i) return PrepColors.redSoft;
    return Colors.white;
  }

  Future<void> _instantPick(int i) async {
    final q = questions[current];
    if (i == q.correctIndex) {
      setState(() {
        answers[current] = i;
        _instantResults[current] = true;
        _instantLocked = true;
        _instantShowAnswer = true;
      });
      return;
    }
    _instantWrongAttempts += 1;
    if (c.hintsEnabled && _instantWrongAttempts == 1 && q.hint.isNotEmpty) {
      final tryAgain = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('💡 ${c.s.hint}'),
          content: Text(q.hint),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(c.s.showAnswer),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(c.s.tryAgain),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (tryAgain == true) return; // let them pick again, nothing recorded
    }
    setState(() {
      answers[current] = i;
      _instantResults[current] = false;
      _instantLocked = true;
      _instantShowAnswer = true;
    });
  }

  // ---- کاغذی شیٹ Paper sheet (design p21) ----
  Widget _buildPaper() {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Column(
                children: [
                  Row(
                    children: [
                      _timerChip(),
                      const Spacer(),
                      Text(
                        c.s.paperName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  DisclaimerStrip(
                    controller: c,
                    text:
                        '${c.s.disclaimer} · ${c.s.source}: ${config.subtitle}',
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                itemCount: questions.length,
                itemBuilder: (context, qi) {
                  final q = questions[qi];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${qi + 1}. ${q.text}',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              height: 1.55,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (var oi = 0; oi < q.options.length; oi++)
                                SizedBox(
                                  width:
                                      (MediaQuery.sizeOf(context).width - 72) /
                                      2,
                                  child: InkWell(
                                    onTap: () =>
                                        setState(() => answers[qi] = oi),
                                    borderRadius: BorderRadius.circular(10),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 13,
                                          backgroundColor: answers[qi] == oi
                                              ? PrepColors.purple
                                              : Colors.white,
                                          child: Text(
                                            optionLetter(c, oi),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: answers[qi] == oi
                                                  ? Colors.white
                                                  : PrepColors.ink,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            q.options[oi],
                                            style: const TextStyle(
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Row(
                children: [
                  Text(
                    c.s.answersOf(answers.length, questions.length),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: PrepColors.purple,
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                    ),
                    onPressed: _confirmSubmit,
                    child: Text(c.s.submit),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- Swipe Cards (kept from v1) ----
  Widget _buildSwipe() {
    final q = questions[current];
    final chosen = answers[current];
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    '${current + 1} / ${questions.length}',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const Spacer(),
                  Text(
                    c.s.swipeName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              LinearProgressIndicator(
                value: (current + 1) / questions.length,
                color: PrepColors.greenBright,
                backgroundColor: PrepColors.creamDark,
              ),
              const SizedBox(height: 14),
              Expanded(
                child: Dismissible(
                  key: Key('swipe-card-$current'),
                  direction: chosen == null
                      ? DismissDirection.none
                      : DismissDirection.horizontal,
                  onDismissed: (_) {
                    if (current >= questions.length - 1) {
                      _finish();
                    } else {
                      _goTo(current + 1);
                    }
                  },
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: ListView(
                        children: [
                          Text(
                            q.text,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 14),
                          for (var i = 0; i < q.options.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: InkWell(
                                onTap: () =>
                                    setState(() => answers[current] = i),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: chosen == null
                                        ? Colors.white
                                        : i == q.correctIndex
                                        ? PrepColors.greenSoft
                                        : chosen == i
                                        ? PrepColors.redSoft
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: PrepColors.border,
                                    ),
                                  ),
                                  child: Text(
                                    '${optionLetter(c, i)}  ${q.options[i]}',
                                    style: const TextStyle(fontSize: 14.5),
                                  ),
                                ),
                              ),
                            ),
                          if (chosen != null && q.explanation.isNotEmpty)
                            Text(
                              q.explanation,
                              style: const TextStyle(
                                fontSize: 13,
                                color: PrepColors.muted,
                                height: 1.55,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                c.s.swipeHint,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: PrepColors.muted),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: chosen == null
                    ? null
                    : () {
                        if (current >= questions.length - 1) {
                          _finish();
                        } else {
                          _goTo(current + 1);
                        }
                      },
                child: Text(
                  current >= questions.length - 1 ? c.s.submit : c.s.next,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
