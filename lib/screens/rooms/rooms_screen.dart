import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../utils/error_text.dart';
import '../../utils/money.dart';
import '../../widgets/common.dart';
import 'room_form.dart';
import 'room_labels.dart';
import 'room_types_dialog.dart';
import 'room_warnings.dart';

class _RoomsData {
  final List<Room> rooms;
  final List<RoomType> types;
  final HotelSettings settings;
  _RoomsData(this.rooms, this.types, this.settings);
}

class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key});

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  final _loader = GlobalKey<LoaderState<_RoomsData>>();
  int? _typeId;
  String? _status;
  bool _inactive = false;

  Future<_RoomsData> _load() async {
    final api = context.read<AuthState>().api;
    final query = Uri(
      queryParameters: {
        if (_typeId != null) 'roomTypeId': '$_typeId',
        'status': ?_status,
        'includeInactive': '$_inactive',
      },
    ).query;
    final rooms = api.getList('/api/rooms?$query');
    final types = api.getList('/api/room-types');
    final settings = api.getObject('/api/settings');
    final results = await Future.wait<Object>([rooms, types, settings]);
    return _RoomsData(
      (results[0] as List<Map<String, dynamic>>).map(Room.fromJson).toList(),
      (results[1] as List<Map<String, dynamic>>)
          .map(RoomType.fromJson)
          .toList(),
      HotelSettings.fromJson(results[2] as Map<String, dynamic>),
    );
  }

  void _reload() => _loader.currentState?.reload();

  void _filter(VoidCallback change) {
    setState(change);
    _reload();
  }

  Future<void> _openForm(_RoomsData data, [Room? room]) async {
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          RoomForm(room: room, types: data.types, settings: data.settings),
    );
    // Reload even after Cancel: a refused save usually means the list is out of date.
    _reload();
  }

  Future<void> _changeStatus(Room room, String status) async {
    final l = AppLocalizations.of(context);
    if (status == 'MAINTENANCE') {
      try {
        final question = await withAffectedBookings(
          context,
          room.id,
          l.confirmMaintenance(room.roomNumber),
        );
        if (!mounted || !await confirm(context, question)) return;
      } catch (e) {
        if (mounted) showMessage(context, errorText(l, e));
        return;
      }
    }
    if (!mounted) return;
    try {
      await context.read<AuthState>().api.post('/api/rooms/${room.id}/status', {
        'status': status,
        'version': room.version,
      });
    } catch (e) {
      if (mounted) showMessage(context, errorText(l, e));
    }
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final user = context.watch<AuthState>().user!;
    final canManage = user.can('MANAGE_ROOMS');
    final canClean = user.can('MARK_ROOM_CLEAN');

    return Loader<_RoomsData>(
      key: _loader,
      load: _load,
      builder: (context, data) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownMenu<int>(
                  width: 220,
                  label: Text(l.roomType),
                  initialSelection: _typeId ?? 0,
                  onSelected: (v) => _filter(() => _typeId = v == 0 ? null : v),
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
                  initialSelection: _status ?? '',
                  onSelected: (v) =>
                      _filter(() => _status = v == '' ? null : v),
                  dropdownMenuEntries: [
                    DropdownMenuEntry(value: '', label: l.all),
                    for (final s in roomStatuses)
                      DropdownMenuEntry(value: s, label: roomStatusText(l, s)),
                  ],
                ),
                if (canManage) ...[
                  FilterChip(
                    label: Text(l.showInactive),
                    selected: _inactive,
                    onSelected: (v) => _filter(() => _inactive = v),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.category_outlined),
                    label: Text(l.roomTypes),
                    onPressed: () async {
                      await showDialog<void>(
                        context: context,
                        builder: (_) => const RoomTypesDialog(),
                      );
                      _reload();
                    },
                  ),
                  FilledButton.icon(
                    icon: const Icon(Icons.add),
                    label: Text(l.addRoom),
                    onPressed: data.types.any((t) => t.active)
                        ? () => _openForm(data)
                        : null,
                  ),
                ],
                IconButton(
                  tooltip: l.reload,
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          Expanded(
            child: data.rooms.isEmpty
                ? EmptyState(
                    icon: Icons.meeting_room_outlined,
                    message: data.types.isEmpty && canManage
                        ? l.noRoomTypes
                        : l.noRooms,
                  )
                : ScrollingTable(
                    columns: [
                      DataColumn(label: Text(l.roomNumber)),
                      DataColumn(label: Text(l.roomType)),
                      DataColumn(label: Text(l.capacity)),
                      DataColumn(label: Text(l.nightlyRate)),
                      DataColumn(label: Text(l.condition)),
                      if (canManage || canClean)
                        DataColumn(label: Text(l.actions)),
                    ],
                    rows: [
                      for (final room in data.rooms)
                        DataRow(
                          cells: [
                            DataCell(
                              Tooltip(
                                message: room.description ?? '',
                                child: Text(
                                  room.active
                                      ? room.roomNumber
                                      : '${room.roomNumber} (${l.inactive})',
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                localName(
                                  language,
                                  room.roomTypeNameEn,
                                  room.roomTypeNameAr,
                                ),
                              ),
                            ),
                            DataCell(Text('${room.capacity}')),
                            // Kept left-to-right so the amount and currency do not swap in Arabic.
                            DataCell(
                              Text(
                                '${formatAmount(room.defaultPriceMinor, data.settings.currencyDecimals)} ${data.settings.currencyCode}',
                                textDirection: TextDirection.ltr,
                              ),
                            ),
                            DataCell(RoomStatusBadge(room.status)),
                            if (canManage || canClean)
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (room.active &&
                                        room.status == 'DIRTY' &&
                                        canClean)
                                      TextButton(
                                        onPressed: () =>
                                            _changeStatus(room, 'CLEAN'),
                                        child: Text(l.markClean),
                                      ),
                                    if (canManage) ...[
                                      IconButton(
                                        tooltip: l.editRoom,
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: () => _openForm(data, room),
                                      ),
                                      if (room.active)
                                        PopupMenuButton<String>(
                                          tooltip: l.condition,
                                          onSelected: (s) =>
                                              _changeStatus(room, s),
                                          itemBuilder: (_) => [
                                            if (room.status == 'CLEAN')
                                              PopupMenuItem(
                                                value: 'DIRTY',
                                                child: Text(l.markDirty),
                                              ),
                                            if (room.status != 'MAINTENANCE')
                                              PopupMenuItem(
                                                value: 'MAINTENANCE',
                                                child: Text(l.startMaintenance),
                                              ),
                                            if (room.status == 'MAINTENANCE')
                                              PopupMenuItem(
                                                value: 'DIRTY',
                                                child: Text(l.endMaintenance),
                                              ),
                                          ],
                                        ),
                                    ],
                                  ],
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
