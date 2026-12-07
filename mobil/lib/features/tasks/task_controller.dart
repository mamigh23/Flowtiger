import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../models/models.dart';
import '../companies/company_scope.dart';

enum TaskListStatus { loading, ready, error }

class TaskListState {
  const TaskListState({
    this.tasks = const <Task>[],
    this.status = TaskListStatus.loading,
    this.page = 1,
    this.lastPage = 1,
    this.total = 0,
    this.todayOnly = true,
    this.error,
  });

  final List<Task> tasks;
  final TaskListStatus status;
  final int page;
  final int lastPage;
  final int total;
  final bool todayOnly;
  final Object? error;

  bool get hasPreviousPage => page > 1;
  bool get hasNextPage => page < lastPage;
}

class TaskRepository {
  const TaskRepository(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>> _listResponse(
    String path, {
    int page = 1,
  }) =>
      _api.getRaw(path, query: <String, String>{'page': '$page'});

  Future<(List<Task>, int, int, int)> _parseList(
    Future<Map<String, dynamic>> Function() request,
  ) async {
    final Map<String, dynamic> payload = await request();
    final List<Task> tasks = (payload['data'] as List<dynamic>? ?? <dynamic>[])
        .map((dynamic item) => Task.fromJson(item as Map<String, dynamic>))
        .toList();
    final Map<String, dynamic> meta =
        payload['meta'] as Map<String, dynamic>? ?? <String, dynamic>{};
    return (
      tasks,
      meta['current_page'] as int? ?? 1,
      meta['last_page'] as int? ?? 1,
      meta['total'] as int? ?? tasks.length,
    );
  }

  Future<(List<Task>, int, int, int)> list({int page = 1}) =>
      _parseList(() => _listResponse('tasks', page: page));

  /// The server defines “today” using the active company's timezone.
  Future<(List<Task>, int, int, int)> today({int page = 1}) =>
      _parseList(() => _listResponse('tasks/today', page: page));

  Future<Task> get(int id) async => Task.fromJson(
        await _api.get<Map<String, dynamic>>('tasks/$id'),
      );

  Future<Task> create(TaskInput input) async => Task.fromJson(
        await _api.post<Map<String, dynamic>>('tasks', body: input.toJson()),
      );

  Future<Task> update(int id, TaskInput input) async => Task.fromJson(
        await _api.put<Map<String, dynamic>>('tasks/$id', body: input.toJson()),
      );

  Future<Task> complete(int id) async => Task.fromJson(
        await _api.post<Map<String, dynamic>>('tasks/$id/complete'),
      );

  Future<Task> reopen(int id) async => Task.fromJson(
        await _api.post<Map<String, dynamic>>('tasks/$id/reopen'),
      );

  Future<void> delete(int id) => _api.delete('tasks/$id');

  Future<(List<Customer>, int)> customersForPicker({int page = 1}) async {
    final Map<String, dynamic> payload = await _api.getRaw(
      'customers',
      query: <String, String>{'per_page': '100', 'page': '$page'},
    );
    final List<Customer> data = (payload['data'] as List<dynamic>? ??
            <dynamic>[])
        .map((dynamic item) => Customer.fromJson(item as Map<String, dynamic>))
        .toList();
    final Map<String, dynamic> meta =
        payload['meta'] as Map<String, dynamic>? ?? <String, dynamic>{};
    return (data, meta['last_page'] as int? ?? 1);
  }

  Future<(List<Member>, int)> membersForPicker({int page = 1}) async {
    final Map<String, dynamic> payload = await _api.getRaw(
      'members',
      query: <String, String>{'per_page': '100', 'page': '$page'},
    );
    final List<Member> data = (payload['data'] as List<dynamic>? ?? <dynamic>[])
        .map((dynamic item) => Member.fromJson(item as Map<String, dynamic>))
        .toList();
    final Map<String, dynamic> meta =
        payload['meta'] as Map<String, dynamic>? ?? <String, dynamic>{};
    return (data, meta['last_page'] as int? ?? 1);
  }
}

final Provider<TaskRepository> taskRepositoryProvider =
    Provider<TaskRepository>(
  (Ref ref) => TaskRepository(ref.watch(apiClientProvider)),
);

class TaskListController extends StateNotifier<TaskListState> {
  TaskListController({required TaskRepository repository})
      : _repository = repository,
        super(const TaskListState());

  final TaskRepository _repository;
  int _revision = 0;
  bool _current(int revision) => mounted && revision == _revision;

  void reset() {
    ++_revision;
    state = const TaskListState();
  }

  Future<void> load({bool todayOnly = true, int page = 1}) async {
    final int revision = ++_revision;
    state = TaskListState(
      status: TaskListStatus.loading,
      todayOnly: todayOnly,
      page: page,
    );
    try {
      final result = todayOnly
          ? await _repository.today(page: page)
          : await _repository.list(page: page);
      if (!_current(revision)) return;
      state = TaskListState(
        tasks: result.$1,
        status: TaskListStatus.ready,
        page: result.$2,
        lastPage: result.$3,
        total: result.$4,
        todayOnly: todayOnly,
      );
    } on ApiException catch (error) {
      if (!_current(revision)) return;
      state = TaskListState(
        status: TaskListStatus.error,
        todayOnly: todayOnly,
        page: page,
        error: error,
      );
    } on NetworkException catch (error) {
      if (!_current(revision)) return;
      state = TaskListState(
        status: TaskListStatus.error,
        todayOnly: todayOnly,
        page: page,
        error: error,
      );
    }
  }

  Future<void> reload() => load(todayOnly: state.todayOnly, page: state.page);
  Future<void> nextPage() =>
      load(todayOnly: state.todayOnly, page: state.page + 1);
  Future<void> previousPage() =>
      load(todayOnly: state.todayOnly, page: state.page - 1);
}

final StateNotifierProvider<TaskListController, TaskListState>
    taskListControllerProvider =
    StateNotifierProvider<TaskListController, TaskListState>((Ref ref) {
  final TaskListController controller = TaskListController(
    repository: ref.watch(taskRepositoryProvider),
  );
  resetOnCompanyScopeChange(ref, controller.reset);
  return controller;
});
