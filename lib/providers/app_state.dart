import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/todo_item.dart';
import '../models/focus_session.dart';
import '../services/file_service.dart';

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  List<TodoItem> _todos = [];
  List<FocusSession> _sessions = [];
  Set<String> _activities = {};
  String? _currentActivity;
  String? _currentNote;

  Timer? _timer;
  int _remainingSeconds = 0;
  int _focusDuration = 25 * 60;
  int _restDuration = 5 * 60;
  bool _isFocusing = true;
  bool _isRunning = false;

  int _dailyGoal = 480;
  int _weeklyGoal = 2400;

  DateTime? _focusEndTime;
  DateTime? _restEndTime;

  // getters
  List<TodoItem> get todos => _todos;
  List<FocusSession> get sessions => _sessions;
  Set<String> get activities => _activities;
  String? get currentActivity => _currentActivity;
  String? get currentNote => _currentNote;
  int get remainingSeconds => _remainingSeconds;
  int get focusDuration => _focusDuration;
  int get restDuration => _restDuration;
  bool get isFocusing => _isFocusing;
  bool get isRunning => _isRunning;
  int get dailyGoal => _dailyGoal;
  int get weeklyGoal => _weeklyGoal;

  AppState() {
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  // ---------- 生命周期 ----------
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _timer?.cancel();
      _saveAndNotify(); // 保存当前结束时间
    } else if (state == AppLifecycleState.resumed) {
      _handleResumeFromBackground();
    }
  }

  void _handleResumeFromBackground() {
    if (!_isRunning) return;
    DateTime? endTime = _isFocusing ? _focusEndTime : _restEndTime;
    if (endTime == null) return;
    final now = DateTime.now();
    if (now.isAfter(endTime)) {
      _onTimerFinished();
    } else {
      _remainingSeconds = endTime.difference(now).inSeconds;
      _startTimer();
      notifyListeners();
    }
  }

  void _onTimerFinished() {
    _timer?.cancel();
    if (_isFocusing) {
      // 专注完成，记录
      _sessions.add(FocusSession(
        id: const Uuid().v4(),
        date: DateTime.now(),
        durationMinutes: _focusDuration ~/ 60,
        activityName: _currentActivity,
        note: _currentNote,
      ));
      _saveAndNotify();
      // 自动切换到休息建议，但不强制开始
      _isRunning = false;
      _isFocusing = false;
      _remainingSeconds = _restDuration;
      _restEndTime = DateTime.now().add(Duration(seconds: _restDuration));
      _focusEndTime = null;
      _currentNote = null;
      notifyListeners();
    } else {
      // 休息结束
      _isRunning = false;
      _isFocusing = true;
      _remainingSeconds = _focusDuration;
      _focusEndTime = null;
      _restEndTime = null;
      notifyListeners();
    }
  }

  Future<void> _init() async {
    final loaded = await FileService.loadAll();
    _todos = loaded.todos;
    _sessions = loaded.sessions;
    _dailyGoal = loaded.dailyGoal;
    _weeklyGoal = loaded.weeklyGoal;

    final data = await FileService.loadData();
    if (data != null) {
      if (data['activities'] != null) {
        _activities = Set<String>.from(data['activities']);
      }
      // 恢复未完成的计时状态
      _isRunning = data['isRunning'] == true;
      _isFocusing = data['isFocusing'] ?? true;
      _currentActivity = data['currentActivity'];
      _currentNote = data['currentNote'];

      if (data['focusEndTime'] != null) {
        _focusEndTime = DateTime.tryParse(data['focusEndTime']);
      }
      if (data['restEndTime'] != null) {
        _restEndTime = DateTime.tryParse(data['restEndTime']);
      }

      if (_isRunning) {
        final endTime = _isFocusing ? _focusEndTime : _restEndTime;
        if (endTime != null) {
          final now = DateTime.now();
          if (now.isAfter(endTime)) {
            // 已经超时，完成计时
            _onTimerFinished();
          } else {
            _remainingSeconds = endTime.difference(now).inSeconds;
            _startTimer(); // 关键：启动定时器
          }
        } else {
          // 数据异常，重置
          _isRunning = false;
          _isFocusing = true;
          _remainingSeconds = _focusDuration;
        }
      } else {
        _remainingSeconds = _isFocusing ? _focusDuration : _restDuration;
      }
    }
    notifyListeners();
  }

  // ---------- 目标设置 ----------
  void setDailyGoal(int minutes) {
    _dailyGoal = minutes.clamp(1, 1440);
    _saveAndNotify();
  }

  void setWeeklyGoal(int minutes) {
    _weeklyGoal = minutes.clamp(1, 10080);
    _saveAndNotify();
  }

  // ---------- 活动与备注 ----------
  void setCurrentActivity(String? activity) {
    _currentActivity = activity;
    if (activity != null && activity.trim().isNotEmpty) {
      _activities.add(activity.trim());
    }
    _saveAndNotify();
  }

  void setCurrentNote(String? note) {
    _currentNote = note;
    notifyListeners();
  }

  // ---------- 待办 ----------
  void addTodo(String title, DateTime? dueDate) {
    final todo = TodoItem(id: const Uuid().v4(), title: title, dueDate: dueDate);
    _todos.add(todo);
    _saveAndNotify();
  }

  void deleteTodo(String id) {
    _todos.removeWhere((t) => t.id == id);
    _saveAndNotify();
  }

  void toggleTodo(String id) {
    final todo = _todos.firstWhere((t) => t.id == id);
    todo.isCompleted = !todo.isCompleted;
    _saveAndNotify();
  }

  void updateTodo(String id, String newTitle, DateTime? newDueDate) {
    final todo = _todos.firstWhere((t) => t.id == id);
    todo.title = newTitle;
    todo.dueDate = newDueDate;
    _saveAndNotify();
  }

  List<TodoItem> getSortedTodos() {
    final incomplete = _todos.where((t) => !t.isCompleted).toList()
      ..sort((a, b) {
        if (a.dueDate == null && b.dueDate == null) return 0;
        if (a.dueDate == null) return 1;
        if (b.dueDate == null) return -1;
        return a.dueDate!.compareTo(b.dueDate!);
      });
    final complete = _todos.where((t) => t.isCompleted).toList();
    return [...incomplete, ...complete];
  }

  // ---------- 番茄钟控制 ----------
  void setFocusDuration(int minutes) {
    _focusDuration = minutes * 60;
    if (!_isRunning) _remainingSeconds = _focusDuration;
    notifyListeners();
  }

  void setRestDuration(int minutes) {
    _restDuration = minutes * 60;
    if (!_isRunning && !_isFocusing) _remainingSeconds = _restDuration;
    notifyListeners();
  }

  void startFocus() {
    if (_isRunning) return;
    _isFocusing = true;
    _focusEndTime = DateTime.now().add(Duration(seconds: _focusDuration));
    _remainingSeconds = _focusDuration;
    _isRunning = true;
    _saveAndNotify();
    _startTimer();
  }

  void startRest() {
    if (_isRunning) return;
    _isFocusing = false;
    _restEndTime = DateTime.now().add(Duration(seconds: _restDuration));
    _remainingSeconds = _restDuration;
    _isRunning = true;
    _saveAndNotify();
    _startTimer();
  }

  void pause() {
    _timer?.cancel();
    _isRunning = false;
    _saveAndNotify();
    notifyListeners();
  }

  void resume() {
    // 只有暂停状态才能恢复
    if (_isRunning) return;
    DateTime? endTime = _isFocusing ? _focusEndTime : _restEndTime;
    if (endTime == null) return;
    final now = DateTime.now();
    if (now.isAfter(endTime)) {
      _onTimerFinished();
      return;
    }
    _remainingSeconds = endTime.difference(now).inSeconds;
    _isRunning = true;
    _startTimer();
    notifyListeners();
  }
  bool get canResume {
    final endTime = _isFocusing ? _focusEndTime : _restEndTime;
    return !_isRunning && endTime != null;
  } 
  void stop() {
    _timer?.cancel();
    _isRunning = false;
    _remainingSeconds = _focusDuration;
    _isFocusing = true;
    _focusEndTime = null;
    _restEndTime = null;
    _currentNote = null;
    _saveAndNotify();
    notifyListeners();
  }

  void completeEarly() {
    if (!_isFocusing || !_isRunning) return;
    _timer?.cancel();
    final now = DateTime.now();
    int elapsedSeconds;
    if (_focusEndTime != null) {
      elapsedSeconds = _focusDuration - _focusEndTime!.difference(now).inSeconds;
      elapsedSeconds = elapsedSeconds.clamp(0, _focusDuration);
    } else {
      elapsedSeconds = _focusDuration - _remainingSeconds;
    }
    final completedMinutes = elapsedSeconds ~/ 60;
    if (completedMinutes > 0) {
      _sessions.add(FocusSession(
        id: const Uuid().v4(),
        date: DateTime.now(),
        durationMinutes: completedMinutes,
        activityName: _currentActivity,
        note: _currentNote,
      ));
    }
    _isRunning = false;
    _remainingSeconds = _focusDuration;
    _isFocusing = true;
    _focusEndTime = null;
    _restEndTime = null;
    _currentNote = null;
    _saveAndNotify();
    notifyListeners();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final endTime = _isFocusing ? _focusEndTime : _restEndTime;
      if (endTime == null) {
        timer.cancel();
        return;
      }
      final now = DateTime.now();
      if (now.isAfter(endTime)) {
        timer.cancel();
        _onTimerFinished();
      } else {
        _remainingSeconds = endTime.difference(now).inSeconds;
        notifyListeners();
      }
    });
  }

  // ---------- 统计 ----------
  int getTodayTotalMinutes() {
    final now = DateTime.now();
    return _sessions
        .where((s) => s.date.year == now.year && s.date.month == now.month && s.date.day == now.day)
        .fold<int>(0, (sum, s) => sum + s.durationMinutes);
  }

  int getWeekTotalMinutes() {
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final mondayStart = DateTime(monday.year, monday.month, monday.day);
    return _sessions
        .where((s) => s.date.isAfter(mondayStart.subtract(const Duration(seconds: 1))))
        .fold<int>(0, (sum, s) => sum + s.durationMinutes);
  }

  Map<String, int> getWeekActivityMinutes() {
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final mondayStart = DateTime(monday.year, monday.month, monday.day);
    final map = <String, int>{};
    for (var s in _sessions) {
      if (s.date.isBefore(mondayStart)) continue;
      final label = s.activityName ?? '未分类';
      map[label] = (map[label] ?? 0) + s.durationMinutes;
    }
    return map;
  }

  List<FocusSession> getSessionsForDate(DateTime date) {
    return _sessions.where((s) =>
        s.date.year == date.year &&
        s.date.month == date.month &&
        s.date.day == date.day
    ).toList();
  }

  // ---------- 导入导出 ----------
  String exportData() {
    final data = {
      'todos': _todos.map((e) => e.toJson()).toList(),
      'sessions': _sessions.map((e) => e.toJson()).toList(),
      'activities': _activities.toList(),
      'dailyGoal': _dailyGoal,
      'weeklyGoal': _weeklyGoal,
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  bool importData(String jsonString) {
    try {
      final data = jsonDecode(jsonString) as Map<String, dynamic>;
      _todos = (data['todos'] as List<dynamic>?)
          ?.map((e) => TodoItem.fromJson(e as Map<String, dynamic>))
          .toList() ?? <TodoItem>[];
      _sessions = (data['sessions'] as List<dynamic>?)
          ?.map((e) => FocusSession.fromJson(e as Map<String, dynamic>))
          .toList() ?? <FocusSession>[];
      _activities = (data['activities'] as List<dynamic>?)
          ?.map((e) => e.toString()).toSet() ?? <String>{};
      _dailyGoal = data['dailyGoal'] as int? ?? 480;
      _weeklyGoal = data['weeklyGoal'] as int? ?? 2400;
      _currentActivity = null;
      _currentNote = null;
      _timer?.cancel();
      _isRunning = false;
      _focusEndTime = null;
      _restEndTime = null;
      _remainingSeconds = _focusDuration;
      _isFocusing = true;
      _saveAndNotify();
      return true;
    } catch (e) {
      return false;
    }
  }

  void _saveAndNotify() {
    FileService.saveData(
      todos: _todos,
      sessions: _sessions,
      activities: _activities.toList(),
      dailyGoal: _dailyGoal,
      weeklyGoal: _weeklyGoal,
      isRunning: _isRunning,
      isFocusing: _isFocusing,
      focusEndTime: _focusEndTime?.toIso8601String(),
      restEndTime: _restEndTime?.toIso8601String(),
      currentActivity: _currentActivity,
      currentNote: _currentNote,
    );
    notifyListeners();
  }
}