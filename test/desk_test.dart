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
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

/// The hotel's date in these tests is 2026-11-26.
class _Server {
  String status = 'RESERVED';
  String checkIn = '2026-11-26';
  String checkOut = '2026-11-29';
  int quoteTotal = 20000;
  int paid = 20000;
  bool overdue = false;
  http.Response? failWrite;
  final writes = <(String, Object?)>[];

  Map<String, Object?> get reservation => {
    'id': 7,
    'reservationNumber': 'R-000007',
    'guestId': 3,
    'guestName': 'Lina Haddad',
    'guestPhone': '0501234567',
    'roomId': 1,
    'roomNumber': '101',
    'checkIn': checkIn,
    'checkOut': checkOut,
    'nights': 3,
    'nightlyRateMinor': 20000,
    'totalMinor': 60000,
    'status': status,
    'notes': null,
    'cancelReason': null,
    'cancelledBy': null,
    'money': {'chargeMinor': 60000, 'paidMinor': 0, 'balanceMinor': 60000},
    'createdBy': 'Sam',
    'version': 2,
    'stayed': {
      'checkedInLocal': status == 'RESERVED' ? null : '2026-11-26 14:05',
      'checkedInBy': status == 'RESERVED' ? null : 'Sam',
      'checkedOutLocal': status == 'CHECKED_OUT' ? '2026-11-26 18:00' : null,
      'checkedOutBy': status == 'CHECKED_OUT' ? 'Sam' : null,
      'chargedNights': status == 'CHECKED_OUT' ? 1 : null,
      'finalTotalMinor': status == 'CHECKED_OUT' ? 20000 : null,
    },
  };

  MockClient client(List<String> permissions) => MockClient((request) async {
    final path = request.url.path;
    if (request.method != 'GET') {
      writes.add((path, jsonDecode(request.body)));
      return failWrite ?? _json(reservation);
    }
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
      '/api/reservations' => _json({
        'items': [reservation],
        'total': 1,
        'page': 0,
        'size': 20,
      }),
      '/api/reservations/7' => _json(reservation),
      '/api/reservations/7/check-out' => _json({
        'today': '2026-11-26',
        'bookedNights': 3,
        'chargedNights': quoteTotal ~/ 20000,
        'nightlyRateMinor': 20000,
        'finalTotalMinor': quoteTotal,
        'early': !overdue,
        'overdue': overdue,
        'paidMinor': paid,
        'balanceMinor': quoteTotal - paid,
        'version': 2,
      }),
      _ => _json({'code': 'NOT_FOUND'}, 404),
    };
  });
}

const _reception = [
  'VIEW_OPERATIONS',
  'VIEW_GUESTS',
  'MANAGE_RESERVATIONS',
  'CHECK_IN_OUT',
];

