import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Override at build time when the API is not reachable at localhost:
/// --dart-define=CAMPUSOS_API_URL=http://10.0.2.2:8000 (Android emulator)
final dioProvider = Provider<Dio>((ref) {
  const baseUrl = String.fromEnvironment(
    'CAMPUSOS_API_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  if (kReleaseMode && Uri.parse(baseUrl).scheme != 'https') {
    throw StateError('Release builds require an HTTPS API URL.');
  }

  return Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
      headers: const {'Accept': 'application/json'},
    ),
  );
});
