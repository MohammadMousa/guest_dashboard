import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../theme/brand.dart';
import '../../utils/dates.dart';
import '../../widgets/brand_widgets.dart';
import '../../widgets/common.dart';
import 'add_charge_dialog.dart';
import 'charge_labels.dart';

class _InHouse {
  final int reservationId;
  final String roomNumber;
  final String typeEn;
  final String? typeAr;
  final String guestName;
  final DateTime checkOut;
  final int extrasMinor;
  final int chargesCount;

  _InHouse.fromJson(Map<String, dynamic> j)
    : reservationId = j['reservationId'] as int,
      roomNumber = j['roomNumber'] as String,
      typeEn = j['roomTypeNameEn'] as String,
      typeAr = j['roomTypeNameAr'] as String?,
      guestName = j['guestName'] as String,
      checkOut = parseDate(j['checkOut'] as String),
      extrasMinor = j['extrasMinor'] as int,
      chargesCount = j['chargesCount'] as int;
}

typedef _Data = ({
  List<_InHouse> rooms,
  List<Charge> today,
  HotelSettings settings,
});

/// For any member of staff: pick the guest's room, then add what they had.
/// Laid out for a phone as much as for the desk.
class AdditionsScreen extends StatefulWidget {
  const AdditionsScreen({super.key});

  @override
  State<AdditionsScreen> createState() => _AdditionsScreenState();
}

class _AdditionsScreenState extends State<AdditionsScreen> {
  final _loader = GlobalKey<LoaderState<_Data>>();

  Future<_Data> _load() async {
    final api = context.read<AuthState>().api;
    final results = await Future.wait([
      api.getList('/api/in-house'),
      api.getList('/api/charges'),
      api.getObject('/api/settings'),
    ]);
    return (
      rooms: (results[0] as List<Map<String, dynamic>>)
          .map(_InHouse.fromJson)
          .toList(),
      today: (results[1] as List<Map<String, dynamic>>)
          .map(Charge.fromJson)
          .toList(),
      settings: HotelSettings.fromJson(results[2] as Map<String, dynamic>),
    );
  }

  Future<void> _add(_InHouse room, HotelSettings settings) async {
    final messenger = ScaffoldMessenger.of(context);
    final done = await showDialog<Object>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AddChargeDialog(
        reservationId: room.reservationId,
        roomNumber: room.roomNumber,
        guestName: room.guestName,
        settings: settings,
      ),
    );
    if (done is String) messenger.showSnackBar(SnackBar(content: Text(done)));
    if (mounted) _loader.currentState?.reload();
  }

  Widget _roomCard(AppLocalizations l, _InHouse r, HotelSettings s) {
    final lang = Localizations.localeOf(context).languageCode;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _add(r, s),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(r.roomNumber, style: Brand.display(context, size: 30)),
                  const Spacer(),
                  const CircleAvatar(
                    radius: 16,
                    backgroundColor: Brand.ink,
                    foregroundColor: Brand.brass2,
                    child: Icon(Icons.add, size: 18),
                  ),
                ],
              ),
              Text(
                Brand.caps(context, localName(lang, r.typeEn, r.typeAr)),
                style: Brand.overline(context, color: Brand.brassText),
              ),
              const SizedBox(height: 8),
              Text(
                r.guestName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                l.nightsLeft(keepLtr(isoDate(r.checkOut))),
                style: const TextStyle(color: Brand.muted, fontSize: 12.5),
              ),
              const SizedBox(height: 8),
              Text(
                r.extrasMinor > 0
                    ? l.extrasSoFar(keepLtr(moneyText(r.extrasMinor, s)))
                    : l.addCharge,
                style: TextStyle(
                  color: r.extrasMinor > 0 ? Brand.sageText : Brand.brassText,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Loader<_Data>(
      key: _loader,
      load: _load,
      builder: (context, data) {
        final s = data.settings;
        final total = data.today
            .where((c) => !c.voided)
            .fold<int>(0, (sum, c) => sum + c.amountMinor);
        return RefreshIndicator(
          onRefresh: () async => _loader.currentState?.reload(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1400),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l.additionsTitle,
                      style: Brand.display(context, size: 30),
                    ),
                    Text(
                      l.additionsNote,
                      style: const TextStyle(color: Brand.muted),
                    ),
                    SectionHeading(
                      title: l.inHouseHeading,
                      note: '${data.rooms.length}',
                    ),
                    if (data.rooms.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: EmptyState(
                          icon: Icons.hotel_outlined,
                          message: l.noInHouse,
                        ),
                      )
                    else
                      EvenGrid(
                        columns: (w) => w >= 1200
                            ? 6
                            : w >= 900
                            ? 4
                            : w >= 560
                            ? 3
                            : 2,
                        children: [
                          for (final r in data.rooms) _roomCard(l, r, s),
                        ],
                      ),
                    SectionHeading(
                      title: l.todaysAdditions,
                      note: total > 0 ? keepLtr(moneyText(total, s)) : null,
                    ),
                    if (data.today.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: EmptyState(
                          icon: Icons.receipt_long_outlined,
                          message: l.noAdditionsToday,
                        ),
                      )
                    else
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          child: Column(
                            children: [
                              for (final c in data.today)
                                ChargeTile(
                                  charge: c,
                                  settings: s,
                                  showRoom: true,
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
