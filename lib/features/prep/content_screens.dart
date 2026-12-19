import 'package:flutter/material.dart';

import 'create_test_screen.dart';
import 'models.dart';
import 'practice_screen.dart';
import 'prep_controller.dart';
import 'theme.dart';
import 'widgets.dart';

void openTopic(BuildContext context, PrepController controller, TopicRef ref) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ContentScreen.topic(controller: controller, ref: ref),
    ),
  );
}

void openPaper(
  BuildContext context,
  PrepController controller,
  PrepPaper paper,
  ContentSourceType sourceType,
) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ContentScreen.paper(
        controller: controller,
        paper: paper,
        sourceType: sourceType,
      ),
    ),
  );
}

class TopicOutlineScreen extends StatelessWidget {
  const TopicOutlineScreen({
    super.key,
    required this.controller,
    required this.subject,
  });

  final PrepController controller;
  final PrepSubject subject;

  @override
  Widget build(BuildContext context) {
    final color = colorFromHex(subject.colorHex);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: Text('${subject.nameUr} · ${subject.nameEn}')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color, color.withValues(alpha: 0.76)],
                  ),
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subject.code,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            '${subject.nameUr} · ${subject.topics.length} topics · '
                            '${subject.questionCount} sample MCQs',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.menu_book_outlined,
                      color: Colors.white,
                      size: 42,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const SectionHeader(
                urdu: 'موضوعات',
                english: 'Topic outline — tap a topic to read all its MCQs',
              ),
              const SizedBox(height: 12),
              for (final topic in subject.topics) ...[
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    leading: SizedBox(
                      width: 48,
                      height: 48,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CircularProgressIndicator(
                            value: controller.progressForTopic(topic),
                            strokeWidth: 5,
                            color: color,
                            backgroundColor: PrepColors.creamDark,
                          ),
                          Text(
                            '${(controller.progressForTopic(topic) * 100).round()}%',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    title: Text(
                      '${topic.titleUr} · ${topic.titleEn}',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    subtitle: Text(
                      '${controller.studiedCountForTopic(topic)}/'
                      '${topic.questionIds.length} studied',
                    ),
                    trailing: ProgressPill(
                      done: controller.studiedCountForTopic(topic),
                      total: topic.questionIds.length,
                    ),
                    onTap: () => openTopic(
                      context,
                      controller,
                      TopicRef(subject: subject, topic: topic),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        );
      },
    );
  }
}

enum _ContentView { readAll, coverSheet }

class ContentScreen extends StatefulWidget {
  const ContentScreen({
    super.key,
    required this.controller,
    required this.title,
    required this.subtitle,
    required this.questions,
    required this.facts,
    required this.sourceLabel,
    required this.sourceType,
  });

  factory ContentScreen.topic({
    required PrepController controller,
    required TopicRef ref,
  }) {
    return ContentScreen(
      controller: controller,
      title: '${ref.topic.titleUr} · ${ref.topic.titleEn}',
      subtitle: '${ref.subject.nameEn} · ${ref.topic.questionIds.length} MCQs',
      questions: controller.data.questionsByIds(ref.topic.questionIds),
      facts: ref.topic.facts,
      sourceLabel: 'Sample topic data for testing',
      sourceType: ContentSourceType.topic,
    );
  }

  factory ContentScreen.paper({
    required PrepController controller,
    required PrepPaper paper,
    required ContentSourceType sourceType,
  }) {
    return ContentScreen(
      controller: controller,
      title: paper.title,
      subtitle: '${paper.service} · ${paper.post} · ${paper.year}',
      questions: controller.data.questionsByIds(paper.questionIds),
      facts: [
        'Service: ${paper.service}',
        'Post: ${paper.post}',
        'Year: ${paper.year}',
        'Questions: ${paper.questionIds.length}',
      ],
      sourceLabel: paper.sourceLabel,
      sourceType: sourceType,
    );
  }

  final PrepController controller;
  final String title;
  final String subtitle;
  final List<PrepQuestion> questions;
  final List<String> facts;
  final String sourceLabel;
  final ContentSourceType sourceType;

  @override
  State<ContentScreen> createState() => _ContentScreenState();
}

