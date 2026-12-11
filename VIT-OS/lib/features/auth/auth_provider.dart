import 'package:campus_os/core/network/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Account {
  const Account({required this.token, required this.name, required this.email});
  final String token, name, email;
}

final secureStorageProvider = Provider<FlutterSecureStorage>(
  (ref) => const FlutterSecureStorage(),
);

final authProvider = AsyncNotifierProvider<AuthNotifier, Account?>(
  AuthNotifier.new,
);

class AuthNotifier extends AsyncNotifier<Account?> {
  static const _key = 'campusos_session';

  @override
  Future<Account?> build() async {
    final token = await ref.read(secureStorageProvider).read(key: _key);
    if (token == null) return null;
    try {
      final response = await ref
          .read(dioProvider)
          .get<Map<String, dynamic>>(
            '/api/auth/me',
            options: Options(headers: {'Authorization': 'Bearer $token'}),
          );
      final user = response.data!;
      return Account(
        token: token,
        name: user['name'] as String,
        email: user['email'] as String,
      );
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        await ref.read(secureStorageProvider).delete(key: _key);
        return null;
      }
      rethrow;
    }
  }

  Future<void> login(String email, String password) async {
    final response = await ref
        .read(dioProvider)
        .post<Map<String, dynamic>>(
          '/api/auth/login',
          data: {'email': email, 'password': password},
        );
    final data = response.data!;
    final token = data['access_token'] as String;
    final user = data['user'] as Map<String, dynamic>;
    await ref.read(secureStorageProvider).write(key: _key, value: token);
    state = AsyncData(
      Account(
        token: token,
        name: user['name'] as String,
        email: user['email'] as String,
      ),
    );
  }

  Future<void> register(String name, String email, String password) async {
    await ref
        .read(dioProvider)
        .post<void>(
          '/api/auth/register',
          data: {'name': name, 'email': email, 'password': password},
        );
    await login(email, password);
  }

  Future<void> updateName(String name) async {
    final account = state.value;
    if (account == null) throw StateError('Not signed in');
    final response = await ref.read(dioProvider).patch<Map<String, dynamic>>(
      '/api/auth/me',
      data: {'name': name},
      options: Options(headers: {'Authorization': 'Bearer ${account.token}'}),
    );
    final user = response.data!;
    state = AsyncData(Account(token: account.token, name: user['name'] as String, email: user['email'] as String));
  }

  Future<void> logout() async {
    final account = state.value;
    if (account == null) return;
    try {
      await ref
          .read(dioProvider)
          .post<void>(
            '/api/auth/logout',
            options: Options(
              headers: {'Authorization': 'Bearer ${account.token}'},
            ),
          );
    } on DioException catch (error) {
      if (error.response?.statusCode != 401) rethrow;
    }
    await ref.read(secureStorageProvider).delete(key: _key);
    state = const AsyncData(null);
  }

  Future<void> clearExpiredSession() async {
    await ref.read(secureStorageProvider).delete(key: _key);
    state = const AsyncData(null);
  }

  Future<void> logoutAll() async {
    final account = state.value;
    if (account == null) return;
    try {
      await ref.read(dioProvider).post<void>('/api/auth/logout-all', options: Options(headers: {'Authorization': 'Bearer ${account.token}'}));
    } on DioException catch (error) {
      if (error.response?.statusCode != 401) rethrow;
    }
    await clearExpiredSession();
  }
}
