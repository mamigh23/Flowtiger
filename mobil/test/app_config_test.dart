import 'package:flowtiger/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('production API accepts a public HTTPS v1 root', () {
    expect(
      () => AppConfig.validateProductionApiBaseUrl(
        'https://api.flowtiger.com/api/v1/',
      ),
      returnsNormally,
    );
  });

  for (final String value in <String>[
    'http://api.flowtiger.example/api/v1',
    'https://localhost/api/v1',
    'https://127.0.0.1/api/v1',
    'https://[::1]/api/v1',
    'https://api.test/api/v1',
    'https://api.example.com/api/v1',
    'https://api.flowtiger.com',
    'https://user:password@api.flowtiger.com/api/v1',
    'https://api.flowtiger.com/api/v1?key=value',
    'https://api.flowtiger.com/api/v1#fragment',
  ]) {
    test('production API rejects unsafe root: $value', () {
      expect(
        () => AppConfig.validateProductionApiBaseUrl(value),
        throwsArgumentError,
      );
    });
  }
}
