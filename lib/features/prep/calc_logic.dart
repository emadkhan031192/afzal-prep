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
  });
  final int years;
  final int months;
  final int days;
  final bool eligible;
  final int effectiveLimitYears;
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
  final eligible = !closing.isAfter(limitBirthday);

  return AgeResult(
    years: years,
    months: months,
    days: days,
    eligible: eligible,
    effectiveLimitYears: limit,
  );
}
