import 'dart:convert';
import 'dart:typed_data';

import 'package:campus_os/core/network/api_client.dart';
import 'package:campus_os/features/auth/auth_provider.dart';
import 'package:campus_os/features/courses/presentation/courses_screen.dart';
import 'package:campus_os/features/tasks/presentation/tasks_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeApi implements HttpClientAdapter {
  bool revoked = false;
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    if (path == '/api/auth/logout') {
      revoked = true;
      return ResponseBody.fromString('', 204);
    }
    Object body;
    if (path == '/api/auth/login') {
      body = {
        'access_token': 'test-token',
        'user': {'name': 'Student', 'email': 'student@example.com'},
      };
    } else if (path == '/api/auth/me') {
      expect(options.headers['Authorization'], 'Bearer test-token');
      body = {'name': options.method == 'PATCH' ? 'Alice' : 'Student', 'email': 'student@example.com'};
    } else if (path == '/api/courses') {
      expect(options.headers['Authorization'], 'Bearer test-token');
      body = [
        {'id': 1, 'code': 'MTH101', 'name': 'Calculus', 'faculty': '', 'held': 10, 'attended': 8},
      ];
    } else if (path == '/api/tasks') {
      expect(options.headers['Authorization'], 'Bearer test-token');
      body = [
        {'id': 1, 'title': 'Study', 'completed': false},
      ];
    } else {
      body = {'id': 1};
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'registration stores a session, restores it, loads tasks and logs out',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final api = FakeApi();
      final dio = Dio()..httpClientAdapter = api;
      final first = ProviderContainer(
        overrides: [dioProvider.overrideWithValue(dio)],
      );
      await first.read(authProvider.future);
      await first
          .read(authProvider.notifier)
          .register('Student', 'student@example.com', 'a long password');
      expect(first.read(authProvider).value?.name, 'Student');
      first.dispose();
      final restored = ProviderContainer(
        overrides: [dioProvider.overrideWithValue(dio)],
      );
      addTearDown(restored.dispose);
      expect(
        (await restored.read(authProvider.future))?.email,
        'student@example.com',
      );
      expect(
        (await restored.read(tasksProvider.future)).single['title'],
        'Study',
      );
      await restored.read(authProvider.notifier).updateName('Alice');
      expect(restored.read(authProvider).value?.name, 'Alice');
      final courses = await restored.read(coursesProvider('test-token').future);
      expect(courses.single.code, 'MTH101');
      expect(courses.single.attended, 8);
      await restored.read(authProvider.notifier).logout();
      expect(api.revoked, isTrue);
      expect(
        await const FlutterSecureStorage().read(key: 'campusos_session'),
        isNull,
      );
    },
  );
}
