import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/todo_item.dart';
import '../models/focus_session.dart';

class FileService {
  static const String _fileName = 'study_data.json';

  static Future<File> _getFile() async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/$_fileName');
  }

  static Future<void> saveData({
    required List<TodoItem> todos,
    required List<FocusSession> sessions,
    List<String>? activities,
    int? dailyGoal,
    int? weeklyGoal,
    bool? isRunning,
    bool? isFocusing,
    String? focusEndTime,
    String? restEndTime,
    String? currentActivity,
    String? currentNote,
  }) async {
    final file = await _getFile();
    final data = {
      'todos': todos.map((e) => e.toJson()).toList(),
      'sessions': sessions.map((e) => e.toJson()).toList(),
      if (activities != null) 'activities': activities,
      if (dailyGoal != null) 'dailyGoal': dailyGoal,
      if (weeklyGoal != null) 'weeklyGoal': weeklyGoal,
      if (isRunning != null) 'isRunning': isRunning,
      if (isFocusing != null) 'isFocusing': isFocusing,
      if (focusEndTime != null) 'focusEndTime': focusEndTime,
      if (restEndTime != null) 'restEndTime': restEndTime,
      if (currentActivity != null) 'currentActivity': currentActivity,
      if (currentNote != null) 'currentNote': currentNote,
    };
    await file.writeAsString(jsonEncode(data));
  }

  static Future<Map<String, dynamic>?> loadData() async {
    try {
      final file = await _getFile();
      if (!await file.exists()) return null;
      final contents = await file.readAsString();
      return jsonDecode(contents);
    } catch (e) {
      return null;
    }
  }

  static Future<({List<TodoItem> todos, List<FocusSession> sessions, int dailyGoal, int weeklyGoal})> loadAll() async {
    final data = await loadData();
    if (data == null) {
      return (todos: <TodoItem>[], sessions: <FocusSession>[], dailyGoal: 480, weeklyGoal: 2400);
    }
    final todos = (data['todos'] as List<dynamic>?)
        ?.map((e) => TodoItem.fromJson(e as Map<String, dynamic>))
        .toList() ?? <TodoItem>[];
    final sessions = (data['sessions'] as List<dynamic>?)
        ?.map((e) => FocusSession.fromJson(e as Map<String, dynamic>))
        .toList() ?? <FocusSession>[];
    final dailyGoal = data['dailyGoal'] as int? ?? 480;
    final weeklyGoal = data['weeklyGoal'] as int? ?? 2400;
    return (todos: todos, sessions: sessions, dailyGoal: dailyGoal, weeklyGoal: weeklyGoal);
  }
}