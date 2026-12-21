import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models.dart';
import 'prep_controller.dart';
import 'theme.dart';

const optionLettersUr = ['الف', 'ب', 'ج', 'د', 'ہ'];
const optionLettersEn = ['A', 'B', 'C', 'D', 'E'];

String optionLetter(PrepController c, int i) =>
    c.s.ur ? optionLettersUr[i] : optionLettersEn[i];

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
    final urdu = containsUrdu(text);
    return Directionality(
      textDirection: urdu ? TextDirection.rtl : TextDirection.ltr,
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
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(c.s.copied)));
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

/// اضافی معلومات — deliberately distinct visual treatment (navy-tinted
/// card, icon header, accent border) so it never looks like a copied
/// source explanation block. Content is reformatted short bullets with
/// source links/mentions stripped at conversion.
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
                controller.s.additionalInfo,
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
              child: BidiText(
                '• $bullet',
                style: const TextStyle(fontSize: 12.5, height: 1.55),
              ),
            ),
        ],
      ),
    );
  }
}

/// Study read-all card: question + answer; tap answer expands all
/// options + اضافی معلومات (user design 2026-12-21).
class ReadAllQuestionCard extends StatefulWidget {
  const ReadAllQuestionCard({
    super.key,
    required this.controller,
    required this.question,
    required this.index,
    required this.total,
  });
  final PrepController controller;
  final PrepQuestion question;
  final int index;
  final int total;

  @override
  State<ReadAllQuestionCard> createState() => _ReadAllQuestionCardState();
}

class _ReadAllQuestionCardState extends State<ReadAllQuestionCard> {
  bool expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final question = widget.question;
    final saved = c.isSaved(question.id);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  '${widget.index + 1} / ${widget.total}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: PrepColors.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: () => c.toggleSaved(question.id),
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
              question.text,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                height: 1.5,
              ),
            ),
            if (question.urduText != null &&
                question.urduText!.isNotEmpty &&
                question.urduText != question.text)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: BidiText(
                  question.urduText!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: PrepColors.muted,
                    height: 1.6,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            InkWell(
              key: Key('answer-expand-${question.id}'),
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => expanded = !expanded),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: PrepColors.greenSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: PrepColors.greenBright),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle,
                      size: 17,
                      color: PrepColors.greenBright,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: BidiText(
                        '${c.s.answer}: ${question.correctAnswer}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                      color: PrepColors.muted,
                    ),
                  ],
                ),
              ),
            ),
            if (!expanded)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  c.s.tapToExpand,
                  style: const TextStyle(fontSize: 11, color: PrepColors.muted),
                ),
              ),
            if (expanded) ...[
              const SizedBox(height: 8),
              for (var i = 0; i < question.options.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: i == question.correctIndex
                        ? PrepColors.greenSoft
                        : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: i == question.correctIndex
                          ? PrepColors.greenBright
                          : PrepColors.border,
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: PrepColors.teal.withValues(
                          alpha: 0.15,
                        ),
                        child: Text(
                          optionLetter(c, i),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: PrepColors.teal,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: BidiText(
                          question.options[i],
                          style: const TextStyle(fontSize: 13.5),
                        ),
                      ),
                      if (i == question.correctIndex)
                        const Icon(
                          Icons.check,
                          size: 16,
                          color: PrepColors.greenBright,
                        ),
                    ],
                  ),
                ),
              InfoBullets(controller: c, info: question.info),
            ],
          ],
        ),
      ),
    );
  }
}

/// Cover-sheet card: red striped strip, tap to reveal green answer (p11).
class CoverSheetQuestionCard extends StatefulWidget {
  const CoverSheetQuestionCard({
    super.key,
    required this.controller,
    required this.question,
    required this.index,
    this.onReveal,
    this.forceRevealed,
  });
  final PrepController controller;
  final PrepQuestion question;
  final int index;
  final VoidCallback? onReveal;

  /// When non-null, overrides internal state (سب دکھائیں / سب چھپائیں).
  final bool? forceRevealed;

  @override
  State<CoverSheetQuestionCard> createState() => _CoverSheetQuestionCardState();
}

class _CoverSheetQuestionCardState extends State<CoverSheetQuestionCard> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final revealed = widget.forceRevealed ?? _revealed;
    final q = widget.question;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BidiText(
              q.text,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            if (revealed)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFB9E7C3),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BidiText(
                      '${widget.controller.s.answer}: ${q.correctAnswer}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: PrepColors.green,
                      ),
                    ),
                    if (q.info.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      InfoBullets(controller: widget.controller, info: q.info),
                    ],
                  ],
                ),
              )
            else
              InkWell(
                key: Key('cover-strip-${q.id}'),
                onTap: () {
                  setState(() => _revealed = true);
                  widget.onReveal?.call();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: const LinearGradient(
                      colors: [Color(0xFFB03A2E), Color(0xFF922B21)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      stops: [0.45, 0.55],
                      tileMode: TileMode.repeated,
                    ),
                  ),
                  child: Text(
                    widget.controller.s.tapToReveal,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
