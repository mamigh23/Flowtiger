import 'package:flowtiger/features/tasks/task_focus.dart';
import 'package:flowtiger/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

Task makeTask(int id, {required int? assignee, bool completed = false}) => Task(
      id: id,
      title: 'Görev $id',
      isCompleted: completed,
      assignedTo: assignee == null
          ? null
          : TaskPersonSummary(id: assignee, name: 'Üye $assignee'),
    );

void main() {
  test('own open task is the focus even when unassigned work is earlier', () {
    final List<Task> tasks = <Task>[
      makeTask(1, assignee: null),
      makeTask(2, assignee: 77),
      makeTask(3, assignee: 9),
    ];

    expect(nextPersonalTask(tasks, 9)?.id, 3);
    expect(
        personalTodayTasks(tasks, 9).map((Task task) => task.id), <int>[1, 3],);
  });

  test('unassigned work is fallback; teammate and completed work stay out', () {
    final List<Task> tasks = <Task>[
      makeTask(1, assignee: 77),
      makeTask(2, assignee: null),
      makeTask(3, assignee: 9, completed: true),
      makeTask(4, assignee: null),
    ];

    expect(nextPersonalTask(tasks, 9)?.id, 2);
    expect(
        personalTodayTasks(tasks, 9).map((Task task) => task.id), <int>[2, 4],);
  });

  test('returns no personal focus when only other members have open work', () {
    expect(nextPersonalTask(<Task>[makeTask(1, assignee: 77)], 9), isNull);
  });
}
