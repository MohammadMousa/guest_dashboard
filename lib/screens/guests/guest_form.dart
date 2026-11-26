import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../state/auth_state.dart';
import '../../utils/money.dart';
import '../../widgets/common.dart';

class GuestForm extends StatefulWidget {
  /// The full profile when editing; null when adding.
  final Map<String, dynamic>? guest;

  /// Called with the profile as the server saved it.
  final void Function(Map<String, dynamic> saved)? onSaved;
  const GuestForm({super.key, this.guest, this.onSaved});

  @override
  State<GuestForm> createState() => _GuestFormState();
}

class _GuestFormState extends State<GuestForm> {
  TextEditingController _controller(String key) =>
      TextEditingController(text: widget.guest?[key] as String?);

  late final _name = _controller('fullName');
  late final _phone = _controller('phone');
  late final _email = _controller('email');
  late final _nationality = _controller('nationality');
  late final _idNumber = _controller('identificationNumber');
  late final _notes = _controller('notes');
  late String _idType = widget.guest?['identificationType'] as String? ?? '';

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _nationality, _idNumber, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final api = context.read<AuthState>().api;
    final body = {
      'fullName': _name.text.trim(),
      'phone': _phone.text.trim(),
      'email': _email.text.trim(),
      'nationality': _nationality.text.trim().isEmpty
          ? null
          : _nationality.text.trim(),
      'identificationType': _idType.isEmpty ? null : _idType,
      'identificationNumber': _idNumber.text.trim(),
      'notes': _notes.text.trim(),
      if (widget.guest != null) 'version': widget.guest!['version'],
    };
    final saved = widget.guest == null
        ? await api.post('/api/guests', body)
        : await api.put('/api/guests/${widget.guest!['id']}', body);
    widget.onSaved?.call(saved as Map<String, dynamic>);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FormDialog(
      title: widget.guest == null ? l.addGuest : l.editGuest,
      onSave: _save,
      fields: (_) => [
        TextFormField(
          key: const Key('guestName'),
          controller: _name,
          maxLength: 150,
          decoration: InputDecoration(labelText: l.fullName, counterText: ''),
          validator: (v) => (v ?? '').trim().isEmpty ? l.required : null,
        ),
        TextFormField(
          key: const Key('guestPhone'),
          controller: _phone,
          maxLength: 30,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(labelText: l.phone, counterText: ''),
          validator: (v) =>
              toWesternDigits(v ?? '').replaceAll(RegExp(r'\D'), '').length < 5
              ? l.invalidPhone
              : null,
        ),
        TextFormField(
          controller: _email,
          maxLength: 200,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: l.optional(l.email),
            counterText: '',
          ),
          validator: (v) {
            final text = (v ?? '').trim();
            return text.isEmpty || RegExp(r'^[^@\s]+@[^@\s]+$').hasMatch(text)
                ? null
                : l.invalidEmail;
          },
        ),
        TextFormField(
          controller: _nationality,
          maxLength: 2,
          textDirection: TextDirection.ltr,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: l.optional(l.nationality),
            counterText: '',
          ),
          validator: (v) {
            final text = (v ?? '').trim();
            return text.isEmpty || RegExp(r'^[A-Za-z]{2}$').hasMatch(text)
                ? null
                : l.invalidCountry;
          },
        ),
        DropdownButtonFormField<String>(
          initialValue: _idType,
          decoration: InputDecoration(labelText: l.optional(l.idType)),
          items: [
            DropdownMenuItem(value: '', child: Text(l.none)),
            DropdownMenuItem(value: 'NATIONAL_ID', child: Text(l.idNational)),
            DropdownMenuItem(
              value: 'RESIDENCE_PERMIT',
              child: Text(l.idResidence),
            ),
            DropdownMenuItem(value: 'PASSPORT', child: Text(l.idPassport)),
            DropdownMenuItem(value: 'OTHER', child: Text(l.idOther)),
          ],
          onChanged: (v) => _idType = v ?? '',
        ),
        TextFormField(
          controller: _idNumber,
          maxLength: 50,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(
            labelText: l.optional(l.idNumber),
            counterText: '',
          ),
        ),
        TextFormField(
          controller: _notes,
          maxLength: 1000,
          maxLines: 3,
          decoration: InputDecoration(labelText: l.optional(l.notes)),
        ),
      ],
    );
  }
}
