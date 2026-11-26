import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guest_dashboard/app.dart';
import 'package:guest_dashboard/screens/reports/range_selector.dart';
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

const _admin = [
  'VIEW_OPERATIONS',
  'VIEW_GUESTS',
  'VIEW_PAYMENTS',
  'VIEW_REPORTS',
];
const _reception = ['VIEW_OPERATIONS', 'VIEW_GUESTS', 'VIEW_PAYMENTS'];
const _viewer = ['VIEW_OPERATIONS'];

Map<String, Object?> _row(int id, String guest, String status) => {
  'id': id,
  'reservationNumber': 'R-00000$id',
  'guestName': guest,
  'roomNumber': '10$id',
  'checkIn': '2026-11-26',
  'checkOut': '2026-11-29',
  'status': status,
};

Map<String, Object?> _roomNight(
  int id,
  String number,
  String occupancy,
  String status,
  String? guest,
) => {
  'room': {
    'id': id,
    'roomNumber': number,
    'roomTypeId': 1,
    'roomTypeNameEn': 'Double',
    'roomTypeNameAr': null,
    'capacity': 2,
    'defaultPriceMinor': 25000,
    'status': status,
    'description': null,
    'active': true,
    'version': 0,
  },
  'occupancy': occupancy,
  'available': occupancy == 'VACANT' && status != 'MAINTENANCE',
  'booking': occupancy == 'VACANT'
      ? null
      : {'reservationId': guest == null ? null : 1, 'guestName': guest},
};

class _Server {
  final requests = <Uri>[];
  bool quiet = false;

  /// Fields an older server does not send.
  String? hotelTime;
  int? createdMinutesAgo;

  MockClient client(List<String> permissions) => MockClient((request) async {
    requests.add(request.url);
    final names = permissions.contains('VIEW_GUESTS');
    return switch (request.url.path) {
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
      '/api/dashboard' => _json({
        'today': '2026-11-26',
        'hotelTime': ?hotelTime,
        'rooms': {
          'total': 12,
          'available': 4,
          'readyNow': 3,
          'occupied': 6,
          'maintenance': 1,
          'dirty': 2,
        },
        'counts': {
          'arrivals': {'expected': 5, 'done': 2, 'pending': 3},
          'departures': {'expected': 4, 'done': 1, 'pending': 3},
          'overdueArrivals': quiet ? 0 : 1,
          'overdueStays': 0,
          'activeReservations': 11,
          'upcomingReservations': 7,
        },
        'lists': names
            ? {
                'arrivals': [_row(1, 'Lina Haddad', 'RESERVED')],
                'departures': [
                  _row(2, 'محمد العلي بن عبدالرحمن', 'CHECKED_IN'),
                ],
                'overdueArrivals': quiet
                    ? []
                    : [_row(3, 'Late Guest', 'RESERVED')],
                'overdueStays': [],
                'upcoming': [],
                'recent': [
                  {
                    ..._row(4, 'Recent Guest', 'CANCELLED'),
                    'createdMinutesAgo': ?createdMinutesAgo,
                  },
                ],
              }
            : null,
        'paymentLinksToReview': permissions.contains('VIEW_PAYMENTS')
            ? (quiet ? 0 : 2)
            : null,
      }),
      '/api/availability/overview' => _json({
        'rooms': [
          _roomNight(1, '101', 'OCCUPIED', 'CLEAN', names ? 'Lina' : null),
          _roomNight(2, '102', 'VACANT', 'CLEAN', null),
          _roomNight(3, '103', 'RESERVED', 'CLEAN', null),
          _roomNight(4, '104', 'VACANT', 'DIRTY', null),
          _roomNight(5, '105', 'VACANT', 'MAINTENANCE', null),
        ],
      }),
      '/api/reports/financial' => _json({
        'from': request.url.queryParameters['from']!,
        'to': request.url.queryParameters['to']!,
        'revenue': {'totalMinor': 123400, 'stays': 3, 'nights': 7},
        'payments': {
          'receivedMinor': 99000,
          'refundedMinor': 4000,
          'reversedMinor': 1000,
          'netMinor': 94000,
          'byMethod': [
            {
              'method': 'CASH',
              'receivedMinor': 99000,
              'refundedMinor': 4000,
              'reversedMinor': 1000,
              'netMinor': 94000,
            },
          ],
        },
        'balances': {
          'checkedOut': {'reservations': 1, 'amountMinor': 5000},
          'inHouse': {'reservations': 2, 'amountMinor': 60000},
          'upcoming': {'reservations': 3, 'amountMinor': 70000},
          'refundsDue': {'reservations': 1, 'amountMinor': 2500},
        },
        'days': [
          {
            'date': '2026-11-25',
            'revenueMinor': 123400,
            'netPaymentsMinor': 94000,
          },
        ],
      }),
      '/api/reports/completed-stays' => _json([
        {
          'id': 5,
          'reservationNumber': 'R-000005',
          'guestName': 'Done Guest',
          'roomNumber': '201',
          'checkedOutLocal': '2026-11-25 11:30',
          'nights': 2,
          'amountMinor': 40000,
        },
      ]),
      '/api/reports/balances' => _json([
        {
          'id': 6,
          'reservationNumber': 'R-000006',
          'guestName': 'Owed Back',
          'roomNumber': '202',
          'checkIn': '2026-11-20',
          'checkOut': '2026-11-22',
          'status': 'CANCELLED',
          'chargeMinor': 0,
          'paidMinor': 2500,
          'balanceMinor': -2500,
        },
      ]),
      _ => _json({'code': 'NOT_FOUND'}, 404),
    };
  });

