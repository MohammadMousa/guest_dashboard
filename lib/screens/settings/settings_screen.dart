import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../state/auth_state.dart';
import 'gateways_tab.dart';
import 'hotel_tab.dart';
import 'users_tab.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final users = context.watch<AuthState>().user!.can('MANAGE_USERS');
    return DefaultTabController(
      length: users ? 3 : 2,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(text: l.hotelTab),
              Tab(text: l.onlinePaymentsTab),
              if (users) Tab(text: l.usersTab),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                const HotelTab(),
                const GatewaysTab(),
                if (users) const UsersTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
