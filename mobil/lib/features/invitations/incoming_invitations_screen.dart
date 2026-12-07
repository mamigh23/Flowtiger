import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/network/api_exception.dart';
import '../../models/models.dart';
import '../../widgets/ui.dart';
import '../companies/company_controller.dart';
import '../companies/company_select_screen.dart' show roleLabel;
import '../profile/profile_controller.dart';
import 'invitation_controller.dart';
import 'invitation_errors.dart';

/// Oturumdaki kullanıcıya gelen davetleri gösterir; aktif şirket gerekmez.
/// Kabul işlemi üyeliği ekler ama aktif şirketi değiştirmez.
class IncomingInvitationsScreen extends ConsumerStatefulWidget {
  const IncomingInvitationsScreen({super.key});

  @override
  ConsumerState<IncomingInvitationsScreen> createState() =>
      _IncomingInvitationsScreenState();
}

class _IncomingInvitationsScreenState
    extends ConsumerState<IncomingInvitationsScreen> {
  int? _acceptingId;
  IncomingInvitation? _accepted;
  String? _actionError;
  bool _companyRefreshFailed = false;
  bool _sendingVerification = false;
  String? _verificationNotice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          ref.read(incomingInvitationControllerProvider.notifier).load(),
        );
      }
    });
  }

  Future<void> _accept(IncomingInvitation invitation) async {
    if (_acceptingId != null) return;
    setState(() {
      _acceptingId = invitation.id;
      _actionError = null;
      _accepted = null;
      _companyRefreshFailed = false;
    });

    try {
      final IncomingInvitation? result = await ref
          .read(incomingInvitationControllerProvider.notifier)
          .accept(invitation.id);
      if (!mounted || result == null) return;

      // The membership has been accepted. Refreshing the company list is a
      // separate read; a refresh error must never re-submit the acceptance.
      setState(() => _accepted = result);
      await ref.read(incomingInvitationControllerProvider.notifier).reload();
      await ref
          .read(companyControllerProvider.notifier)
          .load(autoSelect: false);
      if (mounted) {
        setState(() {
          _companyRefreshFailed =
              ref.read(companyControllerProvider).status == CompanyStatus.error;
        });
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _actionError = error is NetworkException
            ? 'Bağlantı kesildi. Davetin durumunu yenileyerek kontrol ettik; kabul işlemini tekrarlamadan önce listedeki duruma bakın.'
            : incomingInvitationErrorMessage(error);
      });
      // A lost response may follow a successful server write. Re-read state;
      // never retry a membership-changing request automatically.
      await ref.read(incomingInvitationControllerProvider.notifier).reload();
      if (error is NetworkException) {
        await ref
            .read(companyControllerProvider.notifier)
            .load(autoSelect: false);
      }
    } finally {
      if (mounted) setState(() => _acceptingId = null);
    }
  }

  Future<void> _switchToCompany(IncomingInvitation invitation) async {
    final int? companyId = invitation.companyId;
    if (companyId == null) return;

    await ref.read(companyControllerProvider.notifier).select(companyId);
    if (!mounted) return;

    final CompanyState state = ref.read(companyControllerProvider);
    if (state.activeCompanyId != companyId && state.selectError != null) {
      setState(() => _actionError = state.selectError);
    }
  }

  Future<void> _sendVerification() async {
    if (_sendingVerification) return;
    setState(() {
      _sendingVerification = true;
      _verificationNotice = null;
    });
    try {
      final VerificationResult result =
          await ref.read(profileRepositoryProvider).sendVerificationLink();
      if (mounted) setState(() => _verificationNotice = result.message);
    } on Object catch (error) {
      if (mounted) {
        setState(() => _verificationNotice = invitationErrorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _sendingVerification = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final IncomingInvitationState state =
        ref.watch(incomingInvitationControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Gelen davetler')),
      body: SafeArea(child: _body(state)),
    );
  }

  Widget _body(IncomingInvitationState state) {
    if (state.status == IncomingInvitationStatus.loading &&
        state.invitations.isEmpty) {
      return const FtLoading();
    }

    if (state.status == IncomingInvitationStatus.error &&
        state.invitations.isEmpty) {
      final bool needsVerification = state.error is ApiException &&
          (state.error! as ApiException).code == 'email_verification_required';
      return ListView(
        padding: const EdgeInsets.all(FtTokens.space4),
        children: <Widget>[
          FtErrorState(
            message: incomingInvitationErrorMessage(state.error),
            onRetry: needsVerification
                ? null
                : () => unawaited(
                      ref
                          .read(incomingInvitationControllerProvider.notifier)
                          .reload(),
                    ),
          ),
          if (needsVerification) ...<Widget>[
            const SizedBox(height: FtTokens.space3),
            FilledButton.icon(
              onPressed: _sendingVerification
                  ? null
                  : () => unawaited(_sendVerification()),
              icon: _sendingVerification
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.mark_email_read_outlined),
              label: const Text('Doğrulama bağlantısı gönder'),
            ),
            if (_verificationNotice != null) ...<Widget>[
              const SizedBox(height: FtTokens.space2),
              Text(_verificationNotice!, textAlign: TextAlign.center),
            ],
          ],
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: () =>
          ref.read(incomingInvitationControllerProvider.notifier).reload(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(FtTokens.space4),
        children: <Widget>[
          Text(
            'Şirket davetlerin burada görünür. Kabul ettiğinde üyeliğin eklenir; hangi şirkette çalışacağını sen seçersin.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (_actionError != null) ...<Widget>[
            const SizedBox(height: FtTokens.space3),
            FtErrorState(message: _actionError!),
          ],
          if (_accepted != null) ...<Widget>[
            const SizedBox(height: FtTokens.space3),
            FtCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${_accepted!.companyName ?? 'Şirket'} davetini kabul ettiniz.',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: FtTokens.space2),
                  const Text('Aktif şirketiniz değişmedi.'),
                  if (_companyRefreshFailed) ...<Widget>[
                    const SizedBox(height: FtTokens.space2),
                    const Text(
                      'Şirket listesi şu an yenilenemedi. Daha sonra tekrar deneyin.',
                    ),
                  ],
                  if (_accepted!.companyId != null &&
                      ref.read(companyControllerProvider).activeCompanyId !=
                          _accepted!.companyId) ...<Widget>[
                    const SizedBox(height: FtTokens.space3),
                    OutlinedButton.icon(
                      onPressed: _acceptingId == null
                          ? () => unawaited(_switchToCompany(_accepted!))
                          : null,
                      icon: const Icon(Icons.arrow_forward),
                      label: const Text('Bu şirkete geç'),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: FtTokens.space4),
          Text('Davetler', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: FtTokens.space2),
          if (state.status == IncomingInvitationStatus.error)
            FtErrorState(
              message: incomingInvitationErrorMessage(state.error),
              onRetry: () => unawaited(
                ref
                    .read(incomingInvitationControllerProvider.notifier)
                    .reload(),
              ),
            )
          else if (state.invitations.isEmpty)
            const FtCard(
              child: Column(
                children: <Widget>[
                  Icon(Icons.mark_email_read_outlined, size: 36),
                  SizedBox(height: FtTokens.space2),
                  Text('Şu anda bekleyen bir davetin yok.'),
                ],
              ),
            )
          else
            for (final IncomingInvitation invitation in state.invitations)
              Padding(
                padding: const EdgeInsets.only(bottom: FtTokens.space3),
                child: FtCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        invitation.companyName ?? 'Şirket daveti',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: FtTokens.space2),
                      Wrap(
                        spacing: FtTokens.space2,
                        runSpacing: FtTokens.space2,
                        children: <Widget>[
                          FtBadge(label: roleLabel(invitation.role)),
                          FtBadge(
                            label: invitationStatusLabel(invitation.status),
                          ),
                        ],
                      ),
                      if (invitation.status ==
                          InvitationStatus.pending) ...<Widget>[
                        const SizedBox(height: FtTokens.space3),
                        FilledButton(
                          onPressed: _acceptingId == null
                              ? () => unawaited(_accept(invitation))
                              : null,
                          child: _acceptingId == invitation.id
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text('Daveti kabul et'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          if (state.hasPreviousPage || state.hasNextPage) ...<Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                TextButton(
                  onPressed: state.hasPreviousPage
                      ? () => unawaited(
                            ref
                                .read(
                                  incomingInvitationControllerProvider.notifier,
                                )
                                .previousPage(),
                          )
                      : null,
                  child: const Text('Önceki'),
                ),
                Text('Sayfa ${state.currentPage} / ${state.lastPage}'),
                TextButton(
                  onPressed: state.hasNextPage
                      ? () => unawaited(
                            ref
                                .read(
                                  incomingInvitationControllerProvider.notifier,
                                )
                                .nextPage(),
                          )
                      : null,
                  child: const Text('Sonraki'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
