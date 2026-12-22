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
  TestConfig config, {
  InProgressTest? resume,
}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) =>
          TestScreen(controller: controller, config: config, resume: resume),
    ),
  );
}

class TestScreen extends StatefulWidget {
  const TestScreen({
    super.key,
    required this.controller,
    required this.config,
    this.resume,
  });
  final PrepController controller;
  final TestConfig config;
  final InProgressTest? resume;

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
  int _elapsedBefore = 0;

  // Instant practice state.
  bool _instantLocked = false;
  bool _instantShowAnswer = false;
  int _instantWrongAttempts = 0;
  final Map<int, bool> _instantResults = {};
  bool _instantDetailShown = false;

  PrepController get c => widget.controller;
  TestConfig get config => widget.config;
  List<PrepQuestion> get questions => config.questions;
  bool get timed => config.timerEnabled;

  @override
  void initState() {
    super.initState();
    final resume = widget.resume;
    if (resume != null) {
      answers.addAll(resume.answers);
      marked.addAll(resume.marked);
      current = resume.current.clamp(0, questions.length - 1);
      _elapsedBefore = resume.elapsedSeconds;
      _instantResults.addAll(resume.instantResults);
      if (_instantResults.containsKey(current)) {
        _instantLocked = true;
        _instantShowAnswer = true;
      }
    }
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
        if (remaining.inSeconds % 5 == 0) _saveProgress();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Duration get _elapsed =>
      Duration(seconds: _elapsedBefore) + DateTime.now().difference(_startedAt);

  void _saveProgress() {
    if (_finished) return;
    c.saveInProgressTest(
      InProgressTest(
        title: config.title,
        subtitle: config.subtitle,
        style: config.style,
        sourceType: config.sourceType,
        settings: config.settings,
        questions: questions,
        answers: Map.of(answers),
        marked: {...marked},
        current: current,
        remainingSeconds: remaining.inSeconds,
        elapsedSeconds: _elapsed.inSeconds,
        savedAtMillis: DateTime.now().millisecondsSinceEpoch,
        instantResults: Map.of(_instantResults),
      ),
    );
  }

  Future<void> _pauseAndLeave() async {
    _saveProgress();
    if (mounted) Navigator.of(context).maybePop();
  }

  Future<void> _leaveDialog() async {
    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(c.s.leaveTestTitle),
        content: Text(c.s.leaveTestBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'discard'),
            child: Text(c.s.discardTest),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'submit'),
            child: Text(c.s.submit),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'pause'),
            child: Text(c.s.pauseTest),
          ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'pause') {
      await _pauseAndLeave();
    } else if (action == 'discard') {
      await c.clearInProgressTest();
      if (mounted) Navigator.of(context).maybePop();
    } else {
      await _confirmSubmit();
    }
  }

  Future<void> _reviewFlagged() async {
    final flagged = marked.toList()..sort();
    final target = await showModalBottomSheet<int>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${c.s.reviewFlagged} · ${c.s.flaggedCount(flagged.length)}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              if (flagged.isEmpty)
                Text(c.s.noFlagged)
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final i in flagged)
                        ListTile(
                          key: Key('flagged-$i'),
                          leading: const Icon(
                            Icons.flag,
                            color: PrepColors.gold,
                          ),
                          title: Text(
                            '${i + 1}. ${questions[i].text}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            answers.containsKey(i)
                                ? c.s.answersOf(1, 1)
                                : c.s.notAnswered,
                          ),
                          onTap: () => Navigator.pop(sheetContext, i),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (target != null && mounted) _goTo(target);
  }

  Future<void> _confirmSubmit() async {
    final ok = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(c.s.submitConfirmTitle),
        content: Text(c.s.submitConfirmBody(answers.length, questions.length)),
        actions: [
          if (marked.isNotEmpty)
            TextButton(
              onPressed: () => Navigator.pop(context, 'flagged'),
              child: Text('${c.s.reviewFlagged} (${marked.length})'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'cancel'),
            child: Text(c.s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'submit'),
            child: Text(c.s.submit),
          ),
        ],
      ),
    );
    if (ok == 'submit') {
      _finish();
    } else if (ok == 'flagged') {
      await _reviewFlagged();
    }
  }

  void _finish({bool auto = false}) {
    if (_finished) return;
    _finished = true;
    _timer?.cancel();
    final score = scoreTest(
      questions,
      answers,
      negativeDeduction: config.settings.negativeMarking
          ? config.settings.negativeDeduction
          : 0,
    );
    final used = _elapsed;
    c.clearInProgressTest();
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
      _instantDetailShown = _instantResults[current] == false;
      if (_instantResults.containsKey(current)) {
        _instantLocked = true;
        _instantShowAnswer = true;
      }
    });
    _saveProgress();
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
  // Bubble grid lives in a draggable slide-up panel (user order
  // 2026-12-21): question + options stay visible above it, the handle
  // is always visible, drag up / tap handle to fill bubbles, drag
  // down / tap again to hide.
  static const double _panelCollapsedHeight = 58;
  double _panelHeight = _panelCollapsedHeight;

  bool get _panelExpanded => _panelHeight > _panelCollapsedHeight + 10;

  /// Snap points: collapsed handle, half sheet, tall sheet (grid
  /// scrolls inside for 100+ MCQs; question stays visible above).
  List<double> _panelSnapPoints(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return [_panelCollapsedHeight, h * 0.45, h * 0.72];
  }

  double _panelMaxHeight(BuildContext context) =>
      _panelSnapPoints(context).last;

  void _togglePanel() {
    final snaps = _panelSnapPoints(context);
    setState(() {
      _panelHeight = _panelExpanded ? snaps.first : snaps[1];
    });
  }

  void _snapPanel(double velocity) {
    final snaps = _panelSnapPoints(context);
    setState(() {
      if (velocity < -350) {
        _panelHeight = snaps.lastWhere(
          (s) => s > _panelHeight + 20,
          orElse: () => snaps.last,
        );
      } else if (velocity > 350) {
        _panelHeight = snaps.firstWhere(
          (s) => s < _panelHeight - 20,
          orElse: () => snaps.first,
        );
      } else {
        _panelHeight = snaps.reduce(
          (a, b) =>
              (_panelHeight - a).abs() <= (_panelHeight - b).abs() ? a : b,
        );
      }
    });
  }

  Widget _buildOmr() {
    final q = questions[current];
    return Scaffold(
      backgroundColor: PrepColors.omrBackground,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(
                            '${current + 1}/${questions.length}',
                            key: const Key('omr-counter'),
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: PrepColors.omrNavyDark,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            c.s.answerSheet,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: PrepColors.omrNavyDark,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: c.s.pauseTest,
                            onPressed: _leaveDialog,
                            icon: const Icon(
                              Icons.close,
                              size: 30,
                              color: PrepColors.omrNavyDark,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: PrepColors.omrNavy,
                            width: 1.4,
                          ),
                        ),
                        child: Row(
                          children: [
                            if (timed) ...[
                              _timerChip(),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                '${c.s.disclaimer} · ${c.s.source}: '
                                '${config.subtitle}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  height: 1.55,
                                  color: PrepColors.omrNavyDark,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: c.s.reviewFlagged,
                              visualDensity: VisualDensity.compact,
                              onPressed: _reviewFlagged,
                              icon: Badge(
                                isLabelVisible: marked.isNotEmpty,
                                label: Text('${marked.length}'),
                                child: const Icon(
                                  Icons.flag_outlined,
                                  color: PrepColors.omrNavy,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: BidiText(
                                q.text,
                                style: const TextStyle(
                                  fontSize: 19.5,
                                  fontWeight: FontWeight.w800,
                                  height: 1.7,
                                  color: PrepColors.omrNavyDark,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: c.s.markReview,
                              onPressed: () {
                                setState(() {
                                  if (!marked.remove(current)) {
                                    marked.add(current);
                                  }
                                });
                                _saveProgress();
                              },
                              icon: Icon(
                                marked.contains(current)
                                    ? Icons.flag
                                    : Icons.flag_outlined,
                                color: PrepColors.omrGold,
                              ),
                            ),
                          ],
                        ),
                        if (q.urduText != null &&
                            q.urduText!.isNotEmpty &&
                            q.urduText != q.text)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: BidiText(
                              q.urduText!,
                              style: const TextStyle(
                                fontSize: 14,
                                height: 1.65,
                                color: PrepColors.muted,
                              ),
                            ),
                          ),
                        const SizedBox(height: 14),
                        for (var i = 0; i < q.options.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: InkWell(
                              key: Key('omr-option-$i'),
                              onTap: () {
                                setState(() => answers[current] = i);
                                _saveProgress();
                              },
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: 68,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: answers[current] == i
                                      ? const Color(0xFFE1E4F8)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: PrepColors.omrNavy,
                                    width: answers[current] == i ? 2.2 : 1.5,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      optionLetter(c, i),
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: PrepColors.omrNavyDark,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: BidiText(
                                        q.options[i],
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          height: 1.45,
                                          color: PrepColors.omrNavyDark,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Container(
                                      key: Key('omr-option-circle-$i'),
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: answers[current] == i
                                            ? PrepColors.omrNavy
                                            : Colors.white,
                                        border: Border.all(
                                          color: PrepColors.omrNavy,
                                          width: 1.8,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
                  child: _numberStrip(),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 64),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: PrepColors.omrNavy,
                            side: const BorderSide(
                              color: PrepColors.omrNavy,
                              width: 1.5,
                            ),
                            minimumSize: const Size(0, 58),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: current == 0
                              ? null
                              : () => _goTo(current - 1),
                          child: Text(c.s.previousBtn),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          key: const Key('omr-next'),
                          style: FilledButton.styleFrom(
                            backgroundColor: PrepColors.omrNavy,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 58),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: current >= questions.length - 1
                              ? _confirmSubmit
                              : () => _goTo(current + 1),
                          child: Text(
                            current >= questions.length - 1
                                ? c.s.submit
                                : c.s.next,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Positioned(left: 0, right: 0, bottom: 0, child: _omrPanel()),
          ],
        ),
      ),
    );
  }

  Widget _omrPanel() {
    final maxHeight = _panelMaxHeight(context);
    return AnimatedContainer(
      key: const Key('omr-panel'),
      duration: const Duration(milliseconds: 180),
      height: _panelHeight.clamp(_panelCollapsedHeight, maxHeight),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F5FC),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: PrepColors.omrNavy, width: 1.4),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 10,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        children: [
          GestureDetector(
            key: const Key('omr-panel-handle'),
            behavior: HitTestBehavior.opaque,
            onTap: _togglePanel,
            onVerticalDragUpdate: (details) {
              setState(() {
                _panelHeight = (_panelHeight - details.delta.dy).clamp(
                  _panelCollapsedHeight,
                  maxHeight,
                );
              });
            },
            onVerticalDragEnd: (details) =>
                _snapPanel(details.primaryVelocity ?? 0),
            child: SizedBox(
              // Minus the panel border so the column never overflows.
              height: _panelCollapsedHeight - 4,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: PrepColors.muted,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${c.s.answerSheet} · '
                        '${c.s.answersOf(answers.length, questions.length)}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: PrepColors.omrNavy,
                        ),
                      ),
                      Icon(
                        _panelExpanded
                            ? Icons.keyboard_arrow_down
                            : Icons.keyboard_arrow_up,
                        size: 18,
                        color: PrepColors.omrNavy,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_panelHeight > _panelCollapsedHeight + 40)
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
                child: _bubbleGrid(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bubbleGrid() {
    return Wrap(
      spacing: 16,
      runSpacing: 10,
      children: [
        for (var qi = 0; qi < questions.length; qi++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => _goTo(qi),
                child: Text(
                  '${qi + 1}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: qi == current
                        ? PrepColors.omrGold
                        : PrepColors.omrNavyDark,
                  ),
                ),
              ),
              if (marked.contains(qi))
                const Icon(Icons.flag, size: 11, color: PrepColors.gold),
              const SizedBox(width: 4),
              for (var oi = 0; oi < questions[qi].options.length; oi++)
                InkWell(
                  onTap: () {
                    setState(() => answers[qi] = oi);
                    _saveProgress();
                  },
                  customBorder: const CircleBorder(),
                  child: Container(
                    key: Key('omr-bubble-$qi-$oi'),
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    width: 19,
                    height: 19,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: answers[qi] == oi
                          ? PrepColors.omrNavy
                          : Colors.white,
                      border: Border.all(color: PrepColors.omrNavy),
                    ),
                  ),
                ),
            ],
          ),
      ],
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
                  color: answered ? PrepColors.omrNavy : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isCurrent
                        ? PrepColors.omrGold
                        : PrepColors.omrBorder,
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
                if (timed) _timerChip(),
                IconButton(
                  tooltip: c.s.markReview,
                  onPressed: () {
                    setState(() {
                      if (!marked.remove(current)) marked.add(current);
                    });
                    _saveProgress();
                  },
                  icon: Icon(
                    marked.contains(current) ? Icons.flag : Icons.flag_outlined,
                    color: PrepColors.gold,
                  ),
                ),
                IconButton(
                  tooltip: c.s.reviewFlagged,
                  onPressed: _reviewFlagged,
                  icon: const Icon(Icons.list_alt_outlined),
                ),
                IconButton(
                  tooltip: c.s.pauseTest,
                  onPressed: _leaveDialog,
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
            BidiText(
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
                          child: BidiText(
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
            if (_instantShowAnswer && _instantDetailShown && q.info.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 8),
                child: InfoBullets(controller: c, info: q.info),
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
        _instantDetailShown = false;
      });
      _saveProgress();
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
      // Approved: wrong answer in فوری مشق auto-opens تفصیل.
      _instantDetailShown = true;
    });
    _saveProgress();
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
                      if (timed) _timerChip(),
                      const Spacer(),
                      Text(
                        c.s.paperName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      IconButton(
                        tooltip: c.s.reviewFlagged,
                        onPressed: _reviewFlagged,
                        icon: Badge(
                          isLabelVisible: marked.isNotEmpty,
                          label: Text('${marked.length}'),
                          child: const Icon(Icons.flag_outlined),
                        ),
                      ),
                      IconButton(
                        tooltip: c.s.pauseTest,
                        onPressed: _leaveDialog,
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
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: BidiText(
                                  '${qi + 1}. ${q.text}',
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1.55,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: c.s.markReview,
                                visualDensity: VisualDensity.compact,
                                onPressed: () {
                                  setState(() {
                                    if (!marked.remove(qi)) marked.add(qi);
                                  });
                                  _saveProgress();
                                },
                                icon: Icon(
                                  marked.contains(qi)
                                      ? Icons.flag
                                      : Icons.flag_outlined,
                                  color: PrepColors.gold,
                                  size: 20,
                                ),
                              ),
                            ],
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
                                    onTap: () {
                                      setState(() => answers[qi] = oi);
                                      _saveProgress();
                                    },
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
                                          child: BidiText(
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
}
