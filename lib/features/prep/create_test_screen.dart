import 'package:flutter/material.dart';

import 'models.dart';
import 'prep_controller.dart';
import 'test_engine.dart';
import 'test_screens.dart';
import 'theme.dart';
import 'widgets.dart';

class CreateTestScreen extends StatefulWidget {
  const CreateTestScreen({
    super.key,
    required this.controller,
    required this.title,
    required this.subtitle,
    required this.initialPool,
    required this.sourceType,
    this.allowCustomSelection = false,
  });

  final PrepController controller;
  final String title;
  final String subtitle;
  final List<PrepQuestion> initialPool;
  final ContentSourceType sourceType;
  final bool allowCustomSelection;

  @override
  State<CreateTestScreen> createState() => _CreateTestScreenState();
}

class _CreateTestScreenState extends State<CreateTestScreen> {
  final Set<String> selectedSubjects = {};
  final Set<String> selectedTopics = {};
  int requestedCount = 25;
  TestStyle style = TestStyle.omr;

  List<PrepQuestion> get pool {
    if (!widget.allowCustomSelection) return widget.initialPool;
    return customTestPool(
      widget.controller.data,
      subjectIds: selectedSubjects,
      topicIds: selectedTopics,
    );
  }

  List<int> get countOptions {
    final options = <int>{
      for (final count in const [10, 25, 50, 100])
        if (count <= pool.length) count,
      if (pool.isNotEmpty) pool.length,
    }.toList()..sort();
    return options;
  }

  @override
  void initState() {
    super.initState();
    if (widget.allowCustomSelection) {
      selectedSubjects.addAll(
        widget.controller.data.subjects.map((subject) => subject.id),
      );
    }
    requestedCount = pool.length >= 25 ? 25 : pool.length;
  }

  @override
  Widget build(BuildContext context) {
    final currentPool = pool;
    final options = countOptions;
    if (options.isNotEmpty && !options.contains(requestedCount)) {
      requestedCount = options.last;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Create Test · ٹیسٹ بنائیں')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Container(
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
                  widget.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.subtitle,
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 12),
                Chip(
                  avatar: const Icon(Icons.quiz_outlined, size: 18),
                  label: Text('${currentPool.length} questions available'),
                ),
              ],
            ),
          ),
          if (widget.allowCustomSelection) ...[
            const SizedBox(height: 22),
            const SectionHeader(
              urdu: 'مضامین منتخب کریں',
              english: 'Choose subjects',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final subject in widget.controller.data.subjects)
                  FilterChip(
                    label: Text('${subject.code} · ${subject.nameUr}'),
                    selected: selectedSubjects.contains(subject.id),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          selectedSubjects.add(subject.id);
                        } else {
                          selectedSubjects.remove(subject.id);
                          selectedTopics.removeWhere(
                            (topicId) => subject.topics.any(
                              (topic) => topic.id == topicId,
                            ),
                          );
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 18),
            const SectionHeader(
              urdu: 'موضوعات (اختیاری)',
              english: 'Topics (optional — empty means all selected subjects)',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ref in widget.controller.data.allTopics.where(
                  (ref) => selectedSubjects.contains(ref.subject.id),
                ))
                  FilterChip(
                    label: Text(ref.topic.titleUr),
                    selected: selectedTopics.contains(ref.topic.id),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          selectedTopics.add(ref.topic.id);
                        } else {
                          selectedTopics.remove(ref.topic.id);
                        }
                      });
                    },
                  ),
              ],
            ),
          ],
          const SizedBox(height: 22),
          const SectionHeader(
            urdu: 'سوالات کی تعداد',
            english: 'Number of questions',
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final count in options)
                ChoiceChip(
                  label: Text('$count'),
                  selected: requestedCount == count,
                  onSelected: (_) => setState(() => requestedCount = count),
                ),
            ],
          ),
          const SizedBox(height: 22),
          const SectionHeader(
            urdu: 'ٹیسٹ کا انداز منتخب کریں',
            english: 'Which test style?',
          ),
          const SizedBox(height: 10),
          for (final item in TestStyle.values) ...[
            _StyleCard(
              style: item,
              selected: style == item,
              onTap: () => setState(() => style = item),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: currentPool.isEmpty ? null : _start,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Start Test · ٹیسٹ شروع کریں'),
          ),
          const SizedBox(height: 10),
          const Text(
            'Assessment rules: timer on, no hints, answers only after submit.',
            textAlign: TextAlign.center,
            style: TextStyle(color: PrepColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  void _start() {
    final questions = createTestQuestions(
      pool,
      requestedCount,
      seed: DateTime.now().millisecondsSinceEpoch,
    );
    final config = TestConfig(
      title: widget.title,
      subtitle: widget.subtitle,
      questions: questions,
      style: style,
      sourceType: widget.sourceType,
      duration: durationForQuestionCount(questions.length),
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            TestScreen(controller: widget.controller, config: config),
      ),
    );
  }
}

class _StyleCard extends StatelessWidget {
  const _StyleCard({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final TestStyle style;
  final bool selected;
  final VoidCallback onTap;

  IconData get icon => switch (style) {
    TestStyle.omr => Icons.grid_view_rounded,
    TestStyle.oneQuestion => Icons.timer_outlined,
    TestStyle.swipeCards => Icons.swipe_outlined,
    TestStyle.fullPaper => Icons.description_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? PrepColors.greenSoft : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? PrepColors.green : PrepColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: selected
                  ? PrepColors.green
                  : PrepColors.creamDark,
              foregroundColor: selected ? Colors.white : PrepColors.green,
              child: Icon(icon),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${style.labelUr} · ${style.labelEn}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    style.description,
                    style: const TextStyle(color: PrepColors.muted),
                  ),
                ],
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
