import 'package:campus_os/features/tasks/task_reminders.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reminds about pending overdue and upcoming calendar deadlines', () {
    final reminders = taskReminders([
      {'title': 'Next week', 'due_date': '2027-01-08', 'completed': false},
      {'title': 'Tomorrow', 'due_date': '2027-01-02', 'completed': false},
      {'title': 'Old', 'due_date': '2026-12-30', 'completed': false},
      {'title': 'Today', 'due_date': '2027-01-01', 'completed': false},
      {'title': 'Later', 'due_date': '2027-01-09', 'completed': false},
      {'title': 'Done', 'due_date': '2027-01-01', 'completed': true},
      {'title': 'No date', 'due_date': null, 'completed': false},
    ], DateTime(2027, 1, 1, 23, 30));
    expect(reminders.map((item) => item.title), ['Old', 'Today', 'Tomorrow', 'Next week']);
    expect(reminders.map((item) => reminderLabel(item.days)),
        ['Overdue', 'Due today', 'Due tomorrow', 'Due in 7 days']);
  });
}
