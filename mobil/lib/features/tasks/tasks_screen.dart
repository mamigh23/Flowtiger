import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../widgets/ui.dart';
import 'task_controller.dart';
import 'task_detail_screen.dart';
import 'task_errors.dart';
import 'task_form_screen.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
          ref.read(taskListControllerProvider.notifier).load(todayOnly: false),);
    });
  }

  Future<void> _openTask(Task task) async {
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
          builder: (_) => TaskDetailScreen(taskId: task.id),),
    );
    if ((changed ?? false) && mounted) {
      await ref.read(taskListControllerProvider.notifier).reload();
    }
  }

  Future<void> _create() async {
    final bool? created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const TaskFormScreen()),
    );
    if ((created ?? false) && mounted) {
      await ref.read(taskListControllerProvider.notifier).reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final TaskListState state = ref.watch(taskListControllerProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('task-create'),
        onPressed: () => unawaited(_create()),
        icon: const Icon(Icons.add),
        label: const Text('Yeni görev'),
      ),
      body: _body(state),
    );
  }

  Widget _body(TaskListState state) {
    if (state.status == TaskListStatus.loading) return const FtLoading();
    if (state.status == TaskListStatus.error) {
      return ListView(
        padding: const EdgeInsets.all(FtTokens.space4),
        children: <Widget>[
          FtErrorState(message: taskErrorMessage(state.error)),
          const SizedBox(height: FtTokens.space4),
          FilledButton(
            onPressed: () => unawaited(
              ref.read(taskListControllerProvider.notifier).reload(),
            ),
            child: const Text('Tekrar dene'),
          ),
        ],
      );
    }

    if (state.tasks.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => ref.read(taskListControllerProvider.notifier).reload(),
        child: ListView(
          children: <Widget>[
            const SizedBox(height: 90),
            const Icon(Icons.task_alt_outlined, size: 56),
            const SizedBox(height: 16),
            const Text('Henüz görev yok', textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              'Ekibinizin işlerini planlayın; kimin ne yapacağı belli olsun.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            Center(
              child: FilledButton.icon(
                onPressed: () => unawaited(_create()),
                icon: const Icon(Icons.add),
                label: const Text('İlk görevi oluştur'),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${state.total} görev',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Text('${state.page} / ${state.lastPage}'),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () =>
                ref.read(taskListControllerProvider.notifier).reload(),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
              itemCount: state.tasks.length,
              itemBuilder: (BuildContext context, int index) {
                final Task task = state.tasks[index];
                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Icon(
                      task.isCompleted
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: task.isCompleted
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.outline,
                    ),
                    title: Text(task.title),
                    subtitle: Text(_subtitle(task)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => unawaited(_openTask(task)),
                  ),
                );
              },
            ),
          ),
        ),
        if (state.lastPage > 1)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                TextButton(
                  onPressed: state.hasPreviousPage
                      ? () => unawaited(
                            ref
                                .read(taskListControllerProvider.notifier)
                                .previousPage(),
                          )
                      : null,
                  child: const Text('Önceki'),
                ),
                Text('Sayfa ${state.page} / ${state.lastPage}'),
                TextButton(
                  onPressed: state.hasNextPage
                      ? () => unawaited(
                            ref
                                .read(taskListControllerProvider.notifier)
                                .nextPage(),
                          )
                      : null,
                  child: const Text('Sonraki'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  String _subtitle(Task task) {
    final List<String> details = <String>[];
    if (task.scheduledDate != null) details.add(_date(task.scheduledDate!));
    if (task.scheduledTime != null) details.add(task.scheduledTime!);
    if (task.customer != null) details.add(task.customer!.name);
    if (task.assignedTo != null) details.add(task.assignedTo!.name);
    if (details.isEmpty) return task.isCompleted ? 'Tamamlandı' : 'Açık';
    return '${details.join(' · ')}${task.isCompleted ? ' · Tamamlandı' : ''}';
  }

  String _date(String value) {
    final List<String> parts = value.split('-');
    if (parts.length != 3) return value;
    return '${parts[2]}.${parts[1]}.${parts[0]}';
  }
}