class _ContentScreenState extends State<ContentScreen> {
  _ContentView view = _ContentView.readAll;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final assessment = widget.controller.isAssessment;
        return Scaffold(
          appBar: AppBar(title: Text(widget.title)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [PrepColors.greenDark, PrepColors.green],
                  ),
                  borderRadius: BorderRadius.circular(26),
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
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Chip(
                          avatar: const Icon(Icons.quiz_outlined, size: 17),
                          label: Text('${widget.questions.length} MCQs'),
                        ),
                        Chip(
                          avatar: const Icon(Icons.source_outlined, size: 17),
                          label: Text(widget.sourceLabel),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (widget.facts.isNotEmpty) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionHeader(
                          urdu: 'حقائق',
                          english: 'Facts first',
                        ),
                        const SizedBox(height: 10),
                        for (final fact in widget.facts)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 3),
                                  child: Icon(
                                    Icons.check_circle,
                                    size: 18,
                                    color: PrepColors.green,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(child: SmartText(fact)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              SegmentedButton<_ContentView>(
                segments: const [
                  ButtonSegment(
                    value: _ContentView.readAll,
                    icon: Icon(Icons.menu_book_outlined),
                    label: Text('Read All'),
                  ),
                  ButtonSegment(
                    value: _ContentView.coverSheet,
                    icon: Icon(Icons.visibility_off_outlined),
                    label: Text('Cover Sheet'),
                  ),
                ],
                selected: {view},
                onSelectionChanged: (selection) {
                  setState(() => view = selection.first);
                },
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (!assessment) ...[
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: widget.questions.isEmpty
                            ? null
                            : () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => PracticeScreen(
                                      controller: widget.controller,
                                      title: widget.title,
                                      questions: widget.questions,
                                      sourceType: widget.sourceType,
                                    ),
                                  ),
                                );
                              },
                        icon: const Icon(Icons.school_outlined),
                        label: const Text('Practice'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: assessment
                        ? FilledButton.icon(
                            onPressed: _createTest,
                            icon: const Icon(Icons.timer_outlined),
                            label: const Text('Create Test'),
                          )
                        : OutlinedButton.icon(
                            onPressed: _createTest,
                            icon: const Icon(Icons.timer_outlined),
                            label: const Text('Create Test'),
                          ),
                  ),
                ],
              ),
              if (assessment) ...[
                const SizedBox(height: 10),
                const Text(
                  'Assessment mode: create a timed test from this content. '
                  'Switch to Preparation for practice and hints.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: PrepColors.muted, fontSize: 12),
                ),
              ],
              const SizedBox(height: 20),
              SectionHeader(
                urdu: view == _ContentView.readAll
                    ? 'تمام سوالات'
                    : 'جواب چھپے ہوئے ہیں',
                english: view == _ContentView.readAll
                    ? 'All questions — read them all'
                    : 'Tap each strip to reveal the answer',
                trailing: view == _ContentView.readAll
                    ? TextButton(
                        onPressed: () => widget.controller.markStudied(
                          widget.questions.map((q) => q.id),
                        ),
                        child: const Text('Mark read'),
                      )
                    : null,
              ),
              const SizedBox(height: 12),
              if (widget.questions.isEmpty)
                const EmptyState(
                  icon: Icons.quiz_outlined,
                  title: 'No sample questions yet',
                  message: 'Real data will replace the sample set later.',
                )
              else
                for (var i = 0; i < widget.questions.length; i++) ...[
                  if (view == _ContentView.readAll)
                    ReadAllQuestionCard(question: widget.questions[i], index: i)
                  else
                    CoverSheetQuestionCard(
                      question: widget.questions[i],
                      index: i,
                      onReveal: () => widget.controller.markStudied([
                        widget.questions[i].id,
                      ]),
                    ),
                  const SizedBox(height: 12),
                ],
              if (widget.questions.isNotEmpty) ...[
                const SizedBox(height: 4),
                FilledButton.icon(
                  onPressed: _createTest,
                  icon: const Icon(Icons.timer_outlined),
                  label: const Text(
                    'Create test from this · اس سے ٹیسٹ بنائیں',
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  void _createTest() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CreateTestScreen(
          controller: widget.controller,
          title: widget.title,
          subtitle: widget.subtitle,
          initialPool: widget.questions,
          sourceType: widget.sourceType,
        ),
      ),
    );
  }
}

class ServicePapersScreen extends StatelessWidget {
  const ServicePapersScreen({
    super.key,
    required this.controller,
    required this.service,
  });

