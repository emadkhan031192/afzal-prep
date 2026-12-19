import 'dart:async';

import 'package:flutter/material.dart';

import 'models.dart';
import 'prep_controller.dart';
import 'results_screen.dart';
import 'test_engine.dart';
import 'theme.dart';
import 'widgets.dart';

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
  late int remainingSeconds;
  Timer? timer;
  bool submitted = false;
  late final PageController pageController;

  List<PrepQuestion> get questions => widget.config.questions;
  PrepQuestion get question => questions[current];
  bool get isLast => current == questions.length - 1;

  @override
  void initState() {
    super.initState();
    remainingSeconds = widget.config.duration.inSeconds;
    pageController = PageController();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || submitted) return;
      if (remainingSeconds <= 1) {
        setState(() => remainingSeconds = 0);
        _finish(autoSubmitted: true);
      } else {
        setState(() => remainingSeconds--);
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.config.title)),
        body: const EmptyState(
          icon: Icons.quiz_outlined,
          title: 'No questions in this test',
          message: 'Choose another topic, paper, or custom selection.',
        ),
      );
    }
    return switch (widget.config.style) {
      TestStyle.omr => _buildOmr(context),
      TestStyle.oneQuestion => _buildOneQuestion(context),
      TestStyle.swipeCards => _buildSwipeCards(context),
      TestStyle.fullPaper => _buildFullPaper(context),
    };
  }

  AppBar _appBar(String title) {
    return AppBar(
      title: Text(title),
      leading: IconButton(
        tooltip: 'Close test',
        onPressed: _confirmExit,
        icon: const Icon(Icons.close),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Chip(
            avatar: const Icon(Icons.timer_outlined, size: 18),
            label: Text(
              formatDuration(Duration(seconds: remainingSeconds)),
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOneQuestion(BuildContext context) {
    return Scaffold(
      appBar: _appBar(widget.config.style.labelEn),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Row(
            children: [
              Text(
                '${current + 1} / ${questions.length}',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: LinearProgressIndicator(
                  value: (current + 1) / questions.length,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(999),
                  color: PrepColors.green,
                  backgroundColor: PrepColors.creamDark,
                ),
              ),
              IconButton(
                tooltip: 'Question palette',
                onPressed: _showPalette,
                icon: const Icon(Icons.grid_view_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _QuestionCard(question: question),
          const SizedBox(height: 14),
          for (var i = 0; i < question.options.length; i++) ...[
            _TestOption(
              question: question,
              optionIndex: i,
              selected: answers[current] == i,
              onTap: () => _select(current, i),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: current == 0
                      ? null
                      : () => setState(() => current--),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Previous'),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filledTonal(
                tooltip: marked.contains(current)
                    ? 'Remove review mark'
                    : 'Mark for review',
                onPressed: () {
                  setState(() {
                    if (!marked.remove(current)) marked.add(current);
                  });
                },
                icon: Icon(
                  marked.contains(current)
                      ? Icons.bookmark
                      : Icons.bookmark_border,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: isLast
                      ? _confirmSubmit
                      : () => setState(() => current++),
                  icon: Icon(
                    isLast ? Icons.send_outlined : Icons.arrow_forward,
                  ),
                  label: Text(isLast ? 'Submit' : 'Next'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Answered ${answers.length}/${questions.length} · '
            'Marked ${marked.length}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: PrepColors.muted),
          ),
        ],
      ),
    );
  }

  Widget _buildSwipeCards(BuildContext context) {
    return Scaffold(
      appBar: _appBar(widget.config.style.labelEn),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                Text(
                  '${current + 1} / ${questions.length}',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: LinearProgressIndicator(
                    value: answers.length / questions.length,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(999),
                    color: PrepColors.green,
                    backgroundColor: PrepColors.creamDark,
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Text(
              'Swipe the card or tap an answer · کارڈ سوائپ کریں یا جواب منتخب کریں',
              textAlign: TextAlign.center,
              style: TextStyle(color: PrepColors.muted, fontSize: 12),
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: pageController,
              itemCount: questions.length,
              onPageChanged: (value) => setState(() => current = value),
              itemBuilder: (context, questionIndex) {
                final item = questions[questionIndex];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Card(
                    child: ListView(
                      padding: const EdgeInsets.all(18),
                      children: [
                        Chip(
                          label: Text(
                            widget.controller.data.subjectName(item.subjectId),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SmartText(
                          item.text,
                          style: const TextStyle(
                            fontSize: 22,
                            height: 1.55,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 20),
                        for (var i = 0; i < item.options.length; i++) ...[
                          _TestOption(
                            question: item,
                            optionIndex: i,
                            selected: answers[questionIndex] == i,
                            onTap: () => _selectSwipe(questionIndex, i),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
            child: FilledButton.icon(
              onPressed: _confirmSubmit,
              icon: const Icon(Icons.send_outlined),
              label: Text(
                'Submit Test · ${answers.length}/${questions.length} answered',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFullPaper(BuildContext context) {
    return Scaffold(
      appBar: _appBar(widget.config.style.labelEn),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: questions.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [PrepColors.greenDark, PrepColors.green],
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.config.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${questions.length} questions · Scroll, answer, then submit',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            );
          }
          final questionIndex = index - 1;
          final item = questions[questionIndex];
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SmartText(
                      '${questionIndex + 1}. ${item.text}',
                      style: const TextStyle(
                        fontSize: 17,
                        height: 1.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (var i = 0; i < item.options.length; i++) ...[
                      _TestOption(
                        question: item,
                        optionIndex: i,
                        selected: answers[questionIndex] == i,
                        compact: true,
                        onTap: () => _select(questionIndex, i),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: FilledButton.icon(
          onPressed: _confirmSubmit,
          icon: const Icon(Icons.send_outlined),
          label: Text(
            'Submit Paper · ${answers.length}/${questions.length} answered',
          ),
        ),
      ),
    );
  }

  Widget _buildOmr(BuildContext context) {
    const navy = Color(0xFF1E3A8A);
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          children: [
            Row(
              children: [
                Text(
                  '${current + 1}/${questions.length}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Expanded(
                  child: Text(
                    'جوابی شیٹ',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  tooltip: 'Close test',
                  onPressed: _confirmExit,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Chip(
                avatar: const Icon(Icons.timer_outlined, size: 17),
                label: Text(
                  formatDuration(Duration(seconds: remainingSeconds)),
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: navy.withValues(alpha: 0.45)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const UrduText(
                    'صرف مشق کے لیے مواد — یہ کسی سرکاری ادارے کی آفیشل ایپ نہیں ہے۔',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Source: ${widget.config.subtitle}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: PrepColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SmartText(
              question.text,
              style: const TextStyle(
                fontSize: 22,
                height: 1.6,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < question.options.length; i++) ...[
              _OmrOption(
                key: Key('omr-option-$i'),
                label: optionLabel(i, urdu: true),
                text: question.options[i],
                selected: answers[current] == i,
                onTap: () => _select(current, i),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: PrepColors.border),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth > 620 ? 3 : 2;
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: questions.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisExtent: 34,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 4,
                    ),
                    itemBuilder: (context, questionIndex) {
                      return Row(
                        children: [
                          SizedBox(
                            width: 28,
                            child: Text(
                              '${questionIndex + 1}',
                              style: TextStyle(
                                fontWeight: questionIndex == current
                                    ? FontWeight.w900
                                    : FontWeight.w600,
                                color: questionIndex == current
                                    ? navy
                                    : PrepColors.muted,
                              ),
                            ),
                          ),
                          for (var option = 0; option < 4; option++)
                            InkWell(
                              key: Key('omr-bubble-$questionIndex-$option'),
                              onTap: () {
                                setState(() => current = questionIndex);
                                _select(questionIndex, option);
                              },
                              customBorder: const CircleBorder(),
                              child: Container(
                                width: 22,
                                height: 22,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: answers[questionIndex] == option
                                      ? navy
                                      : Colors.white,
                                  border: Border.all(
                                    color: answers[questionIndex] == option
                                        ? navy
                                        : const Color(0xFF94A3B8),
                                    width: 1.4,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: questions.length,
                separatorBuilder: (_, _) => const SizedBox(width: 7),
                itemBuilder: (context, index) {
                  final selected = index == current;
                  final answered = answers.containsKey(index);
                  return InkWell(
                    onTap: () => setState(() => current = index),
                    borderRadius: BorderRadius.circular(9),
                    child: Container(
                      width: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? PrepColors.amber
                            : answered
                            ? navy
                            : Colors.white,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: selected || answered
                              ? Colors.transparent
                              : PrepColors.border,
                        ),
                      ),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          color: selected
                              ? PrepColors.ink
                              : answered
                              ? Colors.white
                              : PrepColors.muted,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: const Key('omr-next'),
                    onPressed: isLast
                        ? _confirmSubmit
                        : () => setState(() => current++),
                    style: FilledButton.styleFrom(backgroundColor: navy),
                    child: Text(isLast ? 'جمع کریں' : 'اگلا'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    key: const Key('omr-previous'),
                    onPressed: current == 0
                        ? null
                        : () => setState(() => current--),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: navy,
                      side: const BorderSide(color: navy),
                    ),
                    child: const Text('پچھلا'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _select(int questionIndex, int optionIndex) {
    setState(() => answers[questionIndex] = optionIndex);
  }

  Future<void> _selectSwipe(int questionIndex, int optionIndex) async {
    _select(questionIndex, optionIndex);
    if (questionIndex >= questions.length - 1) return;
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (!mounted || current != questionIndex) return;
    await pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  Future<void> _showPalette() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Question Palette',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              const Text(
                'Green = answered · Amber = marked · White = untouched',
                style: TextStyle(color: PrepColors.muted),
              ),
              const SizedBox(height: 16),
              GridView.builder(
                shrinkWrap: true,
                itemCount: questions.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 6,
                  mainAxisSpacing: 9,
                  crossAxisSpacing: 9,
                ),
                itemBuilder: (context, index) {
                  final answered = answers.containsKey(index);
                  final isMarked = marked.contains(index);
                  return InkWell(
                    onTap: () {
                      setState(() => current = index);
                      Navigator.pop(context);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isMarked
                            ? PrepColors.amber
                            : answered
                            ? PrepColors.green
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: index == current
                              ? PrepColors.greenDark
                              : PrepColors.border,
                          width: index == current ? 2.4 : 1,
                        ),
                      ),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          color: answered && !isMarked
                              ? Colors.white
                              : PrepColors.ink,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmSubmit() async {
    final unanswered = questions.length - answers.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Submit test?'),
        content: Text(
          'Answered: ${answers.length}\n'
          'Unanswered: $unanswered\n'
          'Marked for review: ${marked.length}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep answering'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) _finish();
  }

  Future<void> _confirmExit() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave this test?'),
        content: const Text('Your answers in this test will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if ((confirmed ?? false) && mounted) Navigator.of(context).pop();
  }

  void _finish({bool autoSubmitted = false}) {
    if (submitted || !mounted) return;
    submitted = true;
    timer?.cancel();
    final navigator = Navigator.of(context);
    final elapsedSeconds = widget.config.duration.inSeconds - remainingSeconds;
    widget.controller.markStudied(questions.map((q) => q.id));
    navigator.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ResultsScreen(
          controller: widget.controller,
          config: widget.config,
          answers: Map<int, int>.from(answers),
          timeUsed: Duration(seconds: elapsedSeconds),
          onRetry: () {
            navigator.pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => TestScreen(
                  controller: widget.controller,
                  config: widget.config,
                ),
              ),
            );
          },
        ),
      ),
    );
    if (autoSubmitted) {
      // The results screen is the feedback; no extra dialog is needed.
    }
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.question});

  final PrepQuestion question;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: SmartText(
          question.text,
          style: const TextStyle(
            fontSize: 21,
            height: 1.55,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _TestOption extends StatelessWidget {
  const _TestOption({
    required this.question,
    required this.optionIndex,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final PrepQuestion question;
  final int optionIndex;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: EdgeInsets.all(compact ? 12 : 15),
        decoration: BoxDecoration(
          color: selected ? PrepColors.greenSoft : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? PrepColors.green : PrepColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: selected
                  ? PrepColors.green
                  : PrepColors.creamDark,
              foregroundColor: selected ? Colors.white : PrepColors.green,
              child: Text(
                optionLabel(optionIndex, urdu: question.isUrdu),
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SmartText(
                question.options[optionIndex],
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: PrepColors.green,
            ),
          ],
        ),
      ),
    );
  }
}

class _OmrOption extends StatelessWidget {
  const _OmrOption({
    super.key,
    required this.label,
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF1E3A8A);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? navy : const Color(0xFFCBD5E1),
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: UrduText(
                '$label · $text',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Container(
              width: 27,
              height: 27,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? navy : Colors.white,
                border: Border.all(color: navy, width: 1.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
