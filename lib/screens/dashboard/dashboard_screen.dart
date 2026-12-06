import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../theme/brand.dart';
import '../../utils/dates.dart';
import '../../widgets/badge.dart';
import '../../widgets/brand_widgets.dart';
import '../../widgets/common.dart';
import '../reports/finance.dart';
import '../reports/range_selector.dart';
import '../reservations/reservation_details.dart';
import '../reservations/reservation_labels.dart';
import 'key_rack.dart';

typedef _Row = ({
  int id,
  String number,
  String guest,
  String room,
  String from,
  String to,
  String status,

  /// Whole minutes since the booking was made; null if the server does not say.
  int? bookedMinutesAgo,
});

class _Board {
  final DateTime today;
  final Map<String, int> rooms;
  final ({int done, int pending, int expected}) arrivals;
  final ({int done, int pending, int expected}) departures;
  final int overdueArrivals;
  final int overdueStays;
  final int active;
  final int upcoming;

  /// Null for users who may not see guests.
  final Map<String, List<_Row>>? lists;
  final int linksToReview;

  /// Online bookings the hotel has not approved yet.
  final int awaiting;
  final HotelSettings settings;
  final List<RoomKey> keys;

  /// The hour at the hotel, 0 to 23; null if the server does not say.
  final int? hour;

  _Board._(
    this.today,
    this.rooms,
    this.arrivals,
    this.departures,
    this.overdueArrivals,
    this.overdueStays,
    this.active,
    this.upcoming,
    this.lists,
    this.linksToReview,
    this.awaiting,
    this.settings,
    this.keys,
    this.hour,
  );

  factory _Board.fromJson(
    Map<String, dynamic> j,
    HotelSettings settings,
    Map<String, dynamic> overview,
  ) {
    final counts = j['counts'] as Map<String, dynamic>;
    ({int done, int pending, int expected}) movement(String key) {
      final m = counts[key] as Map<String, dynamic>;
      return (
        done: m['done'] as int,
        pending: m['pending'] as int,
        expected: m['expected'] as int,
      );
    }

    final lists = j['lists'] as Map<String, dynamic>?;
    return _Board._(
      parseDate(j['today'] as String),
      (j['rooms'] as Map<String, dynamic>).cast<String, int>(),
      movement('arrivals'),
      movement('departures'),
      counts['overdueArrivals'] as int,
      counts['overdueStays'] as int,
      counts['activeReservations'] as int,
      counts['upcomingReservations'] as int,
      lists?.map(
        (key, value) => MapEntry(key, [
          for (final r in (value as List).cast<Map<String, dynamic>>())
            (
              id: r['id'] as int,
              number: r['reservationNumber'] as String,
              guest: r['guestName'] as String,
              room: r['roomNumber'] as String,
              from: r['checkIn'] as String,
              to: r['checkOut'] as String,
              status: r['status'] as String,
              bookedMinutesAgo: r['createdMinutesAgo'] as int?,
            ),
        ]),
      ),
      (j['paymentLinksToReview'] as int?) ?? 0,
      (counts['awaitingApproval'] as int?) ?? 0,
      settings,
      [
        for (final r in (overview['rooms'] as List))
          RoomKey.fromJson(r as Map<String, dynamic>),
      ],
      int.tryParse((j['hotelTime'] as String?)?.split(':').first ?? ''),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _loader = GlobalKey<LoaderState<_Board>>();
  final _finance = GlobalKey<LoaderState<FinancialReport>>();

  /// Null until chosen: this month so far.
  DateSpan? _range;

  Future<_Board> _load() async {
    final api = context.read<AuthState>().api;
    final results = await Future.wait([
      api.getObject('/api/dashboard'),
      api.getObject('/api/settings'),
      api.getObject('/api/availability/overview'),
    ]);
    return _Board.fromJson(
      results[0],
      HotelSettings.fromJson(results[1]),
      results[2],
    );
  }

  void _reload() {
    _loader.currentState?.reload();
    _finance.currentState?.reload();
  }

  Future<void> _open(int id) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ReservationDetails(id: id),
    );
    if (mounted) _reload();
  }

  String _greeting(AppLocalizations l, int? hour) => switch (hour) {
    null => l.greetAny,
    >= 5 && < 12 => l.greetMorning,
    >= 12 && < 17 => l.greetAfternoon,
    _ => l.greetEvening,
  };

