import 'package:flutter/foundation.dart';

/// 单条考试安排。
@immutable
class ExamScheduleItem {
  const ExamScheduleItem({
    required this.courseName,
    required this.time,
    this.examinationPlace = '',
    this.courseNumber = '',
  });

  final String courseName;
  final String examinationPlace;
  final String time;
  final String courseNumber;

  Map<String, Object?> toJson() => <String, Object?>{
    'courseName': courseName,
    'examinationPlace': examinationPlace,
    'time': time,
    'courseNumber': courseNumber,
  };

  static ExamScheduleItem? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final String courseName = (raw['courseName'] ?? '').toString().trim();
    final String time = (raw['time'] ?? '').toString().trim();
    if (courseName.isEmpty || time.isEmpty) return null;

    return ExamScheduleItem(
      courseName: courseName,
      examinationPlace: (raw['examinationPlace'] ?? '').toString().trim(),
      time: time,
      courseNumber: (raw['courseNumber'] ?? '').toString().trim(),
    );
  }

  static final RegExp _datePattern = RegExp(r'(\d{4})-(\d{1,2})-(\d{1,2})');
  static final RegExp _timePattern = RegExp(r'(\d{1,2}):(\d{2})');

  /// 解析考试起止时间；无法解析出有效日期时返回 `null`。
  ///
  /// 支持 `YYYY-MM-DD HH:mm-HH:mm`（兼容 `~`、`～`、`至` 等分隔符）；
  /// 仅含开始时间时默认时长 2 小时；仅含日期时默认当天 `09:00–11:00`。
  ({DateTime start, DateTime end})? parseTimeRange() {
    final RegExpMatch? dateMatch = _datePattern.firstMatch(time);
    if (dateMatch == null) return null;

    final int? year = int.tryParse(dateMatch.group(1)!);
    final int? month = int.tryParse(dateMatch.group(2)!);
    final int? day = int.tryParse(dateMatch.group(3)!);
    if (year == null || month == null || day == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;

    final DateTime date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }

    final String afterDate = time.substring(dateMatch.end);
    final List<RegExpMatch> timeMatches =
        _timePattern.allMatches(afterDate).toList();

    if (timeMatches.isEmpty) {
      final DateTime start = DateTime(year, month, day, 9, 0);
      return (start: start, end: start.add(const Duration(hours: 2)));
    }

    final ({int hour, int minute})? startHm = _parseHm(timeMatches.first);
    if (startHm == null) {
      final DateTime start = DateTime(year, month, day, 9, 0);
      return (start: start, end: start.add(const Duration(hours: 2)));
    }

    final DateTime start = DateTime(
      year,
      month,
      day,
      startHm.hour,
      startHm.minute,
    );

    if (timeMatches.length >= 2) {
      final ({int hour, int minute})? endHm = _parseHm(timeMatches[1]);
      if (endHm != null) {
        final DateTime end = DateTime(
          year,
          month,
          day,
          endHm.hour,
          endHm.minute,
        );
        if (end.isAfter(start)) {
          return (start: start, end: end);
        }
      }
    }

    return (start: start, end: start.add(const Duration(hours: 2)));
  }

  static ({int hour, int minute})? _parseHm(RegExpMatch match) {
    final int? hour = int.tryParse(match.group(1)!);
    final int? minute = int.tryParse(match.group(2)!);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return (hour: hour, minute: minute);
  }
}
