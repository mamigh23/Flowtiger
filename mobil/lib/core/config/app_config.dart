/// Ortam yapılandırması.
///
/// Değerler `--dart-define` ile derleme sırasında verilir; kaynak koda
/// gömülü adres yoktur:
///
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
///   flutter build apk --dart-define=API_BASE_URL=https://api.flowtiger.com/api/v1
///
/// Ortam ayrımı (dev/staging/prod) tek bir değişkenle yapılır; ayrı
/// flavor altyapısı foundation aşamasında gereksiz karmaşıklık olurdu.
///
/// BURAYA SIR KONMAZ. --dart-define ile verilen değerler derlenmiş
/// pakete gömülür ve APK/IPA açılarak okunabilir. API adresi sır
/// değildir; API anahtarı, parola, token asla buraya girmez.
class AppConfig {
  const AppConfig({required this.apiBaseUrl, required this.environment});

  /// Derleme zamanı değerlerinden okur.
  ///
  /// Varsayılan Android emülatörünün host makineye baktığı adrestir
  /// (10.0.2.2 = geliştirme makinesinin localhost'u).
  factory AppConfig.fromEnvironment() {
    const AppConfig config = AppConfig(
      apiBaseUrl: String.fromEnvironment(
        'API_BASE_URL',
        defaultValue: 'http://10.0.2.2:8000/api/v1',
      ),
      environment: String.fromEnvironment(
        'APP_ENV',
        defaultValue: 'development',
      ),
    );
    if (config.isProduction) {
      validateProductionApiBaseUrl(config.apiBaseUrl);
    }
    return config;
  }

  final String apiBaseUrl;
  final String environment;

  bool get isProduction => environment == 'production';

  /// Production binary'nin yanlışlıkla localhost/test API'sine bağlanmasını
  /// ve kimlik bilgisi taşıyan bir origin'in pakete gömülmesini engeller.
  static void validateProductionApiBaseUrl(String value) {
    final Uri? uri = Uri.tryParse(value);
    final String host = uri?.host.toLowerCase() ?? '';
    final bool localOrTestHost = host == 'localhost' ||
        host.endsWith('.localhost') ||
        host == '0.0.0.0' ||
        host.startsWith('127.') ||
        host == '::1' ||
        host == '::' ||
        host.endsWith('.test') ||
        host == 'example.com' ||
        host.endsWith('.example.com') ||
        host == 'example.org' ||
        host.endsWith('.example.org') ||
        host == 'example.net' ||
        host.endsWith('.example.net') ||
        host.endsWith('.example') ||
        host.endsWith('.invalid') ||
        host.endsWith('.local');
    final String path = uri?.path.replaceFirst(RegExp(r'/+$'), '') ?? '';

    if (uri == null ||
        !uri.hasAuthority ||
        uri.scheme != 'https' ||
        localOrTestHost ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        !path.endsWith('/api/v1')) {
      throw ArgumentError.value(
        value,
        'API_BASE_URL',
        'Üretim API adresi HTTPS olmalı, /api/v1 ile bitmeli ve yerel/test adresi olmamalı.',
      );
    }
  }

  /// Hassas ayrıntıların loglanabileceği tek durum.
  bool get isDebugLoggingEnabled => !isProduction;
}
