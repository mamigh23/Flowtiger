import 'package:flowtiger/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
      'TaskInput sends the complete write contract without server-owned fields',
      () {
    final Map<String, dynamic> json = const TaskInput(
      title: 'Teklif gönder',
      note: null,
      scheduledDate: '2026-10-19',
      scheduledTime: null,
      customerId: 501,
      assignedTo: 21,
    ).toJson();

    expect(json, <String, dynamic>{
      'title': 'Teklif gönder',
      'note': null,
      'scheduled_date': '2026-10-19',
      'scheduled_time': null,
      'customer_id': 501,
      'assigned_to': 21,
    });
    expect(json.keys, isNot(contains('company_id')));
    expect(json.keys, isNot(contains('is_completed')));
  });

  test('Task reads nullable time and server completion state', () {
    final Task task = Task.fromJson(<String, dynamic>{
      'id': 42,
      'title': 'Müşteriyi ara',
      'note': null,
      'scheduled_date': '2026-10-19',
      'scheduled_time': null,
      'completed_at': null,
      'is_completed': false,
      'customer': null,
      'created_by': <String, dynamic>{'id': 21, 'name': 'Ada'},
      'assigned_to': null,
    });

    expect(task.scheduledTime, isNull);
    expect(task.isCompleted, isFalse);
    expect(task.customer, isNull);
    expect(task.createdBy?.name, 'Ada');
  });
}
