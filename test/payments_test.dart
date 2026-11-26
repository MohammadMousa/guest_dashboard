import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guest_dashboard/app.dart';
import 'package:guest_dashboard/services/api_client.dart';
import 'package:guest_dashboard/state/auth_state.dart';
import 'package:guest_dashboard/state/locale_state.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

const _admin = [
  'VIEW_OPERATIONS',
  'VIEW_PAYMENTS',
  'RECORD_PAYMENTS',
  'REVERSE_PAYMENTS',
  'MANAGE_SETTINGS',
  'MANAGE_USERS',
];
const _reception = ['VIEW_OPERATIONS', 'VIEW_PAYMENTS', 'RECORD_PAYMENTS'];

Map<String, Object?> _payment({String source = 'MANUAL'}) => {
  'id': 11,
  'reservationId': 7,
  'reservationNumber': 'R-000007',
  'guestName': 'Lina Haddad',
  'type': 'PAYMENT',
  'amountMinor': 20000,
  'method': 'CARD',
  'source': source,
  'paymentDate': '2026-11-26',
  'reference': null,
  'notes': null,
  'correctsId': null,
  'recordedBy': 'Sam',
  'refundableMinor': 20000,
  'reversible': source == 'MANUAL',
};

Map<String, Object?> _link(
  String status, {
  String provider = 'STRIPE',
  bool stillPayable = false,
}) => {
  'id': 5,
  'reservationId': 7,
  'provider': provider,
  'amountMinor': 40000,
  'currencyCode': 'SAR',
  'status': status,
  'url': status == 'PENDING' ? 'https://checkout.example/abc' : null,
  'detail': null,
  'stillPayable': stillPayable,
};

class _Server {
  int paid = 20000;
  List<Map<String, Object?>> payments = [_payment()];
  List<Map<String, Object?>> links = [];
  bool gatewayAvailable = true;
  http.Response? failWrite;
  int accountReads = 0;
  final writes = <(String, String, Object?)>[];

  MockClient client(List<String> permissions) => MockClient((request) async {
    final path = request.url.path;
    if (request.method != 'GET') {
      writes.add((request.method, path, jsonDecode(request.body)));
      return failWrite ?? _json({}, 201);
    }
    if (path == '/api/reservations/7/payments') accountReads++;
    return switch (path) {
      '/api/auth/me' => _json({
        'id': 1,
        'username': 'sam',
        'fullName': 'Sam',
        'role': 'ADMIN',
        'permissions': permissions,
      }),
      '/api/settings' => _json({
        'hotelNameEn': 'My Hotel',
        'hotelNameAr': null,
        'currencyCode': 'SAR',
        'currencyDecimals': 2,
        'timeZone': 'Asia/Riyadh',
        'version': 0,
        'today': '2026-11-26',
      }),
      '/api/payments' => _json({
        'items': payments,
        'total': payments.length,
        'page': 0,
        'size': 20,
        'receivedMinor': 20000,
        'refundedMinor': 0,
        'reversedMinor': 0,
      }),
      '/api/reservations/7/payments' => _json({
        'reservationId': 7,
        'chargeMinor': 60000,
        'paidMinor': paid,
        'balanceMinor': 60000 - paid,
        'payments': payments,
        'links': links,
      }),
      '/api/payment-gateways' => _json([
        {
          'provider': 'STRIPE',
          'configured': gatewayAvailable,
          'supported': true,
          'enabled': true,
          'available': gatewayAvailable,
          'liveMode': false,
        },
        {
          'provider': 'MYFATOORAH',
          'configured': false,
          'supported': false,
          'enabled': false,
          'available': false,
          'liveMode': false,
        },
      ]),
      _ => _json({'code': 'NOT_FOUND'}, 404),
    };
  });
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder);
  await _settle(tester);
}

/// Like pumpAndSettle, but an open link keeps a progress bar moving for ever.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _start(
  WidgetTester tester,
  _Server server,
  List<String> permissions, {
  String language = 'en',
  Size size = const Size(1280, 900),
  String section = 'Payments',
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'guest_token': 't'});
  final locale = LocaleState();
  await locale.load(language);
  final auth = AuthState(ApiClient(httpClient: server.client(permissions)));
  await auth.restore();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: locale),
        ChangeNotifierProvider.value(value: auth),
      ],
      child: const GuestApp(),
    ),
  );
  await tester.pumpAndSettle();
  if (size.width < 900) {
    await _tap(tester, find.byType(DrawerButton));
  }
  await _tap(tester, find.widgetWithText(ListTile, section));
}

