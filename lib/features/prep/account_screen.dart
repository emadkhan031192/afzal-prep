import 'package:flutter/material.dart';

import 'content_screens.dart';
import 'prep_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// Saved questions + saved papers, shown inside Progress (میرا ریکارڈ).
class SavedSection extends StatelessWidget {
  const SavedSection({super.key, required this.controller});
  final PrepController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final questions = c.data.questions
            .where((q) => c.savedQuestionIds.contains(q.id))
            .toList();
        final papers = c.data.papers
            .where((p) => c.savedPaperIds.contains(p.id))
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(text: c.s.savedQuestions),
            if (questions.isEmpty)
              Text(
                c.s.noSavedQuestions,
                style: const TextStyle(fontSize: 12.5, color: PrepColors.muted),
              ),
            for (final q in questions)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        onTap: () => c.toggleSaved(q.id),
                        child: const Icon(
                          Icons.star,
                          color: PrepColors.gold,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            BidiText(
                              q.text,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                height: 1.55,
                              ),
                            ),
                            BidiText(
                              labelledAnswer(c.s.answer, q.correctAnswer),
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: PrepColors.green,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (c.data.subjectById[q.subjectId] != null)
                              Text(
                                c.s.subjectName(
                                  c.data.subjectById[q.subjectId]!,
                                ),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: PrepColors.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            SectionTitle(text: c.s.savedPapers),
            if (papers.isEmpty)
              Text(
                c.s.noSavedPapers,
                style: const TextStyle(fontSize: 12.5, color: PrepColors.muted),
              ),
            for (final paper in papers) PaperRow(controller: c, paper: paper),
          ],
        );
      },
    );
  }
}

/// Settings (ترتیبات), opened from the Home gear. Language, text size,
/// hints, content packs, disclaimer and feedback — nothing lost from
/// the old Account tab; preferences keep their stored keys.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});
  final PrepController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              children: [
                Row(
                  children: [
                    IconButton(
                      key: const Key('settings-back'),
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.chevron_right),
                    ),
                    Text(
                      c.s.settings,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.s.language,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        LangToggle(controller: c),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          c.s.textSize,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _sizeButton(c, c.s.small, TextSizeChoice.small),
                            const SizedBox(width: 8),
                            _sizeButton(c, c.s.medium, TextSizeChoice.medium),
                            const SizedBox(width: 8),
                            _sizeButton(c, c.s.large, TextSizeChoice.large),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: PrepColors.cream,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            c.s.t(
                              'پاکستان کا سب سے بلند پہاڑ کون سا ہے؟',
                              'Which is the highest mountain of Pakistan?',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 15),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: SwitchListTile(
                    title: Text(
                      c.s.hintsSetting,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    subtitle: Text(
                      c.s.hintsSub,
                      style: const TextStyle(fontSize: 12),
                    ),
                    value: c.hintsEnabled,
                    activeThumbColor: PrepColors.greenBright,
                    onChanged: c.setHintsEnabled,
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          c.s.offline,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          c.s.offlineNote,
                          style: const TextStyle(fontSize: 12.5, height: 1.6),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: PrepColors.goldSoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: PrepColors.gold.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        c.s.important,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        c.s.importantNote,
                        style: const TextStyle(fontSize: 12.5, height: 1.65),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    title: Text(
                      c.s.feedback,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    subtitle: Text(
                      c.s.feedbackNote,
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () => copyText(context, c, '03161185662'),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          c.s.contentPacks,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          '${c.s.contentPacksSub} · '
                          '${c.s.totalQuestionsLabel(c.data.totalQuestions)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: PrepColors.muted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final pack in c.data.packs)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              c.s.ur && pack.titleUr.isNotEmpty
                                  ? pack.titleUr
                                  : pack.titleEn,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            subtitle: Text(
                              '${c.s.questionsCount(pack.questionCount)} · '
                              '${pack.sizeLabel}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            trailing: c.isPackDownloaded(pack.id)
                                ? IconButton(
                                    tooltip: c.s.deletePack,
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: PrepColors.red,
                                    ),
                                    onPressed: () => c.deletePack(pack.id),
                                  )
                                : IconButton(
                                    tooltip: c.s.download,
                                    icon: const Icon(Icons.download_outlined),
                                    onPressed: () =>
                                        ensurePackUi(context, c, pack.id),
                                  ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          c.s.aboutCounts,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          c.s.aboutCountsNote(
                            c.data.arrangedQuestions,
                            c.data.totalQuestions,
                          ),
                          style: const TextStyle(fontSize: 12.5, height: 1.6),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    c.s.brandLine,
                    key: const Key('settings-brand'),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: PrepColors.muted,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _sizeButton(PrepController c, String label, TextSizeChoice choice) {
    final selected = c.textSize == choice;
    return Expanded(
      child: InkWell(
        onTap: () => c.setTextSize(choice),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? PrepColors.greenBright : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: PrepColors.border),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 13.5,
              color: selected ? Colors.white : PrepColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
