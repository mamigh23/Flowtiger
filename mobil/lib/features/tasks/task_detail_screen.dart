import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../widgets/ui.dart';
import 'task_controller.dart';
import 'task_errors.dart';
import 'task_form_screen.dart';

class TaskDetailScreen extends ConsumerStatefulWidget {
  const TaskDetailScreen({required this.taskId, super.key});

  final int taskId;

  @override
  ConsumerState<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends ConsumerState<TaskDetailScreen> {
  Task? _task;
  bool _loading = true;
  bool _busy = false;
  bool _changed = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final Task task =
          await ref.read(taskRepositoryProvider).get(widget.taskId);
      if (mounted) setState(() => _task = task);
    } on Object catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleCompletion() async {
    final Task? task = _task;
    if (task == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final Task updated = task.isCompleted
          ? await ref.read(taskRepositoryProvider).reopen(task.id)
          : await ref.read(taskRepositoryProvider).complete(task.id);
      if (mounted) {
        setState(() {
          _task = updated;
          _changed = true;
        });
      }
    } on Object catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    final Task? task = _task;
    if (task == null) return;
    final bool? saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => TaskFormScreen(existing: task)),
    );
    if (saved ?? false) {
      _changed = true;
      await _load();
    }
  }

  Future<void> _delete() async {
    final Task? task = _task;
    if (task == null || _busy) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Görev silinsin mi?'),
        content: Text('“${task.title}” görevi kalıcı olarak silinecek.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(taskRepositoryProvider).delete(task.id);
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Task? task = _task;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Görev ayrıntısı'),
        leading:
            BackButton(onPressed: () => Navigator.of(context).pop(_changed)),
        actions: <Widget>[
          if (task != null)
            IconButton(
              tooltip: 'Düzenle',
              onPressed: _busy ? null : _edit,
              icon: const Icon(Icons.edit_outlined),
            ),
          if (task != null)
            IconButton(
              tooltip: 'Sil',
              onPressed: _busy ? null : _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: SafeArea(child: _body(task)),
    );
  }

  Widget _body(Task? task) {
    if (_loading && task == null) return const FtLoading();
    if (task == null) {
      return ListView(
        padding: const EdgeInsets.all(FtTokens.space4),
        children: <Widget>[
          FtErrorState(message: taskErrorMessage(_error)),
          const SizedBox(height: FtTokens.space3),
          OutlinedButton(onPressed: _load, child: const Text('Tekrar dene')),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(FtTokens.space4),
      children: <Widget>[
        if (_error != null) ...<Widget>[
          FtErrorState(message: taskErrorMessage(_error)),
          const SizedBox(height: FtTokens.space3),
        ],
        FtCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(task.title,
                  style: Theme.of(context).textTheme.headlineSmall,),
              const SizedBox(height: FtTokens.space3),
              FtBadge(label: task.isCompleted ? 'Tamamlandı' : 'Açık'),
              if (task.note != null && task.note!.isNotEmpty)
                _DetailRow(label: 'Not', value: task.note!),
              if (task.scheduledDate != null)
                _DetailRow(
                  label: 'Tarih',
                  value: _calendarDate(task.scheduledDate!),
                ),
              if (task.scheduledTime != null)
                _DetailRow(label: 'Saat', value: task.scheduledTime!),
              if (task.customer != null)
                _DetailRow(
                  label: 'Müşteri',
                  value:
                      '${task.customer!.name} · #${task.customer!.customerNo}',
                ),
              _DetailRow(
                label: 'Sorumlu',
                value: task.assignedTo?.name ?? 'Henüz atanmamış',
              ),
              if (task.createdBy != null)
                _DetailRow(label: 'Oluşturan', value: task.createdBy!.name),
              if (task.completedAt != null)
                _DetailRow(label: 'Tamamlandı', value: task.completedAt!),
            ],
          ),
        ),
        const SizedBox(height: FtTokens.space4),
        FilledButton.icon(
          key: const Key('task-toggle-completion'),
          onPressed: _busy ? null : _toggleCompletion,
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(task.isCompleted ? Icons.undo : Icons.check),
          label: Text(task.isCompleted ? 'Yeniden aç' : 'Görevi tamamla'),
        ),
      ],
    );
  }

  String _calendarDate(String value) {
    final List<String> parts = value.split('-');
    return parts.length == 3 ? '${parts[2]}.${parts[1]}.${parts[0]}' : value;
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: FtTokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: FtTokens.space1),
            Text(value),
          ],
        ),
      );
}
