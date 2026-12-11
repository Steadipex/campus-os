import 'package:campus_os/features/auth/auth_provider.dart';
import 'package:campus_os/features/tasks/presentation/tasks_screen.dart';
import 'package:campus_os/features/tasks/task_reminders.dart';
import 'package:campus_os/features/timetable/models/timetable_entry.dart';
import 'package:campus_os/features/timetable/providers/timetable_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

TimetableEntry? nextClassToday(List<TimetableEntry> entries, DateTime now) {
  final upcoming = entries.where((entry) {
    final start = DateTime(now.year, now.month, now.day, entry.startTime.hour, entry.startTime.minute);
    return start.isAfter(now);
  }).toList()..sort((a, b) => a.startTime.compareTo(b.startTime));
  return upcoming.isEmpty ? null : upcoming.first;
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(authProvider).value;
    final now = DateTime.now();
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
    final day = now.weekday <= days.length ? days[now.weekday - 1] : null;
    return Scaffold(
      appBar: AppBar(title: const Text('CampusOS')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text(account == null ? 'Welcome to CampusOS' : 'Hello, ${account.name}', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        const Text('Timetable information below is demo data, not live VTOP data.'),
        const SizedBox(height: 24),
        Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Today’s classes', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (day == null) const Text('No demo classes scheduled for Sunday.') else ref.watch(timetableProvider(day)).when(
            loading: () => const CircularProgressIndicator(),
            error: (_, _) => TextButton(onPressed: () => ref.invalidate(timetableProvider(day)), child: const Text('Could not load timetable. Retry')),
            data: (entries) {
              final next = nextClassToday(entries, now);
              if (entries.isEmpty) return const Text('No classes scheduled today.');
              if (next == null) return Text('${entries.length} classes today · No upcoming classes today.');
              final time = TimeOfDay.fromDateTime(next.startTime).format(context);
              return Text('${entries.length} classes today\nNext: ${next.courseName} at $time · ${next.venue}');
            },
          ),
        ]))),
        const SizedBox(height: 16),
        Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Your tasks', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (account == null) const Text('Sign in to see your tasks.') else ref.watch(tasksProvider).when(
            loading: () => const CircularProgressIndicator(),
            error: (_, _) => TextButton(onPressed: () => ref.invalidate(tasksProvider), child: const Text('Could not load tasks. Retry')),
            data: (tasks) {
              final pending = tasks.where((task) => task['completed'] == false).length;
              final reminders = taskReminders(tasks, now);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$pending pending ${pending == 1 ? 'task' : 'tasks'}'),
                  if (reminders.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text('Deadline reminders'),
                    for (final reminder in reminders.take(5))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(reminder.days < 0 ? Icons.warning_amber : Icons.event_outlined),
                        title: Text(reminder.title),
                        subtitle: Text('${reminderLabel(reminder.days)} · ${MaterialLocalizations.of(context).formatMediumDate(reminder.due)}'),
                      ),
                    if (reminders.length > 5)
                      Text('${reminders.length - 5} more in Tasks'),
                  ],
                ],
              );
            },
          ),
        ]))),
      ]),
    );
  }
}
