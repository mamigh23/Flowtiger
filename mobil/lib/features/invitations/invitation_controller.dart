import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../models/models.dart';
import '../auth/auth_controller.dart';
import '../companies/company_scope.dart';

/// Davet listesi durumu.
///
/// Arama/sıralama/durum filtresi YOK: uçta böyle bir parametre yok.
/// Backend durum filtresi sunmadığı için iptal edilmiş ve süresi dolmuş
/// davetler de listelenir.
enum InvitationListStatus { loading, ready, error }

class InvitationListState {
  const InvitationListState({
    this.invitations = const <Invitation>[],
    this.status = InvitationListStatus.loading,
    this.currentPage = 1,
    this.lastPage = 1,
    this.total = 0,
    this.error,
  });

  final List<Invitation> invitations;
  final InvitationListStatus status;
  final int currentPage;
  final int lastPage;
  final int total;
  final Object? error;

  bool get isEmpty =>
      status == InvitationListStatus.ready && invitations.isEmpty;
  bool get hasPreviousPage => currentPage > 1;
  bool get hasNextPage => currentPage < lastPage;
}

class InvitationListController extends StateNotifier<InvitationListState> {
  InvitationListController({required ApiClient api})
      : _api = api,
        super(const InvitationListState());

  final ApiClient _api;
  int _revision = 0;
  bool _current(int revision) => mounted && revision == _revision;

  void reset() {
    ++_revision;
    state = const InvitationListState();
  }

  Future<void> load({int page = 1}) async {
    final int revision = ++_revision;
    state = InvitationListState(
      status: InvitationListStatus.loading,
      currentPage: page,
    );

    try {
      final Map<String, dynamic> payload = await _api.getRaw(
        'invitations',
        query: <String, String>{'page': '$page'},
      );
      if (!_current(revision)) return;

      final List<Invitation> invitations =
          (payload['data'] as List<dynamic>? ?? <dynamic>[])
              .map(
                (dynamic item) =>
                    Invitation.fromJson(item as Map<String, dynamic>),
              )
              .toList();

      final Map<String, dynamic> meta =
          payload['meta'] as Map<String, dynamic>? ?? <String, dynamic>{};

      state = InvitationListState(
        invitations: invitations,
        status: InvitationListStatus.ready,
        currentPage: meta['current_page'] as int? ?? page,
        lastPage: meta['last_page'] as int? ?? 1,
        total: meta['total'] as int? ?? invitations.length,
      );
    } on ApiException catch (error) {
      if (!_current(revision)) return;
      // 401'de token zaten silindi ve oturum düştü; burada ek iş yok.
      state = InvitationListState(
        status: InvitationListStatus.error,
        error: error,
        currentPage: page,
      );
    } on NetworkException catch (error) {
      if (!_current(revision)) return;
      state = InvitationListState(
        status: InvitationListStatus.error,
        error: error,
        currentPage: page,
      );
    }
  }

  Future<void> nextPage() => load(page: state.currentPage + 1);

  Future<void> previousPage() => load(page: state.currentPage - 1);

  Future<void> reload() => load(page: state.currentPage);
}

final StateNotifierProvider<InvitationListController, InvitationListState>
    invitationListControllerProvider =
    StateNotifierProvider<InvitationListController, InvitationListState>(
  (Ref ref) {
    final InvitationListController controller =
        InvitationListController(api: ref.watch(apiClientProvider));
    resetOnCompanyScopeChange(ref, controller.reset);
    return controller;
  },
);

/// Davet oluşturma ve iptal.
///
/// GÖVDE SÖZLEŞMESİ: yalnızca `email` ve `role`. `name` GÖNDERİLMEZ —
/// davet edilenin adı bu aşamada bilinmez, kendisi kabul ekranında girer.
///
/// Yanıtta `token` YOKTUR ve burada hiçbir yerde beklenmez; plaintext
/// token yalnızca gönderilen mailde yaşar.
///
/// Misafir için kullanılan public token uçları bu sınıfta yoktur. Mobil
/// uygulama yalnızca oturumdaki kullanıcıya gelen davetleri yönetir.
class InvitationRepository {
  const InvitationRepository(this._api);

  final ApiClient _api;

