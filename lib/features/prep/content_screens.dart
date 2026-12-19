import 'package:flutter/material.dart';

import 'calculators_screen.dart';
import 'models.dart';
import 'practice_screen.dart';
import 'prep_controller.dart';
import 'syllabus_screen.dart';
import 'theme.dart';
import 'widgets.dart';

void openTopic(BuildContext context, PrepController c, TopicRef ref) {
  c.setLastActivity(
    LastActivity(
      kind: 'topic',
      id: ref.topic.id,
      title: c.s.topicName(ref.topic),
      done: c.studiedCountForTopic(ref.topic),
      total: ref.topic.questionIds.length,
    ),
  );
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => TopicPage(controller: c, ref: ref),
    ),
  );
}

void openSubject(BuildContext context, PrepController c, PrepSubject subject) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => TopicOutlineScreen(controller: c, subject: subject),
    ),
  );
}

void openPaper(BuildContext context, PrepController c, PrepPaper paper) {
  c.setLastActivity(
    LastActivity(
      kind: 'paper',
      id: paper.id,
      title: paper.title,
      done: c.studiedCountForPaper(paper),
      total: paper.questionIds.length,
    ),
  );
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PaperDetailScreen(controller: c, paper: paper),
    ),
  );
}

/// Topic outline with % rings (design p5).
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
    final c = controller;
    return Scaffold(
      body: SafeArea(
        child: AnimatedBuilder(
          animation: c,
          builder: (context, _) {
            TopicRef? nextRef;
            for (final topic in subject.topics) {
              if (c.progressForTopic(topic) < 1) {
                nextRef = TopicRef(subject: subject, topic: topic);
                break;
              }
            }
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Column(
                    children: [
                      PrepHeader(
                        controller: c,
                        title: c.s.subjectName(subject),
                        subtitle:
                            '${c.s.subjectName(subject)} · ${c.s.topicsCount(subject.topics.length)}',
                        onBack: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(height: 10),
                      DisclaimerStrip(controller: c),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    itemCount: subject.topics.length,
                    itemBuilder: (context, i) {
                      final topic = subject.topics[i];
                      final done = c.studiedCountForTopic(topic);
                      final progress = c.progressForTopic(topic);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => openTopic(
                            context,
                            c,
                            TopicRef(subject: subject, topic: topic),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                ProgressRing(progress: progress),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              c.s.topicName(topic),
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                          if (done == 0) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 1,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: PrepColors.gold,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                c.s.newBadge,
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      Text(
                                        c.s.doneOf(
                                          done,
                                          topic.questionIds.length,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: PrepColors.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_left,
                                  color: PrepColors.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (nextRef != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: PrepColors.navy,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: () => openTopic(context, c, nextRef!),
                        child: Text(
                          c.s.nextTopic(
                            c.s.topicName(nextRef.topic),
                            nextRef.topic.facts.length,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

enum _ViewMode { readAll, coverSheet }

/// Topic page: facts + یاد رکھیں + all MCQs, read-all / cover-sheet (p6).
class TopicPage extends StatefulWidget {
  const TopicPage({super.key, required this.controller, required this.ref});
  final PrepController controller;
  final TopicRef ref;

  @override
  State<TopicPage> createState() => _TopicPageState();
}

class _TopicPageState extends State<TopicPage> {
  _ViewMode mode = _ViewMode.readAll;
  final Set<String> seen = {};
  bool? forceRevealed;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final topic = widget.ref.topic;
    final questions = c.data.questionsByIds(topic.questionIds);
    return Scaffold(
      body: SafeArea(
        child: AnimatedBuilder(
          animation: c,
          builder: (context, _) {
            final learned = c.studiedCountForTopic(topic);
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Column(
                    children: [
                      PrepHeader(
                        controller: c,
                        title: c.s.topicName(topic),
                        subtitle: c.s.subjectName(widget.ref.subject),
                        showToggle: false,
                        onBack: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(height: 8),
                      DisclaimerStrip(controller: c),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    children: [
                      if (topic.facts.isNotEmpty) ...[
                        Text(
                          c.s.facts,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final fact in topic.facts)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Text(
                                      '💡 $fact',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        height: 1.6,
                                      ),
                                    ),
                                  ),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: PrepColors.navy,
                                      style: BorderStyle.solid,
                                    ),
                                  ),
                                  child: Text(
                                    '${c.s.remember}: ${topic.facts.first}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      height: 1.6,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Chip(
                            label: Text(
                              c.s.learnedOf(learned, topic.questionIds.length),
                            ),
                          ),
                        ),
                      ],
                      SectionTitle(
                        text: c.s.questions,
                        trailing: TextButton(
                          onPressed: () => setState(() {
                            mode = mode == _ViewMode.readAll
                                ? _ViewMode.coverSheet
                                : _ViewMode.readAll;
                          }),
                          child: Text(
                            mode == _ViewMode.readAll
                                ? c.s.coverSheetLink
                                : c.s.readAllLink,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ),
                      if (mode == _ViewMode.coverSheet)
                        _coverControls(questions.length),
                      for (var i = 0; i < questions.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: mode == _ViewMode.readAll
                              ? ReadAllQuestionCard(
                                  controller: c,
                                  question: questions[i],
                                  index: i,
                                  total: questions.length,
                                )
                              : CoverSheetQuestionCard(
                                  controller: c,
                                  question: questions[i],
                                  index: i,
                                  forceRevealed: forceRevealed,
                                  onReveal: () => setState(() {
                                    seen.add(questions[i].id);
                                    c.markStudied([questions[i].id]);
                                  }),
                                ),
                        ),
                      if (mode == _ViewMode.coverSheet)
                        Center(
                          child: Text(
                            c.s.seenOf(
                              forceRevealed == true
                                  ? questions.length
                                  : seen.length,
                              questions.length,
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              color: PrepColors.muted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: PrepColors.navy,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () => showMethodChooser(
                        context,
                        c,
                        title: c.s.topicName(topic),
                        questions: questions,
                        sourceType: ContentSourceType.topic,
                      ),
                      child: Text(c.s.topicQuiz),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _coverControls(int total) {
    final c = widget.controller;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => setState(() {
                forceRevealed = false;
                seen.clear();
              }),
              child: Text(c.s.hideAll),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              onPressed: () => setState(() => forceRevealed = true),
              child: Text(c.s.showAll),
            ),
          ),
        ],
      ),
    );
  }
}

/// Paper detail: read-all / cover-sheet, share text, mock test (p10, p11).
class PaperDetailScreen extends StatefulWidget {
  const PaperDetailScreen({
    super.key,
    required this.controller,
    required this.paper,
  });
  final PrepController controller;
  final PrepPaper paper;

  @override
  State<PaperDetailScreen> createState() => _PaperDetailScreenState();
}

class _PaperDetailScreenState extends State<PaperDetailScreen> {
  _ViewMode mode = _ViewMode.readAll;
  final Set<String> seen = {};
  bool? forceRevealed;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final paper = widget.paper;
    final questions = c.data.questionsByIds(paper.questionIds);
    return Scaffold(
      body: SafeArea(
        child: AnimatedBuilder(
          animation: c,
          builder: (context, _) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        paper.title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => c.toggleSavedPaper(paper.id),
                      icon: Icon(
                        c.isPaperSaved(paper.id)
                            ? Icons.bookmark
                            : Icons.bookmark_border,
                        color: PrepColors.gold,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                DisclaimerStrip(controller: c),
                const SizedBox(height: 6),
                Text(
                  '${c.s.source}: ${paper.sourceLabel} · ${paper.year}',
                  style: const TextStyle(fontSize: 12, color: PrepColors.muted),
                ),
                if (c.data.sampleData)
                  Text(
                    c.s.ur ? c.data.sampleNoticeUr : c.data.sampleNoticeEn,
                    style: const TextStyle(
                      fontSize: 11,
                      color: PrepColors.muted,
                    ),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: PrepColors.teal,
                        ),
                        onPressed: () => showMethodChooser(
                          context,
                          c,
                          title: paper.title,
                          questions: questions,
                          sourceType: ContentSourceType.pastPaper,
                        ),
                        child: Text(c.s.mockTestBtn),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => copyText(
                          context,
                          c,
                          _paperAsText(c, paper, questions),
                        ),
                        child: Text(c.s.shareText),
                      ),
                    ),
                  ],
                ),
                Center(
                  child: TextButton(
                    onPressed: () => setState(() {
                      mode = mode == _ViewMode.readAll
                          ? _ViewMode.coverSheet
                          : _ViewMode.readAll;
                    }),
                    child: Text(
                      mode == _ViewMode.readAll
                          ? c.s.coverSheetLink
                          : c.s.readAllLink,
                    ),
                  ),
                ),
                if (mode == _ViewMode.coverSheet)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() {
                              forceRevealed = false;
                              seen.clear();
                            }),
                            child: Text(c.s.hideAll),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () =>
                                setState(() => forceRevealed = true),
                            child: Text(c.s.showAll),
                          ),
                        ),
                      ],
                    ),
                  ),
                for (var i = 0; i < questions.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: mode == _ViewMode.readAll
                        ? ReadAllQuestionCard(
                            controller: c,
                            question: questions[i],
                            index: i,
                            total: questions.length,
                          )
                        : CoverSheetQuestionCard(
                            controller: c,
                            question: questions[i],
                            index: i,
                            forceRevealed: forceRevealed,
                            onReveal: () => setState(() {
                              seen.add(questions[i].id);
                              c.markStudied([questions[i].id]);
                            }),
                          ),
                  ),
                if (mode == _ViewMode.coverSheet)
                  Center(
                    child: Text(
                      c.s.seenOf(
                        forceRevealed == true ? questions.length : seen.length,
                        questions.length,
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        color: PrepColors.muted,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _paperAsText(
    PrepController c,
    PrepPaper paper,
    List<PrepQuestion> questions,
  ) {
    final b = StringBuffer()
      ..writeln(paper.title)
      ..writeln('${c.s.source}: ${paper.sourceLabel}')
      ..writeln(c.s.disclaimer)
      ..writeln();
    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      b.writeln('${i + 1}. ${q.text}');
      for (var oi = 0; oi < q.options.length; oi++) {
        b.writeln('   ${optionLetter(c, oi)} ${q.options[oi]}');
      }
      b.writeln('   ${c.s.answer}: ${q.correctAnswer}');
      b.writeln();
    }
    return b.toString();
  }
}

/// Post page: Syllabus / Papers / Create test / age + merit doors.
class PostPage extends StatelessWidget {
  const PostPage({
    super.key,
    required this.controller,
    required this.postType,
    required this.post,
  });
  final PrepController controller;
  final String postType;
  final String post;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final papers = c.data.papers.where((p) => p.post == post).toList()
      ..sort((a, b) => b.year.compareTo(a.year));
    final questions = <PrepQuestion>[];
    final seenIds = <String>{};
    for (final p in papers) {
      for (final q in c.data.questionsByIds(p.questionIds)) {
        if (seenIds.add(q.id)) questions.add(q);
      }
    }
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            PrepHeader(
              controller: c,
              title: post,
              subtitle: postType,
              showToggle: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 10),
            DisclaimerStrip(controller: c),
            const SizedBox(height: 14),
            _door(
              context,
              icon: Icons.description_outlined,
              color: PrepColors.navy,
              title: c.s.checkSyllabus,
              subtitle: c.s.syllabusTextForm,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      SyllabusScreen(controller: c, postFilter: post),
                ),
              ),
            ),
            _door(
              context,
              icon: Icons.quiz_outlined,
              color: PrepColors.greenBright,
              title: c.s.createTest,
              subtitle: c.s.questionsCount(questions.length),
              onTap: questions.isEmpty
                  ? null
                  : () => showMethodChooser(
                      context,
                      c,
                      title: post,
                      questions: questions,
                      sourceType: ContentSourceType.postPaper,
                    ),
            ),
            _door(
              context,
              icon: Icons.calendar_month_outlined,
              color: PrepColors.teal,
              title: c.s.checkAgeForPost,
              subtitle: c.s.ageSub,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AgeCalculatorScreen(controller: c),
                ),
              ),
            ),
            _door(
              context,
              icon: Icons.calculate_outlined,
              color: PrepColors.gold,
              title: c.s.calcMerit,
              subtitle: c.s.aggregateSub,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AggregateCalculatorScreen(controller: c),
                ),
              ),
            ),
            SectionTitle(text: c.s.recentPapers),
            if (papers.isEmpty)
              Text(
                c.s.noResults,
                style: const TextStyle(color: PrepColors.muted, fontSize: 12.5),
              ),
            for (final paper in papers) PaperRow(controller: c, paper: paper),
          ],
        ),
      ),
    );
  }

  Widget _door(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color,
          child: Icon(icon, color: Colors.white, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900),
        ),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.chevron_left),
        onTap: onTap,
      ),
    );
  }
}

