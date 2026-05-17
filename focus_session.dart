class FocusSession {
  final String id;
  final DateTime date;
  final int durationMinutes;
  final String? activityName;
  final String? note;   // 新增：备注

  FocusSession({
    required this.id,
    required this.date,
    required this.durationMinutes,
    this.activityName,
    this.note,
  });

  factory FocusSession.fromJson(Map<String, dynamic> json) {
    return FocusSession(
      id: json['id'],
      date: DateTime.parse(json['date']),
      durationMinutes: json['durationMinutes'],
      activityName: json['activityName'],
      note: json['note'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'durationMinutes': durationMinutes,
      if (activityName != null) 'activityName': activityName,
      if (note != null) 'note': note,
    };
  }
}