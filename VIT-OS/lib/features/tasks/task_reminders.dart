typedef TaskReminder = ({String title, DateTime due, int days});

List<TaskReminder> taskReminders(Iterable<dynamic> tasks, DateTime now) {
  final today = DateTime.utc(now.year, now.month, now.day);
  final reminders = <TaskReminder>[];
  for (final task in tasks) {
    if (task['completed'] != false) continue;
    final value = task['due_date'];
    final due = value is String ? DateTime.tryParse(value) : null;
    if (due == null) continue;
    final days = DateTime.utc(due.year, due.month, due.day).difference(today).inDays;
    if (days <= 7) {
      reminders.add((title: task['title'] as String, due: due, days: days));
    }
  }
  reminders.sort((a, b) => a.days.compareTo(b.days));
  return reminders;
}

String reminderLabel(int days) => switch (days) {
  < 0 => 'Overdue',
  0 => 'Due today',
  1 => 'Due tomorrow',
  _ => 'Due in $days days',
};
