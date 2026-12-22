// Pure calculator maths: academic aggregate, percentage, age eligibility.
// Kept separate from UI so it is unit-testable.

class QualificationMarks {
  const QualificationMarks({
    required this.obtained,
    required this.total,
    required this.weightPercent,
  });
  final double obtained;
  final double total;
  final double weightPercent;

  double get percent => total <= 0 ? 0 : (obtained / total) * 100;
}

/// Weighted aggregate. Returns null when inputs are unusable
/// (no rows, or total weight is zero).
double? academicAggregate(List<QualificationMarks> rows) {
  if (rows.isEmpty) return null;
  final totalWeight = rows.fold(0.0, (s, r) => s + r.weightPercent);
  if (totalWeight <= 0) return null;
  var sum = 0.0;
  for (final row in rows) {
    if (row.total <= 0) continue;
    sum += row.percent * (row.weightPercent / totalWeight);
  }
  return sum;
}

double? percentageOf(double obtained, double total) {
  if (total <= 0) return null;
  return (obtained / total) * 100;
}

/// Marks needed to reach [targetPercent] out of [total].
double? marksForTarget(double targetPercent, double total) {
  if (total <= 0 || targetPercent < 0) return null;
  return (targetPercent / 100) * total;
}

class AgeResult {
  const AgeResult({
    required this.years,
    required this.months,
    required this.days,
    required this.eligible,
    required this.effectiveLimitYears,
    this.tooYoung = false,
    this.minAgeYears = 0,
  });
  final int years;
  final int months;
  final int days;

  /// Within the maximum (incl. relaxation) and not below the minimum.
  final bool eligible;
  final int effectiveLimitYears;
  final bool tooYoung;
  final int minAgeYears;
}

/// Age on [closingDate] for someone born on [dateOfBirth], checked against
/// a maximum age of [maxAgeYears] plus [relaxationYears].
///
/// Eligibility edge: turning exactly maxAge+relaxation ON the closing date
/// counts as within the limit (age must not exceed the limit).
AgeResult ageOnClosingDate({
  required DateTime dateOfBirth,
  required DateTime closingDate,
  required int maxAgeYears,
  int relaxationYears = 0,
  int minAgeYears = 0,
}) {
  final dob = DateTime(dateOfBirth.year, dateOfBirth.month, dateOfBirth.day);
  final closing = DateTime(
    closingDate.year,
    closingDate.month,
    closingDate.day,
  );

  var years = closing.year - dob.year;
  var months = closing.month - dob.month;
  var days = closing.day - dob.day;
  if (days < 0) {
    months -= 1;
    // Days in the month before the closing month.
    final prevMonth = DateTime(closing.year, closing.month, 0);
    days += prevMonth.day;
  }
  if (months < 0) {
    years -= 1;
    months += 12;
  }

  final limit = maxAgeYears + relaxationYears;
  // The (limit)th birthday must fall on or after the closing date... i.e.
  // closing date must be <= dob + limit years.
  final limitBirthday = DateTime(dob.year + limit, dob.month, dob.day);
  final minBirthday = DateTime(dob.year + minAgeYears, dob.month, dob.day);
  final tooYoung = minAgeYears > 0 && closing.isBefore(minBirthday);
  final eligible = !closing.isAfter(limitBirthday) && !tooYoung;

  return AgeResult(
    years: years,
    months: months,
    days: days,
    eligible: eligible,
    effectiveLimitYears: limit,
    tooYoung: tooYoung,
    minAgeYears: minAgeYears,
  );
}

// ---- Smart calculators (v1.3.3, formulas from user's other chat) ----

/// Percent from obtained/total, or a directly-entered percent.
/// A direct percent (when > 0) wins, matching the UI's "or %" field.
double percentInput({
  double obtained = 0,
  double total = 0,
  double directPercent = 0,
}) {
  if (directPercent > 0) return directPercent.clamp(0, 100);
  if (total <= 0) return 0;
  return ((obtained / total) * 100).clamp(0, 100);
}

enum TeachingDegreeRoute { none, baMa, bs4 }

enum TeachingProfRoute { none, adeMed, bsEducation }

class TeachingAcademicResult {
  const TeachingAcademicResult({
    required this.academic,
    required this.parts,
    this.testMarks,
  });

  /// Academic score out of 100 (exact, 2-decimal display in UI).
  final double academic;

  /// Label -> weighted marks, for the breakdown/share text.
  final Map<String, double> parts;
  final double? testMarks;

  double? get total200 =>
      testMarks == null ? null : academic + testMarks!.clamp(0, 100);
}

