import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../services/api_client.dart';
import '../../theme/brand.dart';
import '../../utils/dates.dart';
import '../../utils/money.dart';
import '../../widgets/brand_widgets.dart';
import 'range_selector.dart';

/// The server's financial report. Parsed while loading, so a bad reply shows as a load error.
class FinancialReport {
  final ({int total, int stays, int nights, int accommodation, int extras})
  revenue;
  final ({int received, int refunded, int reversed, int net}) payments;
  final List<
    ({String method, int received, int refunded, int reversed, int net})
  >
  byMethod;
  final ({int count, int amount}) checkedOut;
  final ({int count, int amount}) inHouse;
  final ({int count, int amount}) upcoming;
  final ({int count, int amount}) refundsDue;
  final List<({String date, int revenue, int net})> days;

  FinancialReport._(
    this.revenue,
    this.payments,
    this.byMethod,
    this.checkedOut,
    this.inHouse,
    this.upcoming,
    this.refundsDue,
    this.days,
  );

  factory FinancialReport.fromJson(Map<String, dynamic> j) {
    final revenue = j['revenue'] as Map<String, dynamic>;
    final payments = j['payments'] as Map<String, dynamic>;
    final balances = j['balances'] as Map<String, dynamic>;
    ({int count, int amount}) bucket(String key) {
      final b = balances[key] as Map<String, dynamic>;
      return (count: b['reservations'] as int, amount: b['amountMinor'] as int);
    }

    return FinancialReport._(
      (
        total: revenue['totalMinor'] as int,
        stays: revenue['stays'] as int,
        nights: revenue['nights'] as int,
        accommodation:
            (revenue['accommodationMinor'] as int?) ??
            revenue['totalMinor'] as int,
        extras: (revenue['extrasMinor'] as int?) ?? 0,
      ),
      (
        received: payments['receivedMinor'] as int,
        refunded: payments['refundedMinor'] as int,
        reversed: payments['reversedMinor'] as int,
        net: payments['netMinor'] as int,
      ),
      [
        for (final m
            in (payments['byMethod'] as List).cast<Map<String, dynamic>>())
          (
            method: m['method'] as String,
            received: m['receivedMinor'] as int,
            refunded: m['refundedMinor'] as int,
            reversed: m['reversedMinor'] as int,
            net: m['netMinor'] as int,
          ),
      ],
      bucket('checkedOut'),
      bucket('inHouse'),
      bucket('upcoming'),
      bucket('refundsDue'),
      [
        for (final d in (j['days'] as List).cast<Map<String, dynamic>>())
          (
            date: d['date'] as String,
            revenue: d['revenueMinor'] as int,
            net: d['netPaymentsMinor'] as int,
          ),
      ],
    );
  }
}

Future<FinancialReport> loadFinancialReport(
  ApiClient api,
  DateSpan range,
) async => FinancialReport.fromJson(
  await api.getObject(
    '/api/reports/financial?from=${isoDate(range.from)}&to=${isoDate(range.to)}',
  ),
);

String moneyText(HotelSettings s, int minor) =>
    '${formatAmount(minor, s.currencyDecimals)} ${s.currencyCode}';

/// Revenue, payments and balances, each in its own card so they are not read as one thing.
class FinanceSummary extends StatelessWidget {
  final FinancialReport report;
  final HotelSettings settings;
  const FinanceSummary({
    super.key,
    required this.report,
    required this.settings,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);

    Widget line(String label, int minor, {Color? color}) => LedgerLine(
      label: label,
      value: moneyText(settings, minor),
      valueColor: color,
    );

    Widget card(String title, String note, List<Widget> children) => Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              note,
              style: const TextStyle(color: Brand.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );

    Widget owed(String label, ({int count, int amount}) b) =>
        line('$label · ${l.reservationsCount(b.count)}', b.amount);

    return EvenGrid(
      columns: (width) => width >= 960 ? 3 : 1,
      children: [
        card(l.revenueTitle, l.revenueNote, [
          Text(
            moneyText(settings, report.revenue.total),
            key: const Key('revenueTotal'),
            textDirection: TextDirection.ltr,
            textAlign: Directionality.of(context) == TextDirection.rtl
                ? TextAlign.right
                : TextAlign.left,
            style: Brand.display(context, size: 36),
          ),
          const SizedBox(height: 8),
          Text(
            l.revenueDetail(report.revenue.stays, report.revenue.nights),
            style: const TextStyle(color: Brand.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 8),
          line(l.accommodation, report.revenue.accommodation),
          line(l.extras, report.revenue.extras),
        ]),
        card(l.paymentsTitle, l.paymentsNote, [
          line(l.received, report.payments.received, color: Brand.sageText),
          line(l.refunded, report.payments.refunded, color: Brand.clayText),
          line(l.reversed, report.payments.reversed, color: Brand.clayText),
          const Divider(color: Brand.ink),
          Row(
            children: [
              Expanded(child: Text(l.netPayments)),
              const SizedBox(width: 8),
              Text(
                moneyText(settings, report.payments.net),
                textDirection: TextDirection.ltr,
                style: Brand.display(
                  context,
                  size: 20,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ]),
        card(l.balancesTitle, l.balancesNote, [
          owed(l.owedCheckedOut, report.checkedOut),
          owed(l.owedInHouse, report.inHouse),
          owed(l.unpaidUpcoming, report.upcoming),
          const Divider(),
          owed(l.refundsDueTotal, report.refundsDue),
        ]),
      ],
    );
  }
}
