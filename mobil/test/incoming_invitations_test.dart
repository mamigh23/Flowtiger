import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'harness.dart';

void main() {
  Map<String, dynamic> incomingFixture({
    String status = 'pending',
    Map<String, dynamic>? extra,
  }) =>
      <String, dynamic>{
        'id': 73,
        'company': <String, dynamic>{'id': 9, 'name': 'Atlas Tasarım'},
        'role': 'member',
        'status': status,
        'expires_at': '2026-11-20T10:00:00Z',
        'created_at': '2026-11-08T10:00:00Z',
        ...?extra,
      };

  testWidgets(
      'gelen daveti gösterir ve üyeliği kabul eder; şirketi kendi başına değiştirmez',
      (WidgetTester tester) async {
    bool accepted = false;
    final RecordingHandler recorder = RecordingHandler(
      routes(<String, ApiRoute>{
        '/companies/9/select': (_) => jsonResponse(200, <String, dynamic>{
              'data':
                  companyFixture(id: 9, name: 'Atlas Tasarım', role: 'member'),
            }),
        '/me': (_) =>
            jsonResponse(200, <String, dynamic>{'data': userFixture()}),
        '/companies': (_) => jsonResponse(200, <String, dynamic>{
              'data': <Map<String, dynamic>>[
                companyFixture(),
                companyFixture(id: 9, name: 'Atlas Tasarım', role: 'member'),
              ],
              'meta': <String, dynamic>{'active_company_id': 7},
            }),
        '/invitations/incoming': (_) => jsonResponse(
              200,
              paginated(
                accepted
                    ? <Map<String, dynamic>>[]
                    : <Map<String, dynamic>>[
                        incomingFixture(
                          extra: <String, dynamic>{
                            'email': 'private@example.test',
                            'token': 'never-display',
                          },
                        ),
                      ],
                accepted ? 0 : 1,
              ),
            ),
        '/invitations/73/accept': (http.Request request) {
          accepted = true;
          return jsonResponse(
            200,
            <String, dynamic>{
              'data': incomingFixture(status: 'accepted'),
            },
          );
        },
      }),
    );

    await tester.pumpWidget(
      appWith(storage: await signedInStorage(), handler: recorder.call),
    );
    await settle(tester);
    await tester.tap(find.text('Diğer'));
    await settle(tester);
    await tester.tap(find.text('Gelen davetler'));
    await settle(tester, advance: const Duration(milliseconds: 300));

    expect(find.text('Atlas Tasarım'), findsOneWidget);
    expect(find.text('private@example.test'), findsNothing);
    expect(find.text('never-display'), findsNothing);

    await tester.tap(find.text('Daveti kabul et'));
    await settle(tester);

    expect(find.text('Atlas Tasarım davetini kabul ettiniz.'), findsOneWidget);
    expect(find.text('Aktif şirketiniz değişmedi.'), findsOneWidget);
    final http.Request accept = recorder.requests.firstWhere(
      (http.Request request) =>
          request.url.path.endsWith('/invitations/73/accept'),
    );
    expect(accept.method, 'POST');
    expect(accept.body, isEmpty);
    expect(recorder.hitPath('/companies/9/select'), isFalse);

    await tester.tap(find.text('Bu şirkete geç'));
    await settle(tester, advance: const Duration(milliseconds: 300));
    expect(recorder.hitPath('/companies/9/select'), isTrue);
  });

  testWidgets(
      'şirketsiz kullanıcı şirket seçimi ekranından gelen davetleri açabilir',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      appWith(
        storage: await signedInStorage(),
        handler: routes(<String, ApiRoute>{
          '/me': (_) => jsonResponse(
                200,
                <String, dynamic>{'data': userFixture(activeCompanyId: null)},
              ),
          '/companies': (_) => jsonResponse(200, <String, dynamic>{
                'data': <Map<String, dynamic>>[],
                'meta': <String, dynamic>{'active_company_id': null},
              }),
          '/invitations/incoming': (_) => jsonResponse(
                200,
                paginated(<Map<String, dynamic>>[incomingFixture()], 1),
              ),
        }),
      ),
    );
    await settle(tester);

    expect(find.text('Gelen davetleri gör'), findsOneWidget);
    await tester.tap(find.text('Gelen davetleri gör'));
    await settle(tester, advance: const Duration(milliseconds: 300));
    expect(find.text('Atlas Tasarım'), findsOneWidget);
    expect(find.text('Daveti kabul et'), findsOneWidget);
  });

  testWidgets(
      'e-posta doğrulaması gerekiyorsa doğrulama bağlantısı isteyebilir',
      (WidgetTester tester) async {
    final RecordingHandler recorder = RecordingHandler(
      routes(<String, ApiRoute>{
        '/me': (_) =>
            jsonResponse(200, <String, dynamic>{'data': userFixture()}),
        '/companies': (_) => jsonResponse(200, <String, dynamic>{
              'data': <Map<String, dynamic>>[companyFixture()],
              'meta': <String, dynamic>{'active_company_id': 7},
            }),
        '/invitations/incoming': (_) => jsonResponse(403, <String, dynamic>{
              'message': 'Doğrulama gerekli.',
              'code': 'email_verification_required',
            }),
        '/auth/email/verification-notification': (http.Request request) =>
            jsonResponse(202, <String, dynamic>{
              'data': <String, dynamic>{
                'code': 'verification_link_sent',
                'message':
                    'Doğrulama bağlantısı e-posta adresinize gönderildi.',
              },
            }),
      }),
    );

    await tester.pumpWidget(
      appWith(storage: await signedInStorage(), handler: recorder.call),
    );
    await settle(tester);
    await tester.tap(find.text('Diğer'));
    await settle(tester);
    await tester.tap(find.text('Gelen davetler'));
    await settle(tester, advance: const Duration(milliseconds: 300));

    expect(find.text('Doğrulama bağlantısı gönder'), findsOneWidget);
    await tester.tap(find.text('Doğrulama bağlantısı gönder'));
    await settle(tester);
    expect(
      find.text('Doğrulama bağlantısı e-posta adresinize gönderildi.'),
      findsOneWidget,
    );
    final http.Request request = recorder.requests.firstWhere(
      (http.Request item) =>
          item.url.path.endsWith('/auth/email/verification-notification'),
    );
    expect(request.method, 'POST');
    expect(request.body, isEmpty);
  });
}
