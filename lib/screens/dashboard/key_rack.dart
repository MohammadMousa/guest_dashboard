import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../theme/brand.dart';
import '../../utils/dates.dart';

/// What a key shows: tonight's occupancy and the room's condition, in one word.
enum KeyState {
  occupied(Color(0xFFE9D8AC), Color(0xFF3A2A0C), Brand.brass2),
  ready(Color(0xFFF6F0E1), Color(0xFF1D3A2E), Color(0xFF8FB09B)),
  reserved(Color(0xFFC6D2DE), Color(0xFF1B3047), Color(0xFF7F9BB8)),
  dirty(Color(0xFFC9D7CC), Color(0xFF1D3A2E), Brand.sage),
  maintenance(Color(0xFFE4B7A6), Color(0xFF5A1F10), Brand.clay);

  final Color background;
  final Color foreground;
  final Color ring;
  const KeyState(this.background, this.foreground, this.ring);

  /// A guest in the room comes first, then whatever stands in the way of the next one.
  static KeyState of(String occupancy, String condition) {
    if (occupancy == 'OCCUPIED') return occupied;
    if (condition == 'MAINTENANCE') return maintenance;
    if (condition == 'DIRTY') return dirty;
    return occupancy == 'RESERVED' ? reserved : ready;
  }

  String label(AppLocalizations l) => switch (this) {
    occupied => l.keyOccupied,
    ready => l.keyReady,
    reserved => l.keyReserved,
    dirty => l.keyDirty,
    maintenance => l.keyMaintenance,
  };
}

/// One room on the rack, from `/api/availability/overview`.
class RoomKey {
  final Room room;
  final KeyState state;

  /// Both are null for users who may not see guests, and for rooms with no booking.
  final int? reservationId;
  final String? guestName;

  RoomKey._(this.room, this.state, this.reservationId, this.guestName);

  factory RoomKey.fromJson(Map<String, dynamic> j) {
    final room = Room.fromJson(j['room'] as Map<String, dynamic>);
    final booking = j['booking'] as Map<String, dynamic>?;
    return RoomKey._(
      room,
      KeyState.of(j['occupancy'] as String, room.status),
      booking?['reservationId'] as int?,
      booking?['guestName'] as String?,
    );
  }
}

/// Every room as a brass key tag. Tapping a booked room's key opens its reservation.
class KeyRack extends StatelessWidget {
  final List<RoomKey> keys;
  final ValueChanged<int> onOpen;
  const KeyRack({super.key, required this.keys, required this.onOpen});

  static const _wood = Color(0xFF2B1D12);
  static const _woodLight = Color(0xFF3A2817);
  static const _onWood = Color(0xFFD8CDB3);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Brand.radius),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_wood, _woodLight],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The brass rail.
          Container(
            height: 8,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Brand.brass2, Brand.brass],
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (keys.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                l.keyRackEmpty,
                textAlign: TextAlign.center,
                style: Brand.display(context, size: 18, color: _onWood),
              ),
            )
          else ...[
            LayoutBuilder(
              builder: (context, box) {
                const gap = 12.0;
                final columns = ((box.maxWidth + gap) / (96 + gap))
                    .floor()
                    .clamp(1, 100);
                final width =
                    (box.maxWidth - gap * (columns - 1)) / columns - 0.01;
                return Wrap(
                  spacing: gap,
                  runSpacing: 18,
                  children: [
                    for (final k in keys)
                      SizedBox(
                        width: width,
                        child: _KeyTag(
                          roomKey: k,
                          tooltip: [
                            localName(
                              language,
                              k.room.roomTypeNameEn,
                              k.room.roomTypeNameAr,
                            ),
                            ?k.guestName,
                          ].join(' · '),
                          onTap: k.reservationId == null
                              ? null
                              : () => onOpen(k.reservationId!),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 18,
              runSpacing: 6,
              children: [
                for (final state in KeyState.values)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: state.background,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        state.label(l),
                        style: const TextStyle(color: _onWood, fontSize: 12.5),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _KeyTag extends StatelessWidget {
  final RoomKey roomKey;
  final String tooltip;
  final VoidCallback? onTap;
  const _KeyTag({required this.roomKey, required this.tooltip, this.onTap});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = roomKey.state;
    return Tooltip(
      message: tooltip,
      child: Material(
        key: Key('roomKey ${roomKey.room.roomNumber}'),
        color: state.background,
        elevation: 4,
        shadowColor: Colors.black,
        borderRadius: BorderRadius.circular(13),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 9, 6, 10),
            child: Column(
              children: [
                // The hole the key ring goes through.
                Container(
                  width: 17,
                  height: 17,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: KeyRack._wood,
                    border: Border.all(color: state.ring, width: 3),
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    keepLtr(roomKey.room.roomNumber),
                    style: Brand.display(
                      context,
                      size: 23,
                      weight: FontWeight.w600,
                      color: state.foreground,
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    Brand.caps(context, state.label(l)),
                    style: Brand.overline(
                      context,
                      color: state.foreground,
                    ).copyWith(fontSize: 10.5),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
