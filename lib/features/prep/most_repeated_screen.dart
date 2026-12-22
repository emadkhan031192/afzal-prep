import 'package:flutter/material.dart';

import 'content_screens.dart';
import 'models.dart';
import 'prep_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// Most Repeated MCQs (v1.3.3): top 1000 unique questions ranked by
/// how many arranged collections (papers/sets) each appears in.
/// All + category filter chips, repeat badge, Study/Test doors.
class MostRepeatedScreen extends StatefulWidget {
  const MostRepeatedScreen({super.key, required this.controller});
  final PrepController controller;

  @override
  State<MostRepeatedScreen> createState() => _MostRepeatedScreenState();
}

class _MostRepeatedScreenState extends State<MostRepeatedScreen> {
  String? subjectId;
  int visible = 50;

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
        ),
      ),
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
