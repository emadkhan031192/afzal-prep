import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'calc_logic.dart';
import 'prep_controller.dart';
import 'theme.dart';
import 'widgets.dart';

/// Smart calculators hub (v1.3.3): Teaching /100, KPPSC /20,
/// MDCAT/KMU aggregate, Age, Percentage.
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
              key: const Key('calc-teaching'),
              icon: Icons.school_outlined,
              color: PrepColors.green,
              title: c.s.teachingCalc,
              subtitle: c.s.teachingCalcSub,
              page: TeachingCalculatorScreen(controller: c),
            ),
            _card(
              context,
              key: const Key('calc-kppsc'),
              icon: Icons.account_balance_outlined,
              color: PrepColors.navy,
              title: c.s.kppscCalc,
              subtitle: c.s.kppscCalcSub,
              page: KppscCalculatorScreen(controller: c),
            ),
            _card(
              context,
              key: const Key('calc-mdcat'),
              icon: Icons.local_hospital_outlined,
              color: PrepColors.red,
              title: c.s.mdcatCalc,
              subtitle: c.s.mdcatCalcSub,
              page: MdcatCalculatorScreen(controller: c),
            ),
            _card(
              context,
              key: const Key('calc-age'),
              icon: Icons.calendar_month_outlined,
              color: PrepColors.teal,
              title: c.s.ageForPost,
              subtitle: c.s.ageSub,
              page: AgeCalculatorScreen(controller: c),
            ),
            _card(
              context,
              key: const Key('calc-percentage'),
              icon: Icons.percent,
              color: const Color(0xFF8A6D1B),
              title: c.s.percentage,
              subtitle: c.s.percentageSub,
              page: PercentageCalculatorScreen(controller: c),
            ),
            DisclaimerStrip(controller: c, text: c.s.estimateNote),
          ],
        ),
      ),
    );
  }

  Widget _card(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required Widget page,
  }) {
    return Card(
      key: key,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: Colors.white),
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 11.5, height: 1.45),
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
            style: const TextStyle(fontSize: 11.5, color: PrepColors.muted),
          ),
        ),
      TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
        onChanged: onChanged,
      ),
    ],
  );
}

double _parse(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;
int _parseInt(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;
String _f2(double v) => v.toStringAsFixed(2);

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
            const SizedBox(height: 14),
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

Widget _resultBox({
  required String label,
  required String value,
  String? sub,
  Color color = PrepColors.teal,
}) {
  return Container(
    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12.5),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.w900,
          ),
        ),
        if (sub != null)
          Text(
            sub,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 11.5),
          ),
      ],
    ),
  );
}

/// One qualification level: obtained/total OR direct percent.
class _LevelInput {
  _LevelInput({String obtained = '', String total = '', String percent = ''})
    : obtained = TextEditingController(text: obtained),
      total = TextEditingController(text: total),
      percent = TextEditingController(text: percent);
  final TextEditingController obtained;
  final TextEditingController total;
  final TextEditingController percent;

  double get value => percentInput(
    obtained: _parse(obtained),
    total: _parse(total),
    directPercent: _parse(percent),
  );

  void dispose() {
    obtained.dispose();
    total.dispose();
    percent.dispose();
  }
}

Widget _levelRow(
  PrepController c,
  String label,
  _LevelInput input,
  VoidCallback refresh,
) {
  return Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: _numField(
                  input.obtained,
                  label: c.s.obtained,
                  onChanged: (_) => refresh(),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _numField(
                  input.total,
                  label: c.s.total,
                  onChanged: (_) => refresh(),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _numField(
                  input.percent,
                  label: c.s.orPercent,
                  onChanged: (_) => refresh(),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

Widget _routeChips<T>(
  String label,
  List<(T, String)> options,
  T selected,
  ValueChanged<T> onChanged,
) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (value, text) in options)
              ChoiceChip(
                label: Text(
                  text,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: selected == value ? Colors.white : PrepColors.ink,
                  ),
                ),
                selected: selected == value,
                selectedColor: PrepColors.greenBright,
                backgroundColor: Colors.white,
                side: const BorderSide(color: PrepColors.border),
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => onChanged(value),
              ),
          ],
        ),
      ],
    ),
  );
}

