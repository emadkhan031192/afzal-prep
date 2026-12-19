import 'package:afzal_prep/features/prep/calc_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('academicAggregate', () {
    test('matches the design example (73.27%)', () {
      final result = academicAggregate(const [
        QualificationMarks(obtained: 980, total: 1100, weightPercent: 20),
        QualificationMarks(obtained: 860, total: 1100, weightPercent: 30),
        QualificationMarks(obtained: 640, total: 1000, weightPercent: 50),
      ]);
      expect(result, closeTo(73.27, 0.01));
    });

    test('normalises when weights do not sum to 100', () {
      final result = academicAggregate(const [
        QualificationMarks(obtained: 50, total: 100, weightPercent: 1),
        QualificationMarks(obtained: 100, total: 100, weightPercent: 1),
      ]);
      expect(result, closeTo(75, 0.001));
    });

    test('null for empty / zero weight', () {
      expect(academicAggregate(const []), isNull);
      expect(
        academicAggregate(const [
          QualificationMarks(obtained: 1, total: 2, weightPercent: 0),
        ]),
        isNull,
      );
    });
  });

  group('percentage', () {
    test('842/1100 = 76.55%', () {
      expect(percentageOf(842, 1100), closeTo(76.55, 0.01));
    });
    test('marks for target', () {
      expect(marksForTarget(80, 1100), closeTo(880, 0.001));
      expect(marksForTarget(80, 0), isNull);
    });
  });

  group('ageOnClosingDate', () {
    test('design example: born 14-3-2001, closing 10-1-2027, limit 25', () {
      final r = ageOnClosingDate(
        dateOfBirth: DateTime(2001, 3, 14),
        closingDate: DateTime(2027, 1, 10),
        maxAgeYears: 25,
      );
      expect(r.years, 25);
      expect(r.months, 9);
      expect(r.days, 27);
      expect(r.eligible, isFalse);
    });

    test('exactly at limit on closing date is eligible', () {
      final r = ageOnClosingDate(
        dateOfBirth: DateTime(2002, 1, 10),
        closingDate: DateTime(2027, 1, 10),
        maxAgeYears: 25,
      );
      expect(r.years, 25);
      expect(r.months, 0);
      expect(r.days, 0);
      expect(r.eligible, isTrue);
    });

    test('one day past limit is not eligible; relaxation saves it', () {
      final over = ageOnClosingDate(
        dateOfBirth: DateTime(2002, 1, 9),
        closingDate: DateTime(2027, 1, 10),
        maxAgeYears: 25,
      );
      expect(over.eligible, isFalse);

      final relaxed = ageOnClosingDate(
        dateOfBirth: DateTime(2002, 1, 9),
        closingDate: DateTime(2027, 1, 10),
        maxAgeYears: 25,
        relaxationYears: 5,
      );
      expect(relaxed.eligible, isTrue);
      expect(relaxed.effectiveLimitYears, 30);
    });
  });
}
