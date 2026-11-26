/// Hotel dates have no time or time zone. They are held as UTC midnight, so counting nights is never
/// off by one where the clocks change.
library;

DateTime parseDate(String iso) {
  final p = iso.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

int nightsBetween(DateTime from, DateTime to) => to.difference(from).inDays;

DateTime addDays(DateTime d, int days) =>
    DateTime.utc(d.year, d.month, d.day + days);

/// Keeps a date, time or range reading left-to-right inside Arabic text.
String keepLtr(String text) => '\u2066$text\u2069';
