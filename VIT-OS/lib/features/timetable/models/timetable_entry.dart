class TimetableEntry {
  const TimetableEntry({
    required this.courseCode,
    required this.courseName,
    required this.slot,
    required this.venue,
    required this.faculty,
    required this.day,
    required this.startTime,
    required this.endTime,
  });

  final String courseCode, courseName, slot, venue, faculty, day;
  final DateTime startTime, endTime;

  factory TimetableEntry.fromJson(Map<String, dynamic> json) {
    return TimetableEntry(
      courseCode: json['course_code'] as String,
      courseName: json['course_name'] as String,
      slot: json['slot'] as String,
      venue: json['venue'] as String,
      faculty: json['faculty'] as String,
      day: json['day'] as String,
      startTime: _parseTime(json['start_time'] as String),
      endTime: _parseTime(json['end_time'] as String),
    );
  }

  static DateTime _parseTime(String value) {
    final parts = value.split(':');
    return DateTime(
      2026,
      1,
      1,
      int.parse(parts[0]),
      int.parse(parts[1]),
      parts.length > 2 ? int.parse(parts[2].split('.').first) : 0,
    );
  }
}
