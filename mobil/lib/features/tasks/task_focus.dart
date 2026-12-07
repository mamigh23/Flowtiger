import '../../models/models.dart';

/// Bugün kartında kullanıcının üstlenebileceği açık işleri API sırasını
/// koruyarak döndürür. Başka üyeye atanmış işler kişisel planın parçası olmaz.
List<Task> personalTodayTasks(List<Task> tasks, int userId) => tasks
    .where(
      (Task task) =>
          !task.isCompleted &&
          (task.assignedTo == null || task.assignedTo!.id == userId),
    )
    .toList(growable: false);

/// Kişiye atanmış en erken açık iş önceliklidir. Kişisel iş yoksa API
/// sırasındaki ilk atanmamış iş önerilir.
Task? nextPersonalTask(List<Task> tasks, int userId) {
  final List<Task> available = personalTodayTasks(tasks, userId);
  for (final Task task in available) {
    if (task.assignedTo?.id == userId) return task;
  }
  for (final Task task in available) {
    if (task.assignedTo == null) return task;
  }
  return null;
}
