import 'package:campus_os/features/timetable/models/timetable_entry.dart';
import 'package:campus_os/features/timetable/data/timetable_repository.dart';
import 'package:campus_os/features/timetable/providers/timetable_provider.dart';
import 'package:campus_os/main.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class FakeTimetableRepository extends TimetableRepository {
  FakeTimetableRepository() : super(Dio());

  static final _mondayEntries = [
    TimetableEntry(
      courseCode: 'CSE2001',
      courseName: 'Data Structures and Algorithms',
      slot: 'E2 + TE2',
      venue: '316-CB',
      faculty: 'Sowjanya',
      day: 'Monday',
      startTime: DateTime(2026, 1, 1, 10),
      endTime: DateTime(2026, 1, 1, 11, 40),
    ),
    TimetableEntry(
      courseCode: 'CSE3002',
      courseName: 'Artificial Intelligence',
      slot: 'C2 + TC2',
      venue: '204-CB',
      faculty: 'Afzal Hussain',
      day: 'Monday',
      startTime: DateTime(2026, 1, 1, 12),
      endTime: DateTime(2026, 1, 1, 13, 40),
    ),
  ];

  @override
  Future<List<TimetableEntry>> getEntriesForDay(String day) async {
    return _mondayEntries.where((entry) => entry.day == day).toList();
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  testWidgets('shows the CampusOS timetable', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          timetableRepositoryProvider.overrideWith(
            (ref) => FakeTimetableRepository(),
          ),
        ],
        child: const CampusOsApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Timetable').last);
    await tester.pumpAndSettle();

    expect(find.text('Monday'), findsOneWidget);
    expect(find.text('Data Structures and Algorithms'), findsOneWidget);
  });

  testWidgets('switches timetable day', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          timetableRepositoryProvider.overrideWith(
            (ref) => FakeTimetableRepository(),
          ),
        ],
        child: const CampusOsApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Timetable').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tue'));
    await tester.pumpAndSettle();

    expect(find.text('Tuesday'), findsOneWidget);
    expect(find.text('No classes scheduled for this day.'), findsOneWidget);
  });
}
