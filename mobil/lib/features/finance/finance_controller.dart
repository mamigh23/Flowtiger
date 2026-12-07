import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../models/models.dart';
import '../companies/company_scope.dart';

enum FinanceSegment { entries, payments }

enum FinanceListStatus { loading, ready, error }

class FinanceListState {
  const FinanceListState({
    this.segment = FinanceSegment.entries,
    this.status = FinanceListStatus.loading,
    this.entries = const <FinanceEntry>[],
    this.payments = const <Payment>[],
    this.page = 1,
    this.lastPage = 1,
    this.total = 0,
    this.error,
  });

  final FinanceSegment segment;
  final FinanceListStatus status;
  final List<FinanceEntry> entries;
  final List<Payment> payments;
  final int page;
  final int lastPage;
  final int total;
  final Object? error;
}

class FinanceRepository {
  const FinanceRepository(this._api);
  final ApiClient _api;

  Future<(List<FinanceEntry>, int, int, int)> entries({
    int page = 1,
    int? perPage,
  }) async {
    final Map<String, String> query = <String, String>{'page': '$page'};
    if (perPage != null) query['per_page'] = '$perPage';
    final Map<String, dynamic> payload = await _api.getRaw(
      'finance-entries',
      query: query,
    );
    final List<FinanceEntry> items =
        (payload['data'] as List<dynamic>? ?? <dynamic>[])
            .map(
              (dynamic row) =>
                  FinanceEntry.fromJson(row as Map<String, dynamic>),
            )
            .toList();
    final Map<String, dynamic> meta =
        payload['meta'] as Map<String, dynamic>? ?? <String, dynamic>{};
    return (
      items,
      meta['current_page'] as int? ?? page,
      meta['last_page'] as int? ?? 1,
      meta['total'] as int? ?? items.length
    );
  }

  Future<(List<Payment>, int, int, int)> payments({int page = 1}) async {
    final Map<String, dynamic> payload = await _api.getRaw(
      'payments',
      query: <String, String>{'page': '$page'},
    );
    final List<Payment> items =
        (payload['data'] as List<dynamic>? ?? <dynamic>[])
            .map((dynamic row) => Payment.fromJson(row as Map<String, dynamic>))
            .toList();
    final Map<String, dynamic> meta =
        payload['meta'] as Map<String, dynamic>? ?? <String, dynamic>{};
    return (
      items,
      meta['current_page'] as int? ?? page,
      meta['last_page'] as int? ?? 1,
      meta['total'] as int? ?? items.length
    );
  }

  Future<FinanceEntry> saveEntry(FinanceEntryInput input, {int? id}) async {
    final Map<String, dynamic> result = id == null
        ? await _api.post<Map<String, dynamic>>(
            'finance-entries',
            body: input.toJson(),
          )
        : await _api.put<Map<String, dynamic>>(
            'finance-entries/$id',
            body: input.toJson(),
          );
    return FinanceEntry.fromJson(result);
  }

  Future<Payment> savePayment(PaymentInput input, {int? id}) async {
    final Map<String, dynamic> result = id == null
        ? await _api.post<Map<String, dynamic>>(
            'payments',
            body: input.toJson(),
          )
        : await _api.put<Map<String, dynamic>>(
            'payments/$id',
            body: input.toJson(),
          );
    return Payment.fromJson(result);
  }

  Future<void> voidEntry(int id, String? reason) async {
    await _api.post<Map<String, dynamic>>(
      'finance-entries/$id/void',
      body: <String, dynamic>{
        'reason': reason?.trim().isEmpty == true ? null : reason,
      },
    );
  }

  Future<void> voidPayment(int id, String? reason) async {
    await _api.post<Map<String, dynamic>>(
      'payments/$id/void',
      body: <String, dynamic>{
        'reason': reason?.trim().isEmpty == true ? null : reason,
      },
    );
  }
}

final Provider<FinanceRepository> financeRepositoryProvider =
    Provider<FinanceRepository>(
  (Ref ref) => FinanceRepository(ref.watch(apiClientProvider)),
);

class FinanceListController extends StateNotifier<FinanceListState> {
  FinanceListController(this._repository) : super(const FinanceListState());
  final FinanceRepository _repository;
  int _revision = 0;

  bool _current(int revision) => mounted && revision == _revision;

  void reset() {
    ++_revision;
    state = const FinanceListState();
  }

  Future<void> load({FinanceSegment? segment, int page = 1}) async {
    final FinanceSegment selected = segment ?? state.segment;
    final int revision = ++_revision;
    state = FinanceListState(
      segment: selected,
      status: FinanceListStatus.loading,
      page: page,
    );
    try {
      if (selected == FinanceSegment.entries) {
        final result = await _repository.entries(page: page);
        if (!_current(revision)) return;
        state = FinanceListState(
          segment: selected,
          status: FinanceListStatus.ready,
          entries: result.$1,
          page: result.$2,
          lastPage: result.$3,
          total: result.$4,
        );
      } else {
        final result = await _repository.payments(page: page);
        if (!_current(revision)) return;
        state = FinanceListState(
          segment: selected,
          status: FinanceListStatus.ready,
          payments: result.$1,
          page: result.$2,
          lastPage: result.$3,
          total: result.$4,
        );
      }
    } on ApiException catch (error) {
      if (_current(revision)) {
        state = FinanceListState(
          segment: selected,
          status: FinanceListStatus.error,
          page: page,
          error: error,
        );
      }
    } on NetworkException catch (error) {
      if (_current(revision)) {
        state = FinanceListState(
          segment: selected,
          status: FinanceListStatus.error,
          page: page,
          error: error,
        );
      }
    }
  }

  Future<void> reload() => load(page: state.page);
  Future<void> nextPage() => load(page: state.page + 1);
  Future<void> previousPage() => load(page: state.page - 1);
}

final StateNotifierProvider<FinanceListController, FinanceListState>
    financeListControllerProvider =
    StateNotifierProvider<FinanceListController, FinanceListState>((Ref ref) {
  final FinanceListController controller =
      FinanceListController(ref.watch(financeRepositoryProvider));
  resetOnCompanyScopeChange(ref, controller.reset);
  return controller;
});
