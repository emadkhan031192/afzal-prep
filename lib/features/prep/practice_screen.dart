import 'package:flutter/material.dart';

import 'create_test_screen.dart';
import 'models.dart';
import 'prep_controller.dart';
import 'theme.dart';
import 'widgets.dart';

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({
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
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  int index = 0;
  int? selected;
  int attempts = 0;
  bool revealed = false;
  bool finished = false;
  int firstTryCorrect = 0;
  final Set<int> wrongOptions = {};

  PrepQuestion get question => widget.questions[index];
  bool get isLast => index == widget.questions.length - 1;

  @override
  Widget build(BuildContext context) {
    if (widget.questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: const EmptyState(
          icon: Icons.quiz_outlined,
          title: 'No questions yet',
          message: 'Sample data for this section will be added later.',
        ),
      );
    }
    if (finished) return _summary(context);

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: Text('${widget.title} · Practice'),
            actions: [
              IconButton(
                tooltip: widget.controller.isSaved(question.id)
                    ? 'Remove from saved'
                    : 'Save for revision',
                onPressed: () => widget.controller.toggleSaved(question.id),
                icon: Icon(
                  widget.controller.isSaved(question.id)
                      ? Icons.bookmark
                      : Icons.bookmark_border,
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Row(
                children: [
                  Text(
                    '${index + 1} / ${widget.questions.length}',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: (index + 1) / widget.questions.length,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(999),
                      color: PrepColors.green,
                      backgroundColor: PrepColors.creamDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lightbulb_outline,
                        color: PrepColors.amber,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Hints · اشارے',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      Switch(
                        value: widget.controller.hintsEnabled,
                        onChanged: widget.controller.setHintsEnabled,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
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
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < question.options.length; i++) ...[
                _PracticeOption(
                  label: optionLabel(i, urdu: question.isUrdu),
                  text: question.options[i],
                  state: _optionState(i),
                  onTap: revealed || wrongOptions.contains(i)
                      ? null
                      : () => _choose(i),
                ),
                const SizedBox(height: 10),
              ],
              if (revealed) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: selected == question.correctIndex
                        ? PrepColors.greenSoft
                        : PrepColors.amberSoft,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: selected == question.correctIndex
                          ? PrepColors.green
                          : PrepColors.amber,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SmartText(
                        selected == question.correctIndex
                            ? (question.isUrdu ? 'درست جواب!' : 'Correct!')
                            : (question.isUrdu
                                  ? 'درست جواب: ${question.correctAnswer}'
                                  : 'Correct answer: ${question.correctAnswer}'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      if (question.explanation.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        SmartText(question.explanation),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _next,
                  icon: Icon(
                    isLast ? Icons.flag_outlined : Icons.arrow_forward,
                  ),
                  label: Text(isLast ? 'Finish · ختم کریں' : 'Next · اگلا'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  _OptionState _optionState(int optionIndex) {
    if (revealed && optionIndex == question.correctIndex) {
      return _OptionState.correct;
    }
    if (wrongOptions.contains(optionIndex) ||
        (revealed && selected == optionIndex)) {
      return _OptionState.wrong;
    }
    if (selected == optionIndex) return _OptionState.selected;
    return _OptionState.normal;
  }

  Future<void> _choose(int optionIndex) async {
    setState(() => selected = optionIndex);
    if (optionIndex == question.correctIndex) {
      if (attempts == 0) firstTryCorrect++;
      setState(() => revealed = true);
      await widget.controller.markStudied([question.id]);
      return;
    }

    attempts++;
    setState(() => wrongOptions.add(optionIndex));

    if (!widget.controller.hintsEnabled || attempts >= 2) {
      setState(() => revealed = true);
      await widget.controller.markStudied([question.id]);
      return;
    }

    final showAnswer = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(
          Icons.lightbulb_outline,
          color: PrepColors.amber,
          size: 36,
        ),
        title: const Text('Hint · اشارہ'),
        content: SmartText(question.hint),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Show answer'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (showAnswer ?? false) {
      setState(() => revealed = true);
      await widget.controller.markStudied([question.id]);
    } else {
      setState(() => selected = null);
    }
  }

  void _next() {
    if (isLast) {
      setState(() => finished = true);
      return;
    }
    setState(() {
      index++;
      selected = null;
      attempts = 0;
      revealed = false;
      wrongOptions.clear();
    });
  }

  Widget _summary(BuildContext context) {
    final total = widget.questions.length;
    final percent = total == 0 ? 0 : (firstTryCorrect / total * 100).round();
    final savedInSet = widget.questions
        .where((q) => widget.controller.isSaved(q.id))
        .length;
    return Scaffold(
      appBar: AppBar(title: Text('${widget.title} · Summary')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [PrepColors.greenDark, PrepColors.green],
              ),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.celebration_outlined,
                  color: Colors.white,
                  size: 44,
                ),
                const SizedBox(height: 12),
                Text(
                  '$firstTryCorrect / $total',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 42,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'Correct on first try · $percent%',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  _SummaryRow(label: 'Questions studied', value: '$total'),
                  _SummaryRow(
                    label: 'Marked for revision',
                    value: '$savedInSet',
                  ),
                  _SummaryRow(
                    label: 'Hints',
                    value: widget.controller.hintsEnabled ? 'ON' : 'OFF',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CreateTestScreen(
                    controller: widget.controller,
                    title: widget.title,
                    subtitle: 'Create a test from this practice set',
                    initialPool: widget.questions,
                    sourceType: widget.sourceType,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.timer_outlined),
            label: const Text('Create test from this'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done · مکمل'),
          ),
        ],
      ),
    );
  }
}

enum _OptionState { normal, selected, correct, wrong }

class _PracticeOption extends StatelessWidget {
  const _PracticeOption({
    required this.label,
    required this.text,
    required this.state,
    required this.onTap,
  });

  final String label;
  final String text;
  final _OptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (background, border, icon) = switch (state) {
      _OptionState.correct => (
        PrepColors.greenSoft,
        PrepColors.green,
        Icons.check_circle,
      ),
      _OptionState.wrong => (PrepColors.redSoft, PrepColors.red, Icons.cancel),
      _OptionState.selected => (
        PrepColors.amberSoft,
        PrepColors.amber,
        Icons.radio_button_checked,
      ),
      _OptionState.normal => (
        Colors.white,
        PrepColors.border,
        Icons.radio_button_unchecked,
      ),
    };
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: border,
            width: state == _OptionState.normal ? 1 : 2,
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: Colors.white,
              foregroundColor: PrepColors.green,
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SmartText(
                text,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(icon, color: border),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}
