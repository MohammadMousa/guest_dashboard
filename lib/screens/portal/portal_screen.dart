import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../theme/brand.dart';
import '../../utils/dates.dart';
import '../../utils/error_text.dart';
import '../../utils/money.dart';
import '../../widgets/badge.dart';
import '../../widgets/brand_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/language_button.dart';
import '../reservations/reservation_labels.dart';

class _Hotel {
  final String nameEn;
  final String? nameAr;
  final String currency;
  final int decimals;
  final DateTime today;
  final String guestName;

  _Hotel.fromJson(Map<String, dynamic> j)
    : nameEn = j['nameEn'] as String,
      nameAr = j['nameAr'] as String?,
      currency = j['currencyCode'] as String,
      decimals = j['currencyDecimals'] as int,
      today = parseDate(j['today'] as String),
      guestName = j['guestName'] as String;

  String money(int minor) => '${formatAmount(minor, decimals)} $currency';
}

class _Offer {
  final int roomTypeId;
  final String nameEn;
  final String? nameAr;
  final int capacity;
  final int rate;
  final int nights;
  final int total;
  final int left;
  final String? description;

  _Offer.fromJson(Map<String, dynamic> j)
    : roomTypeId = j['roomTypeId'] as int,
      nameEn = j['nameEn'] as String,
      nameAr = j['nameAr'] as String?,
      capacity = j['capacity'] as int,
      rate = j['nightlyRateMinor'] as int,
      nights = j['nights'] as int,
      total = j['totalMinor'] as int,
      left = j['roomsLeft'] as int,
      description = j['description'] as String?;
}

class _Stay {
  final int id;
  final String number;
  final String? typeEn;
  final String? typeAr;
  final DateTime checkIn;
  final DateTime checkOut;
  final int nights;
  final int charge;
  final int paid;
  final int balance;
  final String status;
  final bool awaiting;
  final int version;

  _Stay.fromJson(Map<String, dynamic> j)
    : id = j['id'] as int,
      number = j['reservationNumber'] as String,
      typeEn = j['roomTypeNameEn'] as String?,
      typeAr = j['roomTypeNameAr'] as String?,
      checkIn = parseDate(j['checkIn'] as String),
      checkOut = parseDate(j['checkOut'] as String),
      nights = j['nights'] as int,
      charge = j['chargeMinor'] as int,
      paid = j['paidMinor'] as int,
      balance = j['balanceMinor'] as int,
      status = j['status'] as String,
      awaiting = j['awaitingApproval'] as bool,
      version = j['version'] as int;
}

/// The hotel's own app for its guests: phone first, and on a computer a centred column.
class PortalScreen extends StatefulWidget {
  const PortalScreen({super.key});

  @override
  State<PortalScreen> createState() => _PortalScreenState();
}

class _PortalScreenState extends State<PortalScreen> {
  int _tab = 0;
  _Hotel? _hotel;
  Object? _error;
  final _stays = GlobalKey<LoaderState<List<_Stay>>>();

  @override
  void initState() {
    super.initState();
    _loadHotel();
  }

