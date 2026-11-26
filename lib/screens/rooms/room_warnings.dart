import 'package:provider/provider.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../state/auth_state.dart';
import '../../utils/dates.dart';

/// [question], followed by the bookings that would be affected, if there are any.
/// Throws if they cannot be fetched, so nobody confirms without seeing them.
Future<String> withAffectedBookings(
  BuildContext context,
  int roomId,
  String question,
) async {
  final l = AppLocalizations.of(context);
  final bookings = await context.read<AuthState>().api.getList(
    '/api/rooms/$roomId/reservations',
  );
  if (bookings.isEmpty) return question;
  const shown = 8;
  return [
    question,
    '',
    l.affectedBookings,
    for (final b in bookings.take(shown))
      '• ${b['reservationNumber']} · ${b['guestName']} · ${keepLtr('${b['checkIn']} → ${b['checkOut']}')}',
    if (bookings.length > shown) l.andMore(bookings.length - shown),
  ].join('\n');
}
