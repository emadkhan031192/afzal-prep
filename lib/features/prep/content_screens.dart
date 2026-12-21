import 'package:flutter/material.dart';

import 'calculators_screen.dart';
import 'models.dart';
import 'practice_screen.dart';
import 'prep_controller.dart';
import 'syllabus_screen.dart';
import 'test_engine.dart';
import 'theme.dart';
import 'widgets.dart';

/// Ensures [packId] is loaded, showing download progress when needed.
/// Returns true when questions are available.
Future<bool> ensurePackUi(
  BuildContext context,
  PrepController c,
  String packId,
) async {
  if (packId.isEmpty || c.data.loadedPackIds.contains(packId)) return true;
  final pack = c.data.packById[packId];
  final progress = ValueNotifier<double?>(null);
  var dialogShown = false;
  if (context.mounted && pack != null && !c.isPackDownloaded(packId)) {
    dialogShown = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        content: ValueListenableBuilder<double?>(
          valueListenable: progress,
          builder: (context, value, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(value: value),
              const SizedBox(height: 14),
              Text(
                '${c.s.downloading} ${pack.sizeLabel}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
  final ok = await c.ensurePack(packId, onProgress: (p) => progress.value = p);
  if (dialogShown && context.mounted) Navigator.of(context).pop();
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(c.s.downloadFailed)));
  }
  return ok;
}

/// Study / Test doors popup (user design 2026-12-21): opening a topic,
/// paper or set asks مطالعہ or ٹیسٹ first.
Future<void> showStudyTestDoors(
  BuildContext context,
  PrepController c, {
  required String title,
  required String subtitle,
  required String packId,
  required int questionCount,
  required List<PrepQuestion> Function() questions,
  required Widget Function() studyPage,
  required ContentSourceType sourceType,
}) async {
  final pack = c.data.packById[packId];
  final needsDownload =
      pack != null &&
      !c.isPackDownloaded(packId) &&
      !c.data.loadedPackIds.contains(packId);
  final choice = await showModalBottomSheet<String>(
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
              title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            Text(
              '$subtitle · ${c.s.questionsCount(questionCount)}'
              '${needsDownload ? ' · ${c.s.download} ${pack.sizeLabel}' : ''}',
              style: const TextStyle(fontSize: 12, color: PrepColors.muted),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _doorCard(
                    sheetContext,
                    icon: Icons.menu_book,
                    color: PrepColors.greenBright,
                    title: c.s.study,
                    subtitle: c.s.studySub,
                    onTap: () => Navigator.of(sheetContext).pop('study'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _doorCard(
                    sheetContext,
                    icon: Icons.timer_outlined,
                    color: PrepColors.navy,
                    title: c.s.test,
                    subtitle: c.s.testSub,
                    onTap: () => Navigator.of(sheetContext).pop('test'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  if (!await ensurePackUi(context, c, packId)) return;
  if (!context.mounted) return;
  if (choice == 'study') {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => studyPage()));
  } else {
    final pool = questions();
    final capped = pool.length > 100
        ? createTestQuestions(pool, 100, seed: title.hashCode)
        : pool;
    showMethodChooser(
      context,
      c,
      title: title,
      questions: capped,
      sourceType: sourceType,
    );
  }
}

Widget _doorCard(
  BuildContext context, {
  required IconData icon,
  required Color color,
  required String title,
  required String subtitle,
  required VoidCallback onTap,
}) {
  return InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.white, size: 30),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 11.5),
          ),
        ],
      ),
    ),
  );
}

