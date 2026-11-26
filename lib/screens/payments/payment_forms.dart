import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../utils/dates.dart';
import '../../utils/money.dart';
import '../../widgets/common.dart';
import '../../widgets/date_field.dart';
import 'payment_labels.dart';

/// An amount from above zero up to [maxMinor].
class _AmountField extends StatelessWidget {
  final TextEditingController controller;
  final HotelSettings settings;
  final int maxMinor;
  const _AmountField(this.controller, this.settings, this.maxMinor);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return TextFormField(
      key: const Key('amount'),
      controller: controller,
      textDirection: TextDirection.ltr,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: '${l.amount} (${settings.currencyCode})',
      ),
      validator: (v) {
        final minor = parseAmount(v ?? '', settings.currencyDecimals);
        if (minor == null) return l.invalidAmount;
        if (minor == 0) return l.amountAboveZero;
        return minor > maxMinor
            ? l.amountTooHigh(formatAmount(maxMinor, settings.currencyDecimals))
            : null;
      },
    );
  }
}

Widget _methodField(
  AppLocalizations l,
  String value,
  ValueChanged<String> onChanged,
) => DropdownButtonFormField<String>(
  initialValue: value,
  decoration: InputDecoration(labelText: l.paymentMethod),
  items: [
    for (final m in paymentMethods)
      DropdownMenuItem(value: m, child: Text(methodText(l, m))),
  ],
  onChanged: (v) => onChanged(v!),
);

class RecordPaymentForm extends StatefulWidget {
  final int reservationId;
  final int balanceMinor;
  final HotelSettings settings;
  const RecordPaymentForm({
    super.key,
    required this.reservationId,
    required this.balanceMinor,
    required this.settings,
  });

  @override
  State<RecordPaymentForm> createState() => _RecordPaymentFormState();
}

class _RecordPaymentFormState extends State<RecordPaymentForm> {
  late final _amount = TextEditingController(
    text: formatAmount(widget.balanceMinor, widget.settings.currencyDecimals),
  );
  final _reference = TextEditingController();
  final _notes = TextEditingController();
  final _requestKey = newRequestKey();
  String _method = 'CASH';
  late DateTime _date = widget.settings.today;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _notes.dispose();
    super.dispose();
  }

  int get _minor =>
      parseAmount(_amount.text, widget.settings.currencyDecimals)!;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = widget.settings;
    return FormDialog(
      title: l.recordPayment,
      saveLabel: l.recordPayment,
      beforeSave: () => confirm(
        context,
        l.confirmPayment(
          keepLtr(
            '${formatAmount(_minor, s.currencyDecimals)} ${s.currencyCode}',
          ),
          methodText(l, _method),
        ),
      ),
      onSave: () => context
          .read<AuthState>()
          .api
          .post('/api/reservations/${widget.reservationId}/payments', {
            'amountMinor': _minor,
            'currencyCode': s.currencyCode,
            'method': _method,
            'paymentDate': isoDate(_date),
            'reference': _reference.text.trim(),
            'notes': _notes.text.trim(),
            'requestKey': _requestKey,
          }),
      fields: (_) => [
        _AmountField(_amount, s, widget.balanceMinor),
        _methodField(l, _method, (v) => _method = v),
        DateField(
          label: l.paymentDate,
          value: _date,
          first: addDays(s.today, -365),
          last: s.today,
          onChanged: (d) => setState(() => _date = d),
        ),
        TextFormField(
          controller: _reference,
          maxLength: 100,
          decoration: InputDecoration(
            labelText: l.optional(l.paymentReference),
            counterText: '',
          ),
        ),
        TextFormField(
          controller: _notes,
          maxLength: 500,
          decoration: InputDecoration(
            labelText: l.optional(l.notes),
            counterText: '',
          ),
        ),
      ],
    );
  }
}

class ReversalForm extends StatefulWidget {
  final Map<String, dynamic> payment;
  final HotelSettings settings;
  const ReversalForm({
    super.key,
    required this.payment,
    required this.settings,
  });

  @override
  State<ReversalForm> createState() => _ReversalFormState();
}

class _ReversalFormState extends State<ReversalForm> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = widget.settings;
    return FormDialog(
      title: l.reversePayment,
      saveLabel: l.reversePayment,
      onSave: () => context.read<AuthState>().api.post(
        '/api/payments/${widget.payment['id']}/reverse',
        {'reason': _reason.text.trim()},
      ),
      fields: (_) => [
        Text(
          l.reverseExplain(
            keepLtr(
              '${formatAmount(widget.payment['amountMinor'] as int, s.currencyDecimals)} ${s.currencyCode}',
            ),
          ),
        ),
        TextFormField(
          key: const Key('reason'),
          controller: _reason,
          maxLength: 500,
          decoration: InputDecoration(labelText: l.reason),
          validator: (v) => (v ?? '').trim().isEmpty ? l.required : null,
        ),
      ],
    );
  }
}

