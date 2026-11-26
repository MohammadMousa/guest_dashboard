import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../utils/dates.dart';
import '../../utils/error_text.dart';
import '../../utils/money.dart';
import '../../widgets/common.dart';
import '../../widgets/date_field.dart';
import '../guests/guest_form.dart';
import '../rooms/room_labels.dart';

/// Dates → available rooms → room → guest → confirm, on one page. Also edits a reservation.
class BookingScreen extends StatefulWidget {
  final Reservation? editing;
  const BookingScreen({super.key, this.editing});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

typedef _Guest = ({int id, String name, String phone});

class _BookingScreenState extends State<BookingScreen> {
  HotelSettings? _settings;
  List<RoomType> _types = const [];
  Object? _loadError;

  DateTime? _checkIn;
  DateTime? _checkOut;
  int _typeId = 0;

  /// Null until searched, and again whenever the dates or type change.
  List<Room>? _rooms;
  int _roomSearch = 0;
  bool _searching = false;
  int? _roomId;
  String? _roomNumber;

  _Guest? _guest;
  List<_Guest> _matches = const [];
  Timer? _debounce;
  int _guestSearch = 0;

  final _rate = TextEditingController();

  /// A rate typed by hand is kept when another room is chosen.
  bool _rateTyped = false;
  final _notes = TextEditingController();
  bool _saving = false;
  Object? _error;

  Reservation? get _old => widget.editing;

  @override
  void initState() {
    super.initState();
    final old = _old;
    if (old != null) {
      _checkIn = old.checkIn;
      _checkOut = old.checkOut;
      _roomId = old.roomId;
      _roomNumber = old.roomNumber;
      _guest = (id: old.guestId, name: old.guestName, phone: old.guestPhone);
      _notes.text = old.notes ?? '';
      _rateTyped = true; // the agreed rate stays unless staff change it
    }
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _rate.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final api = context.read<AuthState>().api;
      final settings = HotelSettings.fromJson(
        await api.getObject('/api/settings'),
      );
      final types = (await api.getList(
        '/api/room-types',
      )).map(RoomType.fromJson).toList();
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _types = types;
        if (_old != null) {
          _rate.text = formatAmount(
            _old!.nightlyRateMinor,
            settings.currencyDecimals,
          );
        }
      });
      if (_old != null) await _findRooms();
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  bool get _datesValid =>
      _checkIn != null && _checkOut != null && _checkOut!.isAfter(_checkIn!);

  bool get _sameDatesAsBefore =>
      _old != null && _checkIn == _old!.checkIn && _checkOut == _old!.checkOut;

  void _datesChanged(VoidCallback change) => setState(() {
    change();
    _rooms = null;
    _roomSearch++;
    _searching = false;
    _error = null;
  });

  Future<void> _findRooms() async {
    if (!_datesValid) return;
    final request = ++_roomSearch;
    setState(() => _searching = true);
    final query = Uri(
      queryParameters: {
        'checkIn': isoDate(_checkIn!),
        'checkOut': isoDate(_checkOut!),
        if (_typeId != 0) 'roomTypeId': '$_typeId',
        if (_old != null) 'excludeReservationId': '${_old!.id}',
      },
    ).query;
    try {
      final rooms = (await context.read<AuthState>().api.getList(
        '/api/availability?$query',
      )).map(Room.fromJson).toList();
      if (!mounted || request != _roomSearch) return;
      setState(() {
        _rooms = rooms;
        _searching = false;
        // The current room stays chosen on unchanged dates even if it cannot be newly booked.
        final keepsCurrent = _sameDatesAsBefore && _roomId == _old!.roomId;
        if (!keepsCurrent && !rooms.any((r) => r.id == _roomId)) {
          _roomId = null;
          _roomNumber = null;
        }
      });
    } catch (e) {
      if (!mounted || request != _roomSearch) return;
      setState(() {
        _error = e;
        _searching = false;
      });
    }
  }

  void _choose(Room room) => setState(() {
    _roomId = room.id;
    _roomNumber = room.roomNumber;
    if (!_rateTyped) {
      _rate.text = formatAmount(
        room.defaultPriceMinor,
        _settings!.currencyDecimals,
      );
    }
    _error = null;
  });

