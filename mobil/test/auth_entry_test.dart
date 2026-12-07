import 'dart:convert';

import 'package:flowtiger/core/storage/token_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'harness.dart';

void main() {
  testWidgets('login screen links to registration and password recovery',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      appWith(
        storage: InMemoryTokenStorage(),
        handler: routes(<String, ApiRoute>{}),
      ),
    );
    await settle(tester);

    expect(find.byKey(const Key('login-register')), findsOneWidget);
    expect(find.byKey(const Key('login-forgot-password')), findsOneWidget);

    await tester.tap(find.byKey(const Key('login-register')));
    await settle(tester, advance: const Duration(milliseconds: 300));
    expect(find.text('Hesabınızı ve şirketinizi oluşturun.'), findsOneWidget);
    expect(find.byKey(const Key('register-company')), findsOneWidget);
  });

  testWidgets(
      'registration sends only the backend contract fields and stores session',
      (WidgetTester tester) async {
    final InMemoryTokenStorage storage = InMemoryTokenStorage();
    final RecordingHandler recorder = RecordingHandler(
      routes(<String, ApiRoute>{
        '/auth/register': (_) => jsonResponse(201, <String, dynamic>{
              'data': <String, dynamic>{
                'token': 'registered-token',
                'user': userFixture(),
              },
            }),
        '/companies': (_) => jsonResponse(200, <String, dynamic>{
              'data': <Map<String, dynamic>>[companyFixture()],
              'meta': <String, dynamic>{'active_company_id': 7},
            }),
      }),
    );

    await tester.pumpWidget(appWith(storage: storage, handler: recorder.call));
    await settle(tester);
    await tester.tap(find.byKey(const Key('login-register')));
    await settle(tester, advance: const Duration(milliseconds: 300));

    await tester.enterText(
      find.byKey(const Key('register-name')),
      'Ada Lovelace',
    );
    await tester.enterText(
      find.byKey(const Key('register-email')),
      'ada@example.test',
    );
    await tester.enterText(
      find.byKey(const Key('register-password')),
      'strong-password',
    );
    await tester.enterText(
      find.byKey(const Key('register-company')),
      'Analytical Engines',
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Kayıt ol'));
    await tester.tap(find.widgetWithText(FilledButton, 'Kayıt ol'));
    await settle(tester, advance: const Duration(milliseconds: 300));

    expect(await storage.read(), 'registered-token');
    final http.Request request = recorder.requests.firstWhere(
      (http.Request item) => item.url.path.endsWith('/auth/register'),
    );
    expect(jsonDecode(request.body), <String, String>{
      'name': 'Ada Lovelace',
      'email': 'ada@example.test',
      'password': 'strong-password',
      'company_name': 'Analytical Engines',
    });
  });

  testWidgets(
      'password recovery submits email and shows a neutral confirmation',
      (WidgetTester tester) async {
    final RecordingHandler recorder = RecordingHandler(
      routes(<String, ApiRoute>{
        '/auth/password/forgot': (_) => jsonResponse(200, <String, dynamic>{
              'data': <String, dynamic>{
                'message': 'Bu adrese ait bir hesap varsa bağlantı gönderildi.',
                'code': 'password_reset_link_requested',
              },
            }),
      }),
    );

    await tester.pumpWidget(
      appWith(storage: InMemoryTokenStorage(), handler: recorder.call),
    );
    await settle(tester);
    await tester.enterText(
      find.byKey(const Key('login-email')),
      'ada@example.test',
    );
    await tester.tap(find.byKey(const Key('login-forgot-password')));
    await settle(tester, advance: const Duration(milliseconds: 300));
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('forgot-email')))
          .controller
          ?.text,
      'ada@example.test',
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Bağlantı gönder'));
    await settle(tester);

    expect(
      find.textContaining('sıfırlama bağlantısını e-posta kutunuzda'),
      findsOneWidget,
    );
    final http.Request request = recorder.requests.firstWhere(
      (http.Request item) => item.url.path.endsWith('/auth/password/forgot'),
    );
    expect(
      jsonDecode(request.body),
      <String, String>{'email': 'ada@example.test'},
    );
  });
}
