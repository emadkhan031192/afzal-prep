import 'package:flutter/material.dart';

import 'calculators_screen.dart';
import 'models.dart';
import 'practice_screen.dart';
import 'prep_controller.dart';
import 'syllabus_screen.dart';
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
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(c.s.downloadFailed)));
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
    showMethodChooser(
      context,
      c,
      title: title,
      questions: questions(),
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

/// Direct Study door for compact paper cards (Past Papers v1.3.2).
Future<void> openPaperStudy(
  BuildContext context,
  PrepController c,
  PrepPaper paper,
) async {
  if (!await ensurePackUi(context, c, paper.packId)) return;
  if (!context.mounted) return;
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PaperDetailScreen(controller: c, paper: paper),
    ),
  );
}

/// Direct Test door for compact paper cards (Past Papers v1.3.2).
Future<void> openPaperTest(
  BuildContext context,
  PrepController c,
  PrepPaper paper,
) async {
  if (!await ensurePackUi(context, c, paper.packId)) return;
  if (!context.mounted) return;
  showMethodChooser(
    context,
    c,
    title: paper.displayTitle(c.s.ur),
    questions: c.data.questionsByIds(paper.questionIds),
    sourceType: ContentSourceType.pastPaper,
  );
}

void openPaper(BuildContext context, PrepController c, PrepPaper paper) {
  c.setLastActivity(
    LastActivity(
      kind: 'paper',
      id: paper.id,
      title: paper.displayTitle(c.s.ur),
      done: c.studiedCountForPaper(paper),
      total: paper.questionCount,
    ),
  );
  showStudyTestDoors(
    context,
    c,
    title: paper.displayTitle(c.s.ur),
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
                          onTap: () {
                            if (topic.subtopics.isEmpty) {
                              openTopic(
                                context,
                                c,
                                TopicRef(subject: subject, topic: topic),
                              );
                            } else {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => SubtopicOutlineScreen(
                                    controller: c,
                                    subject: subject,
                                    topic: topic,
                                  ),
                                ),
                              );
                            }
                          },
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
                                        topic.subtopics.isEmpty
                                            ? c.s.doneOf(
                                                done,
                                                topic.questionCount,
                                              )
                                            : '${c.s.subtopicsCount(topic.subtopics.length)} · ${c.s.doneOf(done, topic.questionCount)}',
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

/// Subject -> Topic -> Subtopics outline. Parent topic remains available
/// as "all topic questions"; subtopics open the same Study/Test doors.
class SubtopicOutlineScreen extends StatelessWidget {
  const SubtopicOutlineScreen({
    super.key,
    required this.controller,
    required this.subject,
    required this.topic,
  });
  final PrepController controller;
  final PrepSubject subject;
  final PrepTopic topic;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            PrepHeader(
              controller: c,
              title: c.s.topicName(topic),
              subtitle:
                  '${c.s.subjectName(subject)} · ${c.s.subtopicsCount(topic.subtopics.length)}',
              showToggle: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 10),
            DisclaimerStrip(controller: c),
            const SizedBox(height: 12),
            Card(
              color: PrepColors.greenSoft,
              child: ListTile(
                leading: const Icon(Icons.menu_book, color: PrepColors.green),
                title: Text(
                  c.s.allTopicQuestions,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                subtitle: Text(c.s.questionsCount(topic.questionCount)),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => openTopic(
                  context,
                  c,
                  TopicRef(subject: subject, topic: topic),
                ),
              ),
            ),
            SectionTitle(text: c.s.subtopics),
            for (final sub in topic.subtopics)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: ProgressRing(
                    progress: c.progressForTopic(sub),
                    size: 44,
                  ),
                  title: Text(
                    c.s.topicName(sub),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(c.s.questionsCount(sub.questionCount)),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => openTopic(
                    context,
                    c,
                    TopicRef(subject: subject, topic: sub),
                  ),
                ),
              ),
          ],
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
                              paper.displayTitle(c.s.ur),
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
                                title: paper.displayTitle(c.s.ur),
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
        b.writeln('   ${optionLetterFor(q, oi)} ${q.options[oi]}');
      }
      b.writeln('   ${c.s.answer}: ${q.correctAnswer}');
      b.writeln();
    }
    return b.toString();
  }
}

