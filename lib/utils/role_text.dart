import '../l10n/app_localizations.dart';

const roles = ['ADMIN', 'RECEPTIONIST', 'VIEWER'];

String roleText(AppLocalizations l, String role) => switch (role) {
  'ADMIN' => l.roleAdmin,
  'RECEPTIONIST' => l.roleReceptionist,
  _ => l.roleViewer,
};