  final PrepController controller;
  final String service;

  @override
  Widget build(BuildContext context) {
    final papers =
        controller.data.papers
            .where((paper) => paper.service == service)
            .toList()
          ..sort((a, b) => b.year.compareTo(a.year));
    return Scaffold(
      appBar: AppBar(title: Text('$service Past Papers')),
      body: papers.isEmpty
          ? const EmptyState(
              icon: Icons.folder_open_outlined,
              title: 'No sample papers yet',
              message:
                  'This service is in the design. Real papers will be added '
                  'when the data zip is processed.',
            )
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: papers.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisExtent: 205,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemBuilder: (context, index) {
                final paper = papers[index];
                return PaperCard(
                  paper: paper,
                  studiedCount: controller.studiedCountForPaper(paper),
                  onTap: () => openPaper(
                    context,
                    controller,
                    paper,
                    ContentSourceType.pastPaper,
                  ),
                );
              },
            ),
    );
  }
}

class PaperFinderScreen extends StatefulWidget {
  const PaperFinderScreen({super.key, required this.controller});

  final PrepController controller;

  @override
  State<PaperFinderScreen> createState() => _PaperFinderScreenState();
}

class _PaperFinderScreenState extends State<PaperFinderScreen> {
  String? service;
  String? post;
  int? year;

  List<PrepPaper> get papers => widget.controller.data.papers;
  List<String> get services =>
      papers.map((paper) => paper.service).toSet().toList()..sort();
  List<String> get posts =>
      papers
          .where((paper) => service == null || paper.service == service)
          .map((paper) => paper.post)
          .toSet()
          .toList()
        ..sort();
  List<int> get years =>
      papers
          .where(
            (paper) =>
                (service == null || paper.service == service) &&
                (post == null || paper.post == post),
          )
          .map((paper) => paper.year)
          .toSet()
          .toList()
        ..sort((a, b) => b.compareTo(a));
  List<PrepPaper> get results => papers.where((paper) {
    return (service == null || paper.service == service) &&
        (post == null || paper.post == post) &&
        (year == null || paper.year == year);
  }).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('3-Step Paper Finder')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          const SectionHeader(
            urdu: 'پرچہ تلاش کریں',
            english: 'Service → Post → Year',
          ),
          const SizedBox(height: 16),
          _FinderStep<String>(
            number: 1,
            title: 'Testing service',
            values: services,
            selected: service,
            label: (value) => value,
            onSelected: (value) {
              setState(() {
                service = value;
                post = null;
                year = null;
              });
            },
          ),
          const SizedBox(height: 14),
          _FinderStep<String>(
            number: 2,
            title: 'Post',
            values: posts,
            selected: post,
            label: (value) => value,
            onSelected: (value) {
              setState(() {
                post = value;
                year = null;
              });
            },
          ),
          const SizedBox(height: 14),
          _FinderStep<int>(
            number: 3,
            title: 'Year',
            values: years,
            selected: year,
            label: (value) => '$value',
            onSelected: (value) => setState(() => year = value),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: SectionHeader(
                  urdu: 'نتائج',
                  english: '${results.length} sample paper(s)',
                ),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    service = null;
                    post = null;
                    year = null;
                  });
                },
                child: const Text('Clear'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (results.isEmpty)
            const EmptyState(
              icon: Icons.search_off_outlined,
              title: 'No matching sample paper',
              message: 'Try another service, post, or year.',
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: results.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisExtent: 205,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemBuilder: (context, index) {
                final paper = results[index];
                return PaperCard(
                  paper: paper,
                  studiedCount: widget.controller.studiedCountForPaper(paper),
                  onTap: () => openPaper(
                    context,
                    widget.controller,
                    paper,
                    ContentSourceType.postPaper,
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _FinderStep<T> extends StatelessWidget {
  const _FinderStep({
    required this.number,
    required this.title,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  final int number;
  final String title;
  final List<T> values;
  final T? selected;
  final String Function(T value) label;
  final ValueChanged<T?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: PrepColors.green,
                  foregroundColor: Colors.white,
                  child: Text(
                    '$number',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: selected == null,
                  onSelected: (_) => onSelected(null),
                ),
                for (final value in values)
                  ChoiceChip(
                    label: Text(label(value)),
                    selected: selected == value,
                    onSelected: (_) => onSelected(value),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