/// Teaching Academic /100 (v1.3.3 smart calculator).
class TeachingCalculatorScreen extends StatefulWidget {
  const TeachingCalculatorScreen({super.key, required this.controller});
  final PrepController controller;

  @override
  State<TeachingCalculatorScreen> createState() =>
      _TeachingCalculatorScreenState();
}

class _TeachingCalculatorScreenState extends State<TeachingCalculatorScreen> {
  final ssc = _LevelInput();
  final hssc = _LevelInput();
  final ba = _LevelInput();
  final ma = _LevelInput();
  final bs = _LevelInput();
  final prof = _LevelInput();
  final med = _LevelInput();
  final bsEd = _LevelInput();
  final ms = _LevelInput();
  final phd = _LevelInput();
  final testMarks = TextEditingController();
  TeachingDegreeRoute degreeRoute = TeachingDegreeRoute.baMa;
  TeachingProfRoute profRoute = TeachingProfRoute.adeMed;

  @override
  void dispose() {
    for (final i in [ssc, hssc, ba, ma, bs, prof, med, bsEd, ms, phd]) {
      i.dispose();
    }
    testMarks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    void refresh() => setState(() {});
    final result = teachingAcademic(
      sscPercent: ssc.value,
      hsscPercent: hssc.value,
      degreeRoute: degreeRoute,
      baPercent: ba.value,
      maPercent: ma.value,
      bsPercent: bs.value,
      profRoute: profRoute,
      profPercent: prof.value,
      medPercent: med.value,
      bsEducationPercent: bsEd.value,
      msPercent: ms.value,
      phdPercent: phd.value,
      testMarks: testMarks.text.trim().isEmpty ? null : _parse(testMarks),
    );
    final breakdown = result.parts.entries
        .where((e) => e.value > 0)
        .map((e) => '${e.key} ${_f2(e.value)}')
        .join(' · ');
    return _CalcScaffold(
      controller: c,
      title: c.s.teachingCalc,
      subtitle: c.s.teachingCalcSub,
      children: [
        _levelRow(c, 'SSC / Matric (15)', ssc, refresh),
        _levelRow(c, 'HSSC / Inter (20)', hssc, refresh),
        _routeChips<TeachingDegreeRoute>(
          c.s.degreeRoute,
          [
            (TeachingDegreeRoute.baMa, 'BA/BSc + MA/MSc (20+15)'),
            (TeachingDegreeRoute.bs4, 'BS 4-year (35)'),
            (TeachingDegreeRoute.none, c.s.routeNone),
          ],
          degreeRoute,
          (v) => setState(() => degreeRoute = v),
        ),
        if (degreeRoute == TeachingDegreeRoute.baMa) ...[
          _levelRow(c, 'BA / BSc (20)', ba, refresh),
          _levelRow(c, 'MA / MSc (15)', ma, refresh),
        ],
        if (degreeRoute == TeachingDegreeRoute.bs4)
          _levelRow(c, 'BS 4-year (35)', bs, refresh),
        _routeChips<TeachingProfRoute>(
          c.s.profRoute,
          [
            (
              TeachingProfRoute.adeMed,
              'ADE/BEd/Shahadatul Almia/Qari + MEd (15+5)',
            ),
            (TeachingProfRoute.bsEducation, 'BS/MA Education (20)'),
            (TeachingProfRoute.none, c.s.routeNone),
          ],
          profRoute,
          (v) => setState(() => profRoute = v),
        ),
        if (profRoute == TeachingProfRoute.adeMed) ...[
          _levelRow(
            c,
            'ADE / BEd / Shahadatul Almia / Qari (15)',
            prof,
            refresh,
          ),
          _levelRow(c, 'MEd (5)', med, refresh),
        ],
        if (profRoute == TeachingProfRoute.bsEducation)
          _levelRow(c, 'BS / MA Education (20)', bsEd, refresh),
        _levelRow(c, 'MS / MPhil (5)', ms, refresh),
        _levelRow(c, 'PhD (5)', phd, refresh),
        _numField(
          testMarks,
          label: c.s.testMarksOptional,
          onChanged: (_) => refresh(),
        ),
        const SizedBox(height: 14),
        _resultBox(
          label: c.s.academicOf100,
          value: _f2(result.academic),
          sub: breakdown.isEmpty ? null : breakdown,
          color: PrepColors.green,
        ),
        if (result.total200 != null) ...[
          const SizedBox(height: 8),
          _resultBox(
            label: c.s.totalOf200,
            value: _f2(result.total200!),
            color: PrepColors.navy,
          ),
        ],
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => copyText(
            context,
            c,
            '${c.s.teachingCalc}: ${_f2(result.academic)}/100'
            '${result.total200 == null ? '' : ' · ${c.s.totalOf200}: ${_f2(result.total200!)}'}'
            ' — Afzal Academy\n${c.s.estimateNote}',
          ),
          icon: const Icon(Icons.share_outlined, size: 18),
          label: Text(c.s.shareResult),
        ),
      ],
    );
  }
}

