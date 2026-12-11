import 'package:campus_os/core/network/api_client.dart';
import 'package:campus_os/features/auth/auth_provider.dart';
import 'package:campus_os/features/auth/login_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

int daysUntilExam(DateTime exam, DateTime today) =>
    DateTime.utc(exam.year, exam.month, exam.day)
        .difference(DateTime.utc(today.year, today.month, today.day)).inDays;

final examsProvider = FutureProvider.autoDispose<List<dynamic>>((ref) async {
  final account = ref.watch(authProvider).value;
  if (account == null) return [];
  try {
    final response = await ref.watch(dioProvider).get<List<dynamic>>(
      '/api/exams', options: Options(headers: {'Authorization': 'Bearer ${account.token}'}));
    return response.data ?? [];
  } on DioException catch (error) {
    if (error.response?.statusCode == 401) {
      await ref.read(authProvider.notifier).clearExpiredSession();
    }
    rethrow;
  }
});

class ExamScreen extends ConsumerWidget {
  const ExamScreen({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref, {Map<String, dynamic>? exam}) async {
    final title = TextEditingController(text: exam?['title'] as String?);
    final venue = TextEditingController(text: exam?['venue'] as String?);
    DateTime? date = exam == null ? null : DateTime.parse(exam['exam_date'] as String);
    final confirmed = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(
      builder: (context, update) => AlertDialog(title: Text(exam == null ? 'Add exam' : 'Edit exam'), content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, maxLength: 200, decoration: const InputDecoration(labelText: 'Exam name')),
        TextField(controller: venue, maxLength: 100, decoration: const InputDecoration(labelText: 'Venue (optional)')),
        TextButton(onPressed: () async {
          final selected = await showDatePicker(context: context, initialDate: date ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
          if (selected != null && context.mounted) update(() => date = selected);
        }, child: Text(date == null ? 'Choose exam date' : MaterialLocalizations.of(context).formatMediumDate(date!))),
      ]), actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () { if (title.text.trim().isNotEmpty && date != null) Navigator.pop(context, true); }, child: const Text('Save')),
      ]),
    ));
    final name = title.text.trim();
    final place = venue.text.trim();
    title.dispose();
    venue.dispose();
    if (confirmed != true || date == null || !context.mounted) return;
    await _request(context, ref, exam == null ? 'POST' : 'PUT', id: exam?['id'] as int?, data: {'title': name, 'venue': place, 'exam_date': date!.toIso8601String().substring(0, 10)});
  }

  Future<void> _request(BuildContext context, WidgetRef ref, String method, {Map<String, dynamic>? data, int? id}) async {
    final account = ref.read(authProvider).value;
    if (account == null) return;
    try {
      await ref.read(dioProvider).request<void>(id == null ? '/api/exams' : '/api/exams/$id', data: data, options: Options(method: method, headers: {'Authorization': 'Bearer ${account.token}'}));
      ref.invalidate(examsProvider);
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        await ref.read(authProvider.notifier).clearExpiredSession();
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not update exam. Please try again.')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    return Scaffold(appBar: AppBar(title: const Text('Exam schedule')), body: auth.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(child: TextButton(onPressed: () => ref.invalidate(authProvider), child: const Text('Could not restore session. Retry'))),
      data: (account) {
        if (account == null) return Center(child: FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const LoginScreen())), child: const Text('Sign in to manage exams')));
        return Column(children: [
          const Padding(padding: EdgeInsets.all(16), child: Text('Your own entries; not synced with VTOP.')),
          Expanded(child: ref.watch(examsProvider).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(child: TextButton(onPressed: () => ref.invalidate(examsProvider), child: const Text('Could not load exams. Retry'))),
            data: (exams) => exams.isEmpty ? const Center(child: Text('No exams added.')) : ListView.builder(itemCount: exams.length, itemBuilder: (context, index) {
              final exam = exams[index] as Map<String, dynamic>;
              final date = DateTime.parse(exam['exam_date'] as String);
              final days = daysUntilExam(date, DateTime.now());
              final countdown = days < 0 ? 'Past' : days == 0 ? 'Today' : '$days days remaining';
              final venue = exam['venue'] as String;
              return ListTile(title: Text(exam['title'] as String), subtitle: Text('${MaterialLocalizations.of(context).formatMediumDate(date)} · $countdown${venue.isEmpty ? '' : ' · $venue'}'), trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: 'Edit exam', icon: const Icon(Icons.edit_outlined), onPressed: () => _add(context, ref, exam: exam)),
                IconButton(tooltip: 'Delete exam', icon: const Icon(Icons.delete_outline), onPressed: () => _request(context, ref, 'DELETE', id: exam['id'] as int)),
              ]));
            }),
          )),
        ]);
      },
    ), floatingActionButton: auth.value == null ? null : FloatingActionButton(onPressed: () => _add(context, ref), tooltip: 'Add exam', child: const Icon(Icons.add)));
  }
}