/// Teaching academic /100: SSC 15 + HSSC 20 + degree 35
/// (BA/BSc 20 + MA/MSc 15, or BS 4-year 35) + professional 20
/// (ADE/BEd/Shahadatul Almia/Qari 15 + MEd 5, or BS/MA Education 20)
/// + MS/MPhil 5 + PhD 5. Inputs are percents (0-100); 0 = not held.
TeachingAcademicResult teachingAcademic({
  double sscPercent = 0,
  double hsscPercent = 0,
  TeachingDegreeRoute degreeRoute = TeachingDegreeRoute.none,
  double baPercent = 0,
  double maPercent = 0,
  double bsPercent = 0,
  TeachingProfRoute profRoute = TeachingProfRoute.none,
  double profPercent = 0,
  double medPercent = 0,
  double bsEducationPercent = 0,
  double msPercent = 0,
  double phdPercent = 0,
  double? testMarks,
}) {
  double w(double percent, double weight) =>
      percent.clamp(0, 100) * weight / 100;
  final parts = <String, double>{
    'SSC': w(sscPercent, 15),
    'HSSC': w(hsscPercent, 20),
    if (degreeRoute == TeachingDegreeRoute.baMa) ...{
      'BA/BSc': w(baPercent, 20),
      'MA/MSc': w(maPercent, 15),
    },
    if (degreeRoute == TeachingDegreeRoute.bs4) 'BS (4-year)': w(bsPercent, 35),
    if (profRoute == TeachingProfRoute.adeMed) ...{
      'ADE/BEd': w(profPercent, 15),
      'MEd': w(medPercent, 5),
    },
    if (profRoute == TeachingProfRoute.bsEducation)
      'BS/MA Education': w(bsEducationPercent, 20),
    'MS/MPhil': w(msPercent, 5),
    'PhD': w(phdPercent, 5),
  };
  return TeachingAcademicResult(
    academic: parts.values.fold(0.0, (s, v) => s + v),
    parts: parts,
    testMarks: testMarks,
  );
}

class KppscAcademicResult {
  const KppscAcademicResult({
    required this.exact,
    required this.rounded,
    required this.estimate100,
  });

  /// Academic marks out of 20, exact.
  final double exact;

  /// Exact rounded to 2 decimals (display value).
  final double rounded;

  /// Estimate out of 100 incl. optional extras; null when no extras given.
  final double? estimate100;
}

/// KPPSC academic /20 from the last 4 exams' percents:
/// average percent scaled to 20. Optional Hifz/distinction marks and a
/// screening-test percent produce a clearly-labelled /100 estimate
/// (screening scaled to 80); the official advertisement governs.
KppscAcademicResult kppscAcademic(
  List<double> lastFourPercents, {
  double hifzMarks = 0,
  double distinctionMarks = 0,
  double? screeningPercent,
}) {
  final usable = lastFourPercents.where((p) => p > 0).take(4).toList();
  final avg = usable.isEmpty
      ? 0.0
      : usable.fold(0.0, (s, p) => s + p.clamp(0, 100)) / usable.length;
  final exact = avg * 20 / 100;
  final hasExtras =
      hifzMarks > 0 || distinctionMarks > 0 || screeningPercent != null;
  final estimate = hasExtras
      ? (exact +
                hifzMarks +
                distinctionMarks +
                (screeningPercent ?? 0).clamp(0, 100) * 80 / 100)
            .clamp(0, 100)
            .toDouble()
      : null;
  return KppscAcademicResult(
    exact: exact,
    rounded: double.parse(exact.toStringAsFixed(2)),
    estimate100: estimate,
  );
}

/// MDCAT/KMU aggregate: Matric 10 + FSc 40 + MDCAT 50 (percents in).
double mdcatAggregate({
  double matricPercent = 0,
  double fscPercent = 0,
  double mdcatPercent = 0,
}) =>
    matricPercent.clamp(0, 100) * 0.10 +
    fscPercent.clamp(0, 100) * 0.40 +
    mdcatPercent.clamp(0, 100) * 0.50;

class MdcatReverseResult {
  const MdcatReverseResult({
    required this.neededPercent,
    required this.neededMarks,
    required this.feasible,
  });
  final double neededPercent;

  /// Marks needed out of [total] (default MDCAT 200).
  final double neededMarks;
  final bool feasible;
}

/// Reverse: MDCAT marks needed for a target aggregate.
MdcatReverseResult mdcatMarksNeeded({
  required double targetAggregate,
  double matricPercent = 0,
  double fscPercent = 0,
  double total = 200,
}) {
  final base =
      matricPercent.clamp(0, 100) * 0.10 + fscPercent.clamp(0, 100) * 0.40;
  final neededPercent = (targetAggregate - base) / 0.50;
  return MdcatReverseResult(
    neededPercent: neededPercent,
    neededMarks: neededPercent * total / 100,
    feasible: neededPercent >= 0 && neededPercent <= 100,
  );
}
