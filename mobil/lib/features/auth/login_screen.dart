import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/storage/token_storage.dart';
import '../../widgets/ui.dart';
import 'auth_controller.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

/// Giriş ekranı.
///
/// Hata gösterimi merkezi kurallara dayanır:
///   422 → alan bazlı hatalar
///   429 → bekleme mesajı
///   401 → backend'in tek tip mesajı; e-posta var/yok ayrımı YAPILMAZ.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();

  bool _submitting = false;
  bool _passwordVisible = false;
  String? _formError;
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _formError = null;
      _emailError = null;
      _passwordError = null;
    });

    try {
      await ref.read(authControllerProvider.notifier).login(
            email: _email.text.trim(),
            password: _password.text,
          );
    } on ApiException catch (error) {
      setState(() {
        if (error.isValidation) {
          _emailError = error.fieldError('email');
          _passwordError = error.fieldError('password');
        } else {
          _formError = error.userMessage;
        }
      });
    } on NetworkException catch (error) {
      setState(() => _formError = error.userMessage);
    } on TokenStorageException catch (error) {
      setState(() => _formError = error.userMessage);
    } finally {
      // Parola arayüzde bırakılmaz — başarıda da, hatada da.
      _password.clear();

      if (mounted) {
        setState(() {
          _submitting = false;
          _passwordVisible = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFFF7900), brightness: Brightness.dark,),
        scaffoldBackgroundColor: const Color(0xFF08090C),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF0D0F14),
          labelStyle: const TextStyle(color: Color(0xFF9AA7C2)),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF282B34)),),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF282B34)),),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide:
                  const BorderSide(color: Color(0xFFFF7900), width: 1.5),),
        ),
        filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFF7900),
                foregroundColor: Colors.black,
                minimumSize: const Size.fromHeight(48),),),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF08090C),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(FtTokens.space5),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: FtCard(
                  color: const Color(0xFF101116),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Image.asset('assets/flowtiger-logo.png',
                          height: 170, fit: BoxFit.contain,),
                      Center(
                          child: Text('FlowTiger',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,),),),
                      const SizedBox(height: FtTokens.space2),
                      Text(
                        'Devam etmek için giriş yapın.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: const Color(0xFF9AA7C2)),
                      ),
                      const SizedBox(height: FtTokens.space5),
                      if (_formError != null) ...<Widget>[
                        FtErrorState(message: _formError!),
                        const SizedBox(height: FtTokens.space4),
                      ],
                      TextField(
                        key: const Key('login-email'),
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'E-posta',
                          errorText: _emailError,
                        ),
                      ),
                      const SizedBox(height: FtTokens.space4),
                      TextField(
                        key: const Key('login-password'),
                        controller: _password,
                        obscureText: !_passwordVisible,
                        // Parola alanında otomatik düzeltme ve öneri
                        // KAPALI: klavye sözlüğüne parola sızmamalı.
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          labelText: 'Parola',
                          errorText: _passwordError,
                          suffixIcon: IconButton(
                            tooltip: _passwordVisible
                                ? 'Parolayı gizle'
                                : 'Parolayı göster',
                            icon: Icon(
                              _passwordVisible
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                            onPressed: () => setState(
                                () => _passwordVisible = !_passwordVisible,),
                          ),
                        ),
                        onSubmitted: (_) => _submitting ? null : _submit(),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          key: const Key('login-forgot-password'),
                          onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) => ForgotPasswordScreen(
                                      initialEmail: _email.text.trim(),),),),
                          child: const Text('Parolamı unuttum',
                              style: TextStyle(color: Color(0xFFFF7900)),),
                        ),
                      ),
                      const SizedBox(height: FtTokens.space5),
                      FilledButton(
                        onPressed: _submitting ? null : _submit,
                        child: _submitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Giriş yap'),
                      ),
                      const SizedBox(height: FtTokens.space2),
                      Center(
                          child: Wrap(
                              alignment: WrapAlignment.center,
                              children: <Widget>[
                            const Text('Hesabınız yok mu? ',
                                style: TextStyle(color: Color(0xFF9AA7C2)),),
                            TextButton(
                              key: const Key('login-register'),
                              onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                      builder: (_) => const RegisterScreen(),),),
                              child: const Text('Kayıt olun',
                                  style: TextStyle(
                                      color: Color(0xFFFF7900),
                                      fontWeight: FontWeight.w600,),),
                            ),
                          ],),),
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
}
