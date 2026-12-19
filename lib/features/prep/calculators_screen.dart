import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'calc_logic.dart';
import 'prep_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// کیلکولیٹرز hub (design p13).
class CalculatorsScreen extends StatelessWidget {
  const CalculatorsScreen({super.key, required this.controller});
  final PrepController controller;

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
              title: c.s.calculatorsTitle,
              subtitle: c.s.calculatorsSubTitle,
              showToggle: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 16),
            _card(
              context,
              icon: Icons.description_outlined,
              color: PrepColors.teal,
              title: c.s.aggregate,
              subtitle: c.s.aggregateSub,
              page: AggregateCalculatorScreen(controller: c),
            ),
            _card(
              context,
              icon: Icons.percent,
              color: PrepColors.red,
              title: c.s.percentage,
              subtitle: c.s.percentageSub,
              page: PercentageCalculatorScreen(controller: c),
            ),
            _card(
              context,
              icon: Icons.calendar_month_outlined,
              color: PrepColors.navy,
              title: c.s.ageForPost,
              subtitle: c.s.ageSub,
              page: AgeCalculatorScreen(controller: c),
            ),
            DisclaimerStrip(controller: c, text: c.s.estimateNote),
          ],
        ),
      ),
    );
  }

  Widget _card(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required Widget page,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: Colors.white),
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 12, height: 1.5),
        ),
        trailing: const Icon(Icons.chevron_left),
        onTap: () =>
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => page)),
      ),
    );
  }
}

Widget _numField(
  TextEditingController controller, {
  String? label,
  ValueChanged<String>? onChanged,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (label != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: PrepColors.muted),
          ),
        ),
      TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        onChanged: onChanged,
      ),
    ],
  );
}

double _parse(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;
int _parseInt(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;

class _CalcScaffold extends StatelessWidget {
  const _CalcScaffold({
    required this.controller,
    required this.title,
    required this.subtitle,
    required this.children,
  });
  final PrepController controller;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            PrepHeader(
              controller: controller,
              title: title,
              subtitle: subtitle,
              showToggle: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 16),
            ...children,
            const SizedBox(height: 12),
            DisclaimerStrip(
              controller: controller,
              text: controller.s.estimateNote,
            ),
          ],
        ),
      ),
    );
  }
}

/// تعلیمی ایگریگیٹ (design p14).
class AggregateCalculatorScreen extends StatefulWidget {
  const AggregateCalculatorScreen({super.key, required this.controller});
  final PrepController controller;

  @override
  State<AggregateCalculatorScreen> createState() =>
      _AggregateCalculatorScreenState();
}

class _AggregateCalculatorScreenState extends State<AggregateCalculatorScreen> {
  // Sample values from the design, editable.
  final rows =
      <(TextEditingController, TextEditingController, TextEditingController)>[
        (
          TextEditingController(text: '980'),
          TextEditingController(text: '1100'),
          TextEditingController(text: '20'),
        ),
        (
          TextEditingController(text: '860'),
          TextEditingController(text: '1100'),
          TextEditingController(text: '30'),
        ),
        (
          TextEditingController(text: '640'),
          TextEditingController(text: '1000'),
          TextEditingController(text: '50'),
        ),
      ];

