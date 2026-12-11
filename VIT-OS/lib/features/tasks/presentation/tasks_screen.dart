import 'package:campus_os/core/network/api_client.dart';
import 'package:campus_os/features/auth/auth_provider.dart';
import 'package:campus_os/features/auth/login_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final tasksProvider = FutureProvider.autoDispose<List<dynamic>>((ref) async {
  final account = ref.watch(authProvider).value;
  if (account == null) return [];
  try {
    final response = await ref
        .watch(dioProvider)
        .get<List<dynamic>>(
          '/api/tasks',
          options: Options(
            headers: {'Authorization': 'Bearer ${account.token}'},
          ),
        );
    return response.data ?? [];
  } on DioException catch (error) {
    if (error.response?.statusCode == 401) {
      await ref.read(authProvider.notifier).clearExpiredSession();
    }
    rethrow;
  }
});

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  Future<void> _change(
    BuildContext context,
    WidgetRef ref, {
    String? title,
    DateTime? dueDate,
    int? id,
    bool? completed,
    bool delete = false,
  }) async {
    final account = ref.read(authProvider).value;
    if (account == null) return;
    final dio = ref.read(dioProvider);
    final options = Options(
      headers: {'Authorization': 'Bearer ${account.token}'},
    );
    try {
      if (title != null) {
        await dio.post<void>(
          '/api/tasks',
          data: {
            'title': title,
            'due_date': dueDate?.toIso8601String().substring(0, 10),
          },
          options: options,
        );
      } else if (delete) {
        await dio.delete<void>('/api/tasks/$id', options: options);
      } else {
        await dio.patch<void>(
          '/api/tasks/$id',
          data: {'completed': completed},
          options: options,
        );
      }
      ref.invalidate(tasksProvider);
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        await ref.read(authProvider.notifier).clearExpiredSession();
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update task. Please try again.'),
          ),
        );
      }
    }
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    DateTime? dueDate;
    final title = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('New task'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                maxLength: 200,
                decoration: const InputDecoration(labelText: 'Task title'),
              ),
              TextButton.icon(
                onPressed: () async {
                  final now = DateTime.now();
                  final selected = await showDatePicker(
                    context: context,
                    initialDate: dueDate ?? now,
                    firstDate: DateTime(now.year - 1),
                    lastDate: DateTime(now.year + 10),
                  );
                  if (selected != null) {
                    setDialogState(() => dueDate = selected);
                  }
                },
                icon: const Icon(Icons.event_outlined),
                label: Text(
                  dueDate == null
                      ? 'Add due date (optional)'
                      : 'Due ${MaterialLocalizations.of(context).formatMediumDate(dueDate!)}',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (context.mounted && title != null && title.isNotEmpty) {
      await _change(context, ref, title: title, dueDate: dueDate);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Tasks')),
      body: auth.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(authProvider),
            child: const Text('Could not restore session. Retry'),
          ),
        ),
        data: (account) {
          if (account == null) {
            return Center(
              child: FilledButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
                ),
                child: const Text('Sign in to manage tasks'),
              ),
            );
          }
          return ref
              .watch(tasksProvider)
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(
                  child: TextButton(
                    onPressed: () => ref.invalidate(tasksProvider),
                    child: const Text('Could not load tasks. Retry'),
                  ),
                ),
                data: (tasks) => tasks.isEmpty
                    ? const Center(child: Text('No tasks yet.'))
                    : ListView.builder(
                        itemCount: tasks.length,
                        itemBuilder: (context, index) {
                          final task = tasks[index] as Map<String, dynamic>;
                          final due = task['due_date'] == null
                              ? null
                              : DateTime.tryParse(task['due_date'] as String);
                          final today = DateUtils.dateOnly(DateTime.now());
                          final overdue =
                              due != null &&
                              due.isBefore(today) &&
                              !(task['completed'] as bool);
                          return CheckboxListTile(
                            value: task['completed'] as bool,
                            title: Text(task['title'] as String),
                            subtitle: due == null
                                ? null
                                : Text(
                                    '${overdue ? 'Overdue · ' : 'Due '}${MaterialLocalizations.of(context).formatMediumDate(due)}',
                                    style: overdue
                                        ? TextStyle(
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.error,
                                          )
                                        : null,
                                  ),
                            onChanged: (value) => _change(
                              context,
                              ref,
                              id: task['id'] as int,
                              completed: value ?? false,
                            ),
                            secondary: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              tooltip: 'Delete task',
                              onPressed: () => _change(
                                context,
                                ref,
                                id: task['id'] as int,
                                delete: true,
                              ),
                            ),
                          );
                        },
                      ),
              );
        },
      ),
      floatingActionButton: auth.value == null
          ? null
          : FloatingActionButton(
              onPressed: () => _add(context, ref),
              tooltip: 'Add task',
              child: const Icon(Icons.add),
            ),
    );
  }
}