void openTopic(BuildContext context, PrepController c, TopicRef ref) {
  c.setLastActivity(
    LastActivity(
      kind: 'topic',
      id: ref.topic.id,
      title: c.s.topicName(ref.topic),
      done: c.studiedCountForTopic(ref.topic),
      total: ref.topic.questionCount,
    ),
  );
  showStudyTestDoors(
    context,
    c,
    title: c.s.topicName(ref.topic),
    subtitle: c.s.subjectName(ref.subject),
    packId: ref.topic.packId,
    questionCount: ref.topic.questionCount,
    questions: () => c.data.questionsByIds(ref.topic.questionIds),
    studyPage: () => TopicPage(controller: c, ref: ref),
    sourceType: ContentSourceType.topic,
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
      total: paper.questionCount,
    ),
  );
  showStudyTestDoors(
    context,
    c,
    title: paper.title,
    subtitle: paper.sourceLabel.isEmpty ? paper.post : paper.sourceLabel,
    packId: paper.packId,
    questionCount: paper.questionCount,
    questions: () => c.data.questionsByIds(paper.questionIds),
    studyPage: () => PaperDetailScreen(controller: c, paper: paper),
    sourceType: ContentSourceType.pastPaper,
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
                            '${c.s.topicsCount(subject.topics.length)} · '
                            '${c.s.questionsCount(subject.questionCount)}',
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
                                        c.s.doneOf(done, topic.questionCount),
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
                            nextRef.topic.questionCount,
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

/// Shared Study paper sheet (user order 2026-12-21) for topic/paper/set:
/// scrolling sheet of question cards, tap to reveal the green answer,
/// tap again for تفصیل. سب دکھائیں / سب چھپائیں controls remain.
/// Question order is exactly as given (dated papers preserved).
class StudyQuestionList extends StatefulWidget {
  const StudyQuestionList({
    super.key,
    required this.controller,
    required this.questions,
  });
  final PrepController controller;
  final List<PrepQuestion> questions;

  @override
  State<StudyQuestionList> createState() => _StudyQuestionListState();
}

class _StudyQuestionListState extends State<StudyQuestionList> {
  final Set<String> revealed = {};
  final Set<String> detailShown = {};

  void _tapCard(PrepQuestion q) {
    setState(() {
      if (!revealed.contains(q.id)) {
        revealed.add(q.id);
        widget.controller.markStudied([q.id]);
      } else if (q.info.isNotEmpty) {
        if (!detailShown.remove(q.id)) detailShown.add(q.id);
      }
    });
  }

  void _tapDetail(PrepQuestion q) {
    setState(() {
      if (!detailShown.remove(q.id)) detailShown.add(q.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final questions = widget.questions;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                c.s.questions,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Text(
              c.s.seenOf(revealed.length, questions.length),
              style: const TextStyle(fontSize: 12, color: PrepColors.muted),
            ),
          ],
        ),
        Text(
          c.s.studyHint,
          style: const TextStyle(fontSize: 11.5, color: PrepColors.muted),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('study-hide-all'),
                onPressed: () => setState(() {
                  revealed.clear();
                  detailShown.clear();
                }),
                child: Text(c.s.hideAll),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                key: const Key('study-show-all'),
                onPressed: () => setState(() {
                  revealed.addAll(questions.map((q) => q.id));
                  c.markStudied(questions.map((q) => q.id));
                }),
                child: Text(c.s.showAll),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 12),
            itemCount: questions.length,
            itemBuilder: (context, i) {
              final q = questions[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: StudyQuestionCard(
                  controller: c,
                  question: q,
                  index: i,
                  total: questions.length,
                  revealed: revealed.contains(q.id),
                  detailShown: detailShown.contains(q.id),
                  onTap: () => _tapCard(q),
                  onDetailTap: () => _tapDetail(q),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Topic study page: facts only when real facts exist, else questions-first.
class TopicPage extends StatelessWidget {
  const TopicPage({super.key, required this.controller, required this.ref});
  final PrepController controller;
  final TopicRef ref;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final topic = ref.topic;
    final questions = c.data.questionsByIds(topic.questionIds);
    return Scaffold(
      body: SafeArea(
        child: AnimatedBuilder(
          animation: c,
          builder: (context, _) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Column(
                    children: [
                      PrepHeader(
                        controller: c,
                        title: c.s.topicName(topic),
                        subtitle: c.s.subjectName(ref.subject),
                        showToggle: false,
                        onBack: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(height: 8),
                      DisclaimerStrip(controller: c),
                      if (topic.facts.isNotEmpty) ...[
                        const SizedBox(height: 10),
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
                                Text(
                                  '${c.s.remember}: ${topic.facts.first}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    height: 1.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: StudyQuestionList(
                      controller: c,
                      questions: questions,
                    ),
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
                        questions: questions.length > 100
                            ? createTestQuestions(
                                questions,
                                100,
                                seed: topic.id.hashCode,
                              )
                            : questions,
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
}

/// Paper/set study page: paper-sheet study, share text, mock test.
class PaperDetailScreen extends StatelessWidget {
  const PaperDetailScreen({
    super.key,
    required this.controller,
    required this.paper,
  });
  final PrepController controller;
  final PrepPaper paper;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final questions = c.data.questionsByIds(paper.questionIds);
    return Scaffold(
      body: SafeArea(
        child: AnimatedBuilder(
          animation: c,
          builder: (context, _) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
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
                        [
                          if (paper.sourceLabel.isNotEmpty)
                            '${c.s.source}: ${paper.sourceLabel}',
                          if (paper.isSet) c.s.questionSet,
                          c.s.questionsCount(paper.questionCount),
                        ].join(' · '),
                        style: const TextStyle(
                          fontSize: 12,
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
                                questions: questions.length > 100
                                    ? createTestQuestions(
                                        questions,
                                        100,
                                        seed: paper.id.hashCode,
                                      )
                                    : questions,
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
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: StudyQuestionList(
                      controller: c,
                      questions: questions,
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

/// Department post page: Syllabus / sets+papers / Create test / age+merit.
class PostPage extends StatelessWidget {
  const PostPage({
    super.key,
    required this.controller,
    required this.department,
    required this.post,
  });
  final PrepController controller;
  final PrepDepartment department;
  final PrepPost post;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final sets = [...post.sets]
      ..sort((a, b) => (b.year ?? 0).compareTo(a.year ?? 0));
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            PrepHeader(
              controller: c,
              title: post.titleEn,
              subtitle: c.s.ur ? department.titleUr : department.titleEn,
              showToggle: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 10),
            DisclaimerStrip(controller: c),
            const SizedBox(height: 14),
            _door(
              icon: Icons.description_outlined,
              color: PrepColors.navy,
              title: c.s.checkSyllabus,
              subtitle: c.s.syllabusTextForm,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      SyllabusScreen(controller: c, postFilter: post.titleEn),
                ),
              ),
            ),
            _door(
              icon: Icons.quiz_outlined,
              color: PrepColors.greenBright,
              title: c.s.createTest,
              subtitle: c.s.questionsCount(post.questionCount),
              onTap: () async {
                if (!await ensurePackUi(context, c, department.packId)) {
                  return;
                }
                if (!context.mounted) return;
                final seen = <String>{};
                final questions = <PrepQuestion>[];
                for (final set in sets) {
                  for (final q in c.data.questionsByIds(set.questionIds)) {
                    if (seen.add(q.id)) questions.add(q);
                  }
                }
                showMethodChooser(
                  context,
                  c,
                  title: post.titleEn,
                  questions: questions.length > 100
                      ? createTestQuestions(
                          questions,
                          100,
                          seed: post.id.hashCode,
                        )
                      : questions,
                  sourceType: ContentSourceType.postPaper,
                );
              },
            ),
            _door(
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
            if (sets.isEmpty)
              Text(
                c.s.noResults,
                style: const TextStyle(color: PrepColors.muted, fontSize: 12.5),
              ),
            for (final set in sets) PaperRow(controller: c, paper: set),
          ],
        ),
      ),
    );
  }

  Widget _door({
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
              if (paper.service.isNotEmpty) ...[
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
              ],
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
                      [
                        if (paper.year != null) '${paper.year}',
                        if (paper.isSet) c.s.questionSet,
                        c.s.questionsCount(paper.questionCount),
                      ].join(' · '),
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

/// Filtered paper/set list with chips + load more (design p8).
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
    final papers =
        c.data.papers.where((p) {
          if (service != null && p.service != service) return false;
          if (year != null && p.year != year) return false;
          if (post != null && p.post != post) return false;
          return true;
        }).toList()..sort((a, b) {
          final byYear = (b.year ?? 0).compareTo(a.year ?? 0);
          return byYear != 0
              ? byYear
              : b.questionCount.compareTo(a.questionCount);
        });

    final services = c.data.services;
    final years = c.data.datedPapers.map((p) => p.year!).toSet().toList()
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

/// 3-step paper finder over dated papers (design p9).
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
    final dated = c.data.datedPapers;
    final services = dated.map((p) => p.service).toSet().toList()..sort();
    final posts = service == null
        ? const <String>[]
        : (dated
              .where((p) => p.service == service)
              .map((p) => p.post)
              .toSet()
              .toList()
            ..sort());
    final years = (service == null || post == null)
        ? const <PrepPaper>[]
        : (dated.where((p) => p.service == service && p.post == post).toList()
            ..sort((a, b) => (b.year ?? 0).compareTo(a.year ?? 0)));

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
                        '${p.year} · ${p.title}',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      subtitle: Text(c.s.questionsCount(p.questionCount)),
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

/// Global search: subjects/topics/departments/posts/papers + loaded
/// question text (starter + downloaded packs).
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
        .take(30)
        .toList();
    final departments = c.data.departments
        .where((d) => match(d.titleEn) || match(d.titleUr))
        .toList();
    final papers = c.data.papers
        .where(
          (p) =>
              match(p.title) ||
              match(p.post) ||
              match(p.service) ||
              (p.year != null && match('${p.year}')),
        )
        .take(30)
        .toList();
    final questions = c.data.questions
        .where((question) => match(question.text))
        .take(20)
        .toList();

    if (subjects.isEmpty &&
        topics.isEmpty &&
        departments.isEmpty &&
        papers.isEmpty &&
        questions.isEmpty) {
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
              subtitle: Text(
                '${c.s.topicsCount(s.topics.length)} · '
                '${c.s.questionsCount(s.questionCount)}',
              ),
              onTap: () => openSubject(context, c, s),
            ),
          ),
        for (final d in departments)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.apartment_outlined),
              title: Text(c.s.ur ? d.titleUr : d.titleEn),
              subtitle: Text(c.s.questionsCount(d.questionCount)),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      DepartmentScreen(controller: c, department: d),
                ),
              ),
            ),
          ),
        for (final r in topics)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.topic_outlined),
              title: Text(c.s.topicName(r.topic)),
              subtitle: Text(
                '${c.s.subjectName(r.subject)} · '
                '${c.s.questionsCount(r.topic.questionCount)}',
              ),
              onTap: () => openTopic(context, c, r),
            ),
          ),
        for (final p in papers) PaperRow(controller: c, paper: p),
        for (final question in questions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _SearchStudyCard(controller: c, question: question),
          ),
      ],
    );
  }
}

/// Department → posts list.
class DepartmentScreen extends StatelessWidget {
  const DepartmentScreen({
    super.key,
    required this.controller,
    required this.department,
  });
  final PrepController controller;
  final PrepDepartment department;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final posts = [...department.posts]
      ..sort((a, b) => b.questionCount.compareTo(a.questionCount));
    return Scaffold(
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          itemCount: posts.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Column(
                children: [
                  PrepHeader(
                    controller: c,
                    title: c.s.ur ? department.titleUr : department.titleEn,
                    subtitle: c.s.questionsCount(department.questionCount),
                    showToggle: false,
                    onBack: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(height: 10),
                  DisclaimerStrip(controller: c),
                  const SizedBox(height: 12),
                ],
              );
            }
            final post = posts[i - 1];
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  post.titleEn,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                subtitle: Text(
                  '${post.sets.length} · ${c.s.questionsCount(post.questionCount)}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PostPage(
                      controller: c,
                      department: department,
                      post: post,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Search-result question as a single Study paper-sheet card.
class _SearchStudyCard extends StatefulWidget {
  const _SearchStudyCard({required this.controller, required this.question});
  final PrepController controller;
  final PrepQuestion question;

  @override
  State<_SearchStudyCard> createState() => _SearchStudyCardState();
}

class _SearchStudyCardState extends State<_SearchStudyCard> {
  bool revealed = false;
  bool detailShown = false;

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    return StudyQuestionCard(
      controller: widget.controller,
      question: q,
      index: 0,
      total: 1,
      revealed: revealed,
      detailShown: detailShown,
      onTap: () => setState(() {
        if (!revealed) {
          revealed = true;
          widget.controller.markStudied([q.id]);
        } else if (q.info.isNotEmpty) {
          detailShown = !detailShown;
        }
      }),
      onDetailTap: () => setState(() => detailShown = !detailShown),
    );
  }
}
