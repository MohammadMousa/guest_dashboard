import '../l10n/app_localizations.dart';

/// Staff roles, as an admin can give them. Guests open their own accounts online.
const roles = ['ADMIN', 'RECEPTIONIST', 'EMPLOYEE', 'VIEWER'];

String roleText(AppLocalizations l, String role) => switch (role) {
  'ADMIN' => l.roleAdmin,
  'RECEPTIONIST' => l.roleReceptionist,
  'EMPLOYEE' => l.roleEmployee,
  'GUEST' => l.roleGuest,
  _ => l.roleViewer,
};
