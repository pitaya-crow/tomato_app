import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';

class TodoPage extends StatelessWidget {
  const TodoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, child) {
        final todos = state.getSortedTodos();
        final now = DateTime.now();
        final todayEnd = DateTime(now.year, now.month, now.day + 1);

        final todayItems = todos.where((t) => !t.isCompleted && t.dueDate != null && t.dueDate!.isBefore(todayEnd)).toList();
        final upcomingItems = todos.where((t) => !t.isCompleted && (t.dueDate == null || t.dueDate!.isAfter(todayEnd))).toList();
        final completedItems = todos.where((t) => t.isCompleted).toList();

        return Scaffold(
          backgroundColor: const Color(0xFFF5F7FA),
          appBar: AppBar(
            title: const Text('待办清单', style: TextStyle(fontWeight: FontWeight.w600)),
            centerTitle: true,
          ),
          body: todos.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.emoji_nature_rounded, size: 64, color: Colors.green.shade200),
                      const SizedBox(height: 12),
                      const Text('还没有待办事项\n点击右下角 + 添加', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 80),
                  children: [
                    if (todayItems.isNotEmpty) _buildSection(context, '今天', todayItems, state),
                    if (upcomingItems.isNotEmpty) _buildSection(context, '以后', upcomingItems, state),
                    if (completedItems.isNotEmpty) _buildSection(context, '已完成', completedItems, state),
                  ],
                ),
          floatingActionButton: FloatingActionButton(
            backgroundColor: const Color(0xFF66BB6A),
            onPressed: () => _showAddDialog(context, state),
            child: const Icon(Icons.add, color: Colors.white),
          ),
        );
      },
    );
  }

  Widget _buildSection(BuildContext context, String title, List items, AppState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2E7D32))),
        ),
        ...items.map((todo) => Card(
              child: ListTile(
                leading: Checkbox(
                  value: todo.isCompleted,
                  onChanged: (_) => state.toggleTodo(todo.id),
                  activeColor: const Color(0xFF66BB6A),
                ),
                title: Text(
                  todo.title,
                  style: TextStyle(decoration: todo.isCompleted ? TextDecoration.lineThrough : null, color: const Color(0xFF333333)),
                ),
                subtitle: todo.dueDate != null
                    ? Text('截止：${_formatDateTime(todo.dueDate!)}', style: const TextStyle(fontSize: 12))
                    : null,
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20, color: Colors.grey),
                  onPressed: () => state.deleteTodo(todo.id),
                ),
                onLongPress: () => _showEditDialog(context, state, todo.id, todo.title, todo.dueDate),
              ),
            )),
      ],
    );
  }

  void _showAddDialog(BuildContext context, AppState state) {
    final titleCtrl = TextEditingController();
    DateTime? selectedDate;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('新增待办'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: '事项', prefixIcon: Icon(Icons.edit)),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.calendar_today, size: 18),
                  const SizedBox(width: 8),
                  Text(selectedDate == null ? '无截止日期' : _formatDateTime(selectedDate!)),
                  const Spacer(),
                  TextButton(
                    onPressed: () => _pickDateTime(ctx, setDialogState, (dt) => selectedDate = dt),
                    child: const Text('选择日期时间'),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            ElevatedButton(
              onPressed: () {
                if (titleCtrl.text.trim().isNotEmpty) {
                  state.addTodo(titleCtrl.text.trim(), selectedDate);
                  Navigator.pop(ctx);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF66BB6A)),
              child: const Text('添加'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditDialog(BuildContext context, AppState state, String id, String oldTitle, DateTime? oldDate) {
    final titleCtrl = TextEditingController(text: oldTitle);
    DateTime? selectedDate = oldDate;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('编辑待办'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: '事项'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.calendar_today, size: 18),
                  const SizedBox(width: 8),
                  Text(selectedDate == null ? '无截止日期' : _formatDateTime(selectedDate!)),
                  const Spacer(),
                  TextButton(
                    onPressed: () => _pickDateTime(ctx, setDialogState, (dt) => selectedDate = dt),
                    child: const Text('更改日期时间'),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            ElevatedButton(
              onPressed: () {
                if (titleCtrl.text.trim().isNotEmpty) {
                  state.updateTodo(id, titleCtrl.text.trim(), selectedDate);
                  Navigator.pop(ctx);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF66BB6A)),
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }

  // 日期+时间选择器
  Future<void> _pickDateTime(BuildContext context, StateSetter setState, Function(DateTime) onPicked) async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2030),
    );
    if (date == null || !context.mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time == null) {
      // 如果没选时间，默认用 23:59
      onPicked(DateTime(date.year, date.month, date.day, 23, 59));
    } else {
      onPicked(DateTime(date.year, date.month, date.day, time.hour, time.minute));
    }
    setState(() {}); // 刷新对话框
  }

  String _formatDateTime(DateTime dt) {
    return '${dt.month}/${dt.day} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}