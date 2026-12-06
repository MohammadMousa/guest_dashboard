import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../utils/dates.dart';
import '../../utils/error_text.dart';
import '../../utils/money.dart';
import '../../widgets/common.dart';
import '../../widgets/date_field.dart';

/// Each dialog returns the message to show once it has saved.

class CheckInDialog extends StatelessWidget {
  final Reservation reservation;
  final DateTime today;
  const CheckInDialog({
    super.key,
    required this.reservation,
    required this.today,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final r = reservation;
    return FormDialog(
      title: l.checkInAction,
      saveLabel: l.checkInAction,
      result: () => l.checkedInDone(r.guestName, r.roomNumber),
      onSave: () => context.read<AuthState>().api.post(
        '/api/reservations/${r.id}/check-in',
        {'version': r.version},
      ),
      fields: (_) => [
        Text(l.checkInQuestion(r.guestName, r.roomNumber)),
        if (r.checkIn.isBefore(today))
          Text(l.lateArrivalNote(isoDate(r.checkIn))),
      ],
    );
  }
}

class ExtendDialog extends StatefulWidget {
  final Reservation reservation;
  final HotelSettings settings;
  const ExtendDialog({
    super.key,
    required this.reservation,
    required this.settings,
  });

  @override
  State<ExtendDialog> createState() => _ExtendDialogState();
}

class _ExtendDialogState extends State<ExtendDialog> {
  DateTime? _checkOut;

  /// The day after the current check-out, but never a past date.
  late final DateTime _earliest = () {
    final next = addDays(widget.reservation.checkOut, 1);
    return next.isBefore(widget.settings.today) ? widget.settings.today : next;
  }();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final r = widget.reservation;
    final s = widget.settings;
    String money(int minor) =>
        '${formatAmount(minor, s.currencyDecimals)} ${s.currencyCode}';
    return FormDialog(
      title: l.extendStay,
      saveLabel: l.extendStay,
      canSave: _checkOut != null,
      result: () => l.extendedDone(isoDate(_checkOut!)),
      onSave: () => context.read<AuthState>().api.post(
        '/api/reservations/${r.id}/extend',
        {'checkOut': isoDate(_checkOut!), 'version': r.version},
      ),
      fields: (_) => [
        Text('${l.checkOut}: ${isoDate(r.checkOut)}'),
        DateField(
          key: const Key('newCheckOut'),
          label: l.newCheckOut,
          value: _checkOut,
          first: _earliest,
          last: addDays(r.checkIn, 365),
          onChanged: (d) => setState(() => _checkOut = d),
        ),
        Text(l.extendNote(money(r.nightlyRateMinor))),
        if (_checkOut != null)
          Text(
            l.newTotal(
              money(nightsBetween(r.checkIn, _checkOut!) * r.nightlyRateMinor),
            ),
            style: Theme.of(context).textTheme.titleMedium,
          ),
      ],
    );
  }
}

/// Shows the charge the server calculated, and sends that same amount back when confirmed.
class CheckOutDialog extends StatefulWidget {
  final int reservationId;
  final HotelSettings settings;
  const CheckOutDialog({
    super.key,
    required this.reservationId,
    required this.settings,
  });

  @override
  State<CheckOutDialog> createState() => _CheckOutDialogState();
}

class _CheckOutDialogState extends State<CheckOutDialog> {
  Map<String, dynamic>? _quote;
  Object? _loadError;
  String _roomNumber = '';

  /// Staff must tick this before a guest leaves still owing money.
  bool _acceptBalance = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _quote = null;
      _loadError = null;
      _acceptBalance = false;
    });
    final api = context.read<AuthState>().api;
    try {
      final reservation = await api.getObject(
        '/api/reservations/${widget.reservationId}',
      );
      final quote = await api.getObject(
        '/api/reservations/${widget.reservationId}/check-out',
      );
      if (!mounted) return;
      setState(() {
        _roomNumber = reservation['roomNumber'] as String;
        _quote = quote;
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  Future<void> _save() async {
    final quote = _quote!;
    try {
      await context
          .read<AuthState>()
          .api
          .post('/api/reservations/${widget.reservationId}/check-out', {
            'expectedTotalMinor': quote['finalTotalMinor'],
            'expectedBalanceMinor': quote['balanceMinor'],
            'version': quote['version'],
          });
    } catch (e) {
      // Show the new figures before staff can confirm again.
      if (const {'CHARGE_CHANGED', 'STALE_DATA'}.contains(errorCode(e)) &&
          mounted) {
        await _load();
      }
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = widget.settings;
    final quote = _quote;
    String money(int minor) =>
        '${formatAmount(minor, s.currencyDecimals)} ${s.currencyCode}';
    Widget row(String label, String value) => Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          value,
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    );
    return FormDialog(
      title: l.checkOutAction,
      saveLabel: l.confirmCheckOut,
      canSave:
          quote != null &&
          ((quote['balanceMinor'] as int) <= 0 || _acceptBalance),
      result: () => l.checkedOutDone(_roomNumber),
      onSave: _save,
      fields: (context) {
        if (_loadError != null) {
          return [
            Text(errorText(l, _loadError!)),
            TextButton(onPressed: _load, child: Text(l.retry)),
          ];
        }
        if (quote == null) return [const LinearProgressIndicator()];
        return [
          row(l.bookedNights, '${quote['bookedNights']}'),
          row(l.chargedNights, '${quote['chargedNights']}'),
          row(l.agreedRate, money(quote['nightlyRateMinor'] as int)),
          const Divider(),
          row(l.finalCharge, money(quote['finalTotalMinor'] as int)),
          if (((quote['extrasMinor'] as int?) ?? 0) > 0)
            row(l.extras, money(quote['extrasMinor'] as int)),
          if (quote['early'] == true) Text(l.earlyNote),
          if (quote['overdue'] == true)
            Text(
              l.overdueNote,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          const Divider(),
          row(l.paidSoFar, money(quote['paidMinor'] as int)),
          if ((quote['balanceMinor'] as int) >= 0)
            row(l.balanceDue, money(quote['balanceMinor'] as int)),
          if ((quote['balanceMinor'] as int) < 0)
            Text(
              l.checkOutRefund(keepLtr(money(-(quote['balanceMinor'] as int)))),
            ),
          if ((quote['balanceMinor'] as int) > 0)
            CheckboxListTile(
              value: _acceptBalance,
              onChanged: (v) => setState(() => _acceptBalance = v ?? false),
              title: Text(
                l.acceptBalance(keepLtr(money(quote['balanceMinor'] as int))),
              ),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
        ];
      },
    );
  }
}
