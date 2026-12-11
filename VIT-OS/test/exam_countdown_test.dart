import 'package:campus_os/features/exams/exam_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('exam countdown uses calendar dates', () {
    expect(daysUntilExam(DateTime(2027, 1, 2), DateTime(2027, 1, 1, 23)), 1);
    expect(daysUntilExam(DateTime(2027, 1, 1), DateTime(2027, 1, 1, 23)), 0);
    expect(daysUntilExam(DateTime(2026, 12, 31), DateTime(2027, 1, 1)), -1);
  });
}
