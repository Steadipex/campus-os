import 'package:campus_os/features/home/presentation/home_screen.dart';
import 'package:campus_os/features/timetable/models/timetable_entry.dart';
import 'package:flutter_test/flutter_test.dart';

TimetableEntry entry(int hour) => TimetableEntry(courseCode: 'TEST', courseName: 'Demo', slot: 'A', venue: '101', faculty: 'Demo', day: 'Monday', startTime: DateTime(2026, 1, 1, hour), endTime: DateTime(2026, 1, 1, hour + 1));

void main() {
  test('next class ignores earlier classes and sorts remaining classes', () {
    expect(nextClassToday([entry(14), entry(9), entry(11)], DateTime(2026, 12, 14, 10))?.startTime.hour, 11);
    expect(nextClassToday([entry(9)], DateTime(2026, 12, 14, 10)), isNull);
  });
}
