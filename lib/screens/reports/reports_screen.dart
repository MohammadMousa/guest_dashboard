import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../utils/dates.dart';
import '../../widgets/common.dart';
import '../payments/account_dialog.dart';
import '../payments/payment_labels.dart';
import '../reservations/reservation_details.dart';
import '../reservations/reservation_labels.dart';
import 'finance.dart';
import 'range_selector.dart';

class _Data {
  final HotelSettings settings;
  final DateSpan range;
  final FinancialReport report;
  final List<Map<String, dynamic>> stays;
  final List<Map<String, dynamic>> balances;
  _Data(this.settings, this.range, this.report, this.stays, this.balances);
}

/// Revenue, payments and balances for a chosen period.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final _loader = GlobalKey<LoaderState<_Data>>();
  DateSpan? _range;

  Future<_Data> _load() async {
    final api = context.read<AuthState>().api;
    final settings = HotelSettings.fromJson(
      await api.getObject('/api/settings'),
    );
    final range = _range ?? thisMonth(settings.today);
    final query = 'from=${isoDate(range.from)}&to=${isoDate(range.to)}';
    final report = loadFinancialReport(api, range);
    final stays = api.getList('/api/reports/completed-stays?$query');
    final balances = api.getList('/api/reports/balances');
    final results = await Future.wait<Object>([report, stays, balances]);
    return _Data(
      settings,
      range,
      results[0] as FinancialReport,
      results[1] as List<Map<String, dynamic>>,
      results[2] as List<Map<String, dynamic>>,
    );
  }

  Widget _table(List<String> titles, List<DataRow> rows) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          showCheckboxColumn: false,
          columnSpacing: 28,
          columns: [for (final t in titles) DataColumn(label: Text(t))],
          rows: rows,
        ),
      );

  DataCell _money(HotelSettings s, int minor) =>
      DataCell(Text(moneyText(s, minor), textDirection: TextDirection.ltr));

  DataCell _ltr(String text) =>
      DataCell(Text(text, textDirection: TextDirection.ltr));

  Future<void> _show(Widget dialog) async {
    await showDialog<void>(context: context, builder: (_) => dialog);
    if (mounted) _loader.currentState?.reload();
  }

  Widget _summary(AppLocalizations l, _Data d) {
    final heading = Theme.of(context).textTheme.titleMedium;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FinanceSummary(report: d.report, settings: d.settings),
        const SizedBox(height: 24),
        Text(l.byMethod, style: heading),
        if (d.report.byMethod.isEmpty)
          Text(l.nothingInRange)
        else
          _table(
            [
              l.paymentMethod,
              l.received,
              l.refunded,
              l.reversed,
              l.netPayments,
            ],
            [
              for (final m in d.report.byMethod)
                DataRow(
                  cells: [
                    DataCell(Text(methodText(l, m.method))),
                    _money(d.settings, m.received),
                    _money(d.settings, m.refunded),
                    _money(d.settings, m.reversed),
                    _money(d.settings, m.net),
                  ],
                ),
            ],
          ),
        const SizedBox(height: 24),
        Text(l.byDay, style: heading),
        if (d.report.days.isEmpty)
          Text(l.nothingInRange)
        else
          _table(
            [l.date, l.revenueColumn, l.netColumn],
            [
              for (final day in d.report.days)
                DataRow(
                  cells: [
                    _ltr(day.date),
                    _money(d.settings, day.revenue),
                    _money(d.settings, day.net),
                  ],
                ),
            ],
          ),
      ],
    );
  }

  Widget _stays(AppLocalizations l, _Data d) => d.stays.isEmpty
      ? EmptyState(icon: Icons.hotel_outlined, message: l.nothingInRange)
      : ScrollingTable(
          columns: [
            for (final t in [
              l.checkedOutAt,
              l.reservationNumber,
              l.guest,
              l.room,
              l.chargedNights,
              l.revenueColumn,
            ])
              DataColumn(label: Text(t)),
          ],
          rows: [
            for (final s in d.stays)
              DataRow(
                onSelectChanged: (_) =>
                    _show(ReservationDetails(id: s['id'] as int)),
                cells: [
                  _ltr(s['checkedOutLocal'] as String),
                  _ltr(s['reservationNumber'] as String),
                  DataCell(Text(s['guestName'] as String)),
                  DataCell(Text(s['roomNumber'] as String)),
                  DataCell(Text('${s['nights']}')),
                  _money(d.settings, s['amountMinor'] as int),
                ],
              ),
          ],
        );

  /// Narrower than this, columns are combined so that balances are never off screen.
  static const _fullBalancesWidth = 1200.0;

  Widget _balances(AppLocalizations l, _Data d) => Column(
    children: [
      Padding(padding: const EdgeInsets.all(12), child: Text(l.balancesNote)),
      Expanded(
        child: d.balances.isEmpty
            ? EmptyState(
                icon: Icons.check_circle_outline,
                message: l.noOpenBalances,
              )
            : LayoutBuilder(
                builder: (context, box) => _balanceTable(
                  l,
                  d,
                  compact: box.maxWidth < _fullBalancesWidth,
                ),
              ),
      ),
    ],
  );

  Widget _balanceTable(AppLocalizations l, _Data d, {required bool compact}) {
    Widget ltr(String text) => Text(text, textDirection: TextDirection.ltr);
    Widget stacked(Widget first, Widget second) => Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [first, const SizedBox(height: 2), second],
    );
    // Long text wraps instead of pushing the amounts away.
    Widget bounded(String text, double width) => ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
    );

    final titles = compact
        ? [
            l.guest,
            '${l.status}\n${l.checkOut}',
            '${l.charge}\n${l.paid}',
            l.balance,
          ]
        : [
            l.reservationNumber,
            l.guest,
            l.status,
            l.checkOut,
            l.charge,
            l.paid,
            l.balance,
          ];

    List<Widget> cells(Map<String, dynamic> b) {
      final owed = b['balanceMinor'] as int;
      final number = ltr(b['reservationNumber'] as String);
      final name = bounded(b['guestName'] as String, 180);
      final status = ReservationBadge(b['status'] as String);
      final checkOut = ltr(b['checkOut'] as String);
      final charge = ltr(moneyText(d.settings, b['chargeMinor'] as int));
      final paid = ltr(moneyText(d.settings, b['paidMinor'] as int));
      final balance = owed < 0
          ? bounded(
              '${l.refundDue}: ${keepLtr(moneyText(d.settings, -owed))}',
              170,
            )
          : ltr(moneyText(d.settings, owed));
      return compact
          ? [
              stacked(name, number),
              stacked(status, checkOut),
              stacked(charge, paid),
              balance,
            ]
          : [number, name, status, checkOut, charge, paid, balance];
    }

    return ScrollingTable(
      rowHeight: 72,
      columns: [for (final t in titles) DataColumn(label: Text(t))],
      rows: [
        for (final b in d.balances)
          DataRow(
            onSelectChanged: (_) => _show(
              AccountDialog(
                reservationId: b['id'] as int,
                reservationNumber: b['reservationNumber'] as String,
              ),
            ),
            cells: [for (final cell in cells(b)) DataCell(cell)],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return DefaultTabController(
      length: 3,
      child: Loader<_Data>(
        key: _loader,
        load: _load,
        builder: (context, d) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: RangeSelector(
                  range: _range ?? d.range,
                  today: d.settings.today,
                  onChanged: (r) {
                    setState(() => _range = r);
                    _loader.currentState?.reload();
                  },
                ),
              ),
            ),
            TabBar(
              tabs: [
                Tab(text: l.tabSummary),
                Tab(text: l.tabStays),
                Tab(text: l.tabBalances),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [_summary(l, d), _stays(l, d), _balances(l, d)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
