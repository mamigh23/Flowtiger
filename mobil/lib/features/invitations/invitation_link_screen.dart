import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../auth/auth_controller.dart';
import '../companies/company_controller.dart';

/// Email invitation acceptance. The token remains only in this widget's memory
/// and is sent in the POST body, never copied into another URL or local storage.
class InvitationLinkScreen extends ConsumerStatefulWidget {
  const InvitationLinkScreen({required this.token, super.key});

  final String token;

  @override
  ConsumerState<InvitationLinkScreen> createState() =>
      _InvitationLinkScreenState();
}

class _InvitationLinkScreenState extends ConsumerState<InvitationLinkScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _busy = false;
  bool _complete = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _accept(bool authenticated) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ApiClient api = ref.read(apiClientProvider);
      await api.post<Map<String, dynamic>>(
        'invitations/accept',
        authenticated: authenticated,
        body: <String, String>{
          'token': widget.token,
          if (!authenticated) 'name': _name.text.trim(),
          if (!authenticated) 'password': _password.text,
        },
      );
      if (authenticated) {
        await ref
            .read(companyControllerProvider.notifier)
            .load(autoSelect: false);
      }
      if (mounted) setState(() => _complete = true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } on NetworkException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } finally {
      _password.clear();
      if (mounted) setState(() => _busy = false);
    }
  }

  String _message(ApiException error) => switch (error.code) {
        'invitation_expired' =>
          'Bu davetin süresi dolmuş. Şirket sahibinden yeni davet isteyin.',
        'invitation_revoked' =>
          'Bu davet iptal edilmiş. Şirket sahibinden yeni davet isteyin.',
        'invitation_accepted' => 'Bu davet daha önce kabul edilmiş.',
        'invitation_email_mismatch' =>
          'Bu davet farklı bir e-posta hesabına ait.',
        _ => error.userMessage,
      };

  @override
  Widget build(BuildContext context) {
    final AuthState auth = ref.watch(authControllerProvider);
    final bool authenticated = auth.status == AuthStatus.authenticated;
    final bool authReady = auth.status != AuthStatus.loading;

    return Scaffold(
      appBar: AppBar(title: const Text('Şirket daveti')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(24),
              shrinkWrap: true,
              children: <Widget>[
                const Icon(Icons.mark_email_read_outlined, size: 56),
                const SizedBox(height: 16),
                Text(
                  _complete ? 'Davet kabul edildi' : 'FlowTiger şirket daveti',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                if (_complete) ...<Widget>[
                  Text(
                    authenticated
                        ? 'Şirkete katıldınız. Aktif şirket tercihiniz değişmedi.'
                        : 'Hesabınız oluşturuldu ve şirkete katıldınız. Devam etmek için giriş yapın.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () => Navigator.of(context)
                        .popUntil((Route<dynamic> route) => route.isFirst),
                    child: Text(
                      authenticated ? 'Uygulamaya dön' : 'Giriş ekranına dön',
                    ),
                  ),
                ] else if (!authReady) ...<Widget>[
                  const Center(child: CircularProgressIndicator()),
                ] else ...<Widget>[
                  Text(
                    authenticated
                        ? 'Davet, oturum açtığınız e-posta hesabıyla doğrulanacaktır.'
                        : 'Davetle yeni hesabınızı oluşturun. Parolanız güvenli şekilde işlenir.',
                    textAlign: TextAlign.center,
                  ),
                  if (!authenticated) ...<Widget>[
                    const SizedBox(height: 20),
                    TextField(
                      controller: _name,
                      onChanged: (_) => setState(() {}),
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      autofillHints: const <String>[AutofillHints.name],
                      decoration: const InputDecoration(labelText: 'Ad soyad'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      onChanged: (_) => setState(() {}),
                      obscureText: true,
                      autofillHints: const <String>[AutofillHints.newPassword],
                      decoration: const InputDecoration(
                        labelText: 'Parola (en az 8 karakter)',
                      ),
                    ),
                  ],
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ||
                            (!authenticated &&
                                (_name.text.trim().isEmpty ||
                                    _password.text.length < 8))
                        ? null
                        : () => _accept(authenticated),
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Daveti kabul et'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
