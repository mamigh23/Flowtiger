import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Erişim token'ının saklandığı tek yer.
///
/// Uygulama kodu hiçbir yerde depolama API'sini doğrudan çağırmaz;
/// yalnızca bu arayüzü kullanır. Böylece depolama stratejisi
/// değiştiğinde (ör. biyometrik kilit eklendiğinde) tek dosya değişir.
abstract interface class TokenStorage {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

/// Platform secure-storage failure without leaking plugin details to UI.
class TokenStorageException implements Exception {
  const TokenStorageException();

  String get userMessage =>
      'Güvenli oturum bilgisine erişilemedi. Lütfen tekrar deneyin.';
}

/// İşletim sisteminin güvenli deposu: Android Keystore / iOS Keychain.
///
/// SharedPreferences KULLANILMAZ: orada değerler düz metin tutulur ve
/// root'lu/jailbreak'li bir cihazda ya da yedeklerden okunabilir.
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(
                // Cihaz kilidi açıldıktan sonra erişilebilir, yedeklere
                // taşınmaz: çalınan bir yedekten token çıkmaz.
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  static const String _tokenKey = 'flowtiger.access_token';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _tokenKey);
    } on Exception {
      throw const TokenStorageException();
    }
  }

  @override
  Future<void> write(String token) async {
    try {
      await _storage.write(key: _tokenKey, value: token);
    } on Exception {
      throw const TokenStorageException();
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: _tokenKey);
    } on Exception {
      throw const TokenStorageException();
    }
  }
}

/// Testler için bellek içi uygulama.
class InMemoryTokenStorage implements TokenStorage {
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}
