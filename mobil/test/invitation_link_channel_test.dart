import 'package:flowtiger/core/links/invitation_link_channel.dart';
import 'package:flowtiger/core/storage/token_storage.dart';
import 'package:flowtiger/features/invitations/invitation_link_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'harness.dart';

void main() {
  group('InvitationLinkChannel.parseInvitationUri', () {
    test('accepts only the HTTPS invitation URL on the configured host', () {
      final Uri? uri = InvitationLinkChannel.parseInvitationUri(
        'https://flowt.gemnative.com/invitations/accept?token=single-use',
      );

      expect(uri?.queryParameters['token'], 'single-use');
    });

    test('rejects other hosts, schemes, paths, and ambiguous token values', () {
      for (final String value in <String>[
        'http://flowt.gemnative.com/invitations/accept?token=x',
        'https://evil-flowt.gemnative.com/invitations/accept?token=x',
        'https://flowt.gemnative.com/other?token=x',
        'https://flowt.gemnative.com/invitations/accept?token=x&token=y',
        'https://flowt.gemnative.com/invitations/accept?token=',
      ]) {
        expect(
          InvitationLinkChannel.parseInvitationUri(value),
          isNull,
          reason: value,
        );
      }
    });
  });

  testWidgets('guest accepts with token in POST body and no bearer token',
      (WidgetTester tester) async {
    final List<http.Request> requests = <http.Request>[];
    await tester.pumpWidget(
      appWith(
        storage: InMemoryTokenStorage(),
        handler: (http.Request request) {
          requests.add(request);
          return jsonResponse(
            200,
            <String, dynamic>{'data': <String, dynamic>{}},
          );
        },
      ),
    );
    await settle(tester);

    final NavigatorState navigator =
        tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const InvitationLinkScreen(token: 'link-token-123'),
      ),
    );
    await settle(tester, advance: const Duration(milliseconds: 350));

    await tester.enterText(find.byType(TextField).first, 'Deniz Yılmaz');
    await tester.enterText(find.byType(TextField).last, 'guclu-parola-123');
    await settle(tester);
    final FilledButton acceptButton = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Daveti kabul et'),
        matching: find.byType(FilledButton),
      ),
    );
    expect(acceptButton.onPressed, isNotNull);
    await tester.tap(find.text('Daveti kabul et'));
    await settle(tester);

    expect(requests, hasLength(1));
    expect(find.text('Davet kabul edildi'), findsOneWidget);
    final http.Request request = requests.single;
    expect(request.url.path, endsWith('/invitations/accept'));
    expect(request.headers.containsKey('Authorization'), isFalse);
    expect(request.body, contains('link-token-123'));
    expect(request.body, contains('Deniz Yılmaz'));
  });
}
