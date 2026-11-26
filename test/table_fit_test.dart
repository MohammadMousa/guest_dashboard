import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guest_dashboard/app.dart';
import 'package:guest_dashboard/services/api_client.dart';
import 'package:guest_dashboard/state/auth_state.dart';
import 'package:guest_dashboard/state/locale_state.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A total cut off at the edge reads as a smaller one: "2250.00" once showed as "250.00".
/// This file loads the app's real fonts, because widths with the test font mean nothing.
Future<void> _loadFonts() async {
  final families = <String, List<String>>{};
  for (final file in Directory('fonts').listSync()) {
    if (file.path.endsWith('.ttf')) {
      final family = file.uri.pathSegments.last.split('-').first;
      families.putIfAbsent(family, () => []).add(file.path);
    }
  }
  for (final MapEntry(key: family, value: files) in families.entries) {
    final loader = FontLoader(family);
    for (final path in files) {
      loader.addFont(
        Future.value(ByteData.sublistView(File(path).readAsBytesSync())),
      );
    }
    await loader.load();
  }
}

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

/// The widest row to expect: a long name, a large total and two badges.
MockClient _server() => MockClient(
  (request) async => switch (request.url.path) {
    '/api/auth/me' => _json({
      'id': 1,
      'username': 'sam',
      'fullName': 'Sam',
      'role': 'ADMIN',
      'permissions': [
        'VIEW_OPERATIONS',
        'VIEW_GUESTS',
        'MANAGE_RESERVATIONS',
        'VIEW_REPORTS',
      ],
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
      'items': [
        {
          'id': 7,
          'reservationNumber': 'R-000007',
          'guestId': 3,
          'guestName': 'محمد العلي بن عبدالرحمن آل سعود',
          'guestPhone': '0501234567',
          'roomId': 1,
          'roomNumber': '101',
          'checkIn': '2026-11-20',
          'checkOut': '2026-11-25',
          'nights': 365,
          'nightlyRateMinor': 250000,
          'totalMinor': 91250000,
          'status': 'CHECKED_IN',
          'notes': null,
          'cancelReason': null,
          'cancelledBy': null,
          'money': {'paidMinor': 0, 'balanceMinor': 91250000},
          'createdBy': 'Sam',
          'version': 0,
        },
      ],
      'total': 1,
      'page': 0,
      'size': 20,
    }),
    '/api/reports/financial' => _json({
      'from': '2026-11-01',
      'to': '2026-11-26',
      'revenue': {'totalMinor': 0, 'stays': 0, 'nights': 0},
      'payments': {
        'receivedMinor': 0,
        'refundedMinor': 0,
        'reversedMinor': 0,
        'netMinor': 0,
        'byMethod': <Object>[],
      },
      'balances': {
        for (final k in ['checkedOut', 'inHouse', 'upcoming', 'refundsDue'])
          k: {'reservations': 0, 'amountMinor': 0},
      },
      'days': <Object>[],
    }),
    '/api/reports/completed-stays' => _json(<Object>[]),
    '/api/reports/balances' => _json([
      {
        'id': 7,
        'reservationNumber': 'R-000007',
        'guestName': 'محمد العلي بن عبدالرحمن آل سعود',
        'roomNumber': '101',
        'checkIn': '2026-11-20',
        'checkOut': '2026-11-25',
        'status': 'CHECKED_OUT',
        'chargeMinor': 91250000,
        'paidMinor': 182500000,
        'balanceMinor': -91250000,
      },
    ]),
    _ => _json({'code': 'NOT_FOUND'}, 404),
  },
);

Future<void> _open(
  WidgetTester tester,
  String language,
  Size size,
  String section,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'guest_token': 't'});
  final locale = LocaleState();
  await locale.load(language);
  final auth = AuthState(ApiClient(httpClient: _server()));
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
  await tester.tap(find.widgetWithText(ListTile, section));
  await tester.pumpAndSettle();
}

void _expectOnScreen(WidgetTester tester, Finder amount) {
  final text = tester.getRect(amount);
  final view = tester.getRect(
    find
        .ancestor(
          of: find.byType(DataTable),
          matching: find.byType(SingleChildScrollView),
        )
        .first,
  );
  expect(text.left, greaterThanOrEqualTo(view.left));
  expect(text.right, lessThanOrEqualTo(view.right));
}

void main() {
  setUpAll(_loadFonts);

  for (final language in ['en', 'ar']) {
    final en = language == 'en';
    for (final size in const [
      Size(768, 1024),
      Size(1024, 768),
      Size(1280, 800),
      Size(1440, 900),
    ]) {
      final where = 'at ${size.width.toInt()} wide in $language';

      testWidgets('the reservation total is wholly on screen $where', (
        tester,
      ) async {
        await _open(tester, language, size, en ? 'Reservations' : 'الحجوزات');
        _expectOnScreen(tester, find.text('912500.00 SAR'));
      });

      testWidgets('the open balance is wholly on screen $where', (
        tester,
      ) async {
        await _open(tester, language, size, en ? 'Reports' : 'التقارير');
        await tester.tap(
          find.widgetWithText(Tab, en ? 'Open balances' : 'الأرصدة المفتوحة'),
        );
        await tester.pumpAndSettle();
        _expectOnScreen(
          tester,
          find.textContaining(en ? 'Refund due to guest' : 'مستحق للنزيل'),
        );
      });
    }
  }
}
