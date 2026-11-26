import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/badge.dart';

const roomStatuses = ['CLEAN', 'DIRTY', 'MAINTENANCE'];

String roomStatusText(AppLocalizations l, String status) => switch (status) {
  'CLEAN' => l.statusClean,
  'DIRTY' => l.statusDirty,
  _ => l.statusMaintenance,
};

class RoomStatusBadge extends StatelessWidget {
  final String status;
  const RoomStatusBadge(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (status) {
      'CLEAN' => (badgeGreen, Icons.check_circle_outline),
      'DIRTY' => (badgeAmber, Icons.cleaning_services_outlined),
      _ => (badgeRed, Icons.build_outlined),
    };
    return StatusBadge(
      color: color,
      icon: icon,
      text: roomStatusText(AppLocalizations.of(context), status),
    );
  }
}
