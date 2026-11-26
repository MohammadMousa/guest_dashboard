import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guest_dashboard/app.dart';
import 'package:guest_dashboard/services/api_client.dart';
import 'package:guest_dashboard/state/auth_state.dart';
import 'package:guest_dashboard/state/locale_state.dart';
import 'package:guest_dashboard/utils/dates.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

const _reception = [
  'VIEW_OPERATIONS',
  'VIEW_GUESTS',
  'MANAGE_GUESTS',
  'MANAGE_RESERVATIONS',
  'MARK_ROOM_CLEAN',
];
const _admin = [..._reception, 'MANAGE_ROOMS'];
const _viewer = ['VIEW_OPERATIONS'];

Map<String, Object?> _room(
  int id,
  String number,
  int price, [
  String status = 'CLEAN',
]) => {
  'id': id,
  'roomNumber': number,
  'roomTypeId': 1,
  'roomTypeNameEn': 'Double',
  'roomTypeNameAr': 'مزدوجة',
  'capacity': 2,
  'defaultPriceMinor': price,
  'status': status,
  'description': null,
  'active': true,
  'version': 0,
};

Map<String, Object?> _reservation({
  String status = 'RESERVED',
  String checkIn = '2026-12-01',
}) => {
  'id': 7,
  'reservationNumber': 'R-000007',
  'guestId': 3,
  'guestName': 'Lina Haddad',
  'guestPhone': '0501234567',
  'roomId': 1,
  'roomNumber': '101',
  'checkIn': checkIn,
  'checkOut': '2026-12-04',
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
};

class _Server {
  final sent = <(String, Uri, Object?)>[];
  http.Response? failBooking;
  List<Map<String, Object?>> free = [
    _room(1, '101', 25000),
    _room(2, '102', 31000, 'DIRTY'),
  ];
  Map<String, Object?> reservation = _reservation();

  MockClient client(List<String> permissions) => MockClient((request) async {
    final path = request.url.path;
    final body = request.body.isEmpty ? null : jsonDecode(request.body);
    sent.add((request.method, request.url, body));
    if (request.method != 'GET') {
      if (path.startsWith('/api/reservations') && failBooking != null) {
        return failBooking!;
      }
      return _json(reservation, 201);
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
      '/api/room-types' => _json([
        {
          'id': 1,
          'nameEn': 'Double',
          'nameAr': 'مزدوجة',
          'active': true,
          'version': 0,
        },
      ]),
      '/api/rooms' => _json([_room(1, '101', 25000)]),
      '/api/rooms/1/reservations' => _json([reservation]),
      '/api/availability' => _json(free),
      '/api/availability/overview' => _json({
        'date': '2026-11-26',
        'today': '2026-11-26',
        'summary': {
          'total': 1,
          'available': 0,
          'reserved': 0,
          'occupied': 1,
          'maintenance': 1,
          'dirty': 0,
        },
        'rooms': [
          {
            'room': _room(1, '101', 25000, 'MAINTENANCE'),
            'occupancy': 'OCCUPIED',
            'available': false,
            'booking': {
              'reservationId': null,
              'reservationNumber': null,
              'guestName': null,
              'checkIn': '2026-11-20',
              'checkOut': '2026-11-25',
              'overdue': true,
            },
          },
        ],
      }),
      '/api/guests' => _json({
        'items': [
          {
            'id': 3,
            'fullName': 'Lina Haddad',
            'phone': '0501234567',
            'email': null,
            'nationality': null,
          },
        ],
        'total': 1,
        'page': 0,
        'size': 8,
      }),
      '/api/reservations' => _json({
        'items': [reservation],
        'total': 1,
        'page': 0,
        'size': 20,
      }),
      '/api/reservations/7' => _json(reservation),
      _ => _json({'code': 'NOT_FOUND'}, 404),
    };
  });

  List<(String, Uri, Object?)> get writes =>
      sent.where((s) => s.$1 != 'GET').toList();
}

