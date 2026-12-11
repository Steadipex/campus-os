import 'package:campus_os/features/auth/auth_provider.dart';
import 'package:campus_os/features/tasks/presentation/tasks_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _channel = MethodChannel('campusos/deadlines');
const _key = 'campusos_deadline_notifications';
bool get supportsDeadlineNotifications => !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

List<Map<String, int>> scheduleTaskDeadlines(Iterable<dynamic> tasks, DateTime now) {
  final entries = <Map<String, int>>[];
  for (final task in tasks) {
    final id = task['id'];
    final date = task['due_date'];
    if (id is! int || date is! String || task['completed'] != false) continue;
    final due = DateTime.tryParse(date);
    if (due == null) continue;
    final at = DateTime(due.year, due.month, due.day, 9);
    if (at.isAfter(now)) {
      entries.add({'id': id, 'at': at.millisecondsSinceEpoch});
    }
  }
  entries.sort((a, b) => a['at']!.compareTo(b['at']!));
  return entries.take(60).toList();
}

final deadlineSettingsProvider = AsyncNotifierProvider<DeadlineSettings, bool>(
  DeadlineSettings.new,
);

class DeadlineSettings extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async =>
      supportsDeadlineNotifications &&
      await ref.read(secureStorageProvider).read(key: _key) == 'enabled';

  Future<void> setEnabled(bool enabled) async {
    if (enabled) await _channel.invokeMethod<void>('permission');
    await ref.read(secureStorageProvider).write(key: _key, value: enabled ? 'enabled' : 'disabled');
    state = AsyncData(enabled);
  }
}

final deadlineSyncProvider = Provider<void>((ref) {
  if (!supportsDeadlineNotifications) return;
  final account = ref.watch(authProvider);
  final enabled = ref.watch(deadlineSettingsProvider).value;
  if (account.isLoading || enabled == null) return;
  if (!enabled || account.value == null) {
    _replace([]);
    return;
  }
  final tasks = ref.watch(tasksProvider);
  if (tasks case AsyncData(:final value) when !tasks.isLoading) {
    _replace(scheduleTaskDeadlines(value, DateTime.now()));
  }
});

Future<void> _replace(List<Map<String, int>> entries) async {
  try {
    await _channel.invokeMethod<void>('replace', entries);
  } on PlatformException catch (error) {
    debugPrint('CampusOS could not update notifications: ${error.code}');
  } on MissingPluginException {
    debugPrint('CampusOS notification channel unavailable.');
  }
}

class DeadlineNotifications extends ConsumerStatefulWidget {
  const DeadlineNotifications({required this.child, super.key});
  final Widget child;

  @override
  ConsumerState<DeadlineNotifications> createState() => _DeadlineNotificationsState();
}

class _DeadlineNotificationsState extends ConsumerState<DeadlineNotifications> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () {
      if (supportsDeadlineNotifications && ref.read(deadlineSettingsProvider).value == true) {
        ref.invalidate(tasksProvider);
      }
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(deadlineSyncProvider);
    return widget.child;
  }
}
