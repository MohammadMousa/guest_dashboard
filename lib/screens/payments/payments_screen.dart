import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../utils/dates.dart';
import '../../utils/money.dart';
import '../../widgets/common.dart';
import '../../widgets/date_field.dart';
import 'account_dialog.dart';
import 'payment_labels.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  final _loader =
      GlobalKey<LoaderState<(Map<String, dynamic>, HotelSettings)>>();
  DateTime? _from;
  DateTime? _to;
  String _method = '';
  int _page = 0;

  Future<(Map<String, dynamic>, HotelSettings)> _load() async {
    final api = context.read<AuthState>().api;
    final query = Uri(
      queryParameters: {
        if (_from != null) 'from': isoDate(_from!),
        if (_to != null) 'to': isoDate(_to!),
        if (_method.isNotEmpty) 'method': _method,
        'page': '$_page',
      },
    ).query;
    final results = await Future.wait([
      api.getObject('/api/payments?$query'),
      api.getObject('/api/settings'),
    ]);
    return (results[0], HotelSettings.fromJson(results[1]));
  }

  void _filter(VoidCallback change) {
    setState(change);
    _page = 0;
    _loader.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // Bounds only for the calendars; the hotel's "today" decides what a payment's date may be.
    final latest = addDays(
      DateTime.utc(
        DateTime.now().year,
        DateTime.now().month,
        DateTime.now().day,
      ),
      1,
    );
    final earliest = addDays(latest, -365 * 5);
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
                DateField(
                  label: l.dateFrom,
                  value: _from,
                  first: earliest,
                  last: _to ?? latest,
                  onChanged: (d) => _filter(() => _from = d),
                ),
                DateField(
                  label: l.dateTo,
                  value: _to,
                  first: _from ?? earliest,
                  last: latest,
                  onChanged: (d) => _filter(() => _to = d),
                ),
                if (_from != null || _to != null)
                  TextButton(
                    onPressed: () => _filter(() {
                      _from = null;
                      _to = null;
                    }),
                    child: Text(l.clearDates),
                  ),
                DropdownMenu<String>(
                  width: 220,
                  label: Text(l.paymentMethod),
                  initialSelection: _method,
                  onSelected: (v) => _filter(() => _method = v ?? ''),
                  dropdownMenuEntries: [
                    DropdownMenuEntry(value: '', label: l.all),
                    for (final m in paymentMethods)
                      DropdownMenuEntry(value: m, label: methodText(l, m)),
                  ],
                ),
                IconButton(
                  tooltip: l.reload,
                  onPressed: () => _loader.currentState?.reload(),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Loader<(Map<String, dynamic>, HotelSettings)>(
            key: _loader,
            load: _load,
            builder: (context, data) {
              final (page, settings) = data;
              String money(int minor) =>
                  '${formatAmount(minor, settings.currencyDecimals)} ${settings.currencyCode}';
              final items = (page['items'] as List)
                  .cast<Map<String, dynamic>>();
              final total = page['total'] as int;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Chip(
                            label: Text(
                              l.totalReceived(
                                keepLtr(money(page['receivedMinor'] as int)),
                              ),
                            ),
                          ),
                          Chip(
                            label: Text(
                              l.totalRefunded(
                                keepLtr(money(page['refundedMinor'] as int)),
                              ),
                            ),
                          ),
                          Chip(
                            label: Text(
                              l.totalReversed(
                                keepLtr(money(page['reversedMinor'] as int)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: items.isEmpty
                        ? EmptyState(
                            icon: Icons.payments_outlined,
                            message: l.noPayments,
                          )
                        : ScrollingTable(
                            columns: [
                              for (final title in [
                                l.paymentDate,
                                l.reservationNumber,
                                l.guest,
                                l.entryType,
                                l.paymentMethod,
                                l.amount,
                              ])
                                DataColumn(label: Text(title)),
                            ],
                            rows: [
                              for (final p in items)
                                DataRow(
                                  onSelectChanged: (_) async {
                                    await showDialog<void>(
                                      context: context,
                                      builder: (_) => AccountDialog(
                                        reservationId:
                                            p['reservationId'] as int,
                                        reservationNumber:
                                            p['reservationNumber'] as String,
                                      ),
                                    );
                                    if (mounted) _loader.currentState?.reload();
                                  },
                                  cells: [
                                    DataCell(
                                      Text(
                                        p['paymentDate'] as String,
                                        textDirection: TextDirection.ltr,
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        p['reservationNumber'] as String,
                                        textDirection: TextDirection.ltr,
                                      ),
                                    ),
                                    DataCell(Text(p['guestName'] as String)),
                                    DataCell(
                                      Text(
                                        paymentTypeText(l, p['type'] as String),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        methodText(l, p['method'] as String),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        money(p['amountMinor'] as int),
                                        textDirection: TextDirection.ltr,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                  ),
                  if (total > 0)
                    Pager(
                      page: page['page'] as int,
                      size: page['size'] as int,
                      shown: items.length,
                      total: total,
                      onPage: (n) {
                        _page = n;
                        _loader.currentState?.reload();
                      },
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