Future<void> _open(
  WidgetTester tester,
  _Server server,
  List<String> permissions,
  String section, {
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
  await tester.tap(find.widgetWithText(ListTile, section));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Picks the day in the calendar that the date field opens.
Future<void> _pickDay(WidgetTester tester, String field, int day) async {
  await _tap(tester, find.byKey(Key(field)));
  await tester.tap(find.text('$day').last);
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> _fillBooking(WidgetTester tester) async {
  await _tap(tester, find.text('New reservation'));
  await _pickDay(tester, 'checkIn', 27);
  await _pickDay(tester, 'checkOut', 30);
  await _tap(tester, find.text('Show available rooms'));
  await _tap(tester, find.text('102 · Double'));
  await tester.enterText(find.byKey(const Key('guestPicker')), 'lina');
  await tester.pumpAndSettle(const Duration(milliseconds: 400));
  await _tap(tester, find.text('Lina Haddad'));
}

void main() {
  test(
    'nights are counted by calendar date, including across clock changes',
    () {
      expect(
        nightsBetween(parseDate('2026-03-28'), parseDate('2026-03-30')),
        2,
      );
      expect(
        nightsBetween(parseDate('2026-12-31'), parseDate('2027-01-02')),
        2,
      );
      expect(isoDate(addDays(parseDate('2028-02-28'), 1)), '2028-02-29');
    },
  );

  testWidgets('booking goes from dates to confirmation on one page', (
    tester,
  ) async {
    final server = _Server();
    await _open(tester, server, _reception, 'Reservations');
    await _fillBooking(tester);

    final search = server.sent
        .firstWhere((s) => s.$2.path == '/api/availability')
        .$2;
    expect(search.queryParameters, {
      'checkIn': '2026-11-27',
      'checkOut': '2026-11-30',
    });
    expect(find.text('Nights: 3 × 310.00 SAR = 930.00 SAR'), findsOneWidget);

    await _tap(tester, find.text('Confirm reservation'));
    expect(server.writes, isEmpty, reason: 'asks before saving');
    await _tap(tester, find.widgetWithText(FilledButton, 'Confirm'));

    expect(server.writes.single.$3, {
      'guestId': 3,
      'roomId': 2,
      'checkIn': '2026-11-27',
      'checkOut': '2026-11-30',
      'nightlyRateMinor': 31000,
      'currencyCode': 'SAR',
      'notes': '',
    });
    expect(find.text('Reservation R-000007 saved'), findsOneWidget);
  });

  testWidgets('a typed rate survives choosing another room', (tester) async {
    final server = _Server();
    await _open(tester, server, _reception, 'Reservations');
    await _fillBooking(tester);
    await tester.enterText(find.byKey(const Key('agreedRate')), '199.99');
    await _tap(tester, find.text('101 · Double'));
    expect(find.text('Nights: 3 × 199.99 SAR = 599.97 SAR'), findsOneWidget);
  });

  testWidgets('losing the room to someone else refreshes the list', (
    tester,
  ) async {
    final server = _Server()
      ..failBooking = _json({'code': 'ROOM_NOT_AVAILABLE'}, 409);
    await _open(tester, server, _reception, 'Reservations');
    await _fillBooking(tester);
    server.free = [_room(1, '101', 25000)];
    await _tap(tester, find.text('Confirm reservation'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Confirm'));

    expect(find.text('102 · Double'), findsNothing);
    expect(find.text('101 · Double'), findsOneWidget);
    expect(find.textContaining('already booked'), findsOneWidget);
    final confirm = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Confirm reservation'),
    );
    expect(confirm.onPressed, isNull);
  });

  testWidgets('changing dates drops the old room list', (tester) async {
    await _open(tester, _Server(), _reception, 'Reservations');
    await _fillBooking(tester);
    await _pickDay(tester, 'checkOut', 29);
    expect(find.text('102 · Double'), findsNothing);
  });

  testWidgets('editing keeps the agreed rate and sends the version', (
    tester,
  ) async {
    final server = _Server();
    await _open(tester, server, _reception, 'Reservations');
    await _tap(tester, find.text('R-000007'));
    await _tap(tester, find.widgetWithText(OutlinedButton, 'Edit'));
    await _tap(tester, find.text('102 · Double'));
    expect(find.text('Nights: 3 × 200.00 SAR = 600.00 SAR'), findsOneWidget);
    await _tap(tester, find.text('Save changes'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Confirm'));

    final write = server.writes.single;
    expect((write.$1, write.$2.path), ('PUT', '/api/reservations/7'));
    expect((write.$3 as Map)['version'], 2);
    expect((write.$3 as Map)['nightlyRateMinor'], 20000);
    final search = server.sent
        .firstWhere((s) => s.$2.path == '/api/availability')
        .$2;
    expect(search.queryParameters['excludeReservationId'], '7');
  });

  testWidgets('cancelling needs a second, clearly worded step', (tester) async {
    final server = _Server();
    await _open(tester, server, _reception, 'Reservations');
    await _tap(tester, find.text('R-000007'));
    await _tap(
      tester,
      find.widgetWithText(OutlinedButton, 'Cancel reservation'),
    );
    await _tap(tester, find.text('Keep reservation'));
    expect(server.writes, isEmpty);

    await _tap(
      tester,
      find.widgetWithText(OutlinedButton, 'Cancel reservation'),
    );
    await tester.enterText(find.byKey(const Key('cancelReason')), 'No-show');
    await _tap(tester, find.widgetWithText(FilledButton, 'Cancel reservation'));
    expect(server.writes.single.$2.path, '/api/reservations/7/cancel');
    expect(server.writes.single.$3, {'reason': 'No-show', 'version': 2});
  });

  testWidgets(
    'a cancelled reservation cannot be edited, and late arrivals are flagged',
    (tester) async {
      final server = _Server()..reservation = _reservation(status: 'CANCELLED');
      await _open(tester, server, _reception, 'Reservations');
      expect(find.text('Arrival overdue'), findsNothing);
      await _tap(tester, find.text('R-000007'));
      expect(find.widgetWithText(OutlinedButton, 'Edit'), findsNothing);
      await _tap(tester, find.text('Close'));

      server.reservation = _reservation(checkIn: '2026-11-25');
      await _tap(tester, find.byTooltip('Reload'));
      expect(find.text('Arrival overdue'), findsOneWidget);
    },
  );

  testWidgets('maintenance lists the affected bookings first', (tester) async {
    final server = _Server();
    await _open(tester, server, _admin, 'Rooms');
    await _tap(tester, find.byTooltip('Room condition'));
    await _tap(tester, find.text('Put under maintenance'));
    expect(find.textContaining('R-000007 · Lina Haddad'), findsOneWidget);
    expect(server.writes, isEmpty);
  });

  testWidgets(
    'viewers get availability without guests, and no reservations menu',
    (tester) async {
      await _open(tester, _Server(), _viewer, 'Rooms');
      expect(find.widgetWithText(ListTile, 'Reservations'), findsNothing);
      await _tap(tester, find.widgetWithText(Tab, 'Availability'));
      expect(
        find.descendant(
          of: find.byType(DataTable),
          matching: find.text('Occupied'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(DataTable),
          matching: find.text('Maintenance'),
        ),
        findsOneWidget,
      );
      expect(find.text('Past check-out date'), findsOneWidget);
      expect(find.textContaining('Lina'), findsNothing);
    },
  );

  for (final language in ['en', 'ar']) {
    testWidgets(
      'on an upright tablet the status is visible without scrolling ($language)',
      (tester) async {
        await _open(
          tester,
          _Server(),
          _reception,
          language == 'en' ? 'Reservations' : 'الحجوزات',
          language: language,
          size: const Size(768, 1024),
        );
        final badge = tester.getRect(
          find.descendant(
            of: find.byType(DataTable),
            matching: find.text(language == 'en' ? 'Reserved' : 'محجوز'),
          ),
        );
        expect(badge.left, greaterThanOrEqualTo(0));
        expect(badge.right, lessThanOrEqualTo(768));
      },
    );
  }

  // Overflowing layouts fail a widget test, so these also check that the new screens fit.
  for (final language in ['en', 'ar']) {
    for (final size in [const Size(1280, 800), const Size(768, 1024)]) {
      testWidgets(
        'reservation screens fit at ${size.width.toInt()} wide in $language',
        (tester) async {
          final en = language == 'en';
          await _open(
            tester,
            _Server(),
            _admin,
            en ? 'Reservations' : 'الحجوزات',
            language: language,
            size: size,
          );
          await _tap(tester, find.text('R-000007'));
          expect(tester.takeException(), isNull);
          await _tap(tester, find.text(en ? 'Edit' : 'تعديل'));
          expect(
            find.text('101 · ${en ? 'Double' : 'مزدوجة'}'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await _open(
            tester,
            _Server(),
            _admin,
            en ? 'Rooms' : 'الغرف',
            language: language,
            size: size,
          );
          await _tap(
            tester,
            find.widgetWithText(Tab, en ? 'Availability' : 'التوفر'),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