/// KPPSC Academic /20 (v1.3.3 smart calculator).
class KppscCalculatorScreen extends StatefulWidget {
  const KppscCalculatorScreen({super.key, required this.controller});
  final PrepController controller;

  @override
  State<KppscCalculatorScreen> createState() => _KppscCalculatorScreenState();
}

class _KppscCalculatorScreenState extends State<KppscCalculatorScreen> {
  final exams = List.generate(4, (_) => TextEditingController());
  final hifz = TextEditingController();
  final distinction = TextEditingController();
  final screening = TextEditingController();

  @override
  void dispose() {
    for (final e in exams) {
      e.dispose();
    }
    hifz.dispose();
    distinction.dispose();
    screening.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    void refresh() => setState(() {});
    final result = kppscAcademic(
      exams.map(_parse).toList(),
      hifzMarks: _parse(hifz),
      distinctionMarks: _parse(distinction),
      screeningPercent: screening.text.trim().isEmpty
          ? null
          : _parse(screening),
    );
    return _CalcScaffold(
      controller: c,
      title: c.s.kppscCalc,
      subtitle: c.s.kppscCalcSub,
      children: [
        Text(
          c.s.lastFourExams,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              if (i > 0) const SizedBox(width: 7),
              Expanded(
                child: _numField(
                  exams[i],
                  label: '${i + 1} %',
                  onChanged: (_) => refresh(),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _numField(
                hifz,
                label: c.s.hifzMarks,
                onChanged: (_) => refresh(),
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: _numField(
                distinction,
                label: c.s.distinctionMarks,
                onChanged: (_) => refresh(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _numField(
          screening,
          label: c.s.screeningPercent,
          onChanged: (_) => refresh(),
        ),
        const SizedBox(height: 14),
        _resultBox(
          label: c.s.academicOf20,
          value: _f2(result.rounded),
          sub: '${c.s.exactLabel}: ${result.exact.toStringAsFixed(4)}',
          color: PrepColors.navy,
        ),
        if (result.estimate100 != null) ...[
          const SizedBox(height: 8),
          _resultBox(
            label: c.s.estimateOf100,
            value: _f2(result.estimate100!),
            sub: c.s.estimateNote,
            color: PrepColors.teal,
          ),
        ],
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => copyText(
            context,
            c,
            '${c.s.kppscCalc}: ${_f2(result.rounded)}/20'
            '${result.estimate100 == null ? '' : ' · ${c.s.estimateOf100}: ${_f2(result.estimate100!)}'}'
            ' — Afzal Academy\n${c.s.estimateNote}',
          ),
          icon: const Icon(Icons.share_outlined, size: 18),
          label: Text(c.s.shareResult),
        ),
      ],
    );
  }
}

/// MDCAT/KMU aggregate + reverse mode (v1.3.3 smart calculator).
class MdcatCalculatorScreen extends StatefulWidget {
  const MdcatCalculatorScreen({super.key, required this.controller});
  final PrepController controller;

  @override
  State<MdcatCalculatorScreen> createState() => _MdcatCalculatorScreenState();
}

class _MdcatCalculatorScreenState extends State<MdcatCalculatorScreen> {
  bool reverse = false;
  final matric = _LevelInput();
  final fsc = _LevelInput();
  final mdcatMarks = TextEditingController();
  final target = TextEditingController();

  @override
  void dispose() {
    matric.dispose();
    fsc.dispose();
    mdcatMarks.dispose();
    target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    void refresh() => setState(() {});
    final aggregate = mdcatAggregate(
      matricPercent: matric.value,
      fscPercent: fsc.value,
      mdcatPercent: _parse(mdcatMarks) / 200 * 100,
    );
    final needed = mdcatMarksNeeded(
      targetAggregate: _parse(target),
      matricPercent: matric.value,
      fscPercent: fsc.value,
    );
    return _CalcScaffold(
      controller: c,
      title: c.s.mdcatCalc,
      subtitle: c.s.mdcatCalcSub,
      children: [
        _routeChips<bool>(
          c.s.mdcatCalc,
          [(false, c.s.calcPercentage), (true, c.s.targetMarks)],
          reverse,
          (v) => setState(() => reverse = v),
        ),
        _levelRow(c, 'Matric (10%)', matric, refresh),
        _levelRow(c, 'FSc (40%)', fsc, refresh),
        if (!reverse)
          _numField(
            mdcatMarks,
            label: c.s.mdcatMarks,
            onChanged: (_) => refresh(),
          )
        else
          _numField(
            target,
            label: c.s.targetAggregate,
            onChanged: (_) => refresh(),
          ),
        const SizedBox(height: 14),
        if (!reverse)
          _resultBox(
            label: c.s.yourAggregate,
            value: '${_f2(aggregate)}%',
            color: PrepColors.red,
          )
        else
          _resultBox(
            label: c.s.mdcatNeeded,
            value: needed.feasible ? needed.neededMarks.ceil().toString() : '—',
            sub: needed.feasible
                ? '${_f2(needed.neededPercent)}% · /200'
                : c.s.notPossible,
            color: PrepColors.red,
          ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => copyText(
            context,
            c,
            reverse
                ? '${c.s.mdcatNeeded}: ${needed.feasible ? needed.neededMarks.ceil() : '—'}/200 — Afzal Academy\n${c.s.estimateNote}'
                : '${c.s.mdcatCalc}: ${_f2(aggregate)}% — Afzal Academy\n${c.s.estimateNote}',
          ),
          icon: const Icon(Icons.share_outlined, size: 18),
          label: Text(c.s.shareResult),
        ),
      ],
    );
  }
}

/// فیصد: percentage + target marks modes (kept simple tool).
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
        _routeChips<bool>(
          c.s.percentage,
          [(false, c.s.calcPercentage), (true, c.s.targetMarks)],
          targetMode,
          (v) => setState(() => targetMode = v),
        ),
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
        _resultBox(
          label: targetMode ? c.s.marksNeeded : c.s.yourPercentage,
          value: targetMode
              ? (needed == null ? '—' : needed.toStringAsFixed(0))
              : (pct == null ? '—' : '${_f2(pct)}%'),
          sub: targetMode ? null : '${obtained.text} / ${total.text}',
          color: PrepColors.green,
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => copyText(
            context,
            c,
            targetMode
                ? '${c.s.marksNeeded}: ${needed?.toStringAsFixed(0)} / ${total.text} — Afzal Academy'
                : '${c.s.percentage}: ${pct == null ? '—' : _f2(pct)}% (${obtained.text}/${total.text}) — Afzal Academy',
          ),
          icon: const Icon(Icons.share_outlined, size: 18),
          label: Text(c.s.shareResult),
        ),
      ],
    );
  }
}

/// پوسٹ کے لیے عمر: exact age + min/max eligibility with relaxation.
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
  final minAge = TextEditingController(text: '18');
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
      minAge,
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
      minAgeYears: _parseInt(minAge),
    );
    final status = result.tooYoung
        ? c.s.tooYoungLabel
        : result.eligible
        ? c.s.withinLimit
        : c.s.overLimit;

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
                minAge,
                label: c.s.minAge,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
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
                status,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: result.eligible ? PrepColors.green : PrepColors.red,
                ),
              ),
              Text(
                '${c.s.minAge}: ${result.minAgeYears} · '
                '${c.s.limitText(result.effectiveLimitYears)}',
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
            '($status, ${c.s.limitText(result.effectiveLimitYears)}) — Afzal Academy\n${c.s.estimateNote}',
          ),
          icon: const Icon(Icons.share_outlined, size: 18),
          label: Text(c.s.shareResult),
        ),
      ],
    );
  }
}
