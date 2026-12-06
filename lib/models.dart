import 'utils/dates.dart';

class Profile {
  final int id;
  final String username;
  final String fullName;
  final String role;
  final Set<String> permissions;

  const Profile({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    required this.permissions,
  });

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    id: json['id'] as int,
    username: json['username'] as String,
    fullName: json['fullName'] as String,
    role: json['role'] as String,
    permissions: (json['permissions'] as List).cast<String>().toSet(),
  );

  bool can(String permission) => permissions.contains(permission);
}

/// Arabic text if there is some and the app is in Arabic; otherwise English.
String localName(String languageCode, String en, String? ar) =>
    languageCode == 'ar' && ar != null && ar.isNotEmpty ? ar : en;

class HotelSettings {
  final String hotelNameEn;
  final String? hotelNameAr;
  final String currencyCode;
  final int currencyDecimals;
  final String timeZone;
  final int version;

  /// The current date at the hotel.
  final DateTime today;

  HotelSettings.fromJson(Map<String, dynamic> j)
    : hotelNameEn = j['hotelNameEn'] as String,
      hotelNameAr = j['hotelNameAr'] as String?,
      currencyCode = j['currencyCode'] as String,
      currencyDecimals = j['currencyDecimals'] as int,
      timeZone = j['timeZone'] as String,
      today = parseDate(j['today'] as String),
      version = j['version'] as int;
}

class RoomType {
  final int id;
  final String nameEn;
  final String? nameAr;
  final bool active;
  final int version;

  RoomType.fromJson(Map<String, dynamic> j)
    : id = j['id'] as int,
      nameEn = j['nameEn'] as String,
      nameAr = j['nameAr'] as String?,
      active = j['active'] as bool,
      version = j['version'] as int;
}

class Room {
  final int id;
  final String roomNumber;
  final int roomTypeId;
  final String roomTypeNameEn;
  final String? roomTypeNameAr;
  final int capacity;
  final int defaultPriceMinor;
  final String status;
  final String? description;
  final bool active;
  final int version;

  Room.fromJson(Map<String, dynamic> j)
    : id = j['id'] as int,
      roomNumber = j['roomNumber'] as String,
      roomTypeId = j['roomTypeId'] as int,
      roomTypeNameEn = j['roomTypeNameEn'] as String,
      roomTypeNameAr = j['roomTypeNameAr'] as String?,
      capacity = j['capacity'] as int,
      defaultPriceMinor = j['defaultPriceMinor'] as int,
      status = j['status'] as String,
      description = j['description'] as String?,
      active = j['active'] as bool,
      version = j['version'] as int;
}

class StaffUser {
  final int id;
  final String username;
  final String fullName;
  final String role;
  final bool active;

  StaffUser.fromJson(Map<String, dynamic> j)
    : id = j['id'] as int,
      username = j['username'] as String,
      fullName = j['fullName'] as String,
      role = j['role'] as String,
      active = j['active'] as bool;
}

class Reservation {
  final int id;
  final String number;
  final int guestId;
  final String guestName;
  final String guestPhone;
  final int roomId;
  final String roomNumber;
  final DateTime checkIn;
  final DateTime checkOut;
  final int nights;
  final int nightlyRateMinor;
  final int totalMinor;
  final String status;
  final String? notes;
  final String? cancelReason;
  final String? cancelledBy;
  final String createdBy;
  final int version;

  /// Hotel wall-clock times; null until it happens.
  final String? checkedInAt;
  final String? checkedInBy;
  final String? checkedOutAt;
  final String? checkedOutBy;
  final int? chargedNights;
  final int? finalTotalMinor;
  final int paidMinor;

  /// Negative if money is owed back to the guest.
  final int balanceMinor;

  /// Room service, laundry and other additions; included in the balance.
  final int extrasMinor;

  /// DESK or ONLINE; an online booking waits for approval (PENDING) until approved or paid.
  final String source;
  final String? approval;
  final String? approvedBy;

  Reservation.fromJson(Map<String, dynamic> j)
    : id = j['id'] as int,
      number = j['reservationNumber'] as String,
      guestId = j['guestId'] as int,
      guestName = j['guestName'] as String,
      guestPhone = j['guestPhone'] as String,
      roomId = j['roomId'] as int,
      roomNumber = j['roomNumber'] as String,
      checkIn = parseDate(j['checkIn'] as String),
      checkOut = parseDate(j['checkOut'] as String),
      nights = j['nights'] as int,
      nightlyRateMinor = j['nightlyRateMinor'] as int,
      totalMinor = j['totalMinor'] as int,
      status = j['status'] as String,
      notes = j['notes'] as String?,
      cancelReason = j['cancelReason'] as String?,
      cancelledBy = j['cancelledBy'] as String?,
      createdBy = j['createdBy'] as String,
      version = j['version'] as int,
      checkedInAt = (j['stayed'] as Map?)?['checkedInLocal'] as String?,
      checkedInBy = (j['stayed'] as Map?)?['checkedInBy'] as String?,
      checkedOutAt = (j['stayed'] as Map?)?['checkedOutLocal'] as String?,
      checkedOutBy = (j['stayed'] as Map?)?['checkedOutBy'] as String?,
      chargedNights = (j['stayed'] as Map?)?['chargedNights'] as int?,
      finalTotalMinor = (j['stayed'] as Map?)?['finalTotalMinor'] as int?,
      paidMinor = (j['money'] as Map)['paidMinor'] as int,
      balanceMinor = (j['money'] as Map)['balanceMinor'] as int,
      extrasMinor = ((j['money'] as Map)['extrasMinor'] as int?) ?? 0,
      source = (j['source'] as String?) ?? 'DESK',
      approval = j['approval'] as String?,
      approvedBy = j['approvedBy'] as String?;

  bool get awaitingApproval => status == 'RESERVED' && approval == 'PENDING';

  /// Still checked in after the check-out date.
  bool stayOverdue(DateTime today) =>
      status == 'CHECKED_IN' && checkOut.isBefore(today);

  bool canCheckInOn(DateTime today) =>
      !today.isBefore(checkIn) && today.isBefore(checkOut);

  bool arrivalOverdue(DateTime today) =>
      status == 'RESERVED' && checkIn.isBefore(today);
}
