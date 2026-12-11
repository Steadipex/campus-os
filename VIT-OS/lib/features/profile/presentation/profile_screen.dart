import 'package:flutter/material.dart';
import 'package:campus_os/features/auth/auth_provider.dart';
import 'package:campus_os/features/auth/change_password_screen.dart';
import 'package:campus_os/features/auth/login_screen.dart';
import 'package:campus_os/features/exams/exam_screen.dart';
import 'package:campus_os/features/materials/materials_screen.dart';
import 'package:campus_os/features/tasks/deadline_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_os/core/theme/app_theme.dart';
import 'package:campus_os/features/attendance/presentation/attendance_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _editName(BuildContext context, WidgetRef ref, String current) async {
    final controller = TextEditingController(text: current);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit name'),
        content: TextField(controller: controller, maxLength: 120, decoration: const InputDecoration(labelText: 'Name')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (!context.mounted || name == null) return;
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Name cannot be blank.')));
      return;
    }
    try {
      await ref.read(authProvider.notifier).updateName(name);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not update your name. Try again.')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(authProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const CircleAvatar(radius: 42, child: Icon(Icons.person, size: 44)),
          const SizedBox(height: 16),
          Center(
            child: Text(
              account?.name ?? 'Student',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              'VIT-AP University',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          const SizedBox(height: 28),
          Card(child: ListTile(
            leading: const Icon(Icons.email_outlined),
            title: const Text('Email'),
            subtitle: Text(account?.email ?? 'Not signed in'),
          )),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.account_circle_outlined),
                  title: Text(account?.name ?? 'Not signed in'),
                  subtitle: account == null ? null : Text(account.email),
                  trailing: TextButton(
                    onPressed: () async {
                      if (account == null) {
                        await Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const LoginScreen(),
                          ),
                        );
                      } else {
                        try {
                          await ref.read(authProvider.notifier).logout();
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Could not sign out. Check your connection and retry.',
                                ),
                              ),
                            );
                          }
                        }
                      }
                    },
                    child: Text(account == null ? 'Sign in' : 'Sign out'),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Appearance'),
                  trailing: DropdownButton<ThemeMode>(
                    value: ref.watch(themeModeProvider),
                    onChanged: (mode) {
                      if (mode != null) {
                        ref.read(themeModeProvider.notifier).setMode(mode);
                      }
                    },
                    items: const [
                      DropdownMenuItem(
                        value: ThemeMode.system,
                        child: Text('System'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.light,
                        child: Text('Light'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.dark,
                        child: Text('Dark'),
                      ),
                    ],
                  ),
                ),
                if (account != null)
                  ListTile(
                    leading: const Icon(Icons.edit_outlined),
                    title: const Text('Edit name'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _editName(context, ref, account.name),
                  ),
                if (supportsDeadlineNotifications && account != null)
                  SwitchListTile(
                    title: const Text('Task notifications'),
                    subtitle: const Text('Around 9 AM on the due date, with device permission.'),
                    value: ref.watch(deadlineSettingsProvider).value ?? false,
                    onChanged: (enabled) async {
                      try {
                        await ref.read(deadlineSettingsProvider.notifier).setEnabled(enabled);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Could not update notification settings.')),
                          );
                        }
                      }
                    },
                  ),
                if (account != null)
                  ListTile(
                    leading: const Icon(Icons.lock_outline),
                    title: const Text('Change password'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ChangePasswordScreen())),
                  ),
                if (account != null)
                  ListTile(
                    leading: const Icon(Icons.logout),
                    title: const Text('Sign out all devices'),
                    onTap: () async {
                      final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
                        title: const Text('Sign out all devices?'),
                        content: const Text('You will need to sign in again on this device and all other devices.'),
                        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sign out all'))],
                      ));
                      if (confirmed != true || !context.mounted) return;
                      try {
                        await ref.read(authProvider.notifier).logoutAll();
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not sign out all devices. Try again.')));
                        }
                      }
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.calculate_outlined),
                  title: const Text('Attendance calculator'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AttendanceScreen(),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.event_note_outlined),
                  title: const Text('Exam schedule'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ExamScreen())),
                ),
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf_outlined),
                  title: const Text('Study materials'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => const MaterialsScreen(),
                  )),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
