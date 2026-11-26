import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../utils/dates.dart';

/// Shows the date as year-month-day and opens a calendar in the app's language.
class DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final DateTime first;
  final DateTime last;
  final ValueChanged<DateTime> onChanged;

  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.first,
    required this.last,
    required this.onChanged,
  });

  Future<void> _pick(BuildContext context) async {
    DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
    var initial = value ?? first;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: local(initial),
      firstDate: local(first),
      lastDate: local(last),
    );
    if (picked != null) {
      onChanged(DateTime.utc(picked.year, picked.month, picked.day));
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 220,
    child: InkWell(
      onTap: () => _pick(context),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today_outlined),
        ),
        child: value == null
            ? Text(AppLocalizations.of(context).chooseDate)
            : Text(isoDate(value!), textDirection: TextDirection.ltr),
      ),
    ),
  );
}
