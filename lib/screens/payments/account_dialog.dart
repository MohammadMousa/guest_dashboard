import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../utils/dates.dart';
import '../../utils/error_text.dart';
import '../../utils/money.dart';
import '../../widgets/common.dart';
import 'payment_forms.dart';
import 'payment_labels.dart';
import 'payment_link_card.dart';

/// One reservation's money: what is owed, what was paid, and any open payment link.
class AccountDialog extends StatefulWidget {
  final int reservationId;
  final String reservationNumber;
  const AccountDialog({
    super.key,
    required this.reservationId,
    required this.reservationNumber,
  });

  @override
  State<AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<AccountDialog> {
  /// While a link is open, the screen asks the server this often whether it has been paid.
  static const _poll = Duration(seconds: 3);

  Map<String, dynamic>? _account;
  HotelSettings? _settings;
  List<Map<String, dynamic>> _gateways = const [];
  Object? _error;
  Timer? _timer;
  int _request = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    _timer?.cancel();
    final request = ++_request;
    final api = context.read<AuthState>().api;
    try {
      final settings =
          _settings ??
          HotelSettings.fromJson(await api.getObject('/api/settings'));
      final account = await api.getObject(
        '/api/reservations/${widget.reservationId}/payments',
      );
      final gateways = await api.getList('/api/payment-gateways');
      if (!mounted || request != _request) return;
      setState(() {
        _settings = settings;
        _account = account;
        _gateways = gateways;
        _error = null;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() => _error = e);
    }
    if (mounted && request == _request && _openLink != null) {
      _timer = Timer(_poll, _load);
    }
  }

  List<Map<String, dynamic>> get _links =>
      ((_account?['links'] as List?) ?? const []).cast<Map<String, dynamic>>();

  Map<String, dynamic>? get _openLink => _links
      .where((x) => x['status'] == 'PENDING' || x['status'] == 'CREATING')
      .firstOrNull;

  String _money(int minor) =>
      '${formatAmount(minor, _settings!.currencyDecimals)} ${_settings!.currencyCode}';

  Future<void> _show(Widget form) async {
    // No polling behind a form.
    _timer?.cancel();
    final saved = await showDialog<Object>(
      context: context,
      barrierDismissible: false,
      builder: (_) => form,
    );
    if (!mounted) return;
    if (saved != null) showMessage(context, AppLocalizations.of(context).saved);
    await _load();
  }

  Future<void> _linkAction(String path) async {
    if (_busy) return;
    final l = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await context.read<AuthState>().api.post(path, const <String, Object>{});
    } catch (e) {
      if (mounted) showMessage(context, errorText(l, e));
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await _load();
  }

  Future<void> _cancelLink(Map<String, dynamic> link) async {
    final l = AppLocalizations.of(context);
    final question = link['provider'] == 'MYFATOORAH'
        ? '${l.cancelLinkQuestion}\n\n${l.cancelLinkMyFatoorah}'
        : l.cancelLinkQuestion;
    if (!await confirm(context, question) || !mounted) return;
    await _linkAction('/api/payment-links/${link['id']}/cancel');
  }

  Widget _figure(String label, int minor, {bool strong = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          _money(minor),
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: strong ? 18 : null,
          ),
        ),
      ],
    ),
  );

  /// Warnings about links that are no longer open but still matter.
  List<Widget> _notices(AppLocalizations l) {
    final notices = <(String, bool)>[
      for (final x in _links)
        if (x['status'] == 'NEEDS_REVIEW')
          (
            l.needsReview(
              providerText(x['provider'] as String),
              keepLtr(_money(x['amountMinor'] as int)),
            ),
            true,
          )
        else if (x['stillPayable'] == true)
          (
            l.stillPayable(
              providerText(x['provider'] as String),
              keepLtr(_money(x['amountMinor'] as int)),
            ),
            false,
          ),
      if (_links.isNotEmpty && _links.first['status'] == 'FAILED')
        (l.linkFailed(providerText(_links.first['provider'] as String)), false),
    ];
    return [
      for (final (text, serious) in notices)
        Card(
          color: serious
              ? Theme.of(context).colorScheme.errorContainer
              : Theme.of(context).colorScheme.secondaryContainer,
          child: Padding(padding: const EdgeInsets.all(12), child: Text(text)),
        ),
    ];
  }

  Widget _paymentTile(
    AppLocalizations l,
    Map<String, dynamic> p,
    bool canCorrect,
  ) {
    final online = p['source'] != 'MANUAL';
    final details = [
      '${methodText(l, p['method'] as String)}${online ? ' · ${providerText(p['source'] as String)}' : ''}',
      keepLtr(p['paymentDate'] as String),
      l.recordedBy(p['recordedBy'] as String),
      if (p['reference'] != null) keepLtr(p['reference'] as String),
      if (p['notes'] != null) p['notes'] as String,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                paymentTypeText(l, p['type'] as String),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              _money(p['amountMinor'] as int),
              textDirection: TextDirection.ltr,
            ),
          ],
        ),
        Text(details, style: Theme.of(context).textTheme.bodySmall),
        if (canCorrect &&
            (p['reversible'] == true || (p['refundableMinor'] as int) > 0))
          Wrap(
            spacing: 8,
            children: [
              if (p['reversible'] == true)
                TextButton(
                  onPressed: () =>
                      _show(ReversalForm(payment: p, settings: _settings!)),
                  child: Text(l.reverse),
                ),
              if ((p['refundableMinor'] as int) > 0)
                TextButton(
                  onPressed: () =>
                      _show(RefundForm(payment: p, settings: _settings!)),
                  child: Text(l.refundAction),
                ),
            ],
          ),
        const Divider(),
      ],
    );
  }

  Widget _body(AppLocalizations l) {
    final account = _account!;
    final user = context.watch<AuthState>().user!;
    final canRecord = user.can('RECORD_PAYMENTS');
    final canCorrect = user.can('REVERSE_PAYMENTS');
    final balance = account['balanceMinor'] as int;
    final payments = (account['payments'] as List).cast<Map<String, dynamic>>();
    final open = _openLink;
    final available = _gateways.where((g) => g['available'] == true).toList();
    return ListView(
      children: [
        _figure(l.charge, account['chargeMinor'] as int),
        _figure(l.paid, account['paidMinor'] as int),
        _figure(
          balance < 0 ? l.refundDue : l.balanceDue,
          balance.abs(),
          strong: true,
        ),
        const SizedBox(height: 8),
        if (_error != null)
          Text(
            errorText(l, _error!),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ..._notices(l),
        if (open != null)
          PaymentLinkCard(
            link: open,
            amount: _money(open['amountMinor'] as int),
            onCheck: canRecord && !_busy
                ? () => _linkAction('/api/payment-links/${open['id']}/check')
                : null,
            onCancel: canRecord && !_busy ? () => _cancelLink(open) : null,
          )
        else if (canRecord && balance > 0) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                icon: const Icon(Icons.add_card),
                label: Text(l.recordPayment),
                onPressed: () => _show(
                  RecordPaymentForm(
                    reservationId: widget.reservationId,
                    balanceMinor: balance,
                    settings: _settings!,
                  ),
                ),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.qr_code),
                label: Text(l.payOnline),
                onPressed: available.isEmpty
                    ? null
                    : () => _show(
                        OnlinePaymentForm(
                          reservationId: widget.reservationId,
                          balanceMinor: balance,
                          settings: _settings!,
                          gateways: available,
                        ),
                      ),
              ),
            ],
          ),
          if (available.isEmpty)
            Text(l.noGateway, style: Theme.of(context).textTheme.bodySmall),
        ],
        const SizedBox(height: 12),
        if (payments.isEmpty) Text(l.noPayments),
        for (final p in payments) _paymentTile(l, p, canCorrect),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.paymentsFor(keepLtr(widget.reservationNumber))),
      content: SizedBox(
        width: 480,
        height: 560,
        child: _account == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(errorText(l, _error!)),
                          const SizedBox(height: 12),
                          FilledButton(onPressed: _load, child: Text(l.retry)),
                        ],
                      ),
              )
            : _body(l),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.close),
        ),
      ],
    );
  }
}
