import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../theme/brand.dart';
import '../../utils/dates.dart';
import '../../utils/money.dart';
import '../../widgets/common.dart';
import '../payments/payment_labels.dart';
import 'charge_labels.dart';

/// Adds one item to a staying guest's bill. Returns a confirmation text when saved.
class AddChargeDialog extends StatefulWidget {
  final int reservationId;
  final String roomNumber;
  final String guestName;
  final HotelSettings settings;
  const AddChargeDialog({
    super.key,
    required this.reservationId,
    required this.roomNumber,
    required this.guestName,
    required this.settings,
  });

  @override
  State<AddChargeDialog> createState() => _AddChargeDialogState();
}

class _AddChargeDialogState extends State<AddChargeDialog> {
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _requestKey = newRequestKey();
  String _category = 'ROOM_SERVICE';
  int _quantity = 1;

  @override
  void dispose() {
    _description.dispose();
    _price.dispose();
    super.dispose();
  }

  int? get _unitMinor =>
      parseAmount(_price.text, widget.settings.currencyDecimals);

  void _pick(ChargePreset preset, AppLocalizations l) => setState(() {
    _category = preset.category;
    _description.text = preset.name(l);
    _price.text = formatAmount(
      preset.price * _unit,
      widget.settings.currencyDecimals,
    );
  });

  int get _unit {
    var unit = 1;
    for (var i = 0; i < widget.settings.currencyDecimals; i++) {
      unit *= 10;
    }
    return unit;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = widget.settings;
    final unit = _unitMinor;
    final total = unit == null ? null : unit * _quantity;
    return FormDialog(
      title:
          '${l.addCharge} · ${l.addChargeTo(widget.roomNumber, widget.guestName)}',
      saveLabel: l.addCharge,
      result: () => l.chargeAdded(widget.roomNumber),
      onSave: () => context
          .read<AuthState>()
          .api
          .post('/api/reservations/${widget.reservationId}/charges', {
            'category': _category,
            'description': _description.text.trim(),
            'quantity': _quantity,
            'unitPriceMinor': _unitMinor,
            'currencyCode': s.currencyCode,
            'requestKey': _requestKey,
          }),
      fields: (_) => [
        Text(l.chargeCategory, style: Brand.overline(context)),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in chargeCategories)
              ChoiceChip(
                avatar: Icon(chargeCategoryIcon(c), size: 18),
                label: Text(chargeCategoryText(l, c)),
                selected: _category == c,
                onSelected: (_) => setState(() => _category = c),
              ),
          ],
        ),
        Text(l.quickPicks, style: Brand.overline(context)),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in chargePresets.where((p) => p.category == _category))
              ActionChip(
                label: Text('${p.name(l)} · ${p.price}'),
                onPressed: () => _pick(p, l),
              ),
          ],
        ),
        TextFormField(
          key: const Key('chargeDescription'),
          controller: _description,
          maxLength: 200,
          validator: (v) => (v ?? '').trim().isEmpty ? l.required : null,
          decoration: InputDecoration(
            labelText: l.chargeDescription,
            counterText: '',
          ),
        ),
        TextFormField(
          key: const Key('chargePrice'),
          controller: _price,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          validator: (v) => (_unitMinor ?? 0) <= 0 ? l.required : null,
          decoration: InputDecoration(
            labelText: l.chargeUnitPrice,
            suffixText: s.currencyCode,
          ),
        ),
        Row(
          children: [
            Expanded(child: Text(l.chargeQuantity)),
            IconButton(
              onPressed: _quantity > 1
                  ? () => setState(() => _quantity--)
                  : null,
              icon: const Icon(Icons.remove_circle_outline),
            ),
            Text(
              '$_quantity',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            ),
            IconButton(
              onPressed: _quantity < 999
                  ? () => setState(() => _quantity++)
                  : null,
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
        if (total != null && total > 0)
          Text(
            l.chargeTotal(keepLtr(moneyText(total, s))),
            style: Brand.display(context, size: 20, color: Brand.brassText),
          ),
      ],
    );
  }
}
