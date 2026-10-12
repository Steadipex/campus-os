import 'package:campus_os/features/timetable/models/timetable_entry.dart';
import 'package:dio/dio.dart';

class TimetableRepository {
  const TimetableRepository(this._dio);

  final Dio _dio;

  Future<List<TimetableEntry>> getEntriesForDay(String day) async {
    final response = await _dio.get<List<dynamic>>(
      '/api/timetable',
      queryParameters: {'day': day},
    );

    final data = response.data;
    if (data == null) {
      throw const FormatException('The timetable API returned an empty response.');
    }

    return data
        .map(
          (item) => TimetableEntry.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }
}
