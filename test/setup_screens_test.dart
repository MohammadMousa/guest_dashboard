import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guest_dashboard/app.dart';
import 'package:guest_dashboard/services/api_client.dart';
import 'package:guest_dashboard/state/auth_state.dart';
import 'package:guest_dashboard/state/locale_state.dart';
import 'package:guest_dashboard/utils/money.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

const _admin = [
  'VIEW_OPERATIONS',
  'VIEW_GUESTS',
  'MANAGE_GUESTS',
  'MARK_ROOM_CLEAN',
  'MANAGE_ROOMS',
  'MANAGE_USERS',
  'MANAGE_SETTINGS',
];
const _reception = [
  'VIEW_OPERATIONS',
  'VIEW_GUESTS',
  'MANAGE_GUESTS',
  'MARK_ROOM_CLEAN',
];
const _viewer = ['VIEW_OPERATIONS'];

Map<String, Object?> _room(String number, String status) => {
  'id': int.parse(number),
  'roomNumber': number,
  'roomTypeId': 1,
  'roomTypeNameEn': 'Double',
  'roomTypeNameAr': 'مزدوجة',
  'capacity': 2,
  'defaultPriceMinor': 25050,
  'status': status,
  'description': null,
  'active': true,
  'version': 3,
};

/// A stand-in backend that records what the app sends.
class _Server {
  final sent = <(String, String, Object?)>[];
  http.Response? failWrites;

  MockClient client(List<String> permissions) => MockClient((request) async {
    final path = request.url.path;
    if (request.method != 'GET') {
      sent.add((request.method, path, jsonDecode(request.body)));
      return failWrites ?? _json({}, 201);
    }
    sent.add(('GET', '$path?${request.url.query}', null));
    return switch (path) {
      '/api/auth/me' => _json({
        'id': 1,
        'username': 'sam',
        'fullName': 'Sam',
        'role': 'ADMIN',
        'permissions': permissions,
      }),
      '/api/rooms' => _json([_room('101', 'DIRTY'), _room('102', 'CLEAN')]),
      '/api/rooms/101/reservations' => _json([]),
      '/api/room-types' => _json([
        {
          'id': 1,
          'nameEn': 'Double',
          'nameAr': 'مزدوجة',
          'active': true,
          'version': 0,
        },
      ]),
      '/api/settings' => _json({
        'hotelNameEn': 'My Hotel',
        'hotelNameAr': null,
        'currencyCode': 'SAR',
        'currencyDecimals': 2,
        'timeZone': 'Asia/Riyadh',
        'version': 0,
        'today': '2026-11-26',
      }),
      '/api/guests' => _json({'items': [], 'total': 0, 'page': 0, 'size': 20}),
      '/api/users' => _json([
        {
          'id': 1,
          'username': 'sam',
          'fullName': 'Sam',
          'role': 'ADMIN',
          'active': true,
        },
      ]),
      _ => _json({'code': 'NOT_FOUND'}, 404),
    };
  });

  List<(String, String, Object?)> get writes =>
      sent.where((s) => s.$1 != 'GET').toList();
}

Future<void> _open(
  WidgetTester tester,
  _Server server,
  List<String> permissions,
  String section, {
  String language = 'en',
  Size size = const Size(1280, 800),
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
  await tester.tap(find.widgetWithText(ListTile, section));
  await tester.pumpAndSettle();
}

void main() {
  test('amounts are read and written without floating point', () {
    expect(parseAmount('250.5', 2), 25050);
    expect(parseAmount('٢٥٠٫٥٠', 2), 25050);
    expect(parseAmount('0.29', 2), 29);
    expect(parseAmount('25', 3), 25000);
    expect(parseAmount('100', 0), 100);
    for (final bad in ['', '-1', '1.234', '1,5', 'abc', '.5', '1.5.0']) {
      expect(parseAmount(bad, 2), isNull, reason: bad);
    }
    expect(formatAmount(5, 2), '0.05');
    expect(formatAmount(25000, 3), '25.000');
    expect(formatAmount(100, 0), '100');
  });

  testWidgets(
    'a receptionist can mark a dirty room clean but not manage rooms',
    (tester) async {
      final server = _Server();
      await _open(tester, server, _reception, 'Rooms');

      expect(find.text('250.50 SAR'), findsNWidgets(2));
      expect(find.text('Add room'), findsNothing);
      expect(find.byTooltip('Edit room'), findsNothing);
      await tester.tap(find.text('Mark clean'));
      await tester.pumpAndSettle();
      expect(server.writes.single.$2, '/api/rooms/101/status');
      expect(server.writes.single.$3, {'status': 'CLEAN', 'version': 3});
    },
  );

  testWidgets('a viewer gets no room actions', (tester) async {
    await _open(tester, _Server(), _viewer, 'Rooms');
    expect(find.text('Mark clean'), findsNothing);
    expect(find.text('Add room'), findsNothing);
  });

  testWidgets('maintenance asks for confirmation first', (tester) async {
    final server = _Server();
    await _open(tester, server, _admin, 'Rooms');
    // The table scrolls sideways when the actions column does not fit.
    await tester.ensureVisible(find.byTooltip('Room condition').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Room condition').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Put under maintenance'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(server.writes, isEmpty);
  });

  testWidgets('the room form sends the price in the smallest unit', (
    tester,
  ) async {
    final server = _Server();
    await _open(tester, server, _admin, 'Rooms');
    await tester.tap(find.text('Add room'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('roomNumber')), '201');
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Double').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('nightlyRate')), '319.99');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final body = server.writes.single.$3 as Map;
    expect(body['defaultPriceMinor'], 31999);
    expect(body['currencyCode'], 'SAR');
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('a refused save keeps the form open and explains why', (
    tester,
  ) async {
    final server = _Server()
      ..failWrites = _json({'code': 'INVALID_PHONE'}, 400);
    await _open(tester, server, _reception, 'Guests');
    expect(find.text('No guests found.'), findsOneWidget);
    await tester.tap(find.text('Add guest'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('guestName')), 'Lina');
    await tester.enterText(find.byKey(const Key('guestPhone')), '0501234567');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Enter a valid phone number'), findsOneWidget);
  });

  testWidgets('guest search is sent to the server', (tester) async {
    final server = _Server();
    await _open(tester, server, _reception, 'Guests');
    await tester.enterText(find.byKey(const Key('guestSearch')), 'لينا & co');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    final url = Uri.parse('http://x${server.sent.last.$2}');
    expect(url.queryParameters['q'], 'لينا & co');
  });

  // Overflowing layouts fail a widget test, so these also check that screens fit.
  for (final language in ['en', 'ar']) {
    for (final size in [const Size(1280, 800), const Size(768, 1024)]) {
      testWidgets('screens fit at ${size.width.toInt()} wide in $language', (
        tester,
      ) async {
        final names = language == 'en'
            ? ['Rooms', 'Guests', 'Settings']
            : ['الغرف', 'النزلاء', 'الإعدادات'];
        for (final name in names) {
          await _open(
            tester,
            _Server(),
            _admin,
            name,
            language: language,
            size: size,
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  }
}
