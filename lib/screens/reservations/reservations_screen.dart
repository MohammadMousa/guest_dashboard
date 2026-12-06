import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../theme/brand.dart';
import '../../utils/dates.dart';
import '../../utils/money.dart';
import '../../widgets/badge.dart';
import '../../widgets/common.dart';
import 'booking_screen.dart';
import 'reservation_details.dart';
import 'reservation_labels.dart';

class _ListData {
  final List<Reservation> items;
  final int total;
  final int page;
  final int size;
  final HotelSettings settings;
  _ListData(this.items, this.total, this.page, this.size, this.settings);
}

class ReservationsScreen extends StatefulWidget {
  const ReservationsScreen({super.key});

  @override
  State<ReservationsScreen> createState() => _ReservationsScreenState();
}

class _ReservationsScreenState extends State<ReservationsScreen> {
  final _loader = GlobalKey<LoaderState<_ListData>>();
  Timer? _debounce;
  String _query = '';
  String _status = '';
  int _page = 0;

  /// A filter choice of its own: online bookings the hotel has not approved yet.
  static const _awaiting = 'AWAITING';

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<_ListData> _load() async {
    final api = context.read<AuthState>().api;
    final query = Uri(
      queryParameters: {
        'q': _query,
        if (_status == _awaiting) 'awaitingApproval': 'true',
        if (_status.isNotEmpty && _status != _awaiting) 'status': _status,
        'page': '$_page',
      },
    ).query;
    final results = await Future.wait([
      api.getObject('/api/reservations?$query'),
      api.getObject('/api/settings'),
    ]);
    final page = results[0];
    return _ListData(
      (page['items'] as List)
          .cast<Map<String, dynamic>>()
          .map(Reservation.fromJson)
          .toList(),
      page['total'] as int,
      page['page'] as int,
      page['size'] as int,
      HotelSettings.fromJson(results[1]),
    );
  }

  void _reload() => _loader.currentState?.reload();

  void _fromFirstPage() {
    _page = 0;
    _reload();
  }

  Future<void> _book() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const BookingScreen()),
    );
    if (mounted) _reload();
  }

  Future<void> _open(int id) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ReservationDetails(id: id),
    );
    if (mounted) _reload();
  }

  /// Narrower than this, columns are combined so that totals are never off screen.
  static const _fullTableWidth = 1000.0;

  Widget _table(AppLocalizations l, _ListData data, {required bool compact}) {
    Widget ltr(String text, [TextStyle? style]) =>
        Text(text, textDirection: TextDirection.ltr, style: style);
    const small = TextStyle(color: Brand.muted, fontSize: 12.5);
    Widget stacked(List<Widget> lines) => Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: lines,
    );
    // Long names wrap instead of pushing the other columns away.
    Widget name(Reservation r) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 190),
      child: Text(r.guestName, maxLines: 2, overflow: TextOverflow.ellipsis),
    );
    Widget status(Reservation r) => stacked([
      ReservationBadge(r.status, awaiting: r.awaitingApproval),
      if (r.stayOverdue(data.settings.today)) ...[
        const SizedBox(height: 4),
        StatusBadge(
          color: badgeRed,
          icon: Icons.warning_amber,
          text: l.overdueStay,
        ),
      ],
      if (r.arrivalOverdue(data.settings.today)) ...[
        const SizedBox(height: 4),
        StatusBadge(
          color: badgeAmber,
          icon: Icons.schedule,
          text: l.overdueArrival,
        ),
      ],
    ]);
    String total(Reservation r) =>
        '${formatAmount(r.finalTotalMinor ?? r.totalMinor, data.settings.currencyDecimals)} ${data.settings.currencyCode}';

    final titles = compact
        ? [l.guest, l.status, l.room, '${l.checkIn}\n${l.checkOut}', l.total]
        : [
            l.reservationNumber,
            l.guest,
            l.status,
            l.room,
            l.checkIn,
            l.checkOut,
            l.nights,
            l.total,
          ];

    return ScrollingTable(
      rowHeight: 72,
      columns: [for (final title in titles) DataColumn(label: Text(title))],
      rows: [
        for (final r in data.items)
          DataRow(
            onSelectChanged: (_) => _open(r.id),
            cells: [
              for (final cell
                  in compact
                      ? [
                          stacked([name(r), ltr(r.number, small)]),
                          status(r),
                          Text(r.roomNumber),
                          stacked([
                            ltr(isoDate(r.checkIn)),
                            ltr(isoDate(r.checkOut)),
                          ]),
                          stacked([
                            ltr(total(r)),
                            Text(l.nightsCount(r.nights), style: small),
                          ]),
                        ]
                      : [
                          ltr(r.number),
                          name(r),
                          status(r),
                          Text(r.roomNumber),
                          ltr(isoDate(r.checkIn)),
                          ltr(isoDate(r.checkOut)),
                          Text('${r.nights}'),
                          ltr(total(r)),
                        ])
                DataCell(cell),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final canManage = context.watch<AuthState>().user!.can(
      'MANAGE_RESERVATIONS',
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 320,
                  child: TextField(
                    key: const Key('reservationSearch'),
                    onChanged: (text) {
                      _debounce?.cancel();
                      _debounce = Timer(const Duration(milliseconds: 300), () {
                        _query = text.trim();
                        _fromFirstPage();
                      });
                    },
                    decoration: InputDecoration(
                      labelText: l.searchReservations,
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                ),
                DropdownMenu<String>(
                  width: 220,
                  label: Text(l.status),
                  initialSelection: _status,
                  onSelected: (v) {
                    _status = v ?? '';
                    _fromFirstPage();
                  },
                  dropdownMenuEntries: [
                    DropdownMenuEntry(value: '', label: l.all),
                    DropdownMenuEntry(
                      value: _awaiting,
                      label: l.awaitingApproval,
                    ),
                    for (final s in reservationStatuses)
                      DropdownMenuEntry(
                        value: s,
                        label: reservationStatusText(l, s),
                      ),
                  ],
                ),
                if (canManage)
                  FilledButton.icon(
                    icon: const Icon(Icons.add),
                    label: Text(l.newReservation),
                    onPressed: _book,
                  ),
                IconButton(
                  tooltip: l.reload,
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Loader<_ListData>(
            key: _loader,
            load: _load,
            builder: (context, data) => Column(
              children: [
                Expanded(
                  child: data.items.isEmpty
                      ? EmptyState(
                          icon: Icons.event_note_outlined,
                          message: l.noReservations,
                        )
                      : LayoutBuilder(
                          builder: (context, box) => _table(
                            l,
                            data,
                            compact: box.maxWidth < _fullTableWidth,
                          ),
                        ),
                ),
                if (data.total > 0)
                  Pager(
                    page: data.page,
                    size: data.size,
                    shown: data.items.length,
                    total: data.total,
                    onPage: (p) {
                      _page = p;
                      _reload();
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
