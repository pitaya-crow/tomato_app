import 'dart:math';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:path_provider/path_provider.dart';
import '../providers/app_state.dart';

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  DateTime _selectedDate = DateTime.now();
  DateTime _calendarMonth = DateTime.now(); // 当前展示的年月

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, child) {
        final today = state.getTodayTotalMinutes();
        final week = state.getWeekTotalMinutes();
        final todayHours = today ~/ 60;
        final todayMins = today % 60;
        final weekHours = week ~/ 60;
        final weekMins = week % 60;
        final activityMap = state.getWeekActivityMinutes();

        // 选中日期的记录
        final dailySessions = state.getSessionsForDate(_selectedDate);
        final dailyTotal = dailySessions.fold<int>(0, (sum, s) => sum + s.durationMinutes);
        final dailyHours = dailyTotal ~/ 60;
        final dailyMins = dailyTotal % 60;

        return Scaffold(
          backgroundColor: const Color(0xFFF5F7FA),
          appBar: AppBar(
            title: const Text('学习统计', style: TextStyle(fontWeight: FontWeight.w600)),
            centerTitle: true,
            actions: [
              IconButton(
                icon: const Icon(Icons.settings),
                onPressed: () => _showGoalSettings(context, state),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                onSelected: (value) {
                  if (value == 'export') _exportData(context, state);
                  if (value == 'import') _importData(context, state);
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'export', child: Text('导出数据')),
                  const PopupMenuItem(value: 'import', child: Text('导入数据')),
                ],
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 今日/本周卡片
                _buildStatCard(Icons.wb_sunny_outlined, '今日学习', todayHours, todayMins, const Color(0xFF66BB6A)),
                const SizedBox(height: 12),
                _buildStatCard(Icons.calendar_view_week, '本周累计', weekHours, weekMins, const Color(0xFF43A047)),
                const SizedBox(height: 16),
                _buildProgressBar('今日进度', today, state.dailyGoal),
                const SizedBox(height: 8),
                _buildProgressBar('本周进度', week, state.weeklyGoal),
                const SizedBox(height: 24),

                // ---------- 内嵌日历 ----------
                const Text('学习日历', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2E7D32))),
                const SizedBox(height: 12),
                _buildCalendar(state),
                const SizedBox(height: 16),

                // ---------- 选中日期日志 ----------
                Text('${_selectedDate.month}/${_selectedDate.day} 记录',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                if (dailySessions.isEmpty)
                  const Text('当天无专注记录', style: TextStyle(color: Colors.grey))
                else
                  ...dailySessions.map((s) => Card(
                        child: ListTile(
                          leading: Icon(
                            s.activityName != null ? Icons.task_alt : Icons.timer,
                            color: const Color(0xFF66BB6A),
                          ),
                          title: Text(s.activityName ?? '未分类'),
                          subtitle: s.note != null && s.note!.isNotEmpty ? Text(s.note!) : null,
                          trailing: Text('${s.durationMinutes} 分钟'),
                        ),
                      )),
                const SizedBox(height: 24),

                // ---------- 饼图 ----------
                if (activityMap.isNotEmpty) ...[
                  const Text('本周任务分布',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2E7D32))),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 200,
                    child: SimplePieChart(data: activityMap),
                  ),
                  const SizedBox(height: 12),
                  ...activityMap.entries.map((entry) {
                    final hours = entry.value ~/ 60;
                    final mins = entry.value % 60;
                    final color = _activityColor(entry.key, activityMap.keys.toList());
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(width: 12, height: 12,
                              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                          const SizedBox(width: 8),
                          Expanded(child: Text(entry.key)),
                          Text('$hours 小时 $mins 分钟',
                              style: const TextStyle(fontWeight: FontWeight.w500)),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------- 日历组件 ----------
  Widget _buildCalendar(AppState state) {
    final year = _calendarMonth.year;
    final month = _calendarMonth.month;
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final firstWeekday = DateTime(year, month, 1).weekday % 7; // 0=周日, 6=周六

    // 收集有记录的日期集合
    final activeDays = <int>{};
    for (var s in state.sessions) {
      if (s.date.year == year && s.date.month == month) {
        activeDays.add(s.date.day);
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            // 月份切换
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () {
                    setState(() {
                      _calendarMonth = DateTime(year, month - 1, 1);
                    });
                  },
                ),
                Text('$year年 $month月', style: const TextStyle(fontWeight: FontWeight.bold)),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () {
                    setState(() {
                      _calendarMonth = DateTime(year, month + 1, 1);
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            // 星期标题
            Row(
              children: ['日', '一', '二', '三', '四', '五', '六']
                  .map((w) => Expanded(
                        child: Center(
                          child: Text(w, style: const TextStyle(fontWeight: FontWeight.w500, color: Colors.grey)),
                        ),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 4),
            // 日期网格
            for (int row = 0; row < 6; row++)
              Row(
                children: List.generate(7, (col) {
                  final dayIndex = row * 7 + col - firstWeekday;
                  if (dayIndex < 0 || dayIndex >= daysInMonth) {
                    return const Expanded(child: SizedBox(height: 36));
                  }
                  final day = dayIndex + 1;
                  final isSelected = _selectedDate.year == year &&
                      _selectedDate.month == month &&
                      _selectedDate.day == day;
                  final hasRecord = activeDays.contains(day);
                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedDate = DateTime(year, month, day);
                        });
                      },
                      child: Container(
                        height: 36,
                        decoration: BoxDecoration(
                          color: isSelected ? const Color(0xFF66BB6A) : null,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '$day',
                                style: TextStyle(
                                  color: isSelected ? Colors.white : Colors.black,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                              if (hasRecord)
                                Container(
                                  width: 4,
                                  height: 4,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF66BB6A),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
          ],
        ),
      ),
    );
  }

  // ---------- 目标设置 ----------
  void _showGoalSettings(BuildContext context, AppState state) {
    final dailyCtrl = TextEditingController(text: state.dailyGoal.toString());
    final weeklyCtrl = TextEditingController(text: state.weeklyGoal.toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('设置目标（分钟）'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: dailyCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: '每日目标'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: weeklyCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: '每周目标'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          ElevatedButton(
            onPressed: () {
              final d = int.tryParse(dailyCtrl.text);
              final w = int.tryParse(weeklyCtrl.text);
              if (d != null && d > 0) state.setDailyGoal(d);
              if (w != null && w > 0) state.setWeeklyGoal(w);
              Navigator.pop(ctx);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  // ---------- 导出/导入 ----------
  Future<void> _exportData(BuildContext context, AppState state) async {
    try {
      final jsonStr = state.exportData();
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/study_backup.json');
      await file.writeAsString(jsonStr);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('数据已导出到: ${file.path}')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('导出失败')));
      }
    }
  }

  Future<void> _importData(BuildContext context, AppState state) async {
    final controller = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('导入数据'),
        content: TextField(
          controller: controller,
          maxLines: 5,
          decoration: const InputDecoration(
            hintText: '请粘贴之前导出的 JSON 文本',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('导入'),
          ),
        ],
      ),
    );
    if (result == true && controller.text.trim().isNotEmpty) {
      final success = state.importData(controller.text.trim());
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(success ? '导入成功' : '导入失败，请检查 JSON 格式')),
        );
      }
    }
  }

  // ---------- UI 辅助方法 ----------
  Color _activityColor(String activity, List<String> allActivities) {
    // 高对比度鲜艳配色
    const colors = [
      Color(0xFFE53935), // 红
      Color(0xFF1E88E5), // 蓝
      Color(0xFF43A047), // 绿
      Color(0xFFFB8C00), // 橙
      Color(0xFF8E24AA), // 紫
      Color(0xFF00ACC1), // 青
      Color(0xFFFFB300), // 琥珀
      Color(0xFF6D4C41), // 棕
    ];
    final index = allActivities.indexOf(activity) % colors.length;
    return colors[index];
  }

  Widget _buildStatCard(IconData icon, String label, int hours, int minutes, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: color.withOpacity(0.15), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 30),
            ),
            const SizedBox(width: 20),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 16, color: Colors.grey)),
                const SizedBox(height: 4),
                Text('$hours 小时 $minutes 分钟',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressBar(String title, int currentMinutes, int goalMinutes) {
    final progress = (currentMinutes / goalMinutes).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(color: Color(0xFF555555), fontWeight: FontWeight.w500)),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: const Color(0xFFE0E0E0),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF66BB6A)),
              minHeight: 10,
            ),
          ),
          const SizedBox(height: 4),
          Text('${(progress * 100).toStringAsFixed(0)}%',
              style: const TextStyle(fontSize: 12, color: Colors.grey)),
        ],
      ),
    );
  }
}

// ========== 自定义饼图 ==========
class SimplePieChart extends StatelessWidget {
  final Map<String, int> data;
  const SimplePieChart({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(double.infinity, 200),
      painter: _PieChartPainter(data: data),
    );
  }
}

class _PieChartPainter extends CustomPainter {
  final Map<String, int> data;
  _PieChartPainter({required this.data});

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - 10;
    final total = data.values.fold<int>(0, (sum, v) => sum + v);
    if (total == 0) return;

    const colors = [
      Color(0xFFE53935),
      Color(0xFF1E88E5),
      Color(0xFF43A047),
      Color(0xFFFB8C00),
      Color(0xFF8E24AA),
      Color(0xFF00ACC1),
      Color(0xFFFFB300),
      Color(0xFF6D4C41),
    ];

    double startAngle = -pi / 2;
    int i = 0;
    data.forEach((key, value) {
      final sweepAngle = (value / total) * 2 * pi;
      final paint = Paint()
        ..color = colors[i % colors.length]
        ..style = PaintingStyle.fill;
      canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius), startAngle, sweepAngle, true, paint);
      startAngle += sweepAngle;
      i++;
    });
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}