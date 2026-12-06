import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models.dart';
import '../state/auth_state.dart';
import '../theme/brand.dart';
import '../widgets/brand_widgets.dart';
import '../widgets/change_password_dialog.dart';
import '../widgets/language_button.dart';
import '../utils/role_text.dart';
import 'additions/additions_screen.dart';
import 'dashboard/dashboard_screen.dart';
import 'guests/guests_screen.dart';
import 'reports/reports_screen.dart';
import 'payments/payments_screen.dart';
import 'reservations/reservations_screen.dart';
import 'rooms/rooms_section.dart';
import 'settings/settings_screen.dart';

enum Section {
  dashboard(Icons.dashboard_outlined, 'VIEW_OPERATIONS'),
  // Any member of staff: add room service, laundry and other extras to a guest's bill.
  additions(Icons.room_service_outlined, 'ADD_CHARGES'),
  rooms(Icons.meeting_room_outlined, 'VIEW_OPERATIONS'),
  // Reservations show guests and money; viewers use Rooms → Availability.
  reservations(Icons.event_note_outlined, 'VIEW_GUESTS'),
  guests(Icons.people_outline, 'VIEW_GUESTS'),
  payments(Icons.payments_outlined, 'VIEW_PAYMENTS'),
  reports(Icons.bar_chart_outlined, 'VIEW_REPORTS'),
  settings(Icons.settings_outlined, 'MANAGE_SETTINGS');

  final IconData icon;
  final String permission;
  const Section(this.icon, this.permission);

  String title(AppLocalizations l) => switch (this) {
    dashboard => l.navDashboard,
    additions => l.navAdditions,
    rooms => l.navRooms,
    reservations => l.navReservations,
    guests => l.navGuests,
    payments => l.navPayments,
    reports => l.navReports,
    settings => l.navSettings,
  };

  static List<Section> visibleTo(Profile user) =>
      values.where((s) => user.can(s.permission)).toList();
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  Section? _chosen;

  Widget _page(Section section) => switch (section) {
    Section.dashboard => const DashboardScreen(),
    Section.additions => const AdditionsScreen(),
    Section.rooms => const RoomsSection(),
    Section.reservations => const ReservationsScreen(),
    Section.guests => const GuestsScreen(),
    Section.payments => const PaymentsScreen(),
    Section.reports => const ReportsScreen(),
    Section.settings => const SettingsScreen(),
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final user = context.watch<AuthState>().user!;
    final sections = Section.visibleTo(user);
    // An employee, for one, has no dashboard: start on the first section they can open.
    final current = sections.contains(_chosen) ? _chosen! : sections.first;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final role = roleText(l, user.role);

    final account = PopupMenuButton<String>(
      icon: const Icon(Icons.account_circle_outlined),
      onSelected: (value) {
        if (value == 'password') {
          showDialog<void>(
            context: context,
            builder: (_) => const ChangePasswordDialog(),
          );
        } else {
          context.read<AuthState>().signOut();
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Text('${user.fullName} · $role'),
        ),
        PopupMenuItem(value: 'password', child: Text(l.changePassword)),
        PopupMenuItem(value: 'signOut', child: Text(l.signOut)),
      ],
    );

    // A sidebar on wide screens, a drawer on narrow ones (portrait tablets).
    Widget sidebar({required bool inDrawer}) => _Sidebar(
      sections: sections,
      selected: current,
      userName: user.fullName,
      role: role,
      onSelected: (s) {
        setState(() => _chosen = s);
        if (inDrawer) Navigator.pop(context);
      },
    );

    return Scaffold(
      appBar: wide
          ? null
          : AppBar(
              title: Text(
                l.appTitle,
                style: Brand.display(context, size: 22, color: Brand.brass2),
              ),
              actions: [
                const LanguageButton(color: Brand.brass2),
                account,
                const SizedBox(width: 8),
              ],
            ),
      drawer: wide ? null : Drawer(width: 260, child: sidebar(inDrawer: true)),
      body: wide
          ? Row(
              children: [
                SizedBox(width: 248, child: sidebar(inDrawer: false)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          24,
                          12,
                          16,
                          4,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                Brand.caps(
                                  context,
                                  '${l.frontDesk} · ${current.title(l)}',
                                ),
                                style: Brand.overline(context),
                              ),
                            ),
                            const LanguageButton(),
                            account,
                          ],
                        ),
                      ),
                      Expanded(child: _page(current)),
                    ],
                  ),
                ),
              ],
            )
          : _page(current),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final List<Section> sections;
  final Section selected;
  final String userName;
  final String role;
  final ValueChanged<Section> onSelected;
  const _Sidebar({
    required this.sections,
    required this.selected,
    required this.userName,
    required this.role,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final initial = userName.trim().isEmpty
        ? ''
        : userName.trim().characters.first.toUpperCase();
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Brand.ink, Brand.inkDeep],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(24, 22, 20, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const BrandMark(),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            l.appTitle,
                            style: Brand.display(
                              context,
                              size: 30,
                              color: Brand.brass2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l.tagline,
                      style:
                          Brand.display(
                            context,
                            size: 14,
                            weight: FontWeight.w400,
                            color: Brand.onInkMuted,
                          ).copyWith(
                            fontStyle: Brand.isArabic(context)
                                ? FontStyle.normal
                                : FontStyle.italic,
                          ),
                    ),
                    const SizedBox(height: 14),
                    const SizedBox(
                      height: 1,
                      width: double.infinity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: AlignmentDirectional.centerStart,
                            end: AlignmentDirectional.centerEnd,
                            colors: [Brand.brass, Color(0x00B98A3E)],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  children: [
                    for (final s in sections)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: ListTile(
                          dense: true,
                          leading: Icon(s.icon, size: 20),
                          title: Text(
                            s.title(l),
                            // The colour is left to the tile, so it follows selection.
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          iconColor: Brand.onInkMuted,
                          textColor: Brand.onInk,
                          selectedColor: Brand.brass2,
                          selectedTileColor: const Color(0x33B98A3E),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          selected: s == selected,
                          onTap: () => onSelected(s),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                margin: const EdgeInsets.all(14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0x33E2C48A)),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: Brand.brass,
                      foregroundColor: Brand.ink,
                      child: Text(
                        initial,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            userName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Brand.onInk,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            role,
                            style: const TextStyle(
                              color: Brand.onInkMuted,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
