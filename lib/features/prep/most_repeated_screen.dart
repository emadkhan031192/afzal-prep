import 'package:flutter/material.dart';

import 'content_screens.dart';
import 'models.dart';
import 'prep_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// Most Repeated MCQs: tab 1 (v1.3.3) top 1000 unique questions
/// ranked by how many arranged collections each appears in; tab 2
/// (v1.3.4) Subject-wise Sets — tiles from the subject most-repeated
/// source files (1000 English, Islamiat, …), honest counts.
class MostRepeatedScreen extends StatefulWidget {
  const MostRepeatedScreen({super.key, required this.controller});
  final PrepController controller;

  @override
  State<MostRepeatedScreen> createState() => _MostRepeatedScreenState();
}

class _MostRepeatedScreenState extends State<MostRepeatedScreen> {
  String? subjectId;
  int visible = 50;
  int tab = 0; // 0 = frequency, 1 = subject-wise sets

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final all = c.data.mostRepeated;
    final counts = <String, int>{};
    for (final item in all) {
      counts[item.question.subjectId] =
          (counts[item.question.subjectId] ?? 0) + 1;
    }
    final subjectIds = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    final filtered = subjectId == null
        ? all
        : all.where((i) => i.question.subjectId == subjectId).toList();
    final questions = filtered.map((i) => i.question).toList();
    final title = subjectId == null
        ? c.s.mostRepeated
        : '${c.s.mostRepeated} · ${_subjectName(c, subjectId!)}';

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
          children: [
            PrepHeader(
              controller: c,
              title: c.s.mostRepeated,
              subtitle: c.s.mostRepeatedSub(
                all.length,
                c.data.mostRepeatedCollections,
              ),
              showToggle: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 8),
            DisclaimerStrip(controller: c),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: PrepChoiceChip(
                    key: const Key('most-repeated-tab-frequency'),
                    label: c.s.mostRepeatedTabFrequency,
                    selected: tab == 0,
                    onSelected: (_) => setState(() => tab = 0),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrepChoiceChip(
                    key: const Key('most-repeated-tab-subjects'),
                    label: c.s.mostRepeatedTabSubjects,
                    selected: tab == 1,
                    onSelected: (_) => setState(() => tab = 1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (tab == 1) _subjectTiles(c),
            if (tab == 0) ...[
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _chip(
                      c.s.allSyllabus,
                      subjectId == null,
                      () => setState(() {
                        subjectId = null;
                        visible = 50;
                      }),
                    ),
                    for (final id in subjectIds)
                      _chip(
                        '${_subjectName(c, id)} (${counts[id]})',
                        subjectId == id,
                        () => setState(() {
                          subjectId = id;
                          visible = 50;
                        }),
                        key: Key('most-repeated-filter-$id'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('most-repeated-study'),
                      style: FilledButton.styleFrom(
                        backgroundColor: PrepColors.greenBright,
                      ),
                      onPressed: questions.isEmpty
                          ? null
                          : () => showStudyTestDoors(
                              context,
                              c,
                              title: title,
                              subtitle: c.s.mostRepeated,
                              packId: '',
                              questionCount: questions.length,
                              questions: () => questions,
                              studyPage: () => _MostRepeatedStudyPage(
                                controller: c,
                                title: title,
                                questions: questions,
                              ),
                              sourceType: ContentSourceType.topic,
                            ),
                      icon: const Icon(Icons.menu_book, size: 17),
                      label: Text(c.s.study),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('most-repeated-test'),
                      style: FilledButton.styleFrom(
                        backgroundColor: PrepColors.navy,
                      ),
                      onPressed: questions.isEmpty
                          ? null
                          : () => showStudyTestDoors(
                              context,
                              c,
                              title: title,
                              subtitle: c.s.mostRepeated,
                              packId: '',
                              questionCount: questions.length,
                              questions: () => questions,
                              studyPage: () => _MostRepeatedStudyPage(
                                controller: c,
                                title: title,
                                questions: questions,
                              ),
                              sourceType: ContentSourceType.topic,
                            ),
                      icon: const Icon(Icons.timer_outlined, size: 17),
                      label: Text(c.s.test),
                    ),
                  ),
                ],
              ),
              SectionTitle(text: '${c.s.questions} · ${filtered.length}'),
              if (filtered.isEmpty)
                EmptyState(icon: Icons.search_off, title: c.s.noResults),
              for (var i = 0; i < filtered.take(visible).length; i++)
                _card(c, filtered[i], i),
              if (filtered.length > visible)
                OutlinedButton(
                  onPressed: () => setState(() => visible += 50),
                  child: Text(c.s.showMore20),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _subjectTiles(PrepController c) {
    final sets = c.data.mostRepeatedSubjectSets;
    if (sets.isEmpty) {
      return EmptyState(icon: Icons.search_off, title: c.s.noResults);
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 108,
      ),
      itemCount: sets.length,
      itemBuilder: (context, i) {
        final set = sets[i];
        final (icon, colors) = subjectSetStyle(set.subjectId);
        final subject = c.data.subjectById[set.subjectId];
        final name = subject == null
            ? set.title(c.s.ur)
            : c.s.subjectName(subject);
        return InkWell(
          key: Key('subject-repeated-tile-${set.subjectId}'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SubjectRepeatedSetScreen(controller: c, set: set),
            ),
          ),
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: colors),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: Colors.white, size: 24),
                const Spacer(),
                Text(
                  '${set.questions.length} $name',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    height: 1.2,
                  ),
                ),
                Text(
                  c.s.mostRepeated,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _subjectName(PrepController c, String id) {
    final subject = c.data.subjectById[id];
    return subject == null ? id : c.s.subjectName(subject);
  }

  Widget _chip(String label, bool selected, VoidCallback onTap, {Key? key}) {
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: ChoiceChip(
        key: key,
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : PrepColors.ink,
          ),
        ),
        selected: selected,
        selectedColor: PrepColors.greenBright,
        backgroundColor: Colors.white,
        side: const BorderSide(color: PrepColors.border),
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        onSelected: (_) => onTap(),
      ),
    );
  }

  Widget _card(PrepController c, MostRepeatedItem item, int index) {
    final q = item.question;
    return Card(
      key: Key('most-repeated-${q.id}'),
      margin: const EdgeInsets.only(bottom: 7),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: PrepColors.goldSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: PrepColors.gold),
                  ),
                  child: Text(
                    c.s.repeatsBadge(item.repeats),
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    _subjectName(c, q.subjectId),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: PrepColors.muted,
                    ),
                  ),
                ),
                Text(
                  '#${index + 1}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: PrepColors.muted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            BidiText(
              q.text,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// کاغذی شیٹ tap-reveal study page for the filtered list.
class _MostRepeatedStudyPage extends StatelessWidget {
  const _MostRepeatedStudyPage({
    required this.controller,
    required this.title,
    required this.questions,
  });
  final PrepController controller;
  final String title;
  final List<PrepQuestion> questions;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrepHeader(
                controller: c,
                title: title,
                subtitle: c.s.questionsCount(questions.length),
                showToggle: false,
                onBack: () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: StudyQuestionList(controller: c, questions: questions),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Prominent Home / Practice card entry.
class MostRepeatedCard extends StatelessWidget {
  const MostRepeatedCard({super.key, required this.controller});
  final PrepController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c.data.mostRepeated.isEmpty) return const SizedBox.shrink();
    return InkWell(
      key: const Key('most-repeated-card'),
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => MostRepeatedScreen(controller: c)),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF7C2D12), Color(0xFFB45309)],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(Icons.repeat, color: PrepColors.gold, size: 26),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.s.mostRepeated,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    c.s.mostRepeatedSub(
                      c.data.mostRepeated.length,
                      c.data.mostRepeatedCollections,
                    ),
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_left, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

/// Distinct icon + gradient per subject-wise Most Repeated tile.
(IconData, List<Color>) subjectSetStyle(String subjectId) =>
    switch (subjectId) {
      'english_language' => (
        Icons.translate_outlined,
        const [Color(0xFF1E3A8A), Color(0xFF2563EB)],
      ),
      'islamic_studies' => (
        Icons.mosque_outlined,
        const [Color(0xFF065F46), Color(0xFF059669)],
      ),
      'pakistan_studies' => (
        Icons.flag_outlined,
        const [Color(0xFF166534), Color(0xFF16A34A)],
      ),
      'world_knowledge' => (
        Icons.public_outlined,
        const [Color(0xFF7C2D12), Color(0xFFEA580C)],
      ),
      'mathematics' => (
        Icons.calculate_outlined,
        const [Color(0xFF581C87), Color(0xFF9333EA)],
      ),
      'computer_it' => (
        Icons.computer_outlined,
        const [Color(0xFF164E63), Color(0xFF0891B2)],
      ),
      'general_everyday_science' => (
        Icons.science_outlined,
        const [Color(0xFF831843), Color(0xFFDB2777)],
      ),
      'urdu_language' => (
        Icons.menu_book_outlined,
        const [Color(0xFF713F12), Color(0xFFCA8A04)],
      ),
      'current_affairs' => (
        Icons.newspaper_outlined,
        const [Color(0xFF7F1D1D), Color(0xFFDC2626)],
      ),
      _ => (Icons.repeat, const [Color(0xFF7C2D12), Color(0xFFB45309)]),
    };

/// One subject-wise Most Repeated set: Study/Test doors + question
/// list (tap-reveal study, same as topics).
class SubjectRepeatedSetScreen extends StatefulWidget {
  const SubjectRepeatedSetScreen({
    super.key,
    required this.controller,
    required this.set,
  });
  final PrepController controller;
  final SubjectRepeatedSet set;

  @override
  State<SubjectRepeatedSetScreen> createState() =>
      _SubjectRepeatedSetScreenState();
}

class _SubjectRepeatedSetScreenState extends State<SubjectRepeatedSetScreen> {
  int visible = 50;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final set = widget.set;
    final title = '${set.questions.length} ${set.title(c.s.ur)}';
    void doors() => showStudyTestDoors(
      context,
      c,
      title: title,
      subtitle: c.s.mostRepeated,
      packId: '',
      questionCount: set.questions.length,
      questions: () => set.questions,
      studyPage: () => _MostRepeatedStudyPage(
        controller: c,
        title: title,
        questions: set.questions,
      ),
      sourceType: ContentSourceType.topic,
    );
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
          children: [
            PrepHeader(
              controller: c,
              title: title,
              subtitle: c.s.subjectSetSub(set.questions.length),
              showToggle: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 8),
            DisclaimerStrip(controller: c),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('subject-repeated-study'),
                    style: FilledButton.styleFrom(
                      backgroundColor: PrepColors.greenBright,
                    ),
                    onPressed: set.questions.isEmpty ? null : doors,
                    icon: const Icon(Icons.menu_book, size: 17),
                    label: Text(c.s.study),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('subject-repeated-test'),
                    style: FilledButton.styleFrom(
                      backgroundColor: PrepColors.navy,
                    ),
                    onPressed: set.questions.isEmpty ? null : doors,
                    icon: const Icon(Icons.timer_outlined, size: 17),
                    label: Text(c.s.test),
                  ),
                ),
              ],
            ),
            SectionTitle(text: '${c.s.questions} · ${set.questions.length}'),
            for (var i = 0; i < set.questions.take(visible).length; i++)
              Card(
                key: Key('subject-repeated-${set.questions[i].id}'),
                margin: const EdgeInsets.only(bottom: 7),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '#${i + 1}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: PrepColors.muted,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: BidiText(
                          set.questions[i].text,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (set.questions.length > visible)
              OutlinedButton(
                onPressed: () => setState(() => visible += 50),
                child: Text(c.s.showMore20),
              ),
          ],
        ),
      ),
    );
  }
}