  Widget _hero(AppLocalizations l, _Board board) {
    final occupied = board.rooms['occupied']!;
    final total = board.rooms['total']!;
    final share = total == 0 ? 0.0 : (occupied / total).clamp(0.0, 1.0);

    final welcome = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: '${_greeting(l, board.hour)} ',
            children: [
              TextSpan(
                text: l.welcomeBack,
                style: TextStyle(
                  color: Brand.brass,
                  fontWeight: FontWeight.w400,
                  fontStyle: Brand.isArabic(context)
                      ? FontStyle.normal
                      : FontStyle.italic,
                ),
              ),
            ],
          ),
          style: Brand.display(context, size: 40),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Flexible(
              child: Text(
                l.todayAt(keepLtr(isoDate(board.today))),
                style: const TextStyle(color: Brand.muted),
              ),
            ),
            IconButton(
              tooltip: l.reload,
              onPressed: _reload,
              icon: const Icon(Icons.refresh, size: 20),
            ),
          ],
        ),
      ],
    );

    final occupancy = Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 62,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: share,
                      strokeWidth: 7,
                      color: Brand.brass,
                      backgroundColor: Brand.brassSoft,
                    ),
                  ),
                  Text(
                    '${(share * 100).round()}%',
                    textDirection: TextDirection.ltr,
                    style: Brand.display(
                      context,
                      size: 15,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Brand.caps(context, l.occupancyTonight),
                    style: Brand.overline(context),
                  ),
                  Text(
                    '$occupied / $total',
                    textDirection: TextDirection.ltr,
                    style: Brand.display(context, size: 22),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, box) => box.maxWidth >= 720
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: welcome),
                const SizedBox(width: 20),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: occupancy,
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [welcome, const SizedBox(height: 12), occupancy],
            ),
    );
  }

  /// [title] also names the figure for tests, as it is before capitals.
  Widget _stat(String title, int value, String detail, Color accent) => Card(
    margin: EdgeInsets.zero,
    child: Stack(
      children: [
        PositionedDirectional(
          start: 18,
          end: 18,
          bottom: 0,
          height: 3,
          child: ColoredBox(color: accent),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(Brand.caps(context, title), style: Brand.overline(context)),
              const SizedBox(height: 4),
              Text(
                '$value',
                key: Key('stat $title'),
                style: Brand.display(context, size: 44),
              ),
              Text(
                detail,
                style: const TextStyle(color: Brand.muted, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _avatar(String name) => CircleAvatar(
    radius: 18,
    backgroundColor: Brand.ink,
    foregroundColor: Brand.brass2,
    child: Text(
      name.trim().isEmpty ? '' : name.trim().characters.first.toUpperCase(),
      style: const TextStyle(fontWeight: FontWeight.w700),
    ),
  );

  String _bookedAgo(AppLocalizations l, int minutes) => minutes < 60
      ? l.bookedMinutesAgo(minutes)
      : minutes < 24 * 60
      ? l.bookedHoursAgo(minutes ~/ 60)
      : l.bookedDaysAgo(minutes ~/ (24 * 60));

  /// One list of reservations. [count] is shown beside the title when it is meaningful.
  Widget _panel(
    String title,
    List<_Row> rows, {
    int? count,
    (String, String)? quiet,
    String Function(_Row row)? detail,
    bool urgent = false,
    bool awaiting = false,
  }) {
    final l = AppLocalizations.of(context);
    return Card(
      margin: EdgeInsets.zero,
      shape: urgent
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Brand.radius),
              side: const BorderSide(color: Brand.clay, width: 1.5),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title, style: Brand.display(context, size: 19)),
                  ),
                  if (count != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Brand.brassSoft,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '$count',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF6B4B14),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (rows.isEmpty && quiet != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: Column(
                  children: [
                    const Icon(
                      Icons.room_service_outlined,
                      size: 38,
                      color: Brand.brass,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      quiet.$1,
                      textAlign: TextAlign.center,
                      style: Brand.display(context, size: 17),
                    ),
                    Text(
                      quiet.$2,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Brand.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            for (final (i, r) in rows.indexed) ...[
              if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
              // Not a ListTile: it reports the wrong height to equal-height rows.
              InkWell(
                onTap: () => _open(r.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      _avatar(r.guest),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.guest,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              detail?.call(r) ??
                                  l.nightsCount(
                                    nightsBetween(
                                      parseDate(r.from),
                                      parseDate(r.to),
                                    ),
                                  ),
                              style: const TextStyle(
                                color: Brand.muted,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            ReservationBadge(r.status, awaiting: awaiting),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        keepLtr(r.room),
                        semanticsLabel: '${l.room} ${r.room}',
                        style: Brand.display(
                          context,
                          size: 19,
                          color: Brand.brassText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _desk(AppLocalizations l, _Board board) {
    final lists = board.lists!;
    String stay(_Row r) => keepLtr('${r.from} → ${r.to}');
    // The two overdue lists only appear when needed. With five or six lists, three across
    // leaves no list stranded on a row of its own.
    final panels =
        4 +
        (board.overdueArrivals > 0 ? 1 : 0) +
        (board.overdueStays > 0 ? 1 : 0) +
        (board.awaiting > 0 ? 1 : 0);
    return EvenGrid(
      columns: (width) => width >= 1080
          ? (panels == 4 ? 4 : 3)
          : width >= 600
          ? 2
          : 1,
      children: [
        if (board.awaiting > 0 && lists['awaitingApproval'] != null)
          _panel(
            l.listAwaiting,
            lists['awaitingApproval']!,
            count: board.awaiting,
            detail: stay,
            awaiting: true,
          ),
        if (board.overdueArrivals > 0)
          _panel(
            l.overdueArrival,
            lists['overdueArrivals']!,
            count: board.overdueArrivals,
            detail: stay,
            urgent: true,
          ),
        if (board.overdueStays > 0)
          _panel(
            l.overdueStay,
            lists['overdueStays']!,
            count: board.overdueStays,
            detail: stay,
            urgent: true,
          ),
        _panel(
          l.cardArrivals,
          lists['arrivals']!,
          count: lists['arrivals']!.length,
          quiet: (l.quietArrivals, l.quietArrivalsNote),
        ),
        _panel(
          l.cardDepartures,
          lists['departures']!,
          count: lists['departures']!.length,
          quiet: (l.quietDepartures, l.quietDeparturesNote),
        ),
        _panel(
          l.listUpcoming,
          lists['upcoming']!,
          count: board.upcoming,
          quiet: (l.quietUpcoming, l.quietUpcomingNote),
          detail: (r) =>
              '${keepLtr(r.from)} · ${l.nightsCount(nightsBetween(parseDate(r.from), parseDate(r.to)))}',
        ),
        _panel(
          l.listRecent,
          lists['recent']!,
          quiet: (l.quietRecent, l.quietRecentNote),
          detail: (r) => r.bookedMinutesAgo == null
              ? stay(r)
              : _bookedAgo(l, r.bookedMinutesAgo!),
        ),
      ],
    );
  }

  Widget _moneySection(AppLocalizations l, _Board board) {
    final range = _range ?? thisMonth(board.today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(title: l.money, note: l.moneyNote),
        RangeSelector(
          range: range,
          today: board.today,
          onChanged: (r) {
            setState(() => _range = r);
            _finance.currentState?.reload();
          },
        ),
        const SizedBox(height: 8),
        Loader<FinancialReport>(
          key: _finance,
          fill: false,
          load: () => loadFinancialReport(
            context.read<AuthState>().api,
            _range ?? thisMonth(board.today),
          ),
          builder: (context, report) => Align(
            alignment: AlignmentDirectional.topStart,
            child: FinanceSummary(report: report, settings: board.settings),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final money = context.watch<AuthState>().user!.can('VIEW_REPORTS');
    return Loader<_Board>(
      key: _loader,
      load: _load,
      builder: (context, board) {
        final rooms = board.rooms;
        final attention = [
          if (board.overdueArrivals > 0)
            l.overdueArrivalsCount(board.overdueArrivals),
          if (board.overdueStays > 0) l.overdueStaysCount(board.overdueStays),
          if (board.linksToReview > 0) l.linksReviewCount(board.linksToReview),
          if (board.awaiting > 0) l.awaitingCount(board.awaiting),
        ];
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1500),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _hero(l, board),
                  const SizedBox(height: 22),
                  EvenGrid(
                    columns: (width) => width >= 1080
                        ? 6
                        : width >= 600
                        ? 3
                        : 2,
                    children: [
                      _stat(
                        l.cardArrivals,
                        board.arrivals.expected,
                        l.arrivalsDetail(
                          board.arrivals.pending,
                          board.arrivals.done,
                        ),
                        Brand.brass,
                      ),
                      _stat(
                        l.cardDepartures,
                        board.departures.expected,
                        l.departuresDetail(
                          board.departures.pending,
                          board.departures.done,
                        ),
                        Brand.ink3,
                      ),
                      _stat(
                        l.cardOccupied,
                        rooms['occupied']!,
                        l.ofRooms(rooms['total']!),
                        Brand.brass2,
                      ),
                      _stat(
                        l.cardAvailable,
                        rooms['available']!,
                        l.readyNow(rooms['readyNow']!),
                        Brand.sage,
                      ),
                      _stat(
                        l.cardMaintenance,
                        rooms['maintenance']!,
                        l.ofRooms(rooms['total']!),
                        Brand.clay,
                      ),
                      _stat(
                        l.cardDirty,
                        rooms['dirty']!,
                        l.ofRooms(rooms['total']!),
                        const Color(0xFF8FA89A),
                      ),
                    ],
                  ),
                  if (attention.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      l.attention,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final text in attention)
                          StatusBadge(
                            color: badgeRed,
                            icon: Icons.warning_amber,
                            text: text,
                          ),
                      ],
                    ),
                  ],
                  SectionHeading(title: l.keyRack, note: l.keyRackNote),
                  KeyRack(keys: board.keys, onOpen: _open),
                  SectionHeading(
                    title: l.onTheDesk,
                    note:
                        '${l.activeCount(board.active)} · ${l.upcomingCount(board.upcoming)}',
                  ),
                  if (board.lists != null) _desk(l, board),
                  if (money) _moneySection(l, board),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