Future<void> _openReservation(
  WidgetTester tester,
  _Server server, {
  List<String> permissions = _reception,
  String language = 'en',
  Size size = const Size(1280, 900),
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
    await tester.tap(find.byType(DrawerButton));
    await tester.pumpAndSettle();
  }
  await tester.tap(
    find.widgetWithText(
      ListTile,
      language == 'en' ? 'Reservations' : 'الحجوزات',
    ),
  );
  await tester.pumpAndSettle();
  await _tap(tester, find.text('R-000007'));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _filled(String text) => find.widgetWithText(FilledButton, text);

void main() {
  testWidgets('check-in asks first and sends the version', (tester) async {
    final server = _Server();
    await _openReservation(tester, server);
    await _tap(tester, _filled('Check in'));
    expect(server.writes, isEmpty);
    expect(find.textContaining('Late arrival'), findsNothing);
    await _tap(tester, _filled('Check in').last);

    expect(server.writes.single.$1, '/api/reservations/7/check-in');
    expect(server.writes.single.$2, {'version': 2});
    expect(find.text('Lina Haddad is checked in to room 101'), findsOneWidget);
  });

  testWidgets('a late arrival is told what will be charged', (tester) async {
    final server = _Server()..checkIn = '2026-11-25';
    await _openReservation(tester, server);
    await _tap(tester, _filled('Check in'));
    expect(
      find.textContaining('still charged from 2026-11-25'),
      findsOneWidget,
    );
  });

  testWidgets(
    'check-in is disabled outside the booked dates, with the reason',
    (tester) async {
      final server = _Server()..checkIn = '2026-11-27';
      await _openReservation(tester, server);
      expect(
        tester.widget<FilledButton>(_filled('Check in')).onPressed,
        isNull,
      );
      expect(
        find.textContaining('Check-in opens on 2026-11-27'),
        findsOneWidget,
      );
    },
  );

  testWidgets('a refused check-in stays open and explains why', (tester) async {
    final server = _Server()
      ..failWrite = _json({'code': 'ROOM_NOT_CLEAN'}, 409);
    await _openReservation(tester, server);
    await _tap(tester, _filled('Check in'));
    await _tap(tester, _filled('Check in').last);
    expect(find.textContaining('must be marked clean'), findsOneWidget);
  });

  testWidgets('check-out shows the charge and sends back that same amount', (
    tester,
  ) async {
    final server = _Server()..status = 'CHECKED_IN';
    await _openReservation(tester, server);
    await _tap(tester, _filled('Check out'));
    expect(find.text('200.00 SAR'), findsWidgets);
    expect(find.textContaining('Early departure'), findsOneWidget);
    expect(server.writes, isEmpty);
    await _tap(tester, _filled('Confirm check-out'));

    expect(server.writes.single.$1, '/api/reservations/7/check-out');
    expect(server.writes.single.$2, {
      'expectedTotalMinor': 20000,
      'expectedBalanceMinor': 0,
      'version': 2,
    });
    expect(find.textContaining('Checked out of room 101'), findsOneWidget);
  });

  testWidgets('leaving with money owed needs a deliberate tick', (
    tester,
  ) async {
    final server = _Server()
      ..status = 'CHECKED_IN'
      ..paid = 5000;
    await _openReservation(tester, server);
    await _tap(tester, _filled('Check out'));
    expect(
      tester.widget<FilledButton>(_filled('Confirm check-out')).onPressed,
      isNull,
    );
    await _tap(tester, find.byType(CheckboxListTile));
    await _tap(tester, _filled('Confirm check-out'));
    expect((server.writes.single.$2 as Map)['expectedBalanceMinor'], 15000);
  });

  testWidgets('a changed charge is shown again before it can be confirmed', (
    tester,
  ) async {
    final server = _Server()
      ..status = 'CHECKED_IN'
      ..failWrite = _json({'code': 'CHARGE_CHANGED'}, 409);
    await _openReservation(tester, server);
    await _tap(tester, _filled('Check out'));
    server.quoteTotal = 40000;
    await _tap(tester, _filled('Confirm check-out'));

    expect(find.text('400.00 SAR'), findsOneWidget);
    expect(find.textContaining('amount has changed'), findsOneWidget);
    expect(server.writes.length, 1, reason: 'never retried on its own');
  });

  testWidgets('an overdue stay warns that extra nights are not charged', (
    tester,
  ) async {
    final server = _Server()
      ..status = 'CHECKED_IN'
      ..checkOut = '2026-11-25'
      ..overdue = true;
    await _openReservation(tester, server);
    await _tap(tester, _filled('Check out'));
    expect(
      find.textContaining('extra nights are NOT in this charge'),
      findsOneWidget,
    );
  });

  testWidgets('extending shows the new total and sends the new date', (
    tester,
  ) async {
    final server = _Server()..status = 'CHECKED_IN';
    await _openReservation(tester, server);
    await _tap(tester, find.widgetWithText(OutlinedButton, 'Extend stay'));
    expect(
      tester.widget<FilledButton>(_filled('Extend stay')).onPressed,
      isNull,
    );
    await _tap(tester, find.byKey(const Key('newCheckOut')));
    await tester.tap(find.text('OK')); // the earliest allowed day
    await tester.pumpAndSettle();
    expect(find.text('New total: 800.00 SAR'), findsOneWidget);
    await _tap(tester, _filled('Extend stay'));
    expect(server.writes.single.$2, {'checkOut': '2026-11-30', 'version': 2});
  });

  testWidgets('a checked-in stay cannot be edited or cancelled', (
    tester,
  ) async {
    await _openReservation(tester, _Server()..status = 'CHECKED_IN');
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Cancel reservation'), findsNothing);
    expect(find.text('\u20662026-11-26 14:05\u2069 · Sam'), findsOneWidget);
  });

  testWidgets('a finished stay shows the final charge and offers no actions', (
    tester,
  ) async {
    await _openReservation(tester, _Server()..status = 'CHECKED_OUT');
    expect(find.text('Final accommodation charge'), findsOneWidget);
    expect(find.text('Booked total'), findsOneWidget);
    for (final action in ['Check in', 'Check out', 'Extend stay', 'Edit']) {
      expect(find.text(action), findsNothing, reason: action);
    }
  });

  testWidgets('without the permission there are no desk actions', (
    tester,
  ) async {
    await _openReservation(
      tester,
      _Server(),
      permissions: const ['VIEW_OPERATIONS', 'VIEW_GUESTS'],
    );
    expect(find.text('Check in'), findsNothing);
  });

  // Overflowing layouts fail a widget test, so these also check that the dialogs fit.
  for (final language in ['en', 'ar']) {
    for (final size in [const Size(1280, 800), const Size(768, 1024)]) {
      testWidgets(
        'desk dialogs fit at ${size.width.toInt()} wide in $language',
        (tester) async {
          final en = language == 'en';
          await _openReservation(
            tester,
            _Server()..status = 'CHECKED_IN',
            language: language,
            size: size,
          );
          expect(tester.takeException(), isNull);
          await _tap(tester, _filled(en ? 'Check out' : 'تسجيل المغادرة'));
          expect(tester.takeException(), isNull);
          await _tap(tester, find.text(en ? 'Cancel' : 'إلغاء'));
          await _tap(
            tester,
            find.widgetWithText(
              OutlinedButton,
              en ? 'Extend stay' : 'تمديد الإقامة',
            ),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
