import 'package:flutter_test/flutter_test.dart';
import 'package:superhut/home/coursetable/schedule/custom_schedule_event.dart';
import 'package:superhut/pages/ExamSchedule/exam_schedule_model.dart';
import 'package:superhut/utils/course/calendar/calendar_event_planner.dart';
import 'package:superhut/utils/course/coursemain.dart';

Course buildCourse({
  String name = '包装材料学',
  String teacher = '何新快',
  String location = '公共222',
  int startSection = 3,
  int duration = 2,
}) {
  return Course(
    name: name,
    teacherName: teacher,
    weekDuration: '1-16',
    location: location,
    startSection: startSection,
    duration: duration,
  );
}

void main() {
  group('期望事件生成', () {
    test('课程按日期展开，时间与节次表一致', () {
      final List<PlannedCalendarEvent> events = buildDesiredCalendarEvents(
        courseData: <String, List<Course>>{
          '2025-03-03': <Course>[buildCourse()],
        },
        schedules: const <CustomScheduleEvent>[],
        reminderMinutes: 10,
      );

      expect(events, hasLength(1));
      final PlannedCalendarEvent event = events.single;
      expect(event.key, 'course|2025-03-03|包装材料学|3|0');
      expect(
        event.startMillis,
        DateTime(2025, 3, 3, 10).millisecondsSinceEpoch,
      );
      expect(
        event.endMillis,
        DateTime(2025, 3, 3, 11, 40).millisecondsSinceEpoch,
      );
      expect(event.reminderMinutes, 10);
      expect(event.title, '包装材料学');
      expect(event.location, '公共222');
      expect(event.description, contains('教师：何新快'));
      expect(event.description, contains('节次：第3–4节'));
    });

    test('同日同名同节的重复课程用序号区分', () {
      final List<PlannedCalendarEvent> events = buildDesiredCalendarEvents(
        courseData: <String, List<Course>>{
          '2025-03-03': <Course>[buildCourse(), buildCourse(teacher: '张老师')],
        },
        schedules: const <CustomScheduleEvent>[],
        reminderMinutes: 0,
      );

      expect(
        events.map((PlannedCalendarEvent event) => event.key),
        <String>[
          'course|2025-03-03|包装材料学|3|0',
          'course|2025-03-03|包装材料学|3|1',
        ],
      );
    });

    test('自定义日程按指定周次展开', () {
      final CustomScheduleEvent schedule = CustomScheduleEvent(
        id: 'schedule-1',
        title: '社团例会',
        location: '活动中心',
        start: DateTime(2025, 3, 5, 14),
        end: DateTime(2025, 3, 5, 16),
        repeat: ScheduleRepeat.weekly,
        repeatUntil: DateTime(2025, 3, 21),
        weeks: const <int>[1, 3],
      );

      final List<PlannedCalendarEvent> events = buildDesiredCalendarEvents(
        courseData: <String, List<Course>>{
          '2025-03-21': <Course>[buildCourse()],
        },
        schedules: <CustomScheduleEvent>[schedule],
        reminderMinutes: 5,
        firstDay: '2025-03-03',
      );

      final List<PlannedCalendarEvent> scheduleEvents = events
          .where((PlannedCalendarEvent event) => event.key.startsWith('custom|'))
          .toList();

      expect(scheduleEvents, hasLength(2));
      expect(
        scheduleEvents.map((PlannedCalendarEvent event) => event.key),
        <String>['custom|schedule-1|2025-03-05', 'custom|schedule-1|2025-03-19'],
      );
      expect(
        scheduleEvents.first.endMillis -
            scheduleEvents.first.startMillis,
        const Duration(hours: 2).inMilliseconds,
      );
    });

    test('不重复的日程只生成一天', () {
      final CustomScheduleEvent schedule = CustomScheduleEvent(
        id: 'once',
        title: '体检',
        start: DateTime(2025, 4, 8, 9, 30),
        end: DateTime(2025, 4, 8, 10, 30),
      );

      final List<PlannedCalendarEvent> events = buildDesiredCalendarEvents(
        courseData: const <String, List<Course>>{},
        schedules: <CustomScheduleEvent>[schedule],
        reminderMinutes: 0,
      );

      expect(events, hasLength(1));
      expect(events.single.key, 'custom|once|2025-04-08');
    });
  });

  group('差量', () {
    PlannedCalendarEvent desired(String key, int fingerprint) {
      return PlannedCalendarEvent(
        key: key,
        title: key,
        location: '',
        description: '',
        startMillis: 0,
        endMillis: 1,
        reminderMinutes: 0,
        fingerprint: fingerprint,
      );
    }

    test('新增 / 更新 / 删除 / 不变 四类分开', () {
      final CalendarSyncPlan plan = planCalendarSync(
        desired: <PlannedCalendarEvent>[
          desired('a', 1),
          desired('b', 2),
        ],
        records: <String, CalendarSyncRecord>{
          'a': const CalendarSyncRecord(eventId: 'id-a', fingerprint: 1),
          'c': const CalendarSyncRecord(eventId: 'id-c', fingerprint: 9),
        },
      );

      expect(plan.inserts.map((PlannedCalendarEvent e) => e.key), <String>['b']);
      expect(plan.updates, isEmpty);
      expect(plan.deleteEventIds, <String>['id-c']);
      expect(plan.unchanged.keys, <String>['a']);
      expect(plan.changeCount, 2);
    });

    test('指纹变化走更新并沿用原事件 id', () {
      final CalendarSyncPlan plan = planCalendarSync(
        desired: <PlannedCalendarEvent>[desired('a', 42)],
        records: <String, CalendarSyncRecord>{
          'a': const CalendarSyncRecord(eventId: 'id-a', fingerprint: 1),
        },
      );

      expect(plan.inserts, isEmpty);
      expect(plan.deleteEventIds, isEmpty);
      expect(plan.updates.single.eventId, 'id-a');
    });

    test('内容没变时整轮为空', () {
      final CalendarSyncPlan plan = planCalendarSync(
        desired: <PlannedCalendarEvent>[desired('a', 7)],
        records: <String, CalendarSyncRecord>{
          'a': const CalendarSyncRecord(eventId: 'id-a', fingerprint: 7),
        },
      );

      expect(plan.isEmpty, isTrue);
    });

    test('指纹对提醒时间敏感', () {
      int fingerprint(int reminder) => calendarFingerprint(
        <String>['t', 'l', 'd', '1', '2', '$reminder'].join('|'),
      );

      expect(fingerprint(10), isNot(fingerprint(15)));
      expect(fingerprint(10), fingerprint(10));
    });
  });

  group('考试安排解析与事件生成', () {
    test('支持标准区间与波浪号等时间格式', () {
      const ExamScheduleItem dash = ExamScheduleItem(
        courseName: '高等数学',
        time: '2026-01-12 08:30-10:30',
      );
      final range1 = dash.parseTimeRange();
      expect(range1, isNotNull);
      expect(range1!.start, DateTime(2026, 1, 12, 8, 30));
      expect(range1.end, DateTime(2026, 1, 12, 10, 30));

      const ExamScheduleItem tilde = ExamScheduleItem(
        courseName: '大学物理',
        time: '2026-01-13 14:00～16:00',
      );
      final range2 = tilde.parseTimeRange();
      expect(range2, isNotNull);
      expect(range2!.start, DateTime(2026, 1, 13, 14, 0));
      expect(range2.end, DateTime(2026, 1, 13, 16, 0));
    });

    test('仅含开始时间或仅含日期时按默认时长兜底，无效日期返回 null', () {
      const ExamScheduleItem startOnly = ExamScheduleItem(
        courseName: '线性代数',
        time: '2026-01-14 09:00',
      );
      final range1 = startOnly.parseTimeRange();
      expect(range1, isNotNull);
      expect(range1!.start, DateTime(2026, 1, 14, 9, 0));
      expect(range1.end, DateTime(2026, 1, 14, 11, 0));

      const ExamScheduleItem dateOnly = ExamScheduleItem(
        courseName: '概率论',
        time: '2026-01-15',
      );
      final range2 = dateOnly.parseTimeRange();
      expect(range2, isNotNull);
      expect(range2!.start, DateTime(2026, 1, 15, 9, 0));
      expect(range2.end, DateTime(2026, 1, 15, 11, 0));

      const ExamScheduleItem invalid = ExamScheduleItem(
        courseName: '无效考试',
        time: '待定',
      );
      expect(invalid.parseTimeRange(), isNull);
    });

    test('考试事件带 [考试] 前缀与独立提醒，关闭 syncExams 时不生成', () {
      const ExamScheduleItem exam = ExamScheduleItem(
        courseName: '高等数学',
        examinationPlace: '公共楼 101',
        time: '2026-01-12 08:30-10:30',
        courseNumber: 'MATH101',
      );

      final List<PlannedCalendarEvent> enabledEvents = buildDesiredCalendarEvents(
        courseData: const <String, List<Course>>{},
        schedules: const <CustomScheduleEvent>[],
        reminderMinutes: 10,
        exams: const <ExamScheduleItem>[exam],
        syncExams: true,
        examReminderMinutes: 60,
      );

      expect(enabledEvents, hasLength(1));
      final PlannedCalendarEvent event = enabledEvents.single;
      expect(event.key, 'exam|MATH101|高等数学|2026-01-12 08:30-10:30|0');
      expect(event.title, '[考试] 高等数学');
      expect(event.location, '公共楼 101');
      expect(event.description, contains('课程编号：MATH101'));
      expect(event.reminderMinutes, 60);

      final List<PlannedCalendarEvent> disabledEvents =
          buildDesiredCalendarEvents(
            courseData: const <String, List<Course>>{},
            schedules: const <CustomScheduleEvent>[],
            reminderMinutes: 10,
            exams: const <ExamScheduleItem>[exam],
            syncExams: false,
            examReminderMinutes: 60,
          );
      expect(disabledEvents, isEmpty);
    });
  });
}