  void _searchGuests(String text) {
    _debounce?.cancel();
    final request = ++_guestSearch;
    if (text.trim().isEmpty) {
      setState(() => _matches = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final query = Uri(queryParameters: {'q': text.trim(), 'size': '8'}).query;
      try {
        final page = await context.read<AuthState>().api.getObject(
          '/api/guests?$query',
        );
        if (!mounted || request != _guestSearch) return;
        setState(
          () => _matches = [
            for (final g
                in (page['items'] as List).cast<Map<String, dynamic>>())
              (
                id: g['id'] as int,
                name: g['fullName'] as String,
                phone: g['phone'] as String,
              ),
          ],
        );
      } catch (e) {
        if (mounted && request == _guestSearch) setState(() => _error = e);
      }
    });
  }

  Future<void> _newGuest() => showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => GuestForm(
      onSaved: (g) => setState(
        () => _guest = (
          id: g['id'] as int,
          name: g['fullName'] as String,
          phone: g['phone'] as String,
        ),
      ),
    ),
  );

  int? get _rateMinor => parseAmount(_rate.text, _settings!.currencyDecimals);

  bool get _complete =>
      _datesValid && _roomId != null && _guest != null && _rateMinor != null;

  String _money(int minor) =>
      '${formatAmount(minor, _settings!.currencyDecimals)} ${_settings!.currencyCode}';

  Future<void> _save() async {
    if (_saving || !_complete) return;
    final l = AppLocalizations.of(context);
    final total = _money(nightsBetween(_checkIn!, _checkOut!) * _rateMinor!);
    final question = _old == null ? l.confirmBooking : l.confirmChanges;
    if (!await confirm(
      context,
      question(
        _roomNumber!,
        _guest!.name,
        isoDate(_checkIn!),
        isoDate(_checkOut!),
        total,
      ),
    )) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final api = context.read<AuthState>().api;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final body = {
      'guestId': _guest!.id,
      'roomId': _roomId,
      'checkIn': isoDate(_checkIn!),
      'checkOut': isoDate(_checkOut!),
      'nightlyRateMinor': _rateMinor,
      'currencyCode': _settings!.currencyCode,
      'notes': _notes.text.trim(),
      if (_old != null) 'version': _old!.version,
    };
    try {
      final saved =
          (_old == null
                  ? await api.post('/api/reservations', body)
                  : await api.put('/api/reservations/${_old!.id}', body))
              as Map<String, dynamic>;
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            l.reservationSaved(saved['reservationNumber'] as String),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e;
      });
      // Someone else got the room: show what is still free.
      const roomErrors = {
        'ROOM_NOT_AVAILABLE',
        'ROOM_IN_MAINTENANCE',
        'ROOM_UNAVAILABLE',
      };
      if (roomErrors.contains(errorCode(e))) {
        setState(() {
          _roomId = null;
          _roomNumber = null;
        });
        final reason = e;
        await _findRooms();
        if (mounted) setState(() => _error = reason);
      }
    }
  }

  Widget _card(String title, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );

  Widget _datesCard(AppLocalizations l, HotelSettings s) {
    final language = Localizations.localeOf(context).languageCode;
    final lastArrival = DateTime.utc(
      s.today.year + 2,
      s.today.month,
      s.today.day,
    );
    // A late arrival keeps its original date.
    final firstArrival = _old != null && _old!.checkIn.isBefore(s.today)
        ? _old!.checkIn
        : s.today;
    final firstDeparture = addDays(_checkIn ?? s.today, 1);
    return _card(l.stepDates, [
      Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          DateField(
            key: const Key('checkIn'),
            label: l.checkIn,
            value: _checkIn,
            first: firstArrival,
            last: lastArrival,
            onChanged: (d) => _datesChanged(() {
              _checkIn = d;
              if (_checkOut == null || !_checkOut!.isAfter(d)) {
                _checkOut = addDays(d, 1);
              }
            }),
          ),
          DateField(
            key: const Key('checkOut'),
            label: l.checkOut,
            value: _checkOut,
            first: firstDeparture,
            last: addDays(_checkIn ?? lastArrival, 365),
            onChanged: (d) => _datesChanged(() => _checkOut = d),
          ),
          DropdownMenu<int>(
            width: 220,
            label: Text(l.roomType),
            initialSelection: _typeId,
            onSelected: (v) => _datesChanged(() => _typeId = v ?? 0),
            dropdownMenuEntries: [
              DropdownMenuEntry(value: 0, label: l.all),
              for (final t in _types)
                DropdownMenuEntry(
                  value: t.id,
                  label: localName(language, t.nameEn, t.nameAr),
                ),
            ],
          ),
          FilledButton.tonal(
            onPressed: _datesValid && !_searching ? _findRooms : null,
            child: Text(l.showRooms),
          ),
        ],
      ),
    ]);
  }

  Widget _roomCard(AppLocalizations l) {
    final language = Localizations.localeOf(context).languageCode;
    final rooms = _rooms;
    final currentNotListed =
        _old != null &&
        _roomId == _old!.roomId &&
        !(rooms?.any((r) => r.id == _roomId) ?? true);
    return _card(l.stepRoom, [
      if (_searching) const LinearProgressIndicator(),
      if (currentNotListed) Text('${l.currentRoom}: ${_old!.roomNumber}'),
      if (rooms != null && rooms.isEmpty) Text(l.noAvailableRooms),
      if (rooms != null)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final room in rooms)
              SizedBox(
                width: 280,
                child: Card.outlined(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    selected: room.id == _roomId,
                    leading: Icon(
                      room.id == _roomId
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                    ),
                    title: Text(
                      '${room.roomNumber} · ${localName(language, room.roomTypeNameEn, room.roomTypeNameAr)}',
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${l.capacity}: ${room.capacity}'),
                        Text(
                          _money(room.defaultPriceMinor),
                          textDirection: TextDirection.ltr,
                        ),
                        const SizedBox(height: 4),
                        RoomStatusBadge(room.status),
                      ],
                    ),
                    onTap: () => _choose(room),
                  ),
                ),
              ),
          ],
        ),
    ]);
  }

  Widget _guestCard(AppLocalizations l) {
    final guest = _guest;
    return _card(l.stepGuest, [
      if (guest != null)
        ListTile(
          leading: const Icon(Icons.person),
          title: Text(guest.name),
          subtitle: Text(guest.phone, textDirection: TextDirection.ltr),
          trailing: TextButton(
            onPressed: () => setState(() {
              _guest = null;
              _matches = const [];
            }),
            child: Text(l.changeGuest),
          ),
        )
      else ...[
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('guestPicker'),
                onChanged: _searchGuests,
                decoration: InputDecoration(
                  labelText: l.searchGuestToBook,
                  prefixIcon: const Icon(Icons.search),
                ),
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.person_add_alt),
              label: Text(l.newGuest),
              onPressed: _newGuest,
            ),
          ],
        ),
        for (final g in _matches)
          ListTile(
            title: Text(g.name),
            subtitle: Text(g.phone, textDirection: TextDirection.ltr),
            onTap: () => setState(() => _guest = g),
          ),
      ],
    ]);
  }

  Widget _confirmCard(AppLocalizations l, HotelSettings s) {
    final rate = _rateMinor;
    final nights = _datesValid ? nightsBetween(_checkIn!, _checkOut!) : 0;
    return _card(l.stepConfirm, [
      TextField(
        key: const Key('agreedRate'),
        controller: _rate,
        textDirection: TextDirection.ltr,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() => _rateTyped = true),
        decoration: InputDecoration(
          labelText: '${l.agreedRate} (${s.currencyCode})',
          errorText: _rate.text.isNotEmpty && rate == null
              ? l.invalidAmount
              : null,
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _notes,
        maxLength: 1000,
        maxLines: 2,
        decoration: InputDecoration(labelText: l.optional(l.notes)),
      ),
      if (rate != null && nights > 0)
        // Shown for convenience; the server calculates the amount that is saved.
        Text(
          l.stayTotal(nights, _money(rate), _money(nights * rate)),
          style: Theme.of(context).textTheme.titleMedium,
        ),
      if (_error != null) ...[
        const SizedBox(height: 8),
        Text(
          errorText(l, _error!),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ],
      const SizedBox(height: 12),
      FilledButton(
        onPressed: _complete && !_saving ? _save : null,
        child: Text(_old == null ? l.confirmReservation : l.saveChanges),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final settings = _settings;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _old == null
              ? l.newReservation
              : '${l.editReservation} ${_old!.number}',
        ),
      ),
      body: settings == null
          ? Center(
              child: _loadError == null
                  ? const CircularProgressIndicator()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(errorText(l, _loadError!)),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _load, child: Text(l.retry)),
                      ],
                    ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _datesCard(l, settings),
                      _roomCard(l),
                      _guestCard(l),
                      _confirmCard(l, settings),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
