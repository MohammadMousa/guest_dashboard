import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import 'availability_tab.dart';
import 'rooms_screen.dart';

class RoomsSection extends StatelessWidget {
  const RoomsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(text: l.roomList),
              Tab(text: l.availability),
            ],
          ),
          const Expanded(
            child: TabBarView(children: [RoomsScreen(), AvailabilityTab()]),
          ),
        ],
      ),
    );
  }
}
