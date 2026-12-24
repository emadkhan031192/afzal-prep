import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  // Pushed on the root navigator: the test is full-screen and the
  // bottom tabs are hidden in every test mode.
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) =>
          TestScreen(controller: controller, config: config, resume: resume),
    ),
  );
}

/// OMR bubble-grid page size: 15 questions per page (3 columns x 5).
const int omrGridPageSize = 15;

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

  // v1.3.2 test chrome state.
  bool _gridVisible = true;
  late double _fontScale;
  late bool _autoNext;
  final PageController _gridPageController = PageController();
  int _gridPage = 0;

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
  int get _gridPageCount =>
      (questions.length + omrGridPageSize - 1) ~/ omrGridPageSize;

  @override
  void initState() {
    super.initState();
    _fontScale = config.settings.testFontScale.clamp(0.85, 1.3);
    _autoNext = config.settings.autoNext;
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
      _gridPage = current ~/ omrGridPageSize;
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_gridPageController.hasClients && _gridPage > 0) {
        _gridPageController.jumpToPage(_gridPage);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _gridPageController.dispose();
    super.dispose();
  }

  Duration get _elapsed =>
      Duration(seconds: _elapsedBefore) + DateTime.now().difference(_startedAt);

  TestSettings get _effectiveSettings =>
      config.settings.copyWith(autoNext: _autoNext, testFontScale: _fontScale);

  void _saveProgress() {
    if (_finished) return;
    c.saveInProgressTest(
      InProgressTest(
        title: config.title,
        subtitle: config.subtitle,
        style: config.style,
        sourceType: config.sourceType,
        settings: _effectiveSettings,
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

  void _persistChromeSettings() {
    c.setTestSettings(
      c.testSettings.copyWith(autoNext: _autoNext, testFontScale: _fontScale),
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
    _syncGridPage();
    _saveProgress();
  }

  void _syncGridPage() {
    final page = current ~/ omrGridPageSize;
    if (page != _gridPage) {
      _gridPage = page;
      if (_gridPageController.hasClients) {
        _gridPageController.animateToPage(
          page,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    }
  }

  void _selectAnswer(int questionIndex, int optionIndex) {
    HapticFeedback.selectionClick();
    setState(() => answers[questionIndex] = optionIndex);
    _saveProgress();
    if (_autoNext &&
        config.style == TestStyle.omr &&
        questionIndex == current &&
        current < questions.length - 1) {
      Future.delayed(const Duration(milliseconds: 280), () {
        if (mounted && !_finished) _goTo(current + 1);
      });
    }
  }

  void _toggleFlag(int index) {
    setState(() {
      if (!marked.remove(index)) marked.add(index);
    });
    _saveProgress();
  }

  void _onQuestionSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity < -300 && current < questions.length - 1) {
      _goTo(current + 1);
    } else if (velocity > 300 && current > 0) {
      _goTo(current - 1);
    }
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

  // ---- shared full-screen top icon bar ----
  Widget _timerChip() {
    // Red in the last 5 minutes.
    final low = remaining <= const Duration(minutes: 5);
    return Container(
      key: const Key('test-timer'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: low ? PrepColors.redSoft : PrepColors.goldSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        formatDuration(remaining),
        style: TextStyle(
          fontWeight: FontWeight.w900,
          fontSize: 12.5,
          color: low ? PrepColors.red : PrepColors.ink,
        ),
      ),
    );
  }

  Widget _iconBtn({
    required Key key,
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
    Color? color,
    int badge = 0,
  }) {
    return IconButton(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 31, minHeight: 34),
      style: IconButton.styleFrom(
        minimumSize: const Size(31, 34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.zero,
      ),
      icon: Badge(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        isLabelVisible: badge > 0,
        label: Text('$badge', style: const TextStyle(fontSize: 9)),
        child: Icon(icon, size: 20, color: color ?? PrepColors.omrNavyDark),
      ),
    );
  }

  Widget _topBar({required bool showGridToggle, required bool flagCurrent}) {
    return Row(
      children: [
        Text(
          '${current + 1}/${questions.length}',
          key: const Key('omr-counter'),
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w900,
            color: PrepColors.omrNavyDark,
          ),
        ),
        const SizedBox(width: 6),
        if (timed) _timerChip(),
        const Spacer(),
        InkWell(
          key: const Key('test-font-minus'),
          onTap: () {
            setState(() => _fontScale = (_fontScale - 0.1).clamp(0.85, 1.3));
            _persistChromeSettings();
          },
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Text(
              'A−',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: PrepColors.omrNavyDark,
              ),
            ),
          ),
        ),
        InkWell(
          key: const Key('test-font-plus'),
          onTap: () {
            setState(() => _fontScale = (_fontScale + 0.1).clamp(0.85, 1.3));
            _persistChromeSettings();
          },
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Text(
              'A+',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: PrepColors.omrNavyDark,
              ),
            ),
          ),
        ),
        _iconBtn(
          key: const Key('test-flag'),
          tooltip: c.s.markReview,
          icon: marked.contains(current) ? Icons.flag : Icons.flag_outlined,
          color: PrepColors.omrGold,
          badge: marked.length,
          onPressed: () =>
              flagCurrent ? _toggleFlag(current) : _reviewFlagged(),
        ),
        if (showGridToggle)
          _iconBtn(
            key: const Key('test-grid-toggle'),
            tooltip: c.s.gridToggle,
            icon: _gridVisible ? Icons.grid_view : Icons.grid_view_outlined,
            onPressed: () => setState(() => _gridVisible = !_gridVisible),
          ),
        _iconBtn(
          key: const Key('test-pause'),
          tooltip: c.s.pause,
          icon: Icons.pause_circle_outline,
          onPressed: _pauseAndLeave,
        ),
        _iconBtn(
          key: const Key('test-submit'),
          tooltip: c.s.submit,
          icon: Icons.check_circle,
          color: PrepColors.greenBright,
          onPressed: _confirmSubmit,
        ),
        _iconBtn(
          key: const Key('test-close'),
          tooltip: c.s.pauseTest,
          icon: Icons.close,
          onPressed: _leaveDialog,
        ),
      ],
    );
  }

  /// Full disclaimer strip only on the first question; after that a
  /// one-line reminder so the test fits one screen.
  Widget _disclaimer() {
    if (current == 0) {
      return Container(
        key: const Key('disclaimer-full'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: PrepColors.omrNavy, width: 1.1),
        ),
        child: Text(
          '${c.s.disclaimer} · ${c.s.source}: ${config.subtitle}',
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10.5,
            height: 1.4,
            color: PrepColors.omrNavyDark,
          ),
        ),
      );
    }
    return Text(
      key: const Key('disclaimer-compact'),
      c.s.disclaimer,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 10, color: PrepColors.muted),
    );
  }

  Widget _autoNextToggle() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          c.s.autoNextShort,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: PrepColors.omrNavyDark,
          ),
        ),
        SizedBox(
          width: 38,
          height: 28,
          child: FittedBox(
            fit: BoxFit.contain,
            child: Switch(
              key: const Key('test-auto-next'),
              value: _autoNext,
              onChanged: (v) {
                setState(() => _autoNext = v);
                _persistChromeSettings();
              },
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
      ],
    );
  }

  // ---- ETEA OMR sheet: fixed bubble grid (user correction 2026-12-22,
  // NOT slide-up). Grid is fixed in the lower screen area, always
  // visible: 3 columns, number + 4 large bubbles, 15 per page,
  // left/right swipe pages, "2/5" dashes on top of the grid.
  Widget _buildOmr() {
    final q = questions[current];
    return Scaffold(
      backgroundColor: PrepColors.omrBackground,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 8, 0),
              child: _topBar(showGridToggle: true, flagCurrent: true),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
              child: _disclaimer(),
            ),
            Expanded(
              child: GestureDetector(
                key: const Key('omr-question-area'),
                behavior: HitTestBehavior.opaque,
                onHorizontalDragEnd: _onQuestionSwipe,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      BidiText(
                        q.text,
                        style: TextStyle(
                          fontSize: 16.5 * _fontScale,
                          fontWeight: FontWeight.w800,
                          height: 1.55,
                          color: PrepColors.omrNavyDark,
                        ),
                      ),
                      if (q.urduText != null &&
                          q.urduText!.isNotEmpty &&
                          q.urduText != q.text)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: BidiText(
                            q.urduText!,
                            style: TextStyle(
                              fontSize: 13 * _fontScale,
                              height: 1.55,
                              color: PrepColors.muted,
                            ),
                          ),
                        ),
                      const SizedBox(height: 9),
                      for (var i = 0; i < q.options.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: InkWell(
                            key: Key('omr-option-$i'),
                            onTap: () => _selectAnswer(current, i),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 46),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: answers[current] == i
                                    ? const Color(0xFFE1E4F8)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: PrepColors.omrNavy,
                                  width: answers[current] == i ? 2.2 : 1.4,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    optionLetterFor(q, i),
                                    style: TextStyle(
                                      fontSize: 14 * _fontScale,
                                      fontWeight: FontWeight.w800,
                                      color: PrepColors.omrNavyDark,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: BidiText(
                                      q.options[i],
                                      style: TextStyle(
                                        fontSize: 14 * _fontScale,
                                        height: 1.4,
                                        color: PrepColors.omrNavyDark,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Container(
                                    key: Key('omr-option-circle-$i'),
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: answers[current] == i
                                          ? PrepColors.omrNavy
                                          : Colors.white,
                                      border: Border.all(
                                        color: PrepColors.omrNavy,
                                        width: 1.7,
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
            ),
            if (_gridVisible) _fixedGrid(),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 5, 12, 0),
              child: _numberStrip(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('omr-prev'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: PrepColors.omrNavy,
                        side: const BorderSide(
                          color: PrepColors.omrNavy,
                          width: 1.5,
                        ),
                        minimumSize: const Size(0, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: current == 0 ? null : () => _goTo(current - 1),
                      child: Text(c.s.previousBtn),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      key: const Key('omr-next'),
                      style: FilledButton.styleFrom(
                        backgroundColor: PrepColors.omrNavy,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _fixedGrid() {
    return Container(
      key: const Key('omr-grid'),
      margin: const EdgeInsets.fromLTRB(10, 2, 10, 0),
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F5FC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PrepColors.omrNavy, width: 1.3),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  '${c.s.answerSheet} · '
                  '${c.s.answersOf(answers.length, questions.length)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    color: PrepColors.omrNavy,
                  ),
                ),
              ),
              const Spacer(),
              // Page indicator dashes + "2/5".
              Row(
                key: const Key('omr-grid-page-indicator'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var p = 0; p < _gridPageCount; p++)
                    Container(
                      width: p == _gridPage ? 14 : 7,
                      height: 4,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(
                        color: p == _gridPage
                            ? PrepColors.omrGold
                            : PrepColors.omrBorder,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  const SizedBox(width: 5),
                  Text(
                    '${_gridPage + 1}/$_gridPageCount',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: PrepColors.omrNavy,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 6),
              _autoNextToggle(),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 5 * 31,
            child: PageView.builder(
              key: const Key('omr-grid-pages'),
              controller: _gridPageController,
              itemCount: _gridPageCount,
              onPageChanged: (p) => setState(() => _gridPage = p),
              itemBuilder: (context, page) => _gridPageView(page),
            ),
          ),
        ],
      ),
    );
  }

  Widget _gridPageView(int page) {
    final start = page * omrGridPageSize;
    return LayoutBuilder(
      builder: (context, constraints) {
        final colWidth = constraints.maxWidth / 3;
        final bubble = ((colWidth - 35) / 4).clamp(16.0, 28.0);
        return Column(
          children: [
            for (var row = 0; row < 5; row++)
              SizedBox(
                height: 31,
                child: Row(
                  children: [
                    for (var col = 0; col < 3; col++)
                      SizedBox(
                        width: colWidth,
                        child: start + row * 3 + col < questions.length
                            ? _gridCell(start + row * 3 + col, bubble)
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _gridCell(int qi, double bubble) {
    final isCurrent = qi == current;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 1, vertical: 1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: isCurrent ? PrepColors.omrGold : Colors.transparent,
          width: 2,
        ),
        color: isCurrent
            ? PrepColors.goldSoft.withValues(alpha: 0.55)
            : Colors.transparent,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          InkWell(
            onTap: () => _goTo(qi),
            child: SizedBox(
              width: 17,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Text(
                    '${qi + 1}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: isCurrent
                          ? PrepColors.omrGold
                          : PrepColors.omrNavyDark,
                    ),
                  ),
                  if (marked.contains(qi))
                    const Positioned(
                      top: -4,
                      right: -3,
                      child: Icon(Icons.flag, size: 9, color: PrepColors.gold),
                    ),
                ],
              ),
            ),
          ),
          for (var oi = 0; oi < 4; oi++)
            InkWell(
              onTap: () {
                if (qi != current) _goTo(qi);
                _selectAnswer(qi, oi);
              },
              customBorder: const CircleBorder(),
              child: Container(
                key: Key('omr-bubble-$qi-$oi'),
                margin: const EdgeInsets.symmetric(horizontal: 1),
                width: bubble,
                height: bubble,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: answers[qi] == oi ? PrepColors.omrNavy : Colors.white,
                  border: Border.all(color: PrepColors.omrNavy, width: 1.3),
                ),
                child: Text(
                  optionLetterFor(questions[qi], oi),
                  style: TextStyle(
                    fontSize: bubble * 0.42,
                    fontWeight: FontWeight.w800,
                    height: 1,
                    color: answers[qi] == oi
                        ? Colors.white
                        : PrepColors.omrNavyDark,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _numberStrip() {
    return SizedBox(
      height: 34,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: questions.length,
        itemBuilder: (context, i) {
          final answered = answers.containsKey(i);
          final isCurrent = i == current;
          return Padding(
            padding: const EdgeInsets.only(right: 5),
            child: InkWell(
              onTap: () => _goTo(i),
              borderRadius: BorderRadius.circular(9),
              child: Container(
                width: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: answered ? PrepColors.omrNavy : Colors.white,
                  borderRadius: BorderRadius.circular(9),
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
                        fontSize: 12,
                        color: answered ? Colors.white : PrepColors.ink,
                      ),
                    ),
                    if (marked.contains(i))
                      const Positioned(
                        top: 1,
                        right: 2,
                        child: Icon(
                          Icons.flag,
                          size: 9,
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

  // ---- فوری مشق Instant practice ----
  Widget _buildInstant() {
    final q = questions[current];
    final chosen = answers[current];
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 8, 0),
              child: _topBar(showGridToggle: true, flagCurrent: true),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
              child: _disclaimer(),
            ),
            if (_gridVisible)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                child: SizedBox(
                  height: 34,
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
                        padding: const EdgeInsets.only(right: 5),
                        child: InkWell(
                          onTap: () => _goTo(i),
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: bg,
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontSize: 11.5,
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
              ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragEnd: _onQuestionSwipe,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                  children: [
                    BidiText(
                      q.text,
                      style: TextStyle(
                        fontSize: 15.5 * _fontScale,
                        fontWeight: FontWeight.w800,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (var i = 0; i < q.options.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: InkWell(
                          key: Key('instant-option-$i'),
                          onTap: _instantLocked ? null : () => _instantPick(i),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: _instantOptionColor(i, chosen),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: PrepColors.border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: PrepColors.muted),
                                    color: chosen == i
                                        ? PrepColors.navy
                                        : Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Text(
                                  optionLetterFor(q, i),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: BidiText(
                                    q.options[i],
                                    style: TextStyle(
                                      fontSize: 13.5 * _fontScale,
                                    ),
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
                                  const Icon(
                                    Icons.close,
                                    color: PrepColors.red,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (_instantShowAnswer &&
                        _instantDetailShown &&
                        q.info.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2, bottom: 6),
                        child: InfoBullets(controller: c, info: q.info),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
              child: Row(
                children: [
                  _autoNextToggle(),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 46),
                      ),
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
                  ),
                ],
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
    HapticFeedback.selectionClick();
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
      if (_autoNext && current < questions.length - 1) {
        Future.delayed(const Duration(milliseconds: 650), () {
          if (mounted && !_finished) _goTo(current + 1);
        });
      }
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

  // ---- کاغذی شیٹ Paper sheet ----
  Widget _buildPaper() {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 8, 0),
              child: _topBar(showGridToggle: false, flagCurrent: false),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
              child: _disclaimer(),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                itemCount: questions.length,
                itemBuilder: (context, qi) {
                  final q = questions[qi];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(11),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: BidiText(
                                  '${qi + 1}. ${q.text}',
                                  style: TextStyle(
                                    fontSize: 13.5 * _fontScale,
                                    fontWeight: FontWeight.w800,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: c.s.markReview,
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () => _toggleFlag(qi),
                                icon: Icon(
                                  marked.contains(qi)
                                      ? Icons.flag
                                      : Icons.flag_outlined,
                                  color: PrepColors.gold,
                                  size: 19,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 7,
                            children: [
                              for (var oi = 0; oi < q.options.length; oi++)
                                SizedBox(
                                  width:
                                      (MediaQuery.sizeOf(context).width - 68) /
                                      2,
                                  child: InkWell(
                                    onTap: () => _selectAnswer(qi, oi),
                                    borderRadius: BorderRadius.circular(10),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 12,
                                          backgroundColor: answers[qi] == oi
                                              ? PrepColors.purple
                                              : Colors.white,
                                          child: Text(
                                            optionLetterFor(q, oi),
                                            style: TextStyle(
                                              fontSize: 10.5,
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
                                            style: TextStyle(
                                              fontSize: 12.5 * _fontScale,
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
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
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
                      minimumSize: const Size(0, 46),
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