class RefundForm extends StatefulWidget {
  final Map<String, dynamic> payment;
  final HotelSettings settings;
  const RefundForm({super.key, required this.payment, required this.settings});

  @override
  State<RefundForm> createState() => _RefundFormState();
}

class _RefundFormState extends State<RefundForm> {
  int get _left => widget.payment['refundableMinor'] as int;
  bool get _online => widget.payment['source'] != 'MANUAL';

  late final _amount = TextEditingController(
    text: formatAmount(_left, widget.settings.currencyDecimals),
  );
  final _reference = TextEditingController();
  final _reason = TextEditingController();
  final _requestKey = newRequestKey();
  late String _method = widget.payment['method'] as String;
  bool _returned = false;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = widget.settings;
    return FormDialog(
      title: l.recordRefund,
      saveLabel: l.recordRefund,
      // Nothing can be saved until staff say the money has really gone back.
      canSave: _returned,
      onSave: () => context
          .read<AuthState>()
          .api
          .post('/api/payments/${widget.payment['id']}/refund', {
            'amountMinor': parseAmount(_amount.text, s.currencyDecimals),
            'currencyCode': s.currencyCode,
            'method': _method,
            'reference': _reference.text.trim(),
            'reason': _reason.text.trim(),
            'requestKey': _requestKey,
          }),
      fields: (_) => [
        Text(
          _online
              ? l.refundOnlineExplain(
                  providerText(widget.payment['source'] as String),
                )
              : l.refundExplain,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        _AmountField(_amount, s, _left),
        _methodField(l, _method, (v) => _method = v),
        TextFormField(
          key: const Key('refundReference'),
          controller: _reference,
          maxLength: 100,
          decoration: InputDecoration(
            labelText: _online
                ? l.paymentReference
                : l.optional(l.paymentReference),
            counterText: '',
          ),
          validator: (v) =>
              _online && (v ?? '').trim().isEmpty ? l.required : null,
        ),
        TextFormField(
          key: const Key('reason'),
          controller: _reason,
          maxLength: 500,
          decoration: InputDecoration(labelText: l.reason, counterText: ''),
          validator: (v) => (v ?? '').trim().isEmpty ? l.required : null,
        ),
        CheckboxListTile(
          value: _returned,
          onChanged: (v) => setState(() => _returned = v ?? false),
          title: Text(l.refundDone),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        ),
      ],
    );
  }
}

class OnlinePaymentForm extends StatefulWidget {
  final int reservationId;
  final int balanceMinor;
  final HotelSettings settings;

  /// Gateways that are available now; at least one.
  final List<Map<String, dynamic>> gateways;
  const OnlinePaymentForm({
    super.key,
    required this.reservationId,
    required this.balanceMinor,
    required this.settings,
    required this.gateways,
  });

  @override
  State<OnlinePaymentForm> createState() => _OnlinePaymentFormState();
}

class _OnlinePaymentFormState extends State<OnlinePaymentForm> {
  late final _amount = TextEditingController(
    text: formatAmount(widget.balanceMinor, widget.settings.currencyDecimals),
  );
  late String _provider = widget.gateways.first['provider'] as String;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = widget.settings;
    final live = widget.gateways.any((g) => g['liveMode'] == true);
    return FormDialog(
      title: l.payOnline,
      saveLabel: l.createLink,
      onSave: () => context
          .read<AuthState>()
          .api
          .post('/api/reservations/${widget.reservationId}/payment-links', {
            'provider': _provider,
            'amountMinor': parseAmount(_amount.text, s.currencyDecimals),
            'currencyCode': s.currencyCode,
          }),
      fields: (context) => [
        Text(
          live ? l.liveMode : l.testMode,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        DropdownButtonFormField<String>(
          initialValue: _provider,
          decoration: InputDecoration(labelText: l.onlineProvider),
          items: [
            for (final g in widget.gateways)
              DropdownMenuItem(
                value: g['provider'] as String,
                child: Text(providerText(g['provider'] as String)),
              ),
          ],
          onChanged: (v) => _provider = v!,
        ),
        _AmountField(_amount, s, widget.balanceMinor),
      ],
    );
  }
}
