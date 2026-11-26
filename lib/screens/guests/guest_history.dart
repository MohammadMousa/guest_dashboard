import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../state/auth_state.dart';
import '../../widgets/common.dart';
import '../reservations/reservation_details.dart';
import '../reservations/reservation_labels.dart';

class GuestHistory extends StatefulWidget {
  final int guestId;
  final String guestName;
  const GuestHistory({
    super.key,
    required this.guestId,
    required this.guestName,
  });

  @override
  State<GuestHistory> createState() => _GuestHistoryState();
}

class _GuestHistoryState extends State<GuestHistory> {
  final _loader = GlobalKey<LoaderState<Map<String, dynamic>>>();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.historyFor(widget.guestName)),
      content: SizedBox(
        width: 520,
        height: 380,
        child: Loader<Map<String, dynamic>>(
          key: _loader,
          load: () => context.read<AuthState>().api.getObject(
            '/api/reservations?guestId=${widget.guestId}&size=100',
          ),
          builder: (context, page) {
            final items = (page['items'] as List).cast<Map<String, dynamic>>();
            if (items.isEmpty) {
              return EmptyState(
                icon: Icons.event_note_outlined,
                message: l.noReservations,
              );
            }
            return ListView(
              children: [
                for (final r in items)
                  ListTile(
                    title: Text(
                      '${r['reservationNumber']} · ${l.room} ${r['roomNumber']}',
                    ),
                    subtitle: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        '${r['checkIn']} → ${r['checkOut']}',
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                    trailing: ReservationBadge(r['status'] as String),
                    onTap: () async {
                      await showDialog<void>(
                        context: context,
                        builder: (_) => ReservationDetails(id: r['id'] as int),
                      );
                      if (mounted) _loader.currentState?.reload();
                    },
                  ),
                if ((page['total'] as int) > items.length)
                  Text(l.showingFirst(items.length, page['total'] as int)),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.close),
        ),
      ],
    );
  }
}
