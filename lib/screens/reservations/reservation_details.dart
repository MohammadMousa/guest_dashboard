import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../utils/dates.dart';
import '../../utils/error_text.dart';
import '../../utils/money.dart';
import '../../widgets/common.dart';
import '../../widgets/badge.dart';
import '../additions/add_charge_dialog.dart';
import '../additions/charge_labels.dart';
import '../payments/account_dialog.dart';
import 'booking_screen.dart';
import 'desk_dialogs.dart';
import 'reservation_labels.dart';

class ReservationDetails extends StatefulWidget {
  final int id;
  const ReservationDetails({super.key, required this.id});

  @override
  State<ReservationDetails> createState() => _ReservationDetailsState();
}

class _ReservationDetailsState extends State<ReservationDetails> {
  final _loader = GlobalKey<LoaderState<(Reservation, HotelSettings)>>();
  Reservation? _loaded;
  HotelSettings? _settings;
  List<Charge> _charges = const [];

  Future<(Reservation, HotelSettings)> _load() async {
    final auth = context.read<AuthState>();
    final api = auth.api;
    final results = await Future.wait([
      api.getObject('/api/reservations/${widget.id}'),
      api.getObject('/api/settings'),
    ]);
    final reservation = Reservation.fromJson(results[0]);
    final settings = HotelSettings.fromJson(results[1]);
    final charges = auth.user!.can('ADD_CHARGES')
        ? (await api.getList(
            '/api/charges?reservationId=${widget.id}',
          )).map(Charge.fromJson).toList()
        : const <Charge>[];
    if (mounted) {
      setState(() {
        _loaded = reservation;
        _settings = settings;
        _charges = charges;
      });
    }
    return (reservation, settings);
  }