Future<void> _openAccount(
  WidgetTester tester,
  _Server server,
  List<String> permissions, {
  String language = 'en',
  Size size = const Size(1280, 900),
}) async {
  await _start(
    tester,
    server,
    permissions,
    language: language,
    size: size,
    section: language == 'en' ? 'Payments' : 'المدفوعات',
  );
  await _tap(tester, find.text('Lina Haddad').first);
}

/// Removes the screen, which must also stop its polling; a left-over timer fails the test.
Future<void> _leave(WidgetTester tester) => tester.pumpWidget(const SizedBox());

void main() {
  testWidgets('a payment is confirmed before it is recorded', (tester) async {
    final server = _Server();
    await _openAccount(tester, server, _reception);
    expect(find.text('400.00 SAR'), findsWidgets);
    await _tap(tester, find.widgetWithText(FilledButton, 'Record payment'));
    await tester.enterText(find.byKey(const Key('amount')), '150.50');
    await _tap(
      tester,
      find.widgetWithText(FilledButton, 'Record payment').last,
    );
    expect(server.writes, isEmpty);
    await _tap(tester, find.widgetWithText(FilledButton, 'Confirm'));

    final body = server.writes.single.$3 as Map;
    expect(server.writes.single.$2, '/api/reservations/7/payments');
    expect(body['amountMinor'], 15050);
    expect(body['method'], 'CASH');
    expect(body['paymentDate'], '2026-11-26');
    expect((body['requestKey'] as String).length, 32);
    await _leave(tester);
  });

  testWidgets('more than the balance is refused in the form', (tester) async {
    final server = _Server();
    await _openAccount(tester, server, _reception);
    await _tap(tester, find.widgetWithText(FilledButton, 'Record payment'));
    await tester.enterText(find.byKey(const Key('amount')), '400.01');
    await _tap(
      tester,
      find.widgetWithText(FilledButton, 'Record payment').last,
    );
    expect(find.text('The most allowed is 400.00'), findsOneWidget);
    expect(server.writes, isEmpty);
    await _leave(tester);
  });

  testWidgets('a retried form sends the same request key', (tester) async {
    final server = _Server()..failWrite = _json({'code': 'BUSY'}, 409);
    await _openAccount(tester, server, _reception);
    await _tap(tester, find.widgetWithText(FilledButton, 'Record payment'));
    for (var i = 0; i < 2; i++) {
      await _tap(
        tester,
        find.widgetWithText(FilledButton, 'Record payment').last,
      );
      await _tap(tester, find.widgetWithText(FilledButton, 'Confirm'));
    }
    final keys = server.writes.map((w) => (w.$3 as Map)['requestKey']).toSet();
    expect((server.writes.length, keys.length), (2, 1));
    await _leave(tester);
  });

  testWidgets('only an admin sees reverse and refund', (tester) async {
    await _openAccount(tester, _Server(), _reception);
    expect(find.text('Reverse'), findsNothing);
    expect(find.text('Refund'), findsNothing);
    await _leave(tester);
    await _openAccount(tester, _Server(), _admin);
    expect(find.text('Reverse'), findsOneWidget);
    expect(find.text('Refund'), findsOneWidget);
    await _leave(tester);
  });

  testWidgets(
    'an online refund needs the portal reference and the money already returned',
    (tester) async {
      final server = _Server()..payments = [_payment(source: 'STRIPE')];
      await _openAccount(tester, server, _admin);
      expect(find.text('Reverse'), findsNothing);
      await _tap(tester, find.text('Refund'));
      expect(
        find.textContaining('First refund the money in the Stripe portal'),
        findsOneWidget,
      );
      final save = find.widgetWithText(FilledButton, 'Record refund');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      await tester.enterText(find.byKey(const Key('reason')), 'Guest asked');
      await _tap(tester, find.byType(CheckboxListTile));
      await _tap(tester, save);
      expect(server.writes, isEmpty, reason: 'no reference yet');
      await tester.enterText(
        find.byKey(const Key('refundReference')),
        're_123',
      );
      await _tap(tester, save);
      expect(server.writes.single.$2, '/api/payments/11/refund');
      expect((server.writes.single.$3 as Map)['reference'], 're_123');
      await _leave(tester);
    },
  );

  testWidgets(
    'creating a link sends gateway and amount and says it is test mode',
    (tester) async {
      final server = _Server();
      await _openAccount(tester, server, _reception);
      await _tap(tester, find.widgetWithText(OutlinedButton, 'Pay online'));
      expect(find.text('TEST MODE: no real money'), findsOneWidget);
      await _tap(
        tester,
        find.widgetWithText(FilledButton, 'Create payment link'),
      );
      expect(server.writes.single.$2, '/api/reservations/7/payment-links');
      expect(server.writes.single.$3, {
        'provider': 'STRIPE',
        'amountMinor': 40000,
        'currencyCode': 'SAR',
      });
      await _leave(tester);
    },
  );

  testWidgets('without a gateway, paying online is disabled with the reason', (
    tester,
  ) async {
    await _openAccount(tester, _Server()..gatewayAvailable = false, _reception);
    final button = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Pay online'),
    );
    expect(button.onPressed, isNull);
    expect(
      find.textContaining('No online gateway is available'),
      findsOneWidget,
    );
    await _leave(tester);
  });

  testWidgets(
    'an open link shows a QR code, then updates by itself once paid',
    (tester) async {
      final server = _Server()..links = [_link('PENDING')];
      await _openAccount(tester, server, _reception);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('Open in browser'), findsOneWidget);
      expect(find.text('Record payment'), findsNothing);
      expect(find.text('Pay online'), findsNothing);

      final reads = server.accountReads;
      server
        ..paid = 60000
        ..links = [_link('PAID')];
      await tester.pump(const Duration(seconds: 4));
      await _settle(tester);
      expect(server.accountReads, greaterThan(reads));
      expect(find.byType(QrImageView), findsNothing);

      // Nothing is open any more, so it stops asking.
      final after = server.accountReads;
      await tester.pump(const Duration(seconds: 10));
      expect(server.accountReads, after);
      expect(
        server.writes,
        isEmpty,
        reason: 'the screen never marks anything paid itself',
      );
      await _leave(tester);
    },
  );

  testWidgets('cancelling a MyFatoorah link warns that it may still be paid', (
    tester,
  ) async {
    final server = _Server()
      ..links = [_link('PENDING', provider: 'MYFATOORAH')];
    await _openAccount(tester, server, _reception);
    await _tap(tester, find.text('Cancel link'));
    expect(find.textContaining('cannot be switched off'), findsOneWidget);
    await _tap(tester, find.widgetWithText(FilledButton, 'Confirm'));
    expect(server.writes.single.$2, '/api/payment-links/5/cancel');
    await _leave(tester);
  });

  testWidgets('mismatched and still-payable links are flagged', (tester) async {
    final server = _Server()
      ..links = [_link('NEEDS_REVIEW'), _link('CANCELLED', stillPayable: true)];
    await _openAccount(tester, server, _reception);
    expect(find.textContaining('CHECK THIS'), findsOneWidget);
    expect(find.textContaining('may still be paid'), findsOneWidget);
    await _leave(tester);
  });

  testWidgets('a gateway is switched from Settings', (tester) async {
    final server = _Server();
    await _start(tester, server, _admin, section: 'Settings');
    await _tap(tester, find.widgetWithText(Tab, 'Online payments'));
    expect(
      find.textContaining('Add its keys to the .env file'),
      findsOneWidget,
    );
    await _tap(tester, find.widgetWithText(SwitchListTile, 'Stripe'));
    expect(
      (server.writes.single.$1, server.writes.single.$2),
      ('PUT', '/api/payment-gateways/STRIPE'),
    );
    expect(server.writes.single.$3, {'enabled': false});
    await _leave(tester);
  });

  // Overflowing layouts fail a widget test, so these also check that the screens fit.
  for (final language in ['en', 'ar']) {
    for (final size in [const Size(1280, 800), const Size(768, 1024)]) {
      testWidgets(
        'payment screens fit at ${size.width.toInt()} wide in $language',
        (tester) async {
          final server = _Server()
            ..payments = [_payment(source: 'MYFATOORAH'), _payment()]
            ..links = [_link('PENDING'), _link('NEEDS_REVIEW')];
          await _openAccount(
            tester,
            server,
            _admin,
            language: language,
            size: size,
          );
          expect(tester.takeException(), isNull);
          await _leave(tester);
          server.links = [];
          await _openAccount(
            tester,
            server,
            _admin,
            language: language,
            size: size,
          );
          await _tap(
            tester,
            find.text(language == 'en' ? 'Refund' : 'استرداد').first,
          );
          expect(tester.takeException(), isNull);
          await _leave(tester);
        },
      );
    }
  }
}