class PaperRow extends StatelessWidget {
  const PaperRow({super.key, required this.controller, required this.paper});
  final PrepController controller;
  final PrepPaper paper;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openPaper(context, c, paper),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: PrepColors.greenBright,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  paper.service,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      paper.title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${paper.year} · ${c.s.questionsCount(paper.questionIds.length)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: PrepColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left, color: PrepColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Filtered paper list with chips + load more (design p8).
class FilteredPapersScreen extends StatefulWidget {
  const FilteredPapersScreen({
    super.key,
    required this.controller,
    this.service,
    this.year,
    this.post,
  });
  final PrepController controller;
  final String? service;
  final int? year;
  final String? post;

  @override
  State<FilteredPapersScreen> createState() => _FilteredPapersScreenState();
}

class _FilteredPapersScreenState extends State<FilteredPapersScreen> {
  String? service;
  int? year;
  String? post;
  String? subjectId;
  int visible = 20;

  @override
  void initState() {
    super.initState();
    service = widget.service;
    year = widget.year;
    post = widget.post;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    var papers = c.data.papers.where((p) {
      if (service != null && p.service != service) return false;
      if (year != null && p.year != year) return false;
      if (post != null && p.post != post) return false;
      if (subjectId != null) {
        final has = c.data
            .questionsByIds(p.questionIds)
            .any((q) => q.subjectId == subjectId);
        if (!has) return false;
      }
      return true;
    }).toList()..sort((a, b) => b.year.compareTo(a.year));

    final services = c.data.services;
    final years = c.data.papers.map((p) => p.year).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    final posts = c.data.papers.map((p) => p.post).toSet().toList()..sort();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            PrepHeader(
              controller: c,
              title: c.s.pastPapersTab,
              showToggle: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 10),
            DisclaimerStrip(controller: c),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _filterChip<String>(
                  label: c.s.service,
                  value: service,
                  options: services,
                  display: (v) => v,
                  onChanged: (v) => setState(() {
                    service = v;
                    visible = 20;
                  }),
                ),
                _filterChip<int>(
                  label: c.s.year,
                  value: year,
                  options: years,
                  display: (v) => '$v',
                  onChanged: (v) => setState(() {
                    year = v;
                    visible = 20;
                  }),
                ),
                _filterChip<String>(
                  label: c.s.post,
                  value: post,
                  options: posts,
                  display: (v) => v,
                  onChanged: (v) => setState(() {
                    post = v;
                    visible = 20;
                  }),
                ),
                _filterChip<String>(
                  label: c.s.subject,
                  value: subjectId,
                  options: c.data.subjects.map((s) => s.id).toList(),
                  display: (v) => c.s.subjectName(c.data.subjectById[v]!),
                  onChanged: (v) => setState(() {
                    subjectId = v;
                    visible = 20;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (papers.isEmpty)
              EmptyState(icon: Icons.search_off, title: c.s.noResults),
            for (final paper in papers.take(visible))
              PaperRow(controller: c, paper: paper),
            if (papers.length > visible)
              OutlinedButton(
                onPressed: () => setState(() => visible += 20),
                child: Text(c.s.showMore20),
              ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip<T>({
    required String label,
    required T? value,
    required List<T> options,
    required String Function(T) display,
    required ValueChanged<T?> onChanged,
  }) {
    return PopupMenuButton<T?>(
      onSelected: onChanged,
      itemBuilder: (context) => [
        PopupMenuItem<T?>(value: null, child: Text('— $label —')),
        for (final o in options)
          PopupMenuItem<T?>(value: o, child: Text(display(o))),
      ],
      child: Chip(
        label: Text(
          value == null ? '$label ▾' : '$label: ${display(value)} ✕',
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        backgroundColor: value == null ? Colors.white : PrepColors.greenSoft,
      ),
    );
  }
}

/// 3-step paper finder (design p9).
class PaperFinderScreen extends StatefulWidget {
  const PaperFinderScreen({super.key, required this.controller});
  final PrepController controller;

  @override
  State<PaperFinderScreen> createState() => _PaperFinderScreenState();
}

class _PaperFinderScreenState extends State<PaperFinderScreen> {
  String? service;
  String? post;
  PrepPaper? paper;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final services = c.data.services;
    final posts = service == null
        ? const <String>[]
        : c.data.papers
              .where((p) => p.service == service)
              .map((p) => p.post)
              .toSet()
              .toList();
    final years = (service == null || post == null)
        ? const <PrepPaper>[]
        : (c.data.papers
              .where((p) => p.service == service && p.post == post)
              .toList()
            ..sort((a, b) => b.year.compareTo(a.year)));

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    c.s.findPaper,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            DisclaimerStrip(controller: c),
            const SizedBox(height: 16),
            _stepCard(
              number: 1,
              title: c.s.service,
              done: service != null,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in services)
                    ChoiceChip(
                      label: Text(s),
                      selected: service == s,
                      onSelected: (_) => setState(() {
                        service = s;
                        post = null;
                        paper = null;
                      }),
                    ),
                ],
              ),
            ),
            _stepCard(
              number: 2,
              title: c.s.choosePost,
              done: post != null,
              child: posts.isEmpty
                  ? const SizedBox.shrink()
                  : Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final p in posts)
                          ChoiceChip(
                            label: Text(p),
                            selected: post == p,
                            onSelected: (_) => setState(() {
                              post = p;
                              paper = null;
                            }),
                          ),
                      ],
                    ),
            ),
            _stepCard(
              number: 3,
              title: c.s.chooseYear,
              done: paper != null,
              child: Column(
                children: [
                  for (final p in years)
                    ListTile(
                      dense: true,
                      leading: Icon(
                        paper?.id == p.id
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: paper?.id == p.id
                            ? PrepColors.navy
                            : PrepColors.muted,
                      ),
                      title: Text(
                        '${p.year}',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      subtitle: Text(c.s.questionsCount(p.questionIds.length)),
                      onTap: () => setState(() => paper = p),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: PrepColors.navy),
              onPressed: paper == null
                  ? null
                  : () => openPaper(context, c, paper!),
              child: Text(c.s.openPaper),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepCard({
    required int number,
    required String title,
    required bool done,
    required Widget child,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: done
                      ? PrepColors.greenBright
                      : PrepColors.navy,
                  child: done
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : Text(
                          '$number',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                        ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$number · $title',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

/// Global search results (kept from v1): subjects/topics/posts/papers.
class SearchResults extends StatelessWidget {
  const SearchResults({
    super.key,
    required this.controller,
    required this.query,
  });
  final PrepController controller;
  final String query;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final q = query.trim().toLowerCase();
    bool match(String s) => s.toLowerCase().contains(q);
    final subjects = c.data.subjects
        .where((s) => match(s.nameEn) || match(s.nameUr) || match(s.code))
        .toList();
    final topics = c.data.allTopics
        .where((r) => match(r.topic.titleEn) || match(r.topic.titleUr))
        .toList();
    final papers = c.data.papers
        .where(
          (p) =>
              match(p.title) ||
              match(p.post) ||
              match(p.service) ||
              match('${p.year}'),
        )
        .toList();

    if (subjects.isEmpty && topics.isEmpty && papers.isEmpty) {
      return EmptyState(icon: Icons.search_off, title: c.s.noResults);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in subjects)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: colorFromHex(s.colorHex),
                child: Text(
                  s.code.substring(0, s.code.length > 2 ? 2 : s.code.length),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              title: Text(c.s.subjectName(s)),
              subtitle: Text(c.s.topicsCount(s.topics.length)),
              onTap: () => openSubject(context, c, s),
            ),
          ),
        for (final r in topics)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.topic_outlined),
              title: Text(c.s.topicName(r.topic)),
              subtitle: Text(c.s.subjectName(r.subject)),
              onTap: () => openTopic(context, c, r),
            ),
          ),
        for (final p in papers) PaperRow(controller: c, paper: p),
      ],
    );
  }
}
