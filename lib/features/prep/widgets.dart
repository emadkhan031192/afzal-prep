import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models.dart';
import 'prep_controller.dart';
import 'theme.dart';

const optionLettersUr = ['الف', 'ب', 'ج', 'د', 'ہ', 'و', 'ز', 'ح', 'ط', 'ی'];
const optionLettersEn = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'];

String optionLetter(PrepController c, int i) {
  final letters = c.s.ur ? optionLettersUr : optionLettersEn;
  return i >= 0 && i < letters.length ? letters[i] : '${i + 1}';
}

/// Option label following the QUESTION's language, not the UI language:
/// English/ETEA questions get A B C D, Urdu questions get الف ب ج د.
String optionLetterFor(PrepQuestion q, int i) {
  final letters = q.englishOptionLabels ? optionLettersEn : optionLettersUr;
  return i >= 0 && i < letters.length ? letters[i] : '${i + 1}';
}

/// Contrast-safe chip used across the app. Explicit ink label/checkmark
/// prevents the white-on-white Custom Test bug on real devices.
class PrepChoiceChip extends StatelessWidget {
  const PrepChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });
  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      label: Text(
        label,
        style: TextStyle(
          color: selected ? PrepColors.green : PrepColors.ink,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
      selected: selected,
      onSelected: onSelected,
      backgroundColor: Colors.white,
      selectedColor: PrepColors.greenSoft,
      checkmarkColor: PrepColors.green,
      side: BorderSide(
        color: selected ? PrepColors.greenBright : PrepColors.border,
      ),
    );
  }
}

/// Direction from the first strong character (Urdu/Arabic block -> RTL,
/// Latin letter -> LTR), so a mixed line follows the script it starts
/// with — e.g. an English تفصیل bullet containing an Urdu word stays
/// LTR with its bullet on the left, and vice versa.
TextDirection textDirectionFor(String text) {
  for (final rune in text.runes) {
    if (rune >= 0x0600 && rune <= 0x06FF) return TextDirection.rtl;
    if ((rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A)) {
      return TextDirection.ltr;
    }
  }
  return TextDirection.ltr;
}

/// Labelled answer with the answer bidi-isolated (FSI/PDI), so trailing
/// punctuation of an English answer stays at its own end inside an Urdu
/// label — "By whom are you laughed at?" must not render "?By whom...".
String labelledAnswer(String label, String answer) =>
    '$label: \u2068$answer\u2069';

/// Text with direction chosen from its own script, so Urdu questions/options
/// render RTL and English LTR even inside the opposite UI language.
/// Mixed Urdu/English/numbers rely on the Unicode bidi algorithm with the
/// correct base direction.
class BidiText extends StatelessWidget {
  const BidiText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
  });
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: textDirectionFor(text),
      child: Text(
        text,
        style: style,
        textAlign: textAlign ?? TextAlign.start,
        maxLines: maxLines,
      ),
    );
  }
}

Future<void> copyText(
  BuildContext context,
  PrepController c,
  String text,
) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(c.s.copied)));
  }
}

/// اردو | EN toggle from the designs.
class LangToggle extends StatelessWidget {
  const LangToggle({super.key, required this.controller});
  final PrepController controller;

  @override
  Widget build(BuildContext context) {
    final ur = controller.language.isUrdu;
    Widget seg(String label, bool selected, AppLanguage lang) {
      return InkWell(
        onTap: () => controller.setLanguage(lang),
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? PrepColors.greenBright : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : PrepColors.ink,
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: PrepColors.border),
      ),
      padding: const EdgeInsets.all(2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.ltr,
        children: [
          seg('اردو', ur, AppLanguage.urdu),
          seg('EN', !ur, AppLanguage.english),
        ],
      ),
    );
  }
}

/// Screen header: big title (+ optional subtitle), language toggle opposite.
class PrepHeader extends StatelessWidget {
  const PrepHeader({
    super.key,
    required this.controller,
    required this.title,
    this.subtitle,
    this.showToggle = true,
    this.onBack,
  });
  final PrepController controller;
  final String title;
  final String? subtitle;
  final bool showToggle;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (onBack != null)
          IconButton(
            onPressed: onBack,
            icon: const Icon(Icons.chevron_right),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: const TextStyle(fontSize: 12, color: PrepColors.muted),
                ),
            ],
          ),
        ),
        if (showToggle) LangToggle(controller: controller),
      ],
    );
  }
}

class DisclaimerStrip extends StatelessWidget {
  const DisclaimerStrip({super.key, required this.controller, this.text});
  final PrepController controller;
  final String? text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: PrepColors.goldSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PrepColors.gold.withValues(alpha: 0.55)),
      ),
      child: Text(
        text ?? controller.s.disclaimer,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, height: 1.5),
      ),
    );
  }
}

class SampleBanner extends StatelessWidget {
  const SampleBanner({super.key, required this.controller});
  final PrepController controller;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.text, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
  });
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13, color: PrepColors.muted),
        prefixIcon: const Icon(Icons.search, size: 20),
      ),
    );
  }
}