/// Offered-position page: papers/sets by name + year FIRST (newest first),
/// syllabus/age/aggregate/test tools below as a compact row.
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
      ..sort((a, b) {
        final byDate = (b.dateValue ?? DateTime(b.year ?? 0)).compareTo(
          a.dateValue ?? DateTime(a.year ?? 0),
        );
        return byDate != 0 ? byDate : a.title.compareTo(b.title);
      });
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            PrepHeader(
              controller: c,
              title: post.title(c.s.ur),
              subtitle:
                  '${c.s.ur ? department.titleUr : department.titleEn} · '
                  '${c.s.papersSetsCount(post.papersAndSets)} · '
                  '${c.s.questionsCount(post.questionCount)}',
              showToggle: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 10),
            DisclaimerStrip(controller: c),
            SectionTitle(text: c.s.papersAndSets),
            if (sets.isEmpty)
              Text(
                c.s.noResults,
                style: const TextStyle(color: PrepColors.muted, fontSize: 12.5),
              ),
            for (final set in sets) PaperRow(controller: c, paper: set),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _toolButton(
                  icon: Icons.description_outlined,
                  label: c.s.checkSyllabus,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SyllabusScreen(
                        controller: c,
                        postFilter: post.titleEn,
                      ),
                    ),
                  ),
                ),
                _toolButton(
                  icon: Icons.quiz_outlined,
                  label: c.s.createTest,
                  onTap: () async {
                    final packIds = sets.map((e) => e.packId).toSet();
                    for (final packId in packIds) {
                      if (!await ensurePackUi(context, c, packId)) return;
                      if (!context.mounted) return;
                    }
                    final seen = <String>{};
                    final questions = <PrepQuestion>[];
                    for (final set in sets) {
                      for (final q in c.data.questionsByIds(set.questionIds)) {
                        if (seen.add(q.id)) questions.add(q);
                      }
                    }
                    if (!context.mounted || questions.isEmpty) return;
                    showMethodChooser(
                      context,
                      c,
                      title: post.title(c.s.ur),
                      questions: questions,
                      sourceType: ContentSourceType.postPaper,
                    );
                  },
                ),
                _toolButton(
                  icon: Icons.calendar_month_outlined,
                  label: c.s.checkAgeForPost,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AgeCalculatorScreen(controller: c),
                    ),
                  ),
                ),
                _toolButton(
                  icon: Icons.calculate_outlined,
                  label: c.s.calcMerit,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => department.id == 'education'
                          ? TeachingCalculatorScreen(controller: c)
                          : KppscCalculatorScreen(controller: c),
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

  Widget _toolButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 17),
      label: Text(label, style: const TextStyle(fontSize: 12.5)),
      style: OutlinedButton.styleFrom(
        foregroundColor: PrepColors.navy,
        side: const BorderSide(color: PrepColors.navy),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

class PaperRow extends StatelessWidget {
  const PaperRow({
    super.key,
    required this.controller,
    required this.paper,
    this.showActions = false,
  });
  final PrepController controller;
  final PrepPaper paper;

  /// Compact Study/Test buttons on the card (Past Papers tab).
  final bool showActions;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final dateLabel = paper.dateValue == null
        ? (paper.year == null ? '' : '${paper.year}')
        : '${paper.dateValue!.day}/${paper.dateValue!.month}/'
              '${paper.dateValue!.year}';
    return Card(
      margin: const EdgeInsets.only(bottom: 7),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openPaper(context, c, paper),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      // Dated papers lead with the post name; sets
                      // keep their own professional title.
                      paper.post.isNotEmpty && !paper.isSet
                          ? paper.post
                          : paper.displayTitle(c.s.ur),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                  ),
                  if (paper.service.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: PrepColors.greenBright,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        paper.service,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                [
                  if (dateLabel.isNotEmpty) dateLabel,
                  if (paper.isSet) c.s.questionSet,
                  c.s.questionsCount(paper.questionCount),
                ].join(' · '),
                style: const TextStyle(fontSize: 11, color: PrepColors.muted),
              ),
              if (showActions) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: Key('paper-study-${paper.id}'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => openPaperStudy(context, c, paper),
                        icon: const Icon(Icons.menu_book, size: 15),
                        label: Text(
                          c.s.study,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        key: Key('paper-test-${paper.id}'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => openPaperTest(context, c, paper),
                        icon: const Icon(Icons.timer_outlined, size: 15),
                        label: Text(
                          c.s.test,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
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
    this.departmentId,
  });
  final PrepController controller;
  final String? service;
  final int? year;
  final String? post;
  final String? departmentId;

  @override
  State<FilteredPapersScreen> createState() => _FilteredPapersScreenState();
}

class _FilteredPapersScreenState extends State<FilteredPapersScreen> {
  String? service;
  int? year;
  String? post;
  String? departmentId;
  int visible = 20;

  @override
  void initState() {
    super.initState();
    service = widget.service;
    year = widget.year;
    post = widget.post;
    departmentId = widget.departmentId;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final papers =
        c.data.papers.where((p) {
          if (service != null && p.service != service) return false;
          if (year != null && p.year != year) return false;
          if (post != null && p.post != post) return false;
          if (departmentId != null && p.departmentId != departmentId) {
            return false;
          }
          return true;
        }).toList()..sort((a, b) {
          final byDate = (b.dateValue ?? DateTime(b.year ?? 0)).compareTo(
            a.dateValue ?? DateTime(a.year ?? 0),
          );
          return byDate != 0
              ? byDate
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
                _filterChip<String>(
                  label: c.s.department,
                  value: departmentId,
                  options: c.data.departments.map((d) => d.id).toList(),
                  display: (v) {
                    final d = c.data.departmentById(v);
                    return d == null ? v : (c.s.ur ? d.titleUr : d.titleEn);
                  },
                  onChanged: (v) => setState(() {
                    departmentId = v;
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
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: PrepColors.ink,
          ),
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
                    PrepChoiceChip(
                      label: s,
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
                          PrepChoiceChip(
                            label: p,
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

enum SearchScope { global, byPost }

/// Search with service/department/year filters. In By Post scope only
/// departments, offered positions and papers/sets appear — topics never
/// leak into By Post (user screenshot 2026-12-22).
class SearchResults extends StatefulWidget {
  const SearchResults({
    super.key,
    required this.controller,
    required this.query,
    this.scope = SearchScope.global,
    this.typeFilter = 'all',
  });
  final PrepController controller;
  final String query;
  final SearchScope scope;

  /// all | papers | posts | topics | questions (Search tab chips).
  final String typeFilter;

  @override
  State<SearchResults> createState() => _SearchResultsState();
}

class _SearchResultsState extends State<SearchResults> {
  String? service;
  String? departmentId;
  int? year;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final q = widget.query.trim().toLowerCase();
    bool match(String s) => s.toLowerCase().contains(q);
    final byPostOnly = widget.scope == SearchScope.byPost;
    bool show(String type) =>
        widget.typeFilter == 'all' || widget.typeFilter == type;
    final subjects = byPostOnly || !show('topics')
        ? const <PrepSubject>[]
        : c.data.subjects
              .where((s) => match(s.nameEn) || match(s.nameUr) || match(s.code))
              .toList();
    final topics = byPostOnly || !show('topics')
        ? const <TopicRef>[]
        : c.data.allTopics
              .where((r) => match(r.topic.titleEn) || match(r.topic.titleUr))
              .take(30)
              .toList();
    final departments =
        (!show('posts') ? const <PrepDepartment>[] : c.data.departments)
            .where(
              (d) =>
                  (match(d.titleEn) || match(d.titleUr)) &&
                  (departmentId == null || d.id == departmentId),
            )
            .toList();
    final positions = <(PrepDepartment, PrepPost)>[
      for (final d in c.data.departments)
        if (show('posts'))
          if (departmentId == null || d.id == departmentId)
            for (final post in d.posts)
              if ((match(post.titleEn) ||
                      (post.titleUr != null && match(post.titleUr!)) ||
                      match(d.titleEn) ||
                      match(d.titleUr)) &&
                  (service == null || post.services.contains(service)))
                (d, post),
    ].take(40).toList();
    final papers =
        (show('papers') ? c.data.papers : const <PrepPaper>[])
            .where(
              (p) =>
                  (match(p.title) ||
                      (p.titleUr != null && match(p.titleUr!)) ||
                      match(p.post) ||
                      match(p.service) ||
                      (p.year != null && match('${p.year}'))) &&
                  (service == null || p.service == service) &&
                  (departmentId == null || p.departmentId == departmentId) &&
                  (year == null || p.year == year),
            )
            .toList()
          ..sort(
            (a, b) => (b.dateValue ?? DateTime(b.year ?? 0)).compareTo(
              a.dateValue ?? DateTime(a.year ?? 0),
            ),
          );
    final questions = byPostOnly || !show('questions')
        ? const <PrepQuestion>[]
        : c.data.questions
              .where((question) => match(question.text))
              .take(20)
              .toList();
    final years = c.data.datedPapers.map((p) => p.year!).toSet().toList()
      ..sort((a, b) => b.compareTo(a));

    Widget filterChip<T>({
      required String label,
      required T? value,
      required List<T> options,
      required String Function(T) display,
      required ValueChanged<T?> onChanged,
    }) {
      return PopupMenuButton<T?>(
        onSelected: onChanged,
        itemBuilder: (context) => [
          PopupMenuItem<T?>(value: null, child: Text('${c.s.all} — $label')),
          for (final o in options)
            PopupMenuItem<T?>(value: o, child: Text(display(o))),
        ],
        child: Chip(
          label: Text(
            value == null ? '$label ▾' : '$label: ${display(value)} ✕',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: PrepColors.ink,
            ),
          ),
          backgroundColor: value == null ? Colors.white : PrepColors.greenSoft,
          side: const BorderSide(color: PrepColors.border),
        ),
      );
    }

    final empty =
        subjects.isEmpty &&
        topics.isEmpty &&
        departments.isEmpty &&
        positions.isEmpty &&
        papers.isEmpty &&
        questions.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            filterChip<String>(
              label: c.s.service,
              value: service,
              options: c.data.services,
              display: (v) => v,
              onChanged: (v) => setState(() => service = v),
            ),
            filterChip<String>(
              label: c.s.department,
              value: departmentId,
              options: c.data.departments.map((d) => d.id).toList(),
              display: (v) {
                final d = c.data.departmentById(v);
                return d == null ? v : (c.s.ur ? d.titleUr : d.titleEn);
              },
              onChanged: (v) => setState(() => departmentId = v),
            ),
            filterChip<int>(
              label: c.s.year,
              value: year,
              options: years,
              display: (v) => '$v',
              onChanged: (v) => setState(() => year = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (empty) EmptyState(icon: Icons.search_off, title: c.s.noResults),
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
        if (departments.isNotEmpty) SectionTitle(text: c.s.departments),
        for (final d in departments)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.apartment_outlined),
              title: Text(c.s.ur ? d.titleUr : d.titleEn),
              subtitle: Text(
                '${d.posts.length} ${c.s.post} · ${c.s.questionsCount(d.questionCount)}',
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      DepartmentScreen(controller: c, department: d),
                ),
              ),
            ),
          ),
        if (positions.isNotEmpty) SectionTitle(text: c.s.offeredPositions),
        for (final (dept, post) in positions)
          Card(
            key: Key('search-position-${post.id}'),
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.work_outline),
              title: Text(post.title(c.s.ur)),
              subtitle: Text(
                '${c.s.ur ? dept.titleUr : dept.titleEn} · '
                '${c.s.papersSetsCount(post.papersAndSets)} · '
                '${c.s.questionsCount(post.questionCount)}',
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      PostPage(controller: c, department: dept, post: post),
                ),
              ),
            ),
          ),
        if (topics.isNotEmpty) SectionTitle(text: c.s.topicsTab),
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
        if (papers.isNotEmpty) SectionTitle(text: c.s.papersAndSets),
        for (final p in papers.take(40)) PaperRow(controller: c, paper: p),
        for (final question in questions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _SearchStudyCard(controller: c, question: question),
          ),
      ],
    );
  }
}

/// Department -> offered positions only, then department practice sets
/// clearly separated below (never presented as positions).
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
      ..sort((a, b) {
        final byPapers = b.papersAndSets.compareTo(a.papersAndSets);
        return byPapers != 0
            ? byPapers
            : b.questionCount.compareTo(a.questionCount);
      });
    final practice = [...department.practiceSets]
      ..sort(
        (a, b) => (b.dateValue ?? DateTime(b.year ?? 0)).compareTo(
          a.dateValue ?? DateTime(a.year ?? 0),
        ),
      );
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            PrepHeader(
              controller: c,
              title: c.s.ur ? department.titleUr : department.titleEn,
              subtitle:
                  '${posts.length} ${c.s.post} · ${c.s.questionsCount(department.questionCount)}',
              showToggle: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 10),
            DisclaimerStrip(controller: c),
            SectionTitle(text: c.s.offeredPositions),
            if (posts.isEmpty)
              Text(
                c.s.noResults,
                style: const TextStyle(color: PrepColors.muted, fontSize: 12.5),
              ),
            for (final post in posts)
              Card(
                key: Key('position-${post.id}'),
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: PrepColors.navy,
                    child: Icon(
                      Icons.work_outline,
                      color: Colors.white,
                      size: 19,
                    ),
                  ),
                  title: Text(
                    post.title(c.s.ur),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    '${c.s.papersSetsCount(post.papersAndSets)} · '
                    '${c.s.questionsCount(post.questionCount)}'
                    '${post.services.isEmpty ? '' : ' · ${post.services.join(', ')}'}',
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
              ),
            if (practice.isNotEmpty) ...[
              SectionTitle(text: c.s.practiceSets),
              for (final set in practice) PaperRow(controller: c, paper: set),
            ],
          ],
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
