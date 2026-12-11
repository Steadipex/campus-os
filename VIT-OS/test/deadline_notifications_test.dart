import 'package:campus_os/features/tasks/deadline_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only future incomplete deadlines get a scheduled notification', () {
    final entries = scheduleTaskDeadlines([
      {'id': 2, 'completed': false, 'due_date': '2027-01-03'},
      {'id': 1, 'completed': false, 'due_date': '2027-01-02'},
      {'id': 3, 'completed': true, 'due_date': '2027-01-02'},
      {'id': 4, 'completed': false, 'due_date': '2027-01-01'},
      {'id': 5, 'completed': false, 'due_date': null},
    ], DateTime(2027, 1, 1, 10));
    expect(entries.map((entry) => entry['id']), [1, 2]);
    expect(entries.first['at'], DateTime(2027, 1, 2, 9).millisecondsSinceEpoch);
  });
}