  Future<Invitation> create({required String email, required Role role}) async {
    final Map<String, dynamic> payload = await _api.post<Map<String, dynamic>>(
      'invitations',
      body: <String, dynamic>{'email': email, 'role': role.value},
    );

    return Invitation.fromJson(payload);
  }

  Future<void> revoke(int id) => _api.delete('invitations/$id');
}

final Provider<InvitationRepository> invitationRepositoryProvider =
    Provider<InvitationRepository>(
  (Ref ref) => InvitationRepository(ref.watch(apiClientProvider)),
);

enum IncomingInvitationStatus { loading, ready, error }

class IncomingInvitationState {
  const IncomingInvitationState({
    this.invitations = const <IncomingInvitation>[],
    this.status = IncomingInvitationStatus.loading,
    this.currentPage = 1,
    this.lastPage = 1,
    this.error,
  });

  final List<IncomingInvitation> invitations;
  final IncomingInvitationStatus status;
  final int currentPage;
  final int lastPage;
  final Object? error;

  bool get hasPreviousPage => currentPage > 1;
  bool get hasNextPage => currentPage < lastPage;
}

/// Gelen davetler kişi hesabına aittir; aktif şirket değişince temizlenmez.
/// Hesap değişiminde geç gelen yanıtların uygulanmaması için nesil kullanır.
class IncomingInvitationController
    extends StateNotifier<IncomingInvitationState> {
  IncomingInvitationController({required ApiClient api})
      : _api = api,
        super(const IncomingInvitationState());

  final ApiClient _api;
  int _revision = 0;
  bool _current(int revision) => mounted && revision == _revision;

  void reset() {
    ++_revision;
    state = const IncomingInvitationState();
  }

  Future<void> load({int page = 1}) async {
    final int revision = ++_revision;
    state = IncomingInvitationState(
      status: IncomingInvitationStatus.loading,
      currentPage: page,
    );

    try {
      final Map<String, dynamic> payload = await _api.getRaw(
        'invitations/incoming',
        query: <String, String>{'page': '$page'},
      );
      if (!_current(revision)) return;

      final List<IncomingInvitation> invitations =
          (payload['data'] as List<dynamic>? ?? <dynamic>[])
              .map(
                (dynamic item) =>
                    IncomingInvitation.fromJson(item as Map<String, dynamic>),
              )
              .toList();
      final Map<String, dynamic> meta =
          payload['meta'] as Map<String, dynamic>? ?? <String, dynamic>{};

      state = IncomingInvitationState(
        invitations: invitations,
        status: IncomingInvitationStatus.ready,
        currentPage: meta['current_page'] as int? ?? page,
        lastPage: meta['last_page'] as int? ?? 1,
      );
    } on ApiException catch (error) {
      if (!_current(revision)) return;
      state = IncomingInvitationState(
        status: IncomingInvitationStatus.error,
        currentPage: page,
        error: error,
      );
    } on NetworkException catch (error) {
      if (!_current(revision)) return;
      state = IncomingInvitationState(
        status: IncomingInvitationStatus.error,
        currentPage: page,
        error: error,
      );
    }
  }

  Future<IncomingInvitation?> accept(int invitationId) async {
    final int revision = _revision;
    try {
      final Map<String, dynamic> payload =
          await _api.post<Map<String, dynamic>>(
        'invitations/$invitationId/accept',
      );
      if (!_current(revision)) return null;
      return IncomingInvitation.fromJson(payload);
    } on ApiException {
      rethrow;
    } on NetworkException {
      rethrow;
    }
  }

  Future<void> nextPage() => load(page: state.currentPage + 1);
  Future<void> previousPage() => load(page: state.currentPage - 1);
  Future<void> reload() => load(page: state.currentPage);
}

final StateNotifierProvider<IncomingInvitationController,
        IncomingInvitationState> incomingInvitationControllerProvider =
    StateNotifierProvider<IncomingInvitationController,
        IncomingInvitationState>(
  (Ref ref) {
    final IncomingInvitationController controller =
        IncomingInvitationController(api: ref.watch(apiClientProvider));
    ref.listen<AuthState>(
      authControllerProvider,
      (_, __) => controller.reset(),
    );
    return controller;
  },
);
