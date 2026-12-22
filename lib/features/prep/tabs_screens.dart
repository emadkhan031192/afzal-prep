import 'package:flutter/material.dart';

import 'account_screen.dart';
import 'content_screens.dart';
import 'models.dart';
import 'prep_controller.dart';
import 'results_screen.dart';
import 'syllabus_screen.dart';
import 'test_screens.dart';
import 'theme.dart';
import 'widgets.dart';

/// Opens a pin / upcoming-test link (paper, topic, post or category).
/// Unknown refs are ignored honestly (admin typo cannot crash the app).
void openPinLink(
  BuildContext context,
  PrepController c,
  String kind,
  String refId,
) {
  switch (kind) {
    case 'paper':
      final paper = c.data.paperById(refId);
      if (paper != null) openPaper(context, c, paper);
    case 'topic':
      final ref = c.data.topicRefById(refId);
      if (ref != null) openTopic(context, c, ref);
    case 'post':
      final found = c.data.postById(refId);
      if (found != null) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                PostPage(controller: c, department: found.$1, post: found.$2),
          ),
        );
      }
    case 'category':
      final subject = c.data.subjectById[refId];
      if (subject != null) openSubject(context, c, subject);
  }
}

/// Topic card for the Topics tab: category badge + colour, EN+UR name,
/// category, question count and studied progress bar. Tap opens the
/// Study/Test popup.
class TopicCard extends StatelessWidget {
  const TopicCard({super.key, required this.controller, required this.ref});
  final PrepController controller;
  final TopicRef ref;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final color = colorFromHex(ref.subject.colorHex);
    final progress = c.progressForTopic(ref.topic);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openTopic(context, c, ref),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  ref.subject.code,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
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
                      ref.topic.titleEn,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      ref.topic.titleUr,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: PrepColors.muted,
                      ),
                    ),
                    Text(
                      '${c.s.subjectName(ref.subject)} · '
                      '${c.s.questionsCount(ref.topic.questionCount)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: PrepColors.muted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress.clamp(0, 1),
                        minHeight: 6,
                        backgroundColor: PrepColors.creamDark,
                        color: color,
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

/// تلاش tab: global search over papers, posts, topics and questions
/// with type filters (plus service/department/year inside results).
class SearchTab extends StatefulWidget {
  const SearchTab({super.key, required this.controller});
  final PrepController controller;

  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  String query = '';
  String type = 'all';

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final types = <(String, String)>[
      ('all', c.s.filterAll),
      ('papers', c.s.pastPapersTab),
      ('posts', c.s.byPostTab),
      ('topics', c.s.topicsTab),
      ('questions', c.s.questions),
    ];
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            PrepHeader(controller: c, title: c.s.searchTab),
            const SizedBox(height: 10),
            DisclaimerStrip(controller: c),
            const SizedBox(height: 12),
            SearchField(
              key: const Key('search-tab-field'),
              hint: c.s.searchAllHint,
              onChanged: (v) => setState(() => query = v),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (value, label) in types)
                  ChoiceChip(
                    key: Key('search-type-$value'),
                    label: Text(
                      label,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: type == value ? Colors.white : PrepColors.ink,
                      ),
                    ),
                    selected: type == value,
                    selectedColor: PrepColors.greenBright,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: PrepColors.border),
                    showCheckmark: false,
                    onSelected: (_) => setState(() => type = value),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (query.trim().isEmpty)
              EmptyState(
                icon: Icons.search,
                title: c.s.searchTab,
                message: c.s.searchAllHint,
              )
            else
              SearchResults(controller: c, query: query, typeFilter: type),
          ],
        );
      },
    );
  }
}

