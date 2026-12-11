import 'package:campus_os/core/network/api_client.dart';
import 'package:campus_os/features/auth/auth_provider.dart';
import 'package:campus_os/features/auth/login_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef Course = ({
  int id,
  String code,
  String name,
  String faculty,
  int attended,
  int held,
});

Options _authorization(String token) =>
    Options(headers: {'Authorization': 'Bearer $token'});

final coursesProvider = FutureProvider.autoDispose
    .family<List<Course>, String>((ref, token) async {
      final response = await ref.watch(dioProvider).get<List<dynamic>>(
        '/api/courses',
        options: _authorization(token),
      );
      return response.data!.map((row) {
        final course = row as Map<String, dynamic>;
        return (
          id: course['id'] as int,
          code: course['code'] as String,
          name: course['name'] as String,
          faculty: course['faculty'] as String,
          attended: course['attended'] as int,
          held: course['held'] as int,
        );
      }).toList();
    });

class CoursesScreen extends ConsumerWidget {
  const CoursesScreen({super.key});

  Future<void> _save(BuildContext context, WidgetRef ref, String token, [Course? course]) async {
    final data = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => _CourseForm(course: course),
    );
    if (data == null || !context.mounted) return;
    await _mutate(context, ref, token, (dio, options) {
      if (course == null) {
        return dio.post<void>('/api/courses', data: data, options: options);
      }
      return dio.put<void>('/api/courses/${course.id}', data: data, options: options);
    });
  }

  Future<void> _mutate(
    BuildContext context,
    WidgetRef ref,
    String token,
    Future<Response<void>> Function(Dio, Options) request,
  ) async {
    if (ref.read(authProvider).value?.token != token) return;
    try {
      await request(ref.read(dioProvider), _authorization(token));
      if (context.mounted) ref.invalidate(coursesProvider(token));
    } on DioException catch (error) {
      if (!context.mounted) return;
      if (error.response?.statusCode == 401 && ref.read(authProvider).value?.token == token) {
        await ref.read(authProvider.notifier).clearExpiredSession();
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the change. Please try again.')),
        );
      }
    }
  }

  Future<void> _editAttendance(
    BuildContext context, WidgetRef ref, String token, Course course,
  ) async {
    final data = await showDialog<Map<String, int>>(
      context: context,
      builder: (_) => _AttendanceForm(course: course),
    );
    if (data == null || !context.mounted) return;
    await _mutate(context, ref, token, (dio, options) => dio.put<void>(
      '/api/courses/${course.id}/attendance', data: data, options: options,
    ));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final token = auth.value?.token;
    return Scaffold(
      appBar: AppBar(title: const Text('Courses')),
      body: auth.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: TextButton(
          onPressed: () => ref.invalidate(authProvider),
          child: const Text('Could not restore session. Retry'),
        )),
        data: (account) {
          if (account == null) {
            return Center(child: FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
              ),
              child: const Text('Sign in to manage courses'),
            ));
          }
          final token = account.token;
          return ref.watch(coursesProvider(token)).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) {
              final expired = error is DioException && error.response?.statusCode == 401;
              return Center(child: TextButton(
                onPressed: () {
                  if (expired) {
                    ref.read(authProvider.notifier).clearExpiredSession();
                  } else {
                    ref.invalidate(coursesProvider(token));
                  }
                },
                child: Text(expired ? 'Session expired. Sign in again' : 'Could not load courses. Retry'),
              ));
            },
            data: (courses) => courses.isEmpty
                ? const Center(child: Text('No courses added.'))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: courses.length,
                    itemBuilder: (context, index) {
                      final course = courses[index];
                      return Card(child: ListTile(
                        title: Text(course.name),
                        subtitle: Text([
                          course.code,
                          if (course.faculty.isNotEmpty) course.faculty,
                          if (course.held == 0)
                            'No attendance recorded'
                          else
                            '${course.attended}/${course.held} attended (${(100 * course.attended / course.held).toStringAsFixed(1)}%)',
                        ].join(' · ')),
                        onTap: () => _save(context, ref, token, course),
                        trailing: PopupMenuButton<String>(
                          tooltip: 'Course actions',
                          onSelected: (action) async {
                            if (action == 'attendance') {
                              await _editAttendance(context, ref, token, course);
                              return;
                            }
                            if (action == 'edit') {
                              await _save(context, ref, token, course);
                              return;
                            }
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('Remove course?'),
                                content: Text(course.name),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                                  FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove')),
                                ],
                              ),
                            );
                            if (confirmed == true && context.mounted) {
                              await _mutate(context, ref, token, (dio, options) =>
                                dio.delete<void>('/api/courses/${course.id}', options: options));
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'attendance', child: Text('Record attendance')),
                            PopupMenuItem(value: 'edit', child: Text('Edit course')),
                            PopupMenuItem(value: 'remove', child: Text('Remove course')),
                          ],
                        ),
                      ));
                    },
                  ),
          );
        },
      ),
      floatingActionButton: token == null ? null : FloatingActionButton(
        onPressed: () => _save(context, ref, token),
        tooltip: 'Add course',
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _AttendanceForm extends StatefulWidget {
  const _AttendanceForm({required this.course});
  final Course course;

  @override
  State<_AttendanceForm> createState() => _AttendanceFormState();
}

class _AttendanceFormState extends State<_AttendanceForm> {
  final _form = GlobalKey<FormState>();
  late final _attended = TextEditingController(text: '${widget.course.attended}');
  late final _held = TextEditingController(text: '${widget.course.held}');

  @override
  void dispose() {
    _attended.dispose();
    _held.dispose();
    super.dispose();
  }

  String? _validateCount(String? value) {
    final count = int.tryParse(value?.trim() ?? '');
    return count == null || count < 0 || count > 10000
        ? 'Enter a whole number from 0 to 10,000.' : null;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Record attendance'),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Enter your running totals for this course.'),
        TextFormField(
          controller: _held,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Classes held'),
          validator: _validateCount,
        ),
        TextFormField(
          controller: _attended,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Classes attended'),
          validator: (value) {
            final error = _validateCount(value);
            if (error != null) return error;
            final held = int.tryParse(_held.text.trim());
            if (held != null && int.parse(value!.trim()) > held) {
              return 'Cannot exceed classes held.';
            }
            return null;
          },
        ),
      ]),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.pop(context, {
            'attended': int.parse(_attended.text.trim()),
            'held': int.parse(_held.text.trim()),
          });
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class _CourseForm extends StatefulWidget {
  const _CourseForm({this.course});
  final Course? course;

  @override
  State<_CourseForm> createState() => _CourseFormState();
}

class _CourseFormState extends State<_CourseForm> {
  final _form = GlobalKey<FormState>();
  late final _code = TextEditingController(text: widget.course?.code);
  late final _name = TextEditingController(text: widget.course?.name);
  late final _faculty = TextEditingController(text: widget.course?.faculty);

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _faculty.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.course == null ? 'Add course' : 'Edit course'),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: _code, maxLength: 20, validator: _required, decoration: const InputDecoration(labelText: 'Course code')),
        TextFormField(controller: _name, maxLength: 200, validator: _required, decoration: const InputDecoration(labelText: 'Course name')),
        TextFormField(controller: _faculty, maxLength: 150, decoration: const InputDecoration(labelText: 'Faculty (optional)')),
      ]),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.pop(context, {
            'code': _code.text.trim(),
            'name': _name.text.trim(),
            'faculty': _faculty.text.trim(),
          });
        },
        child: const Text('Save'),
      ),
    ],
  );
}
