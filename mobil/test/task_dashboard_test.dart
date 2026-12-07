import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import 'harness.dart';

void main() {
  final Map<String, dynamic> todayTask = <String, dynamic>{
    'id': 42,
    'title': 'Teklif dosyasını gönder',
    'note': 'Son fiyatı ekle',
    'scheduled_date': '2026-10-19',
    'scheduled_time': '10:30',
    'completed_at': null,
    'is_completed': false,
    'customer': <String, dynamic>{
      'id': 501,
      'customer_no': 1,
      'name': 'Zeynep Kaya',
    },
    'created_by': <String, dynamic>{'id': 21, 'name': 'Ada Lovelace'},
    'assigned_to': <String, dynamic>{'id': 1, 'name': 'Ada Lovelace'},
    'created_at': '2026-10-18T08:00:00Z',
    'updated_at': '2026-10-18T08:00:00Z',
  };
  final Map<String, dynamic> teammateTask = <String, dynamic>{
    ...todayTask,
    'id': 43,
    'title': 'Ekip arkadaşının işi',
    'assigned_to': <String, dynamic>{'id': 88, 'name': 'Başka Üye'},
  };

  Map<String, ApiRoute> sessionRoutes() => <String, ApiRoute>{
        '/me': (_) =>
            jsonResponse(200, <String, dynamic>{'data': userFixture()}),
        '/companies': (_) => jsonResponse(200, <String, dynamic>{
              'data': <Map<String, dynamic>>[companyFixture()],
              'meta': <String, dynamic>{'active_company_id': 7},
            }),
        '/customers': (_) =>
            jsonResponse(200, paginated(<Map<String, dynamic>>[], 0)),
        '/members': (_) =>
            jsonResponse(200, paginated(<Map<String, dynamic>>[], 0)),
        '/audit-logs': (_) =>
            jsonResponse(200, paginated(<Map<String, dynamic>>[], 0)),
        '/tasks/today': (_) => jsonResponse(
              200,
              paginated(<Map<String, dynamic>>[teammateTask, todayTask], 2),
            ),
        '/tasks': (http.Request request) => request.method == 'POST'
            ? jsonResponse(201, <String, dynamic>{'data': todayTask})
            : jsonResponse(
                200,
                paginated(<Map<String, dynamic>>[todayTask], 1),
              ),
        '/tasks/42': (_) =>
            jsonResponse(200, <String, dynamic>{'data': todayTask}),
      };

  testWidgets('Bugün shows real task and opens its detail',
      (WidgetTester tester) async {
    final RecordingHandler recorder = RecordingHandler(routes(sessionRoutes()));
    await tester.pumpWidget(
      appWith(storage: await signedInStorage(), handler: recorder.call),
    );
    await settle(tester);

    expect(find.text('Bugünkü planın'), findsOneWidget);
    expect(find.text('Teklif dosyasını gönder'), findsOneWidget);
    expect(find.text('10:30 · Zeynep Kaya'), findsOneWidget);
    expect(find.text('Ekip arkadaşının işi'), findsNothing);
    expect(
      recorder.requests.any(
        (http.Request request) =>
            request.url.path.endsWith('/tasks/today') &&
            request.url.queryParameters['date'] == null,
      ),
      isTrue,
      reason: 'Today is resolved by the company timezone on the server.',
    );

    await tester.tap(find.text('Teklif dosyasını gönder'));
    await settle(tester, advance: const Duration(milliseconds: 300));
    expect(find.text('Görev ayrıntısı'), findsOneWidget);
    expect(find.text('Görevi tamamla'), findsOneWidget);
    expect(recorder.hitPath('/tasks/42'), isTrue);
  });

  testWidgets('bottom navigation exposes the five simple work areas',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      appWith(
        storage: await signedInStorage(),
        handler: routes(sessionRoutes()),
      ),
    );
    await settle(tester);

    for (final String label in <String>[
      'Bugün',
      'Görevler',
      'Müşteriler',
      'Finans',
      'Diğer',
    ]) {
      expect(find.text(label), findsOneWidget);
    }

    await tester.tap(find.text('Görevler'));
    await settle(tester);
    expect(find.text('1 görev'), findsOneWidget);
    expect(find.text('Teklif dosyasını gönder'), findsOneWidget);
  });

  testWidgets('new task defaults to today and sends the backend write contract',
      (WidgetTester tester) async {
    final RecordingHandler recorder = RecordingHandler(routes(sessionRoutes()));
    await tester.pumpWidget(
      appWith(storage: await signedInStorage(), handler: recorder.call),
    );
    await settle(tester);
    await tester.tap(find.text('Görevler'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('task-create')));
    await settle(tester, advance: const Duration(milliseconds: 16));

    expect(find.text('Yeni görev'), findsOneWidget);
    final DateTime now = DateTime.now();
    final String expectedDate = '${now.day.toString().padLeft(2, '0')}.'
        '${now.month.toString().padLeft(2, '0')}.${now.year.toString().padLeft(4, '0')}';
    expect(find.text('Tarih · $expectedDate'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('task-title')),
      'Müşteriyi ara',
    );
    await tester.ensureVisible(find.byKey(const Key('task-save')));
    await tester.tap(find.byKey(const Key('task-save')));
    await settle(tester, advance: const Duration(milliseconds: 16));

    final http.Request createRequest = recorder.requests.firstWhere(
      (http.Request request) =>
          request.method == 'POST' && request.url.path.endsWith('/tasks'),
    );
    final Map<String, dynamic> body =
        jsonDecode(createRequest.body) as Map<String, dynamic>;
    expect(body['title'], 'Müşteriyi ara');
    expect(body['scheduled_time'], isNull);
    expect(body.keys, isNot(contains('company_id')));
  });
}
