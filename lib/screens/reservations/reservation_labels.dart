import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/badge.dart';

const reservationStatuses = [
  'RESERVED',
  'CHECKED_IN',
  'CHECKED_OUT',
  'CANCELLED',
];

String reservationStatusText(AppLocalizations l, String status) =>
    switch (status) {
      'RESERVED' => l.resReserved,
      'CHECKED_IN' => l.resCheckedIn,
      'CHECKED_OUT' => l.resCheckedOut,
      _ => l.resCancelled,
    };

class ReservationBadge extends StatelessWidget {
  final String status;
  const ReservationBadge(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (status) {
      'RESERVED' => (badgeBlue, Icons.event_available_outlined),
      'CHECKED_IN' => (badgeGreen, Icons.login),
      'CHECKED_OUT' => (badgeGrey, Icons.logout),
      _ => (badgeRed, Icons.cancel_outlined),
    };
    return StatusBadge(
      color: color,
      icon: icon,
      text: reservationStatusText(AppLocalizations.of(context), status),
    );
  }
}
