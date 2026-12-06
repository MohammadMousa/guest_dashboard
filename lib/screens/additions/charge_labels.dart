import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../utils/money.dart';

const chargeCategories = [
  'ROOM_SERVICE',
  'RESTAURANT',
  'MINIBAR',
  'LAUNDRY',
  'SPA',
  'TRANSPORT',
  'OTHER',
];

String chargeCategoryText(AppLocalizations l, String category) =>
    switch (category) {
      'ROOM_SERVICE' => l.catROOM_SERVICE,
      'RESTAURANT' => l.catRESTAURANT,
      'MINIBAR' => l.catMINIBAR,
      'LAUNDRY' => l.catLAUNDRY,
      'SPA' => l.catSPA,
      'TRANSPORT' => l.catTRANSPORT,
      _ => l.catOTHER,
    };

IconData chargeCategoryIcon(String category) => switch (category) {
  'ROOM_SERVICE' => Icons.room_service_outlined,
  'RESTAURANT' => Icons.restaurant_outlined,
  'MINIBAR' => Icons.local_bar_outlined,
  'LAUNDRY' => Icons.local_laundry_service_outlined,
  'SPA' => Icons.spa_outlined,
  'TRANSPORT' => Icons.airport_shuttle_outlined,
  _ => Icons.add_card_outlined,
};

/// A common item, with a suggested price in whole currency units. Staff can change both.
typedef ChargePreset = ({
  String category,
  String Function(AppLocalizations) name,
  int price,
});

final List<ChargePreset> chargePresets = [
  (category: 'ROOM_SERVICE', name: (l) => l.presetBreakfastInRoom, price: 85),
  (category: 'ROOM_SERVICE', name: (l) => l.presetClubSandwich, price: 45),
  (category: 'ROOM_SERVICE', name: (l) => l.presetCoffeeDates, price: 35),
  (category: 'RESTAURANT', name: (l) => l.presetDinnerBuffet, price: 160),
  (category: 'RESTAURANT', name: (l) => l.presetLunchSet, price: 120),
  (category: 'RESTAURANT', name: (l) => l.presetKidsMeal, price: 55),
  (category: 'MINIBAR', name: (l) => l.presetSoftDrink, price: 12),
  (category: 'MINIBAR', name: (l) => l.presetWater, price: 8),
  (category: 'MINIBAR', name: (l) => l.presetSnacks, price: 18),
  (category: 'LAUNDRY', name: (l) => l.presetPressing, price: 15),
  (category: 'LAUNDRY', name: (l) => l.presetWashFold, price: 45),
  (category: 'LAUNDRY', name: (l) => l.presetDryCleaning, price: 60),
  (category: 'SPA', name: (l) => l.presetMassage, price: 280),
  (category: 'SPA', name: (l) => l.presetHammam, price: 220),
  (category: 'TRANSPORT', name: (l) => l.presetAirport, price: 150),
  (category: 'TRANSPORT', name: (l) => l.presetCityTour, price: 250),
  (category: 'OTHER', name: (l) => l.presetLateCheckout, price: 200),
  (category: 'OTHER', name: (l) => l.presetExtraBed, price: 120),
];

/// One charge on a guest's bill, as the API sends it.
class Charge {
  final int id;
  final int reservationId;
  final String reservationNumber;
  final String roomNumber;
  final String guestName;
  final String category;
  final String description;
  final int quantity;
  final int unitPriceMinor;
  final int amountMinor;
  final String recordedBy;
  final DateTime recordedAt;
  final bool voided;
  final String? voidReason;

  Charge.fromJson(Map<String, dynamic> j)
    : id = j['id'] as int,
      reservationId = j['reservationId'] as int,
      reservationNumber = j['reservationNumber'] as String,
      roomNumber = j['roomNumber'] as String,
      guestName = j['guestName'] as String,
      category = j['category'] as String,
      description = j['description'] as String,
      quantity = j['quantity'] as int,
      unitPriceMinor = j['unitPriceMinor'] as int,
      amountMinor = j['amountMinor'] as int,
      recordedBy = j['recordedBy'] as String,
      recordedAt = DateTime.parse(j['recordedAt'] as String).toLocal(),
      voided = j['voided'] as bool,
      voidReason = j['voidReason'] as String?;
}

String moneyText(int minor, HotelSettings s) =>
    '${formatAmount(minor, s.currencyDecimals)} ${s.currencyCode}';

/// A charge as a list row: category icon, what it was, who added it, and the amount.
class ChargeTile extends StatelessWidget {
  final Charge charge;
  final HotelSettings settings;

  /// Shows the room and guest; leave out inside one reservation's details.
  final bool showRoom;
  final VoidCallback? onVoid;
  const ChargeTile({
    super.key,
    required this.charge,
    required this.settings,
    this.showRoom = false,
    this.onVoid,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = charge;
    final strike = c.voided
        ? const TextStyle(decoration: TextDecoration.lineThrough)
        : null;
    final what = c.quantity > 1
        ? '${c.description} × ${c.quantity}'
        : c.description;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: const Color(0xFFF0E1BD),
        foregroundColor: const Color(0xFF855C1C),
        child: Icon(chargeCategoryIcon(c.category), size: 20),
      ),
      title: Text(
        what,
        style: strike,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        [
          if (showRoom) '${l.room} ${c.roomNumber} · ${c.guestName}',
          chargeCategoryText(l, c.category),
          l.chargeBy(c.recordedBy),
          if (c.voided) '${l.voided}: ${c.voidReason ?? ''}',
        ].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            moneyText(c.amountMinor, settings),
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontWeight: FontWeight.w700).merge(strike),
          ),
          if (onVoid != null && !c.voided)
            IconButton(
              tooltip: l.voidCharge,
              icon: const Icon(Icons.block, size: 18),
              onPressed: onVoid,
            ),
        ],
      ),
    );
  }
}