  Future<void> _loadHotel() async {
    try {
      final hotel = _Hotel.fromJson(
        await context.read<AuthState>().api.getObject('/api/portal/hotel'),
      );
      if (mounted) setState(() => _hotel = hotel);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _booked(String number) {
    final l = AppLocalizations.of(context);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l.bookingSent(number))));
    setState(() => _tab = 1);
    _stays.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final hotel = _hotel;
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      backgroundColor: Brand.paper,
      appBar: AppBar(
        toolbarHeight: 64,
        titleSpacing: 16,
        title: Row(
          children: [
            const BrandMark(size: 30),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                hotel == null
                    ? l.appTitle
                    : localName(lang, hotel.nameEn, hotel.nameAr),
                overflow: TextOverflow.ellipsis,
                style: Brand.display(context, size: 21, color: Brand.brass2),
              ),
            ),
          ],
        ),
        actions: [
          const LanguageButton(color: Brand.brass2),
          IconButton(
            tooltip: l.signOut,
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthState>().signOut(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: hotel == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Text(errorText(l, _error!)),
            )
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: IndexedStack(
                  index: _tab,
                  children: [
                    _BookTab(hotel: hotel, onBooked: _booked),
                    _StaysTab(loaderKey: _stays, hotel: hotel),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        backgroundColor: Brand.card,
        indicatorColor: Brand.brassSoft,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          if (i == 1) _stays.currentState?.reload();
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.search),
            selectedIcon: const Icon(Icons.travel_explore),
            label: l.portalTabBook,
          ),
          NavigationDestination(
            icon: const Icon(Icons.luggage_outlined),
            selectedIcon: const Icon(Icons.luggage),
            label: l.portalTabStays,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- book

class _BookTab extends StatefulWidget {
  final _Hotel hotel;
  final ValueChanged<String> onBooked;
  const _BookTab({required this.hotel, required this.onBooked});

  @override
  State<_BookTab> createState() => _BookTabState();
}

class _BookTabState extends State<_BookTab> {
  late DateTime _from = addDays(widget.hotel.today, 1);
  late DateTime _to = addDays(widget.hotel.today, 4);
  List<_Offer>? _offers;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _search();
  }

  Future<void> _search() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final list = await context.read<AuthState>().api.getList(
        '/api/portal/offers?checkIn=${isoDate(_from)}&checkOut=${isoDate(_to)}',
      );
      if (mounted) setState(() => _offers = list.map(_Offer.fromJson).toList());
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDates() async {
    DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
    final today = widget.hotel.today;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: local(today),
      lastDate: local(addDays(today, 365)),
      initialDateRange: DateTimeRange(start: local(_from), end: local(_to)),
    );
    if (picked == null || !picked.end.isAfter(picked.start)) return;
    setState(() {
      _from = DateTime.utc(
        picked.start.year,
        picked.start.month,
        picked.start.day,
      );
      _to = DateTime.utc(picked.end.year, picked.end.month, picked.end.day);
    });
    _search();
  }

  Future<void> _book(_Offer offer) async {
    final number = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Brand.card,
      builder: (_) => _ConfirmSheet(
        hotel: widget.hotel,
        offer: offer,
        from: _from,
        to: _to,
      ),
    );
    if (number != null) {
      widget.onBooked(number);
      _search();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nights = nightsBetween(_from, _to);
    final offers = _offers;
    return RefreshIndicator(
      onRefresh: _search,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _Hero(name: widget.hotel.guestName),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: InkWell(
              onTap: _pickDates,
              borderRadius: BorderRadius.circular(Brand.radius),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: Brand.brassSoft,
                      foregroundColor: Brand.brassText,
                      child: Icon(Icons.date_range),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Brand.caps(context, l.whenStaying),
                            style: Brand.overline(context),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l.roomsFor(
                              nights,
                              keepLtr(isoDate(_from)),
                              keepLtr(isoDate(_to)),
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.edit_calendar_outlined,
                      color: Brand.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            height: 4,
            child: _busy ? const LinearProgressIndicator() : null,
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(errorText(l, _error!)),
            ),
          if (offers != null && offers.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: EmptyState(
                icon: Icons.event_busy_outlined,
                message: l.noOffers,
              ),
            ),
          if (offers != null)
            for (final (i, o) in offers.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: _OfferCard(
                  offer: o,
                  hotel: widget.hotel,
                  tone: i,
                  onBook: () => _book(o),
                ),
              ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final String name;
  const _Hero({required this.name});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final first = name.trim().split(RegExp(r'\s+')).first;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Brand.radius + 4),
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [Brand.ink3, Brand.ink, Brand.inkDeep],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            Brand.caps(context, l.portalHello(first)),
            style: Brand.overline(context, color: Brand.brass2),
          ),
          const SizedBox(height: 8),
          Text(
            l.portalHero,
            style: Brand.display(context, size: 28, color: Brand.onInk),
          ),
          const SizedBox(height: 6),
          Text(
            l.tagline,
            style:
                Brand.display(
                  context,
                  size: 16,
                  weight: FontWeight.w400,
                  color: Brand.brass2,
                ).copyWith(
                  fontStyle: Brand.isArabic(context)
                      ? FontStyle.normal
                      : FontStyle.italic,
                ),
          ),
        ],
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  final _Offer offer;
  final _Hotel hotel;
  final int tone;
  final VoidCallback onBook;
  const _OfferCard({
    required this.offer,
    required this.hotel,
    required this.tone,
    required this.onBook,
  });

  static const _tones = [
    [Color(0xFF2F5D4A), Color(0xFF10291F)],
    [Color(0xFF8C6A33), Color(0xFF3E2A12)],
    [Color(0xFF4F6D7A), Color(0xFF1C2E36)],
    [Color(0xFF7A4B3A), Color(0xFF2E1810)],
  ];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final o = offer;
    final icon = o.capacity >= 4
        ? Icons.villa_outlined
        : o.capacity >= 3
        ? Icons.family_restroom
        : o.capacity == 2
        ? Icons.king_bed_outlined
        : Icons.single_bed_outlined;
    final colors = _tones[tone % _tones.length];
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 120,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: colors,
              ),
            ),
            child: Stack(
              children: [
                PositionedDirectional(
                  end: -10,
                  bottom: -18,
                  child: Icon(
                    icon,
                    size: 140,
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: Brand.brass2, size: 30),
                      const Spacer(),
                      Text(
                        localName(lang, o.nameEn, o.nameAr),
                        style: Brand.display(
                          context,
                          size: 24,
                          color: Brand.onInk,
                        ),
                      ),
                    ],
                  ),
                ),
                PositionedDirectional(
                  top: 14,
                  end: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Brand.brassSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      l.roomsLeft(o.left),
                      style: const TextStyle(
                        color: Brand.brassText,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.people_outline,
                      size: 18,
                      color: Brand.muted,
                    ),
                    const SizedBox(width: 6),
                    Text(l.sleeps(o.capacity)),
                    const Spacer(),
                    Text(
                      l.perNight(keepLtr(hotel.money(o.rate))),
                      style: const TextStyle(color: Brand.muted),
                    ),
                  ],
                ),
                if (o.description != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    o.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Brand.muted, fontSize: 13),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.nightsCount(o.nights),
                            style: Brand.overline(context),
                          ),
                          Text(
                            hotel.money(o.total),
                            textDirection: TextDirection.ltr,
                            style: Brand.display(context, size: 24),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      icon: const Icon(Icons.check_circle_outline),
                      label: Text(l.bookNow),
                      onPressed: onBook,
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

class _ConfirmSheet extends StatefulWidget {
  final _Hotel hotel;
  final _Offer offer;
  final DateTime from;
  final DateTime to;
  const _ConfirmSheet({
    required this.hotel,
    required this.offer,
    required this.from,
    required this.to,
  });

  @override
  State<_ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<_ConfirmSheet> {
  final _notes = TextEditingController();
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      final o = widget.offer;
      final stay =
          await context.read<AuthState>().api.post('/api/portal/reservations', {
                'roomTypeId': o.roomTypeId,
                'capacity': o.capacity,
                'nightlyRateMinor': o.rate,
                'checkIn': isoDate(widget.from),
                'checkOut': isoDate(widget.to),
                'currencyCode': widget.hotel.currency,
                'notes': _notes.text.trim(),
              })
              as Map<String, dynamic>;
      navigator.pop(stay['reservationNumber'] as String);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final o = widget.offer;
    final h = widget.hotel;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.portalConfirmTitle, style: Brand.display(context, size: 24)),
          const SizedBox(height: 12),
          LedgerLine(
            label: l.roomType,
            value: localName(lang, o.nameEn, o.nameAr),
          ),
          LedgerLine(label: l.checkIn, value: keepLtr(isoDate(widget.from))),
          LedgerLine(label: l.checkOut, value: keepLtr(isoDate(widget.to))),
          LedgerLine(
            label: l.nights,
            value: '${o.nights} × ${keepLtr(h.money(o.rate))}',
          ),
          const Divider(color: Brand.ink),
          LedgerLine(label: l.total, value: keepLtr(h.money(o.total))),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            maxLength: 300,
            decoration: InputDecoration(
              labelText: l.optional(l.specialRequests),
              prefixIcon: const Icon(Icons.edit_note),
            ),
          ),
          Row(
            children: [
              const Icon(
                Icons.payments_outlined,
                size: 18,
                color: Brand.sageText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l.payAtHotel,
                  style: const TextStyle(color: Brand.sageText),
                ),
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                errorText(l, _error!),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _confirm,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            child: Text(l.bookNow),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- my stays

class _StaysTab extends StatelessWidget {
  final GlobalKey<LoaderState<List<_Stay>>> loaderKey;
  final _Hotel hotel;
  const _StaysTab({required this.loaderKey, required this.hotel});

  Future<void> _cancel(BuildContext context, _Stay s) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final api = context.read<AuthState>().api;
    if (!await confirm(context, l.cancelMyBookingAsk(s.number))) return;
    try {
      await api.post('/api/portal/reservations/${s.id}/cancel', {
        'version': s.version,
      });
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
    }
    loaderKey.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Loader<List<_Stay>>(
      key: loaderKey,
      load: () async => (await context.read<AuthState>().api.getList(
        '/api/portal/reservations',
      )).map(_Stay.fromJson).toList(),
      builder: (context, stays) {
        if (stays.isEmpty) {
          return EmptyState(icon: Icons.luggage_outlined, message: l.noStays);
        }
        final upcoming = stays
            .where((s) => s.status == 'RESERVED' || s.status == 'CHECKED_IN')
            .toList()
            .reversed
            .toList();
        final past = stays
            .where((s) => s.status == 'CHECKED_OUT' || s.status == 'CANCELLED')
            .toList();
        return RefreshIndicator(
          onRefresh: () async => loaderKey.currentState?.reload(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (upcoming.isNotEmpty) ...[
                SectionHeading(title: l.upcomingStays),
                for (final s in upcoming)
                  _StayCard(
                    stay: s,
                    hotel: hotel,
                    onCancel: s.status == 'RESERVED'
                        ? () => _cancel(context, s)
                        : null,
                  ),
              ],
              if (past.isNotEmpty) ...[
                SectionHeading(title: l.pastStays),
                for (final s in past) _StayCard(stay: s, hotel: hotel),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _StayCard extends StatelessWidget {
  final _Stay stay;
  final _Hotel hotel;
  final VoidCallback? onCancel;
  const _StayCard({required this.stay, required this.hotel, this.onCancel});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final s = stay;
    final badge = s.status == 'RESERVED' && !s.awaiting
        ? StatusBadge(
            color: badgeGreen,
            icon: Icons.verified_outlined,
            text: l.confirmed,
          )
        : ReservationBadge(s.status, awaiting: s.awaiting);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.typeEn == null
                        ? s.number
                        : localName(lang, s.typeEn!, s.typeAr),
                    style: Brand.display(context, size: 21),
                  ),
                ),
                badge,
              ],
            ),
            const SizedBox(height: 2),
            Text(
              s.number,
              textDirection: TextDirection.ltr,
              style: const TextStyle(color: Brand.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.calendar_month_outlined,
                  size: 18,
                  color: Brand.brassText,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${keepLtr('${isoDate(s.checkIn)} → ${isoDate(s.checkOut)}')} · ${l.nightsCount(s.nights)}',
                  ),
                ),
              ],
            ),
            const Divider(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.status == 'CANCELLED'
                        ? ''
                        : s.balance > 0
                        ? l.toPay(keepLtr(hotel.money(s.balance)))
                        : l.youPaid(keepLtr(hotel.money(s.paid))),
                    style: TextStyle(
                      color: s.balance > 0 ? Brand.brassText : Brand.sageText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  hotel.money(s.charge),
                  textDirection: TextDirection.ltr,
                  style: Brand.display(context, size: 20),
                ),
              ],
            ),
            if (onCancel != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: onCancel,
                  child: Text(l.cancelMyBooking),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
