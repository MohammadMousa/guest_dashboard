import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../utils/money.dart';
import '../../widgets/common.dart';
import 'room_warnings.dart';

class RoomForm extends StatefulWidget {
  final Room? room;
  final List<RoomType> types;
  final HotelSettings settings;
  const RoomForm({
    super.key,
    this.room,
    required this.types,
    required this.settings,
  });

  @override
  State<RoomForm> createState() => _RoomFormState();
}

class _RoomFormState extends State<RoomForm> {
  late final _number = TextEditingController(text: widget.room?.roomNumber);
  late final _capacity = TextEditingController(
    text: '${widget.room?.capacity ?? 2}',
  );
  late final _price = TextEditingController(
    text: widget.room == null
        ? ''
        : formatAmount(
            widget.room!.defaultPriceMinor,
            widget.settings.currencyDecimals,
          ),
  );
  late final _description = TextEditingController(
    text: widget.room?.description,
  );
  late int? _typeId = widget.room?.roomTypeId;
  late bool _active = widget.room?.active ?? true;

  @override
  void dispose() {
    for (final c in [_number, _capacity, _price, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get _capacityValue =>
      int.tryParse(toWesternDigits(_capacity.text.trim()));

  Future<void> _save() {
    final api = context.read<AuthState>().api;
    final body = {
      'roomNumber': _number.text.trim(),
      'roomTypeId': _typeId,
      'capacity': _capacityValue,
      'defaultPriceMinor': parseAmount(
        _price.text,
        widget.settings.currencyDecimals,
      ),
      'currencyCode': widget.settings.currencyCode,
      'description': _description.text.trim(),
      if (widget.room != null) 'active': _active,
      if (widget.room != null) 'version': widget.room!.version,
    };
    return widget.room == null
        ? api.post('/api/rooms', body)
        : api.put('/api/rooms/${widget.room!.id}', body);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    return FormDialog(
      title: widget.room == null ? l.addRoom : l.editRoom,
      beforeSave: () async {
        if (widget.room?.active == true && !_active) {
          final question = await withAffectedBookings(
            context,
            widget.room!.id,
            l.confirmDeactivateRoom(widget.room!.roomNumber),
          );
          if (!context.mounted) return false;
          return confirm(context, question);
        }
        return true;
      },
      onSave: _save,
      fields: (_) => [
        TextFormField(
          key: const Key('roomNumber'),
          controller: _number,
          maxLength: 20,
          decoration: InputDecoration(labelText: l.roomNumber, counterText: ''),
          validator: (v) => (v ?? '').trim().isEmpty ? l.required : null,
        ),
        DropdownButtonFormField<int>(
          initialValue: _typeId,
          decoration: InputDecoration(labelText: l.roomType),
          items: [
            for (final t in widget.types)
              if (t.active || t.id == widget.room?.roomTypeId)
                DropdownMenuItem(
                  value: t.id,
                  child: Text(localName(language, t.nameEn, t.nameAr)),
                ),
          ],
          onChanged: (v) => _typeId = v,
          validator: (v) => v == null ? l.required : null,
        ),
        TextFormField(
          controller: _capacity,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: l.capacity),
          validator: (_) {
            final n = _capacityValue;
            return n == null || n < 1 || n > 50 ? l.capacityRange : null;
          },
        ),
        TextFormField(
          key: const Key('nightlyRate'),
          controller: _price,
          textDirection: TextDirection.ltr,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: '${l.nightlyRate} (${widget.settings.currencyCode})',
          ),
          validator: (v) =>
              parseAmount(v ?? '', widget.settings.currencyDecimals) == null
              ? l.invalidAmount
              : null,
        ),
        TextFormField(
          controller: _description,
          maxLength: 500,
          maxLines: 2,
          decoration: InputDecoration(labelText: l.optional(l.description)),
        ),
        if (widget.room != null)
          SwitchListTile(
            title: Text(l.active),
            value: _active,
            onChanged: (v) => setState(() => _active = v),
          ),
      ],
    );
  }
}
