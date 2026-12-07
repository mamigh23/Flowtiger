import 'dart:convert';

import 'package:flowtiger/features/finance/finance_screen.dart';
import 'package:flowtiger/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'harness.dart';

void main() {
  test('TRY decimal input uses integer kuruş without floating point', () {
    expect(parseMinor('1.234,56'), isNull);
    expect(parseMinor('1234,56'), 123456);
    expect(parseMinor('0,5'), 50);
    expect(parseMinor('0,005'), isNull);
    expect(formatMinor(123456), '1.234,56');
  });

  test('finance write contract contains input basis and no server calculations',
      () {
    final Map<String, dynamic> body = const FinanceEntryInput(
      direction: 'in',
      financialDate: '2026-10-22',
      amountBasis: 'gross',
      amountMinor: 125050,
      vatRateBp: 2000,
    ).toJson();

    expect(body['amount_minor'], 125050);
    expect(body['amount_basis'], 'gross');
    expect(body['vat_rate_bp'], 2000);
    expect(body['currency'], 'TRY');
    expect(body.keys, isNot(contains('net_minor')));
    expect(body.keys, isNot(contains('vat_minor')));
    expect(body.keys, isNot(contains('gross_minor')));
    expect(body.keys, isNot(contains('company_id')));
  });

  test('payment reads server derived distribution and void state', () {
    final Payment payment = Payment.fromJson(<String, dynamic>{
      'id': 8,
      'financial_date': '2026-10-22',
      'amount_minor': 10000,
      'currency': 'TRY',
      'method': 'Havale',
      'note': null,
      'customer': null,
      'allocations': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 80,
          'amount_minor': 3000,
          'finance_entry': <String, dynamic>{
            'id': 55,
            'direction': 'in',
            'financial_date': '2026-10-20',
            'gross_minor': 3000,
          },
        },
      ],
      'allocated_minor': 3000,
      'remaining_minor': 7000,
      'voided_at': null,
      'void_reason': null,
    });

    expect(payment.allocatedMinor, 3000);
    expect(payment.remainingMinor, 7000);
    expect(payment.allocations.single.entryId, 55);
    expect(payment.isVoided, isFalse);
  });

  test('payment PUT body can represent multiple allocations without totals',
      () {
    final Map<String, dynamic> body = const PaymentInput(
      financialDate: '2026-10-22',
      amountMinor: 10000,
      allocations: <Map<String, int>>[
        <String, int>{'finance_entry_id': 55, 'amount_minor': 3000},
        <String, int>{'finance_entry_id': 56, 'amount_minor': 2000},
      ],
    ).toJson();

    expect(body['allocations'], <Map<String, int>>[
      <String, int>{'finance_entry_id': 55, 'amount_minor': 3000},
      <String, int>{'finance_entry_id': 56, 'amount_minor': 2000},
    ]);
    expect(body.keys, isNot(contains('allocated_minor')));
    expect(body.keys, isNot(contains('remaining_minor')));
  });

  testWidgets(
      'owner can create a finance entry using only the established API body',
      (WidgetTester tester) async {
    final List<http.Request> requests = <http.Request>[];
    await tester.pumpWidget(
      appWith(
        storage: await signedInStorage(),
        handler: (http.Request request) {
          requests.add(request);
          if (request.url.path.endsWith('/me')) {
            return jsonResponse(200, <String, dynamic>{'data': userFixture()});
          }
          if (request.url.path.endsWith('/companies')) {
            return jsonResponse(200, <String, dynamic>{
              'data': <Map<String, dynamic>>[companyFixture()],
              'meta': <String, dynamic>{'active_company_id': 7},
            });
          }
          if (request.url.path.endsWith('/finance-entries') &&
              request.method == 'GET') {
            return jsonResponse(200, paginated(<Map<String, dynamic>>[], 0));
          }
          if (request.url.path.endsWith('/finance-entries') &&
              request.method == 'POST') {
            return jsonResponse(201, <String, dynamic>{
              'data': <String, dynamic>{
                'id': 91,
                'direction': 'in',
                'financial_date': '2026-10-22',
                'category': 'Danışmanlık',
                'note': null,
                'net_minor': 10000,
                'vat_rate_bp': 2000,
                'vat_minor': 2000,
                'gross_minor': 12000,
                'currency': 'TRY',
                'customer': null,
                'calculation': <String, dynamic>{
                  'basis': 'gross',
                  'rounding': 'half_up',
                  'vat_applicable': true,
                },
                'voided_at': null,
                'void_reason': null,
                'created_at': null,
                'updated_at': null,
              },
            });
          }
          if (request.url.path.endsWith('/tasks/today') ||
              request.url.path.endsWith('/customers') ||
              request.url.path.endsWith('/members') ||
              request.url.path.endsWith('/audit-logs')) {
            return jsonResponse(200, paginated(<Map<String, dynamic>>[], 0));
          }
          return jsonResponse(404, <String, dynamic>{'message': 'not found'});
        },
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Finans'));
    await settle(tester);
    await tester.tap(find.text('Yeni kayıt'));
    await settle(tester, advance: const Duration(milliseconds: 16));
    await tester.enterText(find.byType(TextField).first, '120,00');
    await tester.enterText(find.byType(TextField).at(1), 'Danışmanlık');
    await tester.tap(find.text('Kaydet'));
    await settle(tester, advance: const Duration(milliseconds: 16));

    final http.Request write = requests.singleWhere(
      (http.Request request) =>
          request.method == 'POST' &&
          request.url.path.endsWith('/finance-entries'),
    );
    final Map<String, dynamic> body =
        jsonDecode(write.body) as Map<String, dynamic>;
    expect(body['amount_minor'], 12000);
    expect(body['amount_basis'], 'gross');
    expect(body['vat_rate_bp'], 2000);
    expect(body.keys, isNot(contains('gross_minor')));
  });

  testWidgets('editing a payment keeps all current allocations in the PUT body',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final List<http.Request> requests = <http.Request>[];
    final Map<String, dynamic> entry = <String, dynamic>{
      'id': 55,
      'direction': 'in',
      'financial_date': '2026-10-20',
      'category': 'Proje',
      'note': null,
      'net_minor': 3000,
      'vat_rate_bp': null,
      'vat_minor': 0,
      'gross_minor': 3000,
      'currency': 'TRY',
      'customer': null,
      'calculation': <String, dynamic>{
        'basis': 'gross',
        'rounding': 'half_up',
        'vat_applicable': false,
      },
      'voided_at': null,
      'void_reason': null,
      'created_at': null,
      'updated_at': null,
    };
    final Map<String, dynamic> payment = <String, dynamic>{
      'id': 77,
      'financial_date': '2026-10-22',
      'amount_minor': 10000,
      'currency': 'TRY',
      'method': 'Havale',
      'note': 'Avans',
      'customer': null,
      'allocations': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'amount_minor': 3000,
          'finance_entry': <String, dynamic>{
            'id': 55,
            'direction': 'in',
            'financial_date': '2026-10-20',
            'gross_minor': 3000,
          },
        },
        <String, dynamic>{
          'id': 2,
          'amount_minor': 2000,
          'finance_entry': <String, dynamic>{
            'id': 56,
            'direction': 'in',
            'financial_date': '2026-10-19',
            'gross_minor': 2000,
          },
        },
      ],
      'allocated_minor': 5000,
      'remaining_minor': 5000,
      'voided_at': null,
      'void_reason': null,
    };

    await tester.pumpWidget(
      appWith(
        storage: await signedInStorage(),
        handler: (http.Request request) {
          requests.add(request);
          if (request.url.path.endsWith('/me')) {
            return jsonResponse(200, <String, dynamic>{'data': userFixture()});
          }
          if (request.url.path.endsWith('/companies')) {
            return jsonResponse(200, <String, dynamic>{
              'data': <Map<String, dynamic>>[companyFixture()],
              'meta': <String, dynamic>{'active_company_id': 7},
            });
          }
          if (request.url.path.endsWith('/finance-entries')) {
            return jsonResponse(
              200,
              paginated(<Map<String, dynamic>>[entry], 1),
            );
          }
          if (request.url.path.endsWith('/payments') &&
              request.method == 'GET') {
            return jsonResponse(
              200,
              paginated(<Map<String, dynamic>>[payment], 1),
            );
          }
          if (request.url.path.endsWith('/payments/77') &&
              request.method == 'PUT') {
            return jsonResponse(200, <String, dynamic>{'data': payment});
          }
          if (request.url.path.endsWith('/tasks/today') ||
              request.url.path.endsWith('/customers') ||
              request.url.path.endsWith('/members') ||
              request.url.path.endsWith('/audit-logs')) {
            return jsonResponse(200, paginated(<Map<String, dynamic>>[], 0));
          }
          return jsonResponse(404, <String, dynamic>{'message': 'not found'});
        },
      ),
    );

    await settle(tester);
    await tester.tap(find.text('Finans'));
    await settle(tester);
    await tester.tap(find.text('Ödemeler'));
    await settle(tester);
    await tester.tap(find.text('Havale'));
    await settle(tester);
    await tester.ensureVisible(find.text('Düzenle'));
    await tester.tap(find.text('Düzenle'));
    await settle(tester, advance: const Duration(milliseconds: 16));
    await tester.ensureVisible(find.text('Ödemeyi kaydet'));
    await tester.tap(find.text('Ödemeyi kaydet'));
    await settle(tester, advance: const Duration(milliseconds: 16));

    final http.Request write = requests.singleWhere(
      (http.Request request) =>
          request.method == 'PUT' && request.url.path.endsWith('/payments/77'),
    );
    final Map<String, dynamic> body =
        jsonDecode(write.body) as Map<String, dynamic>;
    expect(body['allocations'], <Map<String, int>>[
      <String, int>{'finance_entry_id': 55, 'amount_minor': 3000},
      <String, int>{'finance_entry_id': 56, 'amount_minor': 2000},
    ]);
    expect(body.keys, isNot(contains('allocated_minor')));
    expect(body.keys, isNot(contains('remaining_minor')));
  });
}