  List<Map<String, String>> get reportQueries => [
    for (final r in requests)
      if (r.path == '/api/reports/financial') r.queryParameters,
  ];
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _start(
  WidgetTester tester,
  _Server server,
  List<String> permissions, {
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
}

String _stat(WidgetTester tester, String title) =>
    tester.widget<Text>(find.byKey(Key('stat $title'))).data!;

void main() {
  test('month presets handle year ends and leap years', () {
    String show(DateSpan s) => '${isoDate(s.from)}..${isoDate(s.to)}';
    expect(show(thisMonth(parseDate('2026-11-26'))), '2026-11-01..2026-11-26');
    expect(show(lastMonth(parseDate('2027-01-15'))), '2026-12-01..2026-12-31');
    expect(show(lastMonth(parseDate('2028-03-02'))), '2028-02-01..2028-02-29');
  });

  testWidgets('the dashboard shows today and what needs attention', (
    tester,
  ) async {
    await _start(tester, _Server(), _admin);
    expect(_stat(tester, 'Arrivals today'), '5');
    expect(find.text('Still to arrive: 3 · Arrived: 2'), findsOneWidget);
    expect(_stat(tester, 'Departures today'), '4');
    expect(_stat(tester, 'Occupied rooms'), '6');
    expect(_stat(tester, 'Available rooms'), '4');
    expect(find.text('Clean and ready now: 3'), findsOneWidget);
    expect(_stat(tester, 'Under maintenance'), '1');
    expect(find.text('Overdue arrivals: 1'), findsOneWidget);
    expect(find.text('Online payments to check: 2'), findsOneWidget);
    expect(find.textContaining('Late Guest'), findsOneWidget);
  });

  testWidgets('the key rack shows each room by what stands in the way', (
    tester,
  ) async {
    await _start(tester, _Server(), _admin);
    for (final (room, state) in [
      ('101', 'OCCUPIED'),
      ('102', 'READY'),
      ('103', 'RESERVED'),
      ('104', 'CLEAN ME'),
      ('105', 'FIXING'),
    ]) {
      expect(
        find.descendant(
          of: find.byKey(Key('roomKey $room')),
          matching: find.text(state),
        ),
        findsOneWidget,
        reason: 'room $room',
      );
    }
    // Only a key with a booking leads anywhere.
    InkWell well(String room) => tester.widget<InkWell>(
      find.descendant(
        of: find.byKey(Key('roomKey $room')),
        matching: find.byType(InkWell),
      ),
    );
    expect(well('101').onTap, isNotNull);
    expect(well('102').onTap, isNull);
  });

  testWidgets('a viewer sees the rack but cannot open a booking from it', (
    tester,
  ) async {
    await _start(tester, _Server(), _viewer);
    expect(find.byKey(const Key('roomKey 101')), findsOneWidget);
    expect(
      tester
          .widget<InkWell>(
            find.descendant(
              of: find.byKey(const Key('roomKey 101')),
              matching: find.byType(InkWell),
            ),
          )
          .onTap,
      isNull,
    );
  });

  for (final (time, greeting) in [
    (null, 'Hello,'),
    ('05:00', 'Good morning,'),
    ('12:00', 'Good afternoon,'),
    ('17:00', 'Good evening,'),
    ('02:30', 'Good evening,'),
  ]) {
    testWidgets('at hotel time $time the greeting is "$greeting"', (
      tester,
    ) async {
      await _start(tester, _Server()..hotelTime = time, _admin);
      expect(find.textContaining(greeting), findsOneWidget);
    });
  }

  for (final (minutes, text) in [
    (null, '2026-11-26 → 2026-11-29'),
    (0, 'Booked just now'),
    (59, 'Booked 59 min ago'),
    (60, 'Booked 1 hour ago'),
    (2880, 'Booked 2 days ago'),
  ]) {
    testWidgets('a booking made $minutes minutes ago reads "$text"', (
      tester,
    ) async {
      await _start(tester, _Server()..createdMinutesAgo = minutes, _admin);
      expect(find.textContaining(text), findsWidgets);
    });
  }

  testWidgets('nothing is flagged when nothing needs attention', (
    tester,
  ) async {
    await _start(tester, _Server()..quiet = true, _admin);
    expect(find.text('Needs attention'), findsNothing);
  });

  testWidgets('money is shown only with the reports permission', (
    tester,
  ) async {
    final server = _Server();
    await _start(tester, server, _reception);
    expect(find.text('The folio'), findsNothing);
    expect(server.reportQueries, isEmpty, reason: 'not even requested');
    expect(find.widgetWithText(ListTile, 'Reports'), findsNothing);
    expect(find.textContaining('Lina Haddad'), findsOneWidget);
  });

  testWidgets('a viewer sees counts without any guest names', (tester) async {
    await _start(tester, _Server(), _viewer);
    expect(_stat(tester, 'Arrivals today'), '5');
    expect(find.textContaining('Lina'), findsNothing);
    expect(find.text('Next arrivals'), findsNothing);
    expect(find.textContaining('Online payments to check'), findsNothing);
  });

  testWidgets(
    'revenue and payments are shown apart and follow the date filter',
    (tester) async {
      final server = _Server();
      await _start(tester, server, _admin);
      expect(server.reportQueries.single, {
        'from': '2026-11-01',
        'to': '2026-11-26',
      });
      expect(find.text('Revenue from completed stays'), findsOneWidget);
      expect(find.text('Payments received'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('revenueTotal'))).data,
        '1234.00 SAR',
      );
      expect(find.text('940.00 SAR'), findsOneWidget);
      expect(
        find.text('Unpaid on future bookings (not yet owed) · Reservations: 3'),
        findsOneWidget,
      );

      await _tap(tester, find.widgetWithText(ChoiceChip, 'Last month'));
      expect(server.reportQueries.last, {
        'from': '2026-10-01',
        'to': '2026-10-31',
      });
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Today'));
      expect(server.reportQueries.last, {
        'from': '2026-11-26',
        'to': '2026-11-26',
      });
    },
  );

  testWidgets(
    'reports list the stays behind the revenue and the open balances',
    (tester) async {
      final server = _Server();
      await _start(tester, server, _admin);
      await _tap(tester, find.widgetWithText(ListTile, 'Reports'));
      // The summary is a lazy list, so scroll to the part below the fold.
      await tester.scrollUntilVisible(
        find.text('Payments by method'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Payments by method'), findsOneWidget);
      await _tap(tester, find.widgetWithText(Tab, 'Completed stays'));
      expect(find.text('2026-11-25 11:30'), findsOneWidget);
      expect(find.text('400.00 SAR'), findsOneWidget);
      await _tap(tester, find.widgetWithText(Tab, 'Open balances'));
      expect(find.textContaining('Refund due to guest: '), findsOneWidget);
      expect(find.textContaining('Not affected by the dates'), findsOneWidget);
    },
  );

  testWidgets(
    'the money cards scroll with the page, not in a box of their own',
    (tester) async {
      await _start(tester, _Server(), _admin, size: const Size(768, 1024));
      final scrollAreas = find.ancestor(
        of: find.byKey(const Key('revenueTotal')),
        matching: find.byType(SingleChildScrollView),
      );
      expect(scrollAreas, findsOneWidget);
    },
  );

  // Overflowing layouts fail a widget test, so these also check that the screens fit.
  for (final language in ['en', 'ar']) {
    for (final size in [const Size(1280, 800), const Size(768, 1024)]) {
      testWidgets(
        'dashboard and reports fit at ${size.width.toInt()} wide in $language',
        (tester) async {
          final en = language == 'en';
          await _start(
            tester,
            _Server(),
            _admin,
            language: language,
            size: size,
          );
          expect(tester.takeException(), isNull);
          if (size.width < 900) await _tap(tester, find.byType(DrawerButton));
          await _tap(
            tester,
            find.widgetWithText(ListTile, en ? 'Reports' : 'التقارير'),
          );
          for (final tab
              in en
                  ? ['Completed stays', 'Open balances', 'Summary']
                  : ['الإقامات المنتهية', 'الأرصدة المفتوحة', 'الملخص']) {
            await _tap(tester, find.widgetWithText(Tab, tab));
            expect(tester.takeException(), isNull);
          }
        },
      );
    }
  }
}