/// % progress ring used on topic rows (design p5).
class ProgressRing extends StatelessWidget {
  const ProgressRing({super.key, required this.progress, this.size = 52});
  final double progress;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pct = (progress * 100).round();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: PrepColors.creamDark,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: size - 8,
            height: size - 8,
            child: CircularProgressIndicator(
              value: progress == 0 ? 0.001 : progress,
              strokeWidth: 5,
              backgroundColor: Colors.white,
              color: PrepColors.greenBright,
            ),
          ),
          Text(
            '$pct%',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
  });
  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: PrepColors.muted),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            if (message != null) ...[
              const SizedBox(height: 4),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: PrepColors.muted, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// تفصیل — deliberately distinct visual treatment (navy-tinted card,
/// icon header, accent border). Content is reworded short bullets with
/// source links/mentions stripped at conversion (never verbatim).
/// Each bullet line gets its own direction from its first strong
/// character, with the bullet dot on the correct side for that line.
class InfoBullets extends StatelessWidget {
  const InfoBullets({super.key, required this.controller, required this.info});
  final PrepController controller;
  final List<String> info;

  @override
  Widget build(BuildContext context) {
    if (info.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFE8EEF7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PrepColors.navy.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: PrepColors.navy,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.lightbulb_outline,
                  size: 15,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                controller.s.detail,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: PrepColors.navy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final bullet in info)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                textDirection: textDirectionFor(bullet),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '• ',
                    style: TextStyle(fontSize: 12.5, height: 1.55),
                  ),
                  Expanded(
                    child: BidiText(
                      bullet,
                      style: const TextStyle(fontSize: 12.5, height: 1.55),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Study paper-sheet card (user order 2026-12-21): question + all options
/// on a scrolling sheet like کاغذی شیٹ, options in 2 columns where they
/// fit. Tap the card -> correct answer reveals green; tap again (or the
/// تفصیل button on the revealed card) -> تفصیل expands/collapses.
/// Question/option order is exactly as given (dated papers preserved).
class StudyQuestionCard extends StatelessWidget {
  const StudyQuestionCard({
    super.key,
    required this.controller,
    required this.question,
    required this.index,
    required this.total,
    required this.revealed,
    required this.detailShown,
    required this.onTap,
    required this.onDetailTap,
  });
  final PrepController controller;
  final PrepQuestion question;
  final int index;
  final int total;
  final bool revealed;
  final bool detailShown;
  final VoidCallback onTap;
  final VoidCallback onDetailTap;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final q = question;
    final saved = c.isSaved(q.id);
    // 2 columns where options are short enough to fit side by side,
    // like the paper test sheet; long options get a full row each.
    final twoColumn = q.options.every((o) => o.length <= 42);
    return Card(
      child: InkWell(
        key: Key('study-card-${q.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    '${index + 1} / $total',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: PrepColors.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: () => c.toggleSaved(q.id),
                    child: Icon(
                      saved ? Icons.star : Icons.star_border,
                      size: 20,
                      color: PrepColors.gold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              BidiText(
                q.text,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                ),
              ),
              if (q.urduText != null &&
                  q.urduText!.isNotEmpty &&
                  q.urduText != q.text)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: BidiText(
                    q.urduText!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: PrepColors.muted,
                      height: 1.6,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final optionWidth = twoColumn
                      ? (constraints.maxWidth - 8) / 2
                      : constraints.maxWidth;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < q.options.length; i++)
                        SizedBox(
                          width: optionWidth,
                          child: _optionRow(c, q, i),
                        ),
                    ],
                  );
                },
              ),
              if (revealed) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle,
                      size: 17,
                      color: PrepColors.greenBright,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: BidiText(
                        labelledAnswer(c.s.answer, q.correctAnswer),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: PrepColors.green,
                        ),
                      ),
                    ),
                    if (q.info.isNotEmpty)
                      OutlinedButton.icon(
                        key: Key('detail-btn-${q.id}'),
                        onPressed: onDetailTap,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: PrepColors.navy,
                          side: const BorderSide(color: PrepColors.navy),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: Icon(
                          detailShown
                              ? Icons.expand_less
                              : Icons.lightbulb_outline,
                          size: 15,
                        ),
                        label: Text(
                          c.s.detail,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                  ],
                ),
                if (detailShown && q.info.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  InfoBullets(controller: c, info: q.info),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _optionRow(PrepController c, PrepQuestion q, int i) {
    final isCorrect = revealed && i == q.correctIndex;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isCorrect ? PrepColors.greenSoft : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isCorrect ? PrepColors.greenBright : PrepColors.border,
          width: isCorrect ? 1.6 : 1,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: isCorrect
                ? PrepColors.greenBright
                : PrepColors.teal.withValues(alpha: 0.15),
            child: Text(
              optionLetterFor(q, i),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: isCorrect ? Colors.white : PrepColors.teal,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: BidiText(
              q.options[i],
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: isCorrect ? FontWeight.w800 : FontWeight.normal,
              ),
            ),
          ),
          if (isCorrect)
            const Icon(Icons.check, size: 16, color: PrepColors.greenBright),
        ],
      ),
    );
  }
}
