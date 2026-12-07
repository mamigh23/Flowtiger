import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/storage/token_storage.dart';
import '../../widgets/ui.dart';
import 'auth_controller.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _company = TextEditingController();
  bool _busy = false;
  bool _passwordVisible = false;
  String? _error;
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _companyError;
  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _company.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
      _nameError = null;
      _emailError = null;
      _passwordError = null;
      _companyError = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).register(
          name: _name.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
          companyName: _company.text.trim(),);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      setState(() {
        if (e.isValidation) {
          _nameError = e.fieldError('name');
          _emailError = e.fieldError('email');
          _passwordError = e.fieldError('password');
          _companyError = e.fieldError('company_name');
          if (_nameError == null &&
              _emailError == null &&
              _passwordError == null &&
              _companyError == null) {
            _error = e.userMessage;
          }
        } else {
          _error = e.userMessage;
        }
      });
    } on NetworkException catch (e) {
      setState(() => _error = e.userMessage);
    } on TokenStorageException catch (e) {
      setState(() => _error = e.userMessage);
    } finally {
      _password.clear();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
        data: ThemeData.dark(useMaterial3: true).copyWith(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFFF7900),
            brightness: Brightness.dark,
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: const Color(0xFF0D0F14),
            labelStyle: const TextStyle(color: Color(0xFF9AA7C2)),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF282B34)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF282B34)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide:
                  const BorderSide(color: Color(0xFFFF7900), width: 1.5),
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF7900),
              foregroundColor: Colors.black,
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ),
        child: Scaffold(
          backgroundColor: const Color(0xFF08090C),
          appBar: AppBar(
            backgroundColor: const Color(0xFF08090C),
            foregroundColor: Colors.white,
            title: const Text('Hesap oluştur'),
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: FtCard(
                    color: const Color(0xFF101116),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Image.asset('assets/flowtiger-logo.png', height: 140),
                        const Text(
                          'Hesabınızı ve şirketinizi oluşturun.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        if (_error != null) FtErrorState(message: _error!),
                        TextField(
                          key: const Key('register-name'),
                          controller: _name,
                          autofocus: true,
                          autofillHints: const <String>[AutofillHints.name],
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: 'Ad Soyad',
                            errorText: _nameError,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('register-email'),
                          controller: _email,
                          autofillHints: const <String>[AutofillHints.email],
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: 'E-posta',
                            errorText: _emailError,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('register-password'),
                          controller: _password,
                          autofillHints: const <String>[
                            AutofillHints.newPassword,
                          ],
                          obscureText: !_passwordVisible,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: 'Parola',
                            helperText: 'En az 8 karakter',
                            errorText: _passwordError,
                            suffixIcon: IconButton(
                              tooltip: _passwordVisible
                                  ? 'Parolayı gizle'
                                  : 'Parolayı göster',
                              onPressed: () => setState(
                                () => _passwordVisible = !_passwordVisible,
                              ),
                              icon: Icon(
                                _passwordVisible
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('register-company'),
                          controller: _company,
                          autofillHints: const <String>[
                            AutofillHints.organizationName,
                          ],
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _busy ? null : _submit(),
                          decoration: InputDecoration(
                            labelText: 'Şirket Adı',
                            errorText: _companyError,
                          ),
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: _busy
                              ? const CircularProgressIndicator()
                              : const Text('Kayıt ol'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
