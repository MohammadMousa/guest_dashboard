import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../utils/dates.dart';
import '../../widgets/badge.dart';
import '../../widgets/common.dart';
import '../../widgets/date_field.dart';
import 'room_labels.dart';

class _Data {
  final Map<String, dynamic> overview;
  final List<RoomType> types;
  _Data(this.overview, this.types);
}

class AvailabilityTab extends StatefulWidget {
  const AvailabilityTab({super.key});

  @override
  State<AvailabilityTab> createState() => _AvailabilityTabState();
}

class _AvailabilityTabState extends State<AvailabilityTab> {
  final _loader = GlobalKey<LoaderState<_Data>>();

  /// Null means today at the hotel, as the server sees it.
  DateTime? _date;
  int _typeId = 0;
  String _condition = '';

  Future<_Data> _load() async {
    final api = context.read<AuthState>().api;
    final query = Uri(
      queryParameters: {
        if (_date != null) 'date': isoDate(_date!),
        if (_typeId != 0) 'roomTypeId': '$_typeId',
        if (_condition.isNotEmpty) 'status': _condition,
      },
    ).query;
    final overview = api.getObject('/api/availability/overview?$query');
    final types = api.getList('/api/room-types');
    final results = await Future.wait<Object>([overview, types]);
    return _Data(
      results[0] as Map<String, dynamic>,
      (results[1] as List<Map<String, dynamic>>)
          .map(RoomType.fromJson)
          .toList(),
    );
  }

  void _filter(VoidCallback change) {
    setState(change);
    _loader.currentState?.reload();
  }

  Widget _occupancy(AppLocalizations l, String state) => switch (state) {
    'OCCUPIED' => StatusBadge(
      color: badgeBlue,
      icon: Icons.person,
      text: l.occOccupied,
    ),
    'RESERVED' => StatusBadge(
      color: badgeAmber,
      icon: Icons.event_outlined,
      text: l.occReserved,
    ),
    _ => StatusBadge(
      color: badgeGreen,
      icon: Icons.door_front_door_outlined,
      text: l.occVacant,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    return Loader<_Data>(
      key: _loader,
      load: _load,
      builder: (context, data) {
        final summary = data.overview['summary'] as Map<String, dynamic>;
        final rooms = (data.overview['rooms'] as List)
            .cast<Map<String, dynamic>>();
        final date = parseDate(data.overview['date'] as String);
        final today = parseDate(data.overview['today'] as String);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Full width, so the filters start at the same edge as the table.
                  const SizedBox(width: double.infinity),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      DateField(
                        label: l.date,
                        value: date,
                        first: addDays(today, -365),
                        last: addDays(today, 730),
                        onChanged: (d) =>
                            _filter(() => _date = d == today ? null : d),
                      ),
                      DropdownMenu<int>(
                        width: 220,
                        label: Text(l.roomType),
                        initialSelection: _typeId,
                        onSelected: (v) => _filter(() => _typeId = v ?? 0),
                        dropdownMenuEntries: [
                          DropdownMenuEntry(value: 0, label: l.all),
                          for (final t in data.types)
                            DropdownMenuEntry(
                              value: t.id,
                              label: localName(language, t.nameEn, t.nameAr),
                            ),
                        ],
                      ),
                      DropdownMenu<String>(
                        width: 200,
                        label: Text(l.condition),
                        initialSelection: _condition,
                        onSelected: (v) => _filter(() => _condition = v ?? ''),
                        dropdownMenuEntries: [
                          DropdownMenuEntry(value: '', label: l.all),
                          for (final s in roomStatuses)
                            DropdownMenuEntry(
                              value: s,
                              label: roomStatusText(l, s),
                            ),
                        ],
                      ),
                      IconButton(
                        tooltip: l.reload,
                        onPressed: () => _loader.currentState?.reload(),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final text in [
                        l.sumAvailable(summary['available'] as int),
                        l.sumReserved(summary['reserved'] as int),
                        l.sumOccupied(summary['occupied'] as int),
                        l.sumMaintenance(summary['maintenance'] as int),
                        l.sumDirty(summary['dirty'] as int),
                      ])
                        Chip(label: Text(text)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l.conditionNote,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Expanded(
              child: rooms.isEmpty
                  ? EmptyState(
                      icon: Icons.meeting_room_outlined,
                      message: l.noRooms,
                    )
                  : ScrollingTable(
                      columns: [
                        for (final title in [
                          l.roomNumber,
                          l.roomType,
                          l.occupancy,
                          l.condition,
                          l.booking,
                        ])
                          DataColumn(label: Text(title)),
                      ],
                      rows: [for (final item in rooms) _row(l, language, item)],
                    ),
            ),
          ],
        );
      },
    );
  }

  DataRow _row(AppLocalizations l, String language, Map<String, dynamic> item) {
    final room = Room.fromJson(item['room'] as Map<String, dynamic>);
    final booking = item['booking'] as Map<String, dynamic>?;
    final dates = booking == null
        ? ''
        : '${booking['checkIn']} → ${booking['checkOut']}';
    return DataRow(
      cells: [
        DataCell(Text(room.roomNumber)),
        DataCell(
          Text(localName(language, room.roomTypeNameEn, room.roomTypeNameAr)),
        ),
        DataCell(_occupancy(l, item['occupancy'] as String)),
        DataCell(RoomStatusBadge(room.status)),
        DataCell(
          booking == null
              ? const Text('—')
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Guest and number are missing for users who may not see guests.
                    if (booking['guestName'] != null) ...[
                      Text(
                        '${booking['guestName']} · ${booking['reservationNumber']}',
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(dates, textDirection: TextDirection.ltr),
                    if (booking['overdue'] == true) ...[
                      const SizedBox(width: 8),
                      StatusBadge(
                        color: badgeRed,
                        icon: Icons.warning_amber,
                        text: l.overdueStay,
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}
