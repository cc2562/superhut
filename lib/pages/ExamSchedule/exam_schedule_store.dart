import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'exam_schedule_model.dart';

/// 考试安排的本地缓存存储。
class ExamScheduleStore {
  ExamScheduleStore({File? file}) : _file = file;

  static const int formatVersion = 1;
  static const String fileName = 'exam_schedules.json';

  /// 测试可注入的文件；为 `null` 时落到应用文档目录。
  final File? _file;

  Future<File> _resolveFile() async {
    final File? injected = _file;
    if (injected != null) return injected;
    final Directory dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$fileName');
  }

  /// 读取本地缓存的考试安排；文件缺失或损坏时返回空列表。
  Future<List<ExamScheduleItem>> load() async {
    final File file = await _resolveFile();
    if (!await file.exists()) return const <ExamScheduleItem>[];

    try {
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) {
        return const <ExamScheduleItem>[];
      }
      final Object? rawExams = decoded['exams'];
      if (rawExams is! List) return const <ExamScheduleItem>[];

      final List<ExamScheduleItem> exams = <ExamScheduleItem>[];
      for (final Object? raw in rawExams) {
        final ExamScheduleItem? item = ExamScheduleItem.tryFromJson(raw);
        if (item != null) exams.add(item);
      }
      return exams;
    } catch (error) {
      debugPrint('读取考试安排缓存失败: $error');
      return const <ExamScheduleItem>[];
    }
  }

  /// 原子写回：先写临时文件再改名，避免中途异常留下半个 JSON。
  Future<void> save(List<ExamScheduleItem> exams) async {
    final File file = await _resolveFile();
    final String payload = jsonEncode(<String, Object?>{
      'version': formatVersion,
      'exams': exams.map((ExamScheduleItem e) => e.toJson()).toList(),
    });

    await file.parent.create(recursive: true);
    final File temp = File('${file.path}.tmp');
    await temp.writeAsString(payload, flush: true);
    try {
      await temp.rename(file.path);
    } on FileSystemException {
      if (await file.exists()) await file.delete();
      await temp.rename(file.path);
    }
  }
}
