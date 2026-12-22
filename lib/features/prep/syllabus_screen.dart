import 'package:flutter/material.dart';

import 'content_screens.dart';
import 'models.dart';
import 'prep_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// Syllabus list: آنے والے / پچھلے toggle (design p12), text form.
class SyllabusScreen extends StatefulWidget {
  const SyllabusScreen({super.key, required this.controller, this.postFilter});
  final PrepController controller;
  final String? postFilter;

  @override
  State<SyllabusScreen> createState() => _SyllabusScreenState();
}

class _SyllabusScreenState extends State<SyllabusScreen> {
  bool upcoming = true;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    var entries = c.data.syllabus.where((e) => e.upcoming == upcoming).toList();
    if (widget.postFilter != null) {
      final filtered = entries
          .where((e) => e.post == widget.postFilter)
          .toList();
      if (filtered.isNotEmpty) entries = filtered;
    }
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            PrepHeader(
              controller: c,
              title: c.s.syllabus,
              subtitle: c.s.syllabusTextForm,
              showToggle: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 10),
            DisclaimerStrip(controller: c),
            SampleBanner(controller: c),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: PrepColors.creamDark,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                children: [
                  _toggle(c.s.upcoming, upcoming, () {
                    setState(() => upcoming = true);
                  }),
                  _toggle(c.s.previous, !upcoming, () {
                    setState(() => upcoming = false);
                  }),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (entries.isEmpty)
              EmptyState(
                icon: Icons.description_outlined,
                title: c.s.noResults,
              ),
            for (final entry in entries)
              _SyllabusCard(controller: c, entry: entry),
          ],
        ),
      ),
    );
  }

  Widget _toggle(String label, bool selected, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? PrepColors.greenBright : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 14,
              color: selected ? Colors.white : PrepColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _SyllabusCard extends StatelessWidget {
  const _SyllabusCard({required this.controller, required this.entry});
  final PrepController controller;
  final SyllabusEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    entry.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (entry.upcoming)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: PrepColors.greenSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      c.s.upcomingBadge,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: PrepColors.green,
                      ),
                    ),
                  ),
                if (entry.sample) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: PrepColors.goldSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      c.s.sampleLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            if (entry.testDateLabel.isNotEmpty ||
                entry.lastDateLabel.isNotEmpty)
              Text(
                [
                  if (entry.testDateLabel.isNotEmpty)
                    c.s.testDate(entry.testDateLabel),
                  if (entry.lastDateLabel.isNotEmpty)
                    c.s.lastDate(entry.lastDateLabel),
                ].join(' · '),
                style: const TextStyle(fontSize: 12, color: PrepColors.muted),
              ),
            const Divider(height: 22),
            Text(
              c.s.syllabusSummary,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: PrepColors.green,
              ),
            ),
            const SizedBox(height: 6),
            for (final sub in entry.subjects)
              InkWell(
                onTap: sub.subjectId.isEmpty
                    ? null
                    : () {
                        var subject = c.data.subjectById[sub.subjectId];
                        subject ??= c.data.subjects
                            .where(
                              (x) =>
                                  x.nameEn.toLowerCase().contains(
                                    sub.nameEn.toLowerCase(),
                                  ) ||
                                  sub.nameEn.toLowerCase().contains(
                                    x.nameEn.toLowerCase(),
                                  ),
                            )
                            .firstOrNull;
                        if (subject != null) openSubject(context, c, subject);
                      },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          c.s.ur ? sub.nameUr : sub.nameEn,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: sub.subjectId.isEmpty
                                ? PrepColors.ink
                                : PrepColors.navy,
                          ),
                        ),
                      ),
                      Text(
                        sub.questions == 0
                            ? '—'
                            : c.s.questionsCount(sub.questions),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (sub.subjectId.isNotEmpty)
                        const Icon(
                          Icons.chevron_left,
                          size: 16,
                          color: PrepColors.muted,
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
            Text(
              c.s.verifyDates,
              style: const TextStyle(
                fontSize: 11.5,
                color: PrepColors.muted,
                height: 1.55,
              ),
            ),
            Text(
              '${c.s.source}: ${entry.sourceLabel}',
              style: const TextStyle(
                fontSize: 11.5,
                color: PrepColors.muted,
                height: 1.55,
              ),
            ),
            if (entry.note.isNotEmpty)
              Text(
                entry.note,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: PrepColors.muted,
                  height: 1.55,
                ),
              ),
            SelectableText(
              entry.website,
              style: const TextStyle(
                fontSize: 11,
                color: PrepColors.navy,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => _showWebsite(context),
              child: Text(c.s.openWebsite),
            ),
          ],
        ),
      ),
    );
  }

  void _showWebsite(BuildContext context) {
    final c = controller;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(entry.title),
        content: SelectableText(entry.website),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(c.s.cancel),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              copyText(context, c, entry.website);
            },
            child: Text(c.s.shareText),
          ),
        ],
      ),
    );
  }
}
