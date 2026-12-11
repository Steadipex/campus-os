import 'package:campus_os/features/attendance/attendance_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('calculates classes required and recognizes a met target', () {
    expect(classesNeeded(attended: 6, held: 10, targetPercent: 75), 6);
    expect(classesNeeded(attended: 8, held: 10, targetPercent: 75), 0);
  });
  test('rejects invalid input', () {
    expect(
      () => classesNeeded(attended: 11, held: 10, targetPercent: 75),
      throwsArgumentError,
    );
    expect(
      () => classesNeeded(attended: 0, held: 0, targetPercent: 100),
      throwsArgumentError,
    );
  });
}
