import 'package:flutter/material.dart';

import 'models.dart';
import 'theme.dart';

class UrduText extends StatelessWidget {
  const UrduText(
    this.text, {
    super.key,
    this.style,
    this.textAlign = TextAlign.right,
    this.maxLines,
    this.overflow,
  });

  final String text;
  final TextStyle? style;
  final TextAlign textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Text(
        text,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
        style: style,
      ),
    );
  }
}

class SmartText extends StatelessWidget {
  const SmartText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final urdu = containsUrdu(text);
    return Directionality(
      textDirection: urdu ? TextDirection.rtl : TextDirection.ltr,
      child: Text(
        text,
        textAlign: urdu ? TextAlign.right : TextAlign.left,
        maxLines: maxLines,
        overflow: overflow,
        style: style,
      ),
    );
  }
}

class DisclaimerStrip extends StatelessWidget {
  const DisclaimerStrip({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: PrepColors.amberSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PrepColors.amber.withValues(alpha: 0.55)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          UrduText(
            'صرف مشق کے لیے مواد — یہ کسی سرکاری ادارے کی آفیشل ایپ نہیں ہے۔',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          SizedBox(height: 2),
          Text(
            'Practice material only. This is not an official government app.',
            style: TextStyle(fontSize: 12, color: PrepColors.muted),
          ),
        ],
      ),
    );
  }
}

class SampleDataBanner extends StatelessWidget {
  const SampleDataBanner({super.key, required this.data});

  final PrepData data;

  @override
  Widget build(BuildContext context) {
    if (!data.sampleData) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PrepColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.science_outlined, size: 18, color: PrepColors.green),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${data.sampleNoticeUr}\n${data.sampleNoticeEn}',
              style: const TextStyle(fontSize: 12, color: PrepColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class ModeSwitch extends StatelessWidget {
  const ModeSwitch({super.key, required this.mode, required this.onChanged});

  final PrepMode mode;
  final ValueChanged<PrepMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: PrepColors.border),
      ),
      child: Row(
        children: [
          _ModeButton(
            selected: mode == PrepMode.preparation,
            icon: Icons.menu_book_outlined,
            urdu: 'تیاری',
            english: 'Preparation',
            onTap: () => onChanged(PrepMode.preparation),
          ),
          _ModeButton(
            selected: mode == PrepMode.assessment,
            icon: Icons.timer_outlined,
            urdu: 'ٹیسٹ',
            english: 'Assessment',
            onTap: () => onChanged(PrepMode.assessment),
          ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.selected,
    required this.icon,
    required this.urdu,
    required this.english,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String urdu;
  final String english;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? PrepColors.green : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? Colors.white : PrepColors.green,
              ),
              const SizedBox(width: 7),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    urdu,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: selected ? Colors.white : PrepColors.ink,
                    ),
                  ),
                  Text(
                    english,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white70 : PrepColors.muted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.urdu,
    required this.english,
    this.trailing,
  });

  final String urdu;
  final String english;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                urdu,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                english,
                style: const TextStyle(color: PrepColors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class ProgressPill extends StatelessWidget {
  const ProgressPill({super.key, required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: PrepColors.greenSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$done/$total',
        style: const TextStyle(
          color: PrepColors.green,
          fontWeight: FontWeight.w900,
          fontSize: 12,
        ),
      ),
    );
  }
}

class SubjectTile extends StatelessWidget {
  const SubjectTile({super.key, required this.subject, required this.onTap});

  final PrepSubject subject;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = colorFromHex(subject.colorHex);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color, color.withValues(alpha: 0.78)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.22),
              blurRadius: 14,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              subject.code,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subject.nameUr,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            Text(
              '${subject.topics.length} topics · ${subject.questionCount} MCQs',
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class PaperCard extends StatelessWidget {
  const PaperCard({
    super.key,
    required this.paper,
    required this.onTap,
    this.studiedCount,
  });

  final PrepPaper paper;
  final VoidCallback onTap;
  final int? studiedCount;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: PrepColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: PrepColors.greenSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    paper.service,
                    style: const TextStyle(
                      color: PrepColors.green,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                    ),
                  ),
                ),
                const Spacer(),
                const Chip(
                  label: Text('Sample'),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${paper.year}',
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                color: PrepColors.greenDark,
              ),
            ),
            Text(
              paper.post,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            const Spacer(),
            Text(
              '${paper.questionIds.length} questions'
              '${studiedCount == null ? '' : ' · $studiedCount studied'}',
              style: const TextStyle(color: PrepColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52, color: PrepColors.green),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: PrepColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

String optionLabel(int index, {required bool urdu}) {
  if (urdu) return const ['الف', 'ب', 'ج', 'د'][index];
  return const ['A', 'B', 'C', 'D'][index];
}

class ReadAllQuestionCard extends StatelessWidget {
  const ReadAllQuestionCard({
    super.key,
    required this.question,
    required this.index,
  });

  final PrepQuestion question;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SmartText(
              '${index + 1}. ${question.text}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: PrepColors.greenSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: SmartText(
                '${question.isUrdu ? 'جواب' : 'Answer'}: ${question.correctAnswer}',
                style: const TextStyle(
                  color: PrepColors.green,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            if (question.explanation.isNotEmpty) ...[
              const SizedBox(height: 8),
              SmartText(
                question.explanation,
                style: const TextStyle(color: PrepColors.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class CoverSheetQuestionCard extends StatefulWidget {
  const CoverSheetQuestionCard({
    super.key,
    required this.question,
    required this.index,
    this.onReveal,
  });

  final PrepQuestion question;
  final int index;
  final VoidCallback? onReveal;

  @override
  State<CoverSheetQuestionCard> createState() => _CoverSheetQuestionCardState();
}

class _CoverSheetQuestionCardState extends State<CoverSheetQuestionCard> {
  bool revealed = false;

  @override
  Widget build(BuildContext context) {
    final question = widget.question;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SmartText(
              '${widget.index + 1}. ${question.text}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            InkWell(
              key: Key('cover-strip-${question.id}'),
              onTap: revealed
                  ? null
                  : () {
                      setState(() => revealed = true);
                      widget.onReveal?.call();
                    },
              borderRadius: BorderRadius.circular(14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: revealed ? PrepColors.greenSoft : PrepColors.redSoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: revealed ? PrepColors.green : PrepColors.red,
                  ),
                ),
                child: revealed
                    ? SmartText(
                        '${question.isUrdu ? 'جواب' : 'Answer'}: '
                        '${question.correctAnswer}',
                        style: const TextStyle(
                          color: PrepColors.green,
                          fontWeight: FontWeight.w900,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.visibility_outlined,
                            color: PrepColors.red,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            question.isUrdu
                                ? 'جواب دیکھنے کے لیے دبائیں'
                                : 'Tap to reveal answer',
                            style: const TextStyle(
                              color: PrepColors.red,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            if (revealed && question.explanation.isNotEmpty) ...[
              const SizedBox(height: 8),
              SmartText(
                question.explanation,
                style: const TextStyle(color: PrepColors.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