  Future<void> _approve(Reservation r) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<AuthState>().api.post(
        '/api/reservations/${r.id}/approve',
        {'version': r.version},
      );
      messenger.showSnackBar(
        SnackBar(content: Text(l.bookingApproved(r.number))),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
    }
    if (mounted) _loader.currentState?.reload();
  }

  Future<void> _addCharge(Reservation r, HotelSettings settings) => _desk(
    AddChargeDialog(
      reservationId: r.id,
      roomNumber: r.roomNumber,
      guestName: r.guestName,
      settings: settings,
    ),
  );

  Future<void> _void(Charge c) async {
    await showDialog<Object>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _VoidDialog(c),
    );
    if (mounted) _loader.currentState?.reload();
  }

  Future<void> _edit(Reservation r) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => BookingScreen(editing: r)),
    );
    if (mounted) _loader.currentState?.reload();
  }

  /// Runs a front-desk dialog, announces what it did, and reloads either way.
  Future<void> _desk(Widget dialog) async {
    final messenger = ScaffoldMessenger.of(context);
    final done = await showDialog<Object>(
      context: context,
      barrierDismissible: false,
      builder: (_) => dialog,
    );
    if (done is String) messenger.showSnackBar(SnackBar(content: Text(done)));
    if (mounted) _loader.currentState?.reload();
  }

  Future<void> _cancel(Reservation r) async {
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CancelDialog(r),
    );
    if (mounted) _loader.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final canManage = context.watch<AuthState>().user!.can(
      'MANAGE_RESERVATIONS',
    );
    final r = _loaded;
    final settings = _settings;
    final canDesk = context.watch<AuthState>().user!.can('CHECK_IN_OUT');
    return AlertDialog(
      title: Text(r == null ? l.reservation : '${l.reservation} ${r.number}'),
      content: SizedBox(
        width: 460,
        // Tall enough to show the bill additions too, but never taller than the window.
        height: (MediaQuery.sizeOf(context).height - 200).clamp(420.0, 700.0),
        child: Loader<(Reservation, HotelSettings)>(
          key: _loader,
          load: _load,
          builder: (context, data) {
            final (r, settings) = data;
            String money(int minor) =>
                '${formatAmount(minor, settings.currencyDecimals)} ${settings.currencyCode}';
            Widget row(String label, String value, {bool ltr = false}) =>
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 160, child: Text(label)),
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            value,
                            textDirection: ltr ? TextDirection.ltr : null,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
            return ListView(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ReservationBadge(r.status, awaiting: r.awaitingApproval),
                    if (r.source == 'ONLINE')
                      StatusBadge(
                        color: badgeBlue,
                        icon: Icons.language,
                        text: l.onlineBooking,
                      ),
                  ],
                ),
                if (r.awaitingApproval)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(l.approvalExplain),
                  ),
                const SizedBox(height: 8),
                row(l.guest, r.guestName),
                row(l.phone, r.guestPhone, ltr: true),
                row(l.room, r.roomNumber),
                row(l.checkIn, isoDate(r.checkIn), ltr: true),
                row(l.checkOut, isoDate(r.checkOut), ltr: true),
                row(l.nights, '${r.nights}'),
                row(l.agreedRate, money(r.nightlyRateMinor), ltr: true),
                row(
                  r.finalTotalMinor == null ? l.total : l.bookedTotal,
                  money(r.totalMinor),
                  ltr: true,
                ),
                if (r.finalTotalMinor != null) ...[
                  row(l.chargedNights, '${r.chargedNights}'),
                  row(l.finalCharge, money(r.finalTotalMinor!), ltr: true),
                ],
                if (r.extrasMinor > 0)
                  row(l.extras, money(r.extrasMinor), ltr: true),
                // Money, and the way to the payments themselves.
                if (context.read<AuthState>().user!.can('VIEW_PAYMENTS')) ...[
                  row(l.paid, money(r.paidMinor), ltr: true),
                  row(
                    r.balanceMinor < 0 ? l.refundDue : l.balanceDue,
                    money(r.balanceMinor.abs()),
                    ltr: true,
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.tonalIcon(
                      icon: const Icon(Icons.payments_outlined),
                      label: Text(l.openPayments),
                      onPressed: () async {
                        await showDialog<void>(
                          context: context,
                          builder: (_) => AccountDialog(
                            reservationId: r.id,
                            reservationNumber: r.number,
                          ),
                        );
                        if (mounted) _loader.currentState?.reload();
                      },
                    ),
                  ),
                ],
                if (r.checkedInAt != null)
                  row(
                    l.checkedInAt,
                    '${keepLtr(r.checkedInAt!)} · ${r.checkedInBy}',
                  ),
                if (r.checkedOutAt != null)
                  row(
                    l.checkedOutAt,
                    '${keepLtr(r.checkedOutAt!)} · ${r.checkedOutBy}',
                  ),
                if (r.status == 'RESERVED' && !r.canCheckInOn(settings.today))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      settings.today.isBefore(r.checkIn)
                          ? l.checkInTooEarly(isoDate(r.checkIn))
                          : l.checkInTooLate,
                    ),
                  ),
                if (_charges.isNotEmpty || r.status == 'CHECKED_IN') ...[
                  const Divider(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l.billAdditions,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      if (r.status == 'CHECKED_IN' &&
                          context.read<AuthState>().user!.can('ADD_CHARGES'))
                        TextButton.icon(
                          icon: const Icon(Icons.add),
                          label: Text(l.addCharge),
                          onPressed: () => _addCharge(r, settings),
                        ),
                    ],
                  ),
                  for (final c in _charges)
                    ChargeTile(
                      charge: c,
                      settings: settings,
                      onVoid:
                          r.status == 'CHECKED_IN' &&
                              context.read<AuthState>().user!.can(
                                'VOID_CHARGES',
                              )
                          ? () => _void(c)
                          : null,
                    ),
                  const Divider(height: 24),
                ],
                if (r.approvedBy != null) row(l.approvedBy, r.approvedBy!),
                if (r.notes != null) row(l.notes, r.notes!),
                row(l.createdBy, r.createdBy),
                if (r.cancelledBy != null) row(l.cancelledBy, r.cancelledBy!),
                if (r.cancelReason != null)
                  row(l.cancelReason, r.cancelReason!),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.close),
        ),
        if (canManage && r != null && r.awaitingApproval) ...[
          OutlinedButton(
            onPressed: () => _cancel(r),
            child: Text(l.rejectBooking),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.verified_outlined),
            onPressed: () => _approve(r),
            label: Text(l.approveBooking),
          ),
        ],
        if (canManage && r?.status == 'RESERVED' && !r!.awaitingApproval) ...[
          OutlinedButton(
            onPressed: () => _cancel(r),
            child: Text(l.cancelReservation),
          ),
          OutlinedButton(onPressed: () => _edit(r), child: Text(l.edit)),
        ],
        if (canDesk &&
            r?.status == 'RESERVED' &&
            !r!.awaitingApproval &&
            settings != null)
          FilledButton(
            onPressed: r.canCheckInOn(settings.today)
                ? () => _desk(
                    CheckInDialog(reservation: r, today: settings.today),
                  )
                : null,
            child: Text(l.checkInAction),
          ),
        if (r?.status == 'CHECKED_IN' && settings != null) ...[
          if (canManage)
            OutlinedButton(
              onPressed: () =>
                  _desk(ExtendDialog(reservation: r!, settings: settings)),
              child: Text(l.extendStay),
            ),
          if (canDesk)
            FilledButton(
              onPressed: () => _desk(
                CheckOutDialog(reservationId: r!.id, settings: settings),
              ),
              child: Text(l.checkOutAction),
            ),
        ],
      ],
    );
  }
}

class _CancelDialog extends StatefulWidget {
  final Reservation reservation;
  const _CancelDialog(this.reservation);

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final r = widget.reservation;
    return FormDialog(
      title: l.cancelReservation,
      saveLabel: l.cancelReservation,
      dismissLabel: l.keepReservation,
      onSave: () => context.read<AuthState>().api.post(
        '/api/reservations/${r.id}/cancel',
        {'reason': _reason.text.trim(), 'version': r.version},
      ),
      fields: (_) => [
        Text(l.cancelExplain(r.number)),
        TextFormField(
          key: const Key('cancelReason'),
          controller: _reason,
          maxLength: 500,
          decoration: InputDecoration(labelText: l.optional(l.cancelReason)),
        ),
      ],
    );
  }
}

class _VoidDialog extends StatefulWidget {
  final Charge charge;
  const _VoidDialog(this.charge);

  @override
  State<_VoidDialog> createState() => _VoidDialogState();
}

class _VoidDialogState extends State<_VoidDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FormDialog(
      title: l.voidChargeTitle,
      saveLabel: l.voidCharge,
      onSave: () => context.read<AuthState>().api.post(
        '/api/charges/${widget.charge.id}/void',
        {'reason': _reason.text.trim()},
      ),
      fields: (_) => [
        Text(widget.charge.description),
        TextFormField(
          controller: _reason,
          maxLength: 500,
          validator: (v) => (v ?? '').trim().isEmpty ? l.required : null,
          decoration: InputDecoration(labelText: l.voidReason),
        ),
      ],
    );
  }
}
