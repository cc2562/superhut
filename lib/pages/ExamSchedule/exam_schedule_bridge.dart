import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:superhut/utils/course/calendar/calendar_sync_controller.dart';
import 'package:superhut/utils/withhttp.dart';

import 'exam_schedule_model.dart';
import 'exam_schedule_store.dart';

Future<List> getSchedule() async {
  await configureDioFromStorage();
  final Response response = await postDioWithCookie(
    '/njwhd/student/examinationArrangement',
    {},
  );
  final Map data = response.data;
  final List schedules = data['data'];
  await _cacheExamSchedules(schedules);
  CalendarSyncController.maybeInstance?.notifyScheduleChanged();
  return schedules;
}

/// 尝试从教务拉取最新考试安排并缓存到本地；失败时返回 `null` 而不抛出异常。
Future<List<ExamScheduleItem>?> fetchAndCacheExamSchedules({
  ExamScheduleStore? store,
}) async {
  try {
    await configureDioFromStorage();
    final Response response = await postDioWithCookie(
      '/njwhd/student/examinationArrangement',
      {},
    );
    final Object? rawData = response.data;
    if (rawData is! Map) return null;
    final Object? schedules = rawData['data'];
    if (schedules is! List) return null;
    return await _cacheExamSchedules(schedules, store: store);
  } catch (error) {
    debugPrint('拉取考试安排失败，将使用本地缓存: $error');
    return null;
  }
}

Future<List<ExamScheduleItem>> _cacheExamSchedules(
  List rawList, {
  ExamScheduleStore? store,
}) async {
  final List<ExamScheduleItem> items = <ExamScheduleItem>[];
  for (final Object? raw in rawList) {
    final ExamScheduleItem? item = ExamScheduleItem.tryFromJson(raw);
    if (item != null) items.add(item);
  }
  await (store ?? ExamScheduleStore()).save(items);
  return items;
}
