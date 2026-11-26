import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../utils/dates.dart';
import '../../widgets/date_field.dart';

/// Both days included, in the hotel's calendar.
typedef DateSpan = ({DateTime from, DateTime to});

DateSpan thisMonth(DateTime today) =>
    (from: DateTime.utc(today.year, today.month), to: today);

DateSpan lastMonth(DateTime today) => (
  from: DateTime.utc(today.year, today.month - 1),
  to: DateTime.utc(today.year, today.month, 0),
);

/// [today] is the hotel's date, from the server.
class RangeSelector extends StatelessWidget {
  static const maxDays = 366;

  final DateSpan range;
  final DateTime today;
  final ValueChanged<DateSpan> onChanged;
  const RangeSelector({
    super.key,
    required this.range,
    required this.today,
    required this.onChanged,
  });

  /// Moves the other end if needed, so the range is always one the server accepts.
  DateSpan _clamped(DateTime from, DateTime to, {required bool fromChanged}) {
    if (from.isAfter(to)) {
      return fromChanged ? (from: from, to: from) : (from: to, to: to);
    }
    if (nightsBetween(from, to) >= maxDays) {
      return fromChanged
          ? (from: from, to: addDays(from, maxDays - 1))
          : (from: addDays(to, 1 - maxDays), to: to);
    }
    return (from: from, to: to);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final first = DateTime.utc(2000);
    Widget preset(String label, DateSpan span) => ChoiceChip(
      label: Text(label),
      selected: span == range,
      onSelected: (_) => onChanged(span),
    );
    return Wrap(
      spacing: 8,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        preset(l.presetToday, (from: today, to: today)),
        preset(l.presetMonth, thisMonth(today)),
        preset(l.presetLastMonth, lastMonth(today)),
        DateField(
          label: l.dateFrom,
          value: range.from,
          first: first,
          last: today,
          onChanged: (d) => onChanged(_clamped(d, range.to, fromChanged: true)),
        ),
        DateField(
          label: l.dateTo,
          value: range.to,
          first: first,
          last: today,
          onChanged: (d) =>
              onChanged(_clamped(range.from, d, fromChanged: false)),
        ),
      ],
    );
  }
}