  @override
  void dispose() {
    for (final r in rows) {
      r.$1.dispose();
      r.$2.dispose();
      r.$3.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final labels = [c.s.matric, c.s.inter, c.s.bachelor];
    final marks = [
      for (final r in rows)
        QualificationMarks(
          obtained: _parse(r.$1),
          total: _parse(r.$2),
          weightPercent: _parse(r.$3),
        ),
    ];
    final aggregate = academicAggregate(marks);
    final totalWeight = marks.fold(0.0, (s, m) => s + m.weightPercent);

    return _CalcScaffold(
      controller: c,
      title: c.s.aggregate,
      subtitle: c.s.adjustWeight,
      children: [
        for (var i = 0; i < rows.length; i++)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    labels[i],
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _numField(
                          rows[i].$1,
                          label: c.s.obtained,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _numField(
                          rows[i].$2,
                          label: c.s.total,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _numField(
                          rows[i].$3,
                          label: c.s.weight,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            color: PrepColors.teal,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Text(
                c.s.yourAggregate,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              Text(
                aggregate == null ? '—' : '${aggregate.toStringAsFixed(2)}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                c.s.totalWeight(totalWeight),
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: aggregate == null
              ? null
              : () => copyText(
                  context,
                  c,
                  '${c.s.aggregate}: ${aggregate.toStringAsFixed(2)}% — Afzal Preps\n${c.s.estimateNote}',
                ),
          icon: const Icon(Icons.share_outlined, size: 18),
          label: Text(c.s.shareResult),
        ),
      ],
    );
  }
}

/// فیصد (design p15): percentage + target marks modes.
class PercentageCalculatorScreen extends StatefulWidget {
  const PercentageCalculatorScreen({super.key, required this.controller});
  final PrepController controller;

  @override
  State<PercentageCalculatorScreen> createState() =>
      _PercentageCalculatorScreenState();
}

class _PercentageCalculatorScreenState
    extends State<PercentageCalculatorScreen> {
  bool targetMode = false;
  final obtained = TextEditingController(text: '842');
  final total = TextEditingController(text: '1100');
  final target = TextEditingController(text: '80');

  @override
  void dispose() {
    obtained.dispose();
    total.dispose();
    target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final pct = percentageOf(_parse(obtained), _parse(total));
    final needed = marksForTarget(_parse(target), _parse(total));
    return _CalcScaffold(
      controller: c,
      title: c.s.percentage,
      subtitle: c.s.percentageSub,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: PrepColors.creamDark,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            children: [
              _toggle(c.s.calcPercentage, !targetMode, () {
                setState(() => targetMode = false);
              }),
              _toggle(c.s.targetMarks, targetMode, () {
                setState(() => targetMode = true);
              }),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (!targetMode)
          _numField(
            obtained,
            label: c.s.obtainedMarks,
            onChanged: (_) => setState(() {}),
          )
        else
          _numField(
            target,
            label: c.s.targetPercent,
            onChanged: (_) => setState(() {}),
          ),
        const SizedBox(height: 12),
        _numField(
          total,
          label: c.s.totalMarks,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            color: PrepColors.greenSoft,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Text(
                targetMode ? c.s.marksNeeded : c.s.yourPercentage,
                style: const TextStyle(fontSize: 13, color: PrepColors.muted),
              ),
              Text(
                targetMode
                    ? (needed == null ? '—' : needed.toStringAsFixed(0))
                    : (pct == null ? '—' : '${pct.toStringAsFixed(2)}%'),
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  color: PrepColors.green,
                ),
              ),
              if (!targetMode)
                Text(
                  '${obtained.text} / ${total.text}',
                  style: const TextStyle(fontSize: 12, color: PrepColors.muted),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => copyText(
            context,
            c,
            targetMode
                ? '${c.s.marksNeeded}: ${needed?.toStringAsFixed(0)} / ${total.text} — Afzal Preps'
                : '${c.s.percentage}: ${pct?.toStringAsFixed(2)}% (${obtained.text}/${total.text}) — Afzal Preps',
          ),
          icon: const Icon(Icons.share_outlined, size: 18),
          label: Text(c.s.shareResult),
        ),
      ],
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
              fontSize: 13.5,
              color: selected ? Colors.white : PrepColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// پوسٹ کے لیے عمر (design p16).
class AgeCalculatorScreen extends StatefulWidget {
  const AgeCalculatorScreen({super.key, required this.controller});
  final PrepController controller;

  @override
  State<AgeCalculatorScreen> createState() => _AgeCalculatorScreenState();
}

class _AgeCalculatorScreenState extends State<AgeCalculatorScreen> {
  final dobDay = TextEditingController(text: '14');
  final dobMonth = TextEditingController(text: '3');
  final dobYear = TextEditingController(text: '2001');
  final closeDay = TextEditingController(text: '10');
  final closeMonth = TextEditingController(text: '1');
  final closeYear = TextEditingController(text: '2027');
  final maxAge = TextEditingController(text: '25');
  final relaxation = TextEditingController(text: '0');

  @override
  void dispose() {
    for (final c in [
      dobDay,
      dobMonth,
      dobYear,
      closeDay,
      closeMonth,
      closeYear,
      maxAge,
      relaxation,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final dob = DateTime(
      _parseInt(dobYear),
      _parseInt(dobMonth).clamp(1, 12),
      _parseInt(dobDay).clamp(1, 31),
    );
    final closing = DateTime(
      _parseInt(closeYear),
      _parseInt(closeMonth).clamp(1, 12),
      _parseInt(closeDay).clamp(1, 31),
    );
    final result = ageOnClosingDate(
      dateOfBirth: dob,
      closingDate: closing,
      maxAgeYears: _parseInt(maxAge),
      relaxationYears: _parseInt(relaxation),
    );

    Widget dateRow(
      String title,
      TextEditingController d,
      TextEditingController m,
      TextEditingController y,
    ) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _numField(
                  d,
                  label: c.s.day,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _numField(
                  m,
                  label: c.s.month,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _numField(
                  y,
                  label: c.s.yearLabel,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
        ],
      );
    }

    return _CalcScaffold(
      controller: c,
      title: c.s.ageForPost,
      subtitle: c.s.ageSub,
      children: [
        dateRow(c.s.dob, dobDay, dobMonth, dobYear),
        const SizedBox(height: 16),
        dateRow(c.s.closingDate, closeDay, closeMonth, closeYear),
        const SizedBox(height: 16),
        Text(
          c.s.ageLimit,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _numField(
                maxAge,
                label: c.s.maxAge,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _numField(
                relaxation,
                label: c.s.relaxation,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
          decoration: BoxDecoration(
            color: result.eligible ? PrepColors.greenSoft : PrepColors.redSoft,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                c.s.ageOnClosing,
                style: const TextStyle(fontSize: 12.5, color: PrepColors.muted),
              ),
              Text(
                c.s.ageText(result.years, result.months, result.days),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: result.eligible ? PrepColors.green : PrepColors.red,
                ),
              ),
              Text(
                result.eligible ? c.s.withinLimit : c.s.overLimit,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: result.eligible ? PrepColors.green : PrepColors.red,
                ),
              ),
              Text(
                c.s.limitText(result.effectiveLimitYears),
                style: const TextStyle(fontSize: 12, color: PrepColors.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => copyText(
            context,
            c,
            '${c.s.ageForPost}: ${c.s.ageText(result.years, result.months, result.days)} '
            '(${result.eligible ? c.s.withinLimit : c.s.overLimit}, ${c.s.limitText(result.effectiveLimitYears)}) — Afzal Preps\n${c.s.estimateNote}',
          ),
          icon: const Icon(Icons.share_outlined, size: 18),
          label: Text(c.s.shareResult),
        ),
      ],
    );
  }
}
