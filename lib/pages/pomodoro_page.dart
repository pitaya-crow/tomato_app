import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:audioplayers/audioplayers.dart';
import '../providers/app_state.dart';

class PomodoroPage extends StatefulWidget {
  const PomodoroPage({super.key});

  @override
  State<PomodoroPage> createState() => _PomodoroPageState();
}

class _PomodoroPageState extends State<PomodoroPage> {
  double? _tempMinutes;
  double _lastAngle = 0.0;
  bool _isDragging = false;
  final List<AudioPlayer> _tickPlayers = [];

  // tick 节流控制
  DateTime? _lastTickTime;
  static const _minTickInterval = Duration(milliseconds: 50);

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    for (final player in _tickPlayers) {
      player.dispose();
    }
    super.dispose();
  }

  Future<void> _playTick() async {
    final player = AudioPlayer();
    _tickPlayers.add(player);
    player.onPlayerComplete.listen((event) async {
      _tickPlayers.remove(player);
      await player.dispose();
    });

    try {
      await player.setPlayerMode(PlayerMode.lowLatency);
      await player.play(AssetSource('tick.wav'), volume: 1.0);
    } catch (error, stack) {
      debugPrint('tick 音效播放失败: $error');
      debugPrint('$stack');
      _tickPlayers.remove(player);
      await player.dispose();
    }
  }

  Future<void> _playComplete() async {
    final player = AudioPlayer();
    try {
      await player.setPlayerMode(PlayerMode.lowLatency);
      await player.play(AssetSource('complete.wav'), volume: 1.0);
    } catch (error, stack) {
      debugPrint('完成音效播放失败: $error');
      debugPrint('$stack');
    }
  }

  void _throttledPlayTick() {
    final now = DateTime.now();
    if (_lastTickTime != null &&
        now.difference(_lastTickTime!) < _minTickInterval) {
      return;
    }
    _lastTickTime = now;
    _playTick();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, child) {
        final isFocus =
            state.isFocusing || (!state.isRunning && !_isDragging);
        final currentSetMinutes =
            isFocus ? state.focusDuration ~/ 60 : state.restDuration ~/ 60;
        final displayMinutes =
            _tempMinutes ?? currentSetMinutes.toDouble();

        final totalSeconds =
            isFocus ? state.focusDuration : state.restDuration;
        final progress = totalSeconds > 0
            ? 1 - (state.remainingSeconds / totalSeconds)
            : 0.0;

        return Scaffold(
          backgroundColor: const Color(0xFFF5F7FA),
          body: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 20),
                // 任务选择与备注合并按钮
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 30),
                  child: Row(
                    children: [
                      const Icon(Icons.bookmark_border,
                          color: Color(0xFF2E7D32), size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.currentActivity ?? '未指定任务',
                          style: const TextStyle(
                            fontSize: 16,
                            color: Color(0xFF2E7D32),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_note,
                            color: Color(0xFF2E7D32)),
                        onPressed: state.isRunning
                            ? null
                            : () => _showTaskEditor(context, state),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                // 状态按钮
                GestureDetector(
                  onTap: () {
                    if (!state.isRunning) {
                      setState(() {
                        _tempMinutes = null;
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 32, vertical: 10),
                    decoration: BoxDecoration(
                      color: state.isRunning
                          ? (isFocus
                              ? const Color(0xFFC8E6C9)
                              : const Color(0xFFFFF9C4))
                          : (isFocus
                              ? const Color(0xFFC8E6C9)
                              : const Color(0xFFFFF9C4)),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: !state.isRunning
                          ? [
                              BoxShadow(
                                color: Colors.green.withOpacity(0.2),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              )
                            ]
                          : null,
                    ),
                    child: Text(
                      state.isRunning
                          ? (isFocus ? '🌱 专注中...' : '☕ 休息中...')
                          : (isFocus ? '🌱 专注' : '☕ 休息'),
                      style: TextStyle(
                        color: const Color(0xFF2E7D32),
                        fontSize: 20,
                        fontWeight: state.isRunning
                            ? FontWeight.w500
                            : FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                // 时钟始终居中
                Expanded(
                  child: Center(
                    child: GestureDetector(
                      onTapUp: (details) {
  const center = Offset(150, 150);
  final delta = details.localPosition - center;
  if (delta.distance < 50) {
    HapticFeedback.lightImpact();
    if (state.isRunning) {
      state.pause();           // 运行中 → 暂停
    } else if (state.canResume) {
      state.resume();          // 已暂停 → 继续
    } else {
      // 从未开始或已重置 → 根据当前模式开始专注/休息
      if (state.isFocusing) {
        state.startFocus();
      } else {
        state.startRest();
      }
    }
  }
},
                      onLongPress: () {
                        HapticFeedback.heavyImpact();
                        state.stop();
                        setState(() => _tempMinutes = null);
                      },
                      onPanStart: (details) {
                        const center = Offset(150, 150);
                        final delta = details.localPosition - center;
                        if (delta.distance > 100 && delta.distance < 160) {
                          _isDragging = true;
                          _lastAngle = atan2(delta.dy, delta.dx);
                        }
                      },
                      onPanUpdate: (details) {
                        if (!_isDragging) return;
                        const center = Offset(150, 150);
                        final delta = details.localPosition - center;
                        final angle = atan2(delta.dy, delta.dx);
                        double deltaAngle = angle - _lastAngle;
                        if (deltaAngle > pi) deltaAngle -= 2 * pi;
                        if (deltaAngle < -pi) deltaAngle += 2 * pi;
                        final change = (deltaAngle / (pi / 6)).round();
                        if (change != 0) {
                          HapticFeedback.selectionClick();
                          for (var i = 0; i < change.abs(); i++) {
                            _throttledPlayTick();
                          }
                          int newVal =
                              (displayMinutes + change).clamp(1, 120).toInt();
                          setState(() => _tempMinutes = newVal.toDouble());
                          _lastAngle = angle;
                        }
                      },
                      onPanEnd: (details) {
                        if (_tempMinutes != null) {
                          if (isFocus) {
                            state.setFocusDuration(_tempMinutes!.toInt());
                          } else {
                            state.setRestDuration(_tempMinutes!.toInt());
                          }
                          _tempMinutes = null;
                        }
                        _isDragging = false;
                      },
                      child: SizedBox(
                        width: 300,
                        height: 300,
                        child: CustomPaint(
                          painter: FreshClockPainter(
                            progress: progress,
                            isFocus: isFocus,
                            remainingSeconds: state.remainingSeconds,
                            displayMinutes: displayMinutes.toInt(),
                            isAdjusting: _isDragging,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // 底部区域：提前完成按钮（固定高度空间）
                SizedBox(
                  height: 48, // 预留固定高度，避免布局跳动
                  child: state.isRunning && state.isFocusing
                      ? TextButton.icon(
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('提前完成'),
                                content: const Text(
                                    '确定提前结束当前专注并记录已用时间吗？'),
                                actions: [
                                  TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text('取消')),
                                  ElevatedButton(
                                    onPressed: () {
                                      _playComplete(); // 播放完成音效
                                      state.completeEarly();
                                      Navigator.pop(ctx);
                                    },
                                    child: const Text('确定'),
                                  ),
                                ],
                              ),
                            );
                          },
                          icon: const Icon(Icons.check_circle_outline,
                              size: 18),
                          label: const Text('提前完成'),
                          style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF2E7D32)),
                        )
                      : null,
                ),
                const Text(
                  '轻点中心暂停/继续 · 长按重置 · 滑动外圈调时',
                  style: TextStyle(
                    color: Color(0xFF888888),
                    fontSize: 12,
                    fontWeight: FontWeight.w300,
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  // 统一的任务编辑对话框（选择/新建活动 + 备注）
  void _showTaskEditor(BuildContext context, AppState state) {
    final activities = state.activities.toList();
    final initialActivity = state.currentActivity != null &&
            activities.contains(state.currentActivity)
        ? state.currentActivity
        : null;
    final noteCtrl = TextEditingController(text: state.currentNote);
    String? selectedActivity = initialActivity;
    bool isNewActivity = false;
    final newActivityCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('任务与备注'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 活动选择
                    const Text('选择任务标签：',
                        style: TextStyle(fontWeight: FontWeight.w500)),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: isNewActivity ? null : selectedActivity,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        hintText: '选择已有或新建',
                      ),
                      items: [
                        ...activities.map((a) =>
                            DropdownMenuItem(value: a, child: Text(a))),
                        const DropdownMenuItem(
                            value: '__new__', child: Text('+ 新建任务标签')),
                      ],
                      onChanged: (val) {
                        setDialogState(() {
                          if (val == '__new__') {
                            isNewActivity = true;
                            selectedActivity = null;
                          } else {
                            isNewActivity = false;
                            selectedActivity = val;
                          }
                        });
                      },
                    ),
                    if (isNewActivity) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: newActivityCtrl,
                        decoration: const InputDecoration(
                          hintText: '输入新标签名称',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    // 备注
                    const Text('备注：',
                        style: TextStyle(fontWeight: FontWeight.w500)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        hintText: '例如：复习第二章习题',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('取消')),
                ElevatedButton(
                  onPressed: () {
                    // 确定活动
                    if (isNewActivity &&
                        newActivityCtrl.text.trim().isNotEmpty) {
                      state.setCurrentActivity(newActivityCtrl.text.trim());
                    } else if (selectedActivity != null) {
                      state.setCurrentActivity(selectedActivity);
                    }
                    // 确定备注
                    final note = noteCtrl.text.trim();
                    state.setCurrentNote(note.isEmpty ? null : note);
                    Navigator.pop(ctx);
                  },
                  child: const Text('确定'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

// ========== 清新立体钟面绘制器 ==========
class FreshClockPainter extends CustomPainter {
  final double progress;
  final bool isFocus;
  final int remainingSeconds;
  final int displayMinutes;
  final bool isAdjusting;

  FreshClockPainter({
    required this.progress,
    required this.isFocus,
    required this.remainingSeconds,
    required this.displayMinutes,
    required this.isAdjusting,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 10;

    // 底座阴影
    canvas.drawCircle(
      center.translate(0, 4),
      radius,
      Paint()..color = const Color(0x18000000),
    );

    // 白色底盘
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = Colors.white,
    );

    // 外环装饰
    final ringPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFA5D6A7), Color(0xFF81C784)],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    canvas.drawCircle(center, radius - 3, ringPaint);

    // 刻度线
    for (int i = 0; i < 60; i++) {
      final angle = (i * 6 - 90) * pi / 180;
      final isMajor = i % 5 == 0;
      final inner = radius - (isMajor ? 18 : 12);
      final outer = radius - 8;
      final linePaint = Paint()
        ..color = isMajor ? const Color(0xFF2E7D32) : const Color(0xFFC8E6C9)
        ..strokeWidth = isMajor ? 2 : 1;
      canvas.drawLine(
        Offset(center.dx + inner * cos(angle),
            center.dy + inner * sin(angle)),
        Offset(center.dx + outer * cos(angle),
            center.dy + outer * sin(angle)),
        linePaint,
      );
    }

    // 进度弧
    if (progress > 0) {
      final sweepAngle = progress * 2 * pi;
      final progressPaint = Paint()
        ..shader = const SweepGradient(
          startAngle: -pi / 2,
          endAngle: 1.5 * pi,
          colors: [Color(0xFF66BB6A), Color(0xFF2E7D32)],
        ).createShader(Rect.fromCircle(center: center, radius: radius))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - 30),
        -pi / 2,
        sweepAngle,
        false,
        progressPaint,
      );
    }

    // 内盘
    final innerRadius = radius * 0.5;
    canvas.drawCircle(
        center, innerRadius, Paint()..color = const Color(0xFFF1F8E9));
    canvas.drawCircle(
        center,
        innerRadius,
        Paint()
          ..color = const Color(0xFFC8E6C9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);

    // 时间文字
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    final textPainter = TextPainter(
      text: TextSpan(
        text:
            '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
        style: const TextStyle(
          color: Color(0xFF1B5E20),
          fontSize: 42,
          fontWeight: FontWeight.w300,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
        canvas,
        Offset(center.dx - textPainter.width / 2,
            center.dy - textPainter.height / 2));

    // 调节时显示临时分钟
    if (isAdjusting) {
      final tmpPainter = TextPainter(
        text: TextSpan(
          text: '$displayMinutes min',
          style: const TextStyle(
              color: Color(0xFF4CAF50),
              fontSize: 16,
              fontWeight: FontWeight.w500),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tmpPainter.paint(
          canvas,
          Offset(center.dx - tmpPainter.width / 2, center.dy + 35));
    }
  }

  @override
  bool shouldRepaint(covariant FreshClockPainter oldDelegate) => true;
}