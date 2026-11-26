import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../utils/error_text.dart';
import '../../widgets/common.dart';

/// Short lists of likely choices. The saved value is always offered too.
const _currencies = [
  'SAR',
  'AED',
  'KWD',
  'BHD',
  'QAR',
  'OMR',
  'JOD',
  'EGP',
  'USD',
  'EUR',
  'GBP',
];
const _timeZones = [
  'Asia/Riyadh',
  'Asia/Dubai',
  'Asia/Kuwait',
  'Asia/Bahrain',
  'Asia/Qatar',
  'Asia/Muscat',
  'Asia/Amman',
  'Asia/Beirut',
  'Asia/Baghdad',
  'Africa/Cairo',
  'Africa/Casablanca',
  'Europe/Istanbul',
  'Europe/London',
  'Europe/Paris',
  'UTC',
];

class HotelTab extends StatefulWidget {
  const HotelTab({super.key});

  @override
  State<HotelTab> createState() => _HotelTabState();
}

class _HotelTabState extends State<HotelTab> {
  final _loader = GlobalKey<LoaderState<HotelSettings>>();

  @override
  Widget build(BuildContext context) => Loader<HotelSettings>(
    key: _loader,
    load: () async => HotelSettings.fromJson(
      await context.read<AuthState>().api.getObject('/api/settings'),
    ),
    builder: (context, settings) => _SettingsForm(
      // A new version gets fresh fields.
      key: ValueKey(settings.version),
      settings: settings,
      onChanged: () => _loader.currentState?.reload(),
    ),
  );
}

class _SettingsForm extends StatefulWidget {
  final HotelSettings settings;
  final VoidCallback onChanged;
  const _SettingsForm({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  @override
  State<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends State<_SettingsForm> {
  final _form = GlobalKey<FormState>();
  late final _en = TextEditingController(text: widget.settings.hotelNameEn);
  late final _ar = TextEditingController(text: widget.settings.hotelNameAr);
  late String _currency = widget.settings.currencyCode;
  late String _zone = widget.settings.timeZone;
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _en.dispose();
    _ar.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final l = AppLocalizations.of(context);
    final old = widget.settings.currencyCode;
    if (_currency != old &&
        !await confirm(context, l.confirmCurrency(old, _currency))) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthState>().api.put('/api/settings', {
        'hotelNameEn': _en.text.trim(),
        'hotelNameAr': _ar.text.trim(),
        'currencyCode': _currency,
        'timeZone': _zone,
        'version': widget.settings.version,
      });
      if (!mounted) return;
      showMessage(context, l.saved);
      widget.onChanged();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _choice(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> onChanged,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final o in {value, ...options})
        DropdownMenuItem(
          value: o,
          child: Text(o, textDirection: TextDirection.ltr),
        ),
    ],
    onChanged: (v) => onChanged(v!),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                TextFormField(
                  controller: _en,
                  maxLength: 150,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: l.hotelNameEn,
                    counterText: '',
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? l.required : null,
                ),
                TextFormField(
                  controller: _ar,
                  maxLength: 150,
                  textDirection: TextDirection.rtl,
                  decoration: InputDecoration(
                    labelText: l.optional(l.hotelNameAr),
                    counterText: '',
                  ),
                ),
                _choice(
                  l.currency,
                  _currency,
                  _currencies,
                  (v) => _currency = v,
                ),
                _choice(l.timeZone, _zone, _timeZones, (v) => _zone = v),
                if (_error != null)
                  Text(
                    errorText(l, _error!),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                Row(
                  children: [
                    FilledButton(
                      onPressed: _busy ? null : _save,
                      child: Text(l.save),
                    ),
                    const SizedBox(width: 12),
                    TextButton(
                      onPressed: widget.onChanged,
                      child: Text(l.reload),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