/// میرا ریکارڈ tab: results history, accuracy, wrong-answer
/// re-practice, weak topics, resume test, studied counts, streak and
/// Saved questions/papers.
class ProgressTab extends StatelessWidget {
  const ProgressTab({super.key, required this.controller});
  final PrepController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final weak = c.weakTopics;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            PrepHeader(
              controller: c,
              title: c.s.progressTab,
              subtitle: c.s.progressSub,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _statCard(
                  c.s.accuracy,
                  c.results.isEmpty ? '—' : '${(c.accuracy * 100).round()}%',
                ),
                const SizedBox(width: 10),
                _statCard(c.s.studiedTotal, '${c.studiedQuestionIds.length}'),
                const SizedBox(width: 10),
                _statCard(c.s.streak, c.s.streakDays(c.streakDays)),
              ],
            ),
            if (c.inProgressTest != null) ...[
              const SizedBox(height: 12),
              Card(
                key: const Key('progress-resume-test'),
                color: PrepColors.goldSoft,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: PrepColors.navy,
                    child: Icon(Icons.play_arrow, color: Colors.white),
                  ),
                  title: Text(
                    '${c.s.pausedTest}: ${c.inProgressTest!.title}',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  subtitle: Text(
                    c.s.pausedSub(
                      c.inProgressTest!.answers.length,
                      c.inProgressTest!.questions.length,
                    ),
                  ),
                  trailing: Text(c.s.resumeTest),
                  onTap: () => startTest(
                    context,
                    c,
                    c.inProgressTest!.toConfig(),
                    resume: c.inProgressTest,
                  ),
                ),
              ),
            ],
            SectionTitle(text: c.s.wrongAnswers),
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: PrepColors.red,
                  child: Text(
                    '${c.wrongAnswers.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                title: Text(
                  c.s.wrongAnswers,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                subtitle: Text(c.s.wrongSub),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => WrongAnswersScreen(controller: c),
                  ),
                ),
              ),
            ),
            if (weak.isNotEmpty) ...[
              SectionTitle(text: c.s.weakTopics),
              for (final (ref, count) in weak)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(
                      Icons.trending_down,
                      color: PrepColors.red,
                    ),
                    title: Text(
                      c.s.topicName(ref.topic),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${c.s.subjectName(ref.subject)} · '
                      '${c.s.wrongAnswers}: $count',
                    ),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () => openTopic(context, c, ref),
                  ),
                ),
            ],
            SectionTitle(text: c.s.resultsHistory),
            if (c.results.isEmpty)
              Text(
                c.s.noResultsYet,
                style: const TextStyle(fontSize: 12.5, color: PrepColors.muted),
              )
            else
              for (final r in c.results)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: PrepColors.creamDark.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          r.title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${r.correct}/${r.total}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: PrepColors.green,
                        ),
                      ),
                    ],
                  ),
                ),
            SavedSection(controller: c),
          ],
        );
      },
    );
  }

  Widget _statCard(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: PrepColors.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: PrepColors.green,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: PrepColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Upcoming-test card used on Home (countdown to apply last date;
/// test date only when officially announced).
class UpcomingTestCard extends StatelessWidget {
  const UpcomingTestCard({
    super.key,
    required this.controller,
    required this.upcoming,
    this.compact = false,
  });
  final PrepController controller;
  final UpcomingTest upcoming;

  /// Small one-card Home version (v1.3.3): title + countdown only.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final days = upcoming.daysToApplyLastDate(DateTime.now());
    final testDays = upcoming.daysToTest(DateTime.now());
    if (compact) {
      return Card(
        key: Key('upcoming-${upcoming.id}'),
        margin: const EdgeInsets.only(bottom: 8),
        color: PrepColors.navy,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            if (upcoming.linkRefId.isNotEmpty) {
              openPinLink(context, c, upcoming.linkKind, upcoming.linkRefId);
            } else if (upcoming.syllabusId.isNotEmpty) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SyllabusScreen(controller: c),
                ),
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            child: Row(
              children: [
                const Icon(
                  Icons.event_outlined,
                  color: PrepColors.gold,
                  size: 20,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        upcoming.title(c.s.ur),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        [
                          if (upcoming.applyLastDate != null)
                            '${c.s.applyLastDate}: ${upcoming.applyLastDate}'
                                '${days == null ? '' : ' · ${c.s.daysLeft(days)}'}',
                          upcoming.testDate == null
                              ? c.s.testDateNotAnnounced
                              : c.s.testDate(upcoming.testDate!),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                if (upcoming.syllabusId.isNotEmpty)
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => SyllabusScreen(controller: c),
                      ),
                    ),
                    child: Text(
                      c.s.syllabus,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return Card(
      key: Key('upcoming-${upcoming.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      color: PrepColors.navy,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          if (upcoming.linkRefId.isNotEmpty) {
            openPinLink(context, c, upcoming.linkKind, upcoming.linkRefId);
          } else if (upcoming.syllabusId.isNotEmpty) {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => SyllabusScreen(controller: c)),
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                upcoming.title(c.s.ur),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              if (upcoming.applyLastDate != null)
                Text(
                  '${c.s.applyLastDate}: ${upcoming.applyLastDate}'
                  '${days == null ? '' : ' · ${c.s.daysLeft(days)}'}',
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              Text(
                upcoming.testDate == null
                    ? c.s.testDateNotAnnounced
                    : '${c.s.testDate(upcoming.testDate!)}'
                          '${testDays == null ? '' : ' · ${c.s.daysLeft(testDays)}'}',
                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
              if (upcoming.note(c.s.ur).isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  upcoming.note(c.s.ur),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    height: 1.55,
                  ),
                ),
              ],
              if (upcoming.syllabusId.isNotEmpty) ...[
                const SizedBox(height: 10),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white70),
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SyllabusScreen(controller: c),
                    ),
                  ),
                  child: Text(c.s.checkSyllabus),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
