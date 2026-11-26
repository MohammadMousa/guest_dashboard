import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../state/auth_state.dart';
import '../../utils/error_text.dart';
import '../../widgets/common.dart';
import 'guest_form.dart';
import 'guest_history.dart';

class GuestsScreen extends StatefulWidget {
  const GuestsScreen({super.key});

  @override
  State<GuestsScreen> createState() => _GuestsScreenState();
}

class _GuestsScreenState extends State<GuestsScreen> {
  static const _pageSize = 20;

  final _loader = GlobalKey<LoaderState<Map<String, dynamic>>>();
  Timer? _debounce;
  String _query = '';
  int _page = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>> _load() {
    final query = Uri(
      queryParameters: {'q': _query, 'page': '$_page', 'size': '$_pageSize'},
    ).query;
    return context.read<AuthState>().api.getObject('/api/guests?$query');
  }

  void _reload() => _loader.currentState?.reload();

  void _search(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _query = text.trim();
      _page = 0;
      _reload();
    });
  }

  void _goTo(int page) {
    _page = page;
    _reload();
  }

  /// With no [id], a new guest. Otherwise the full profile is fetched first.
  Future<void> _open([int? id]) async {
    Map<String, dynamic>? guest;
    if (id != null) {
      try {
        guest = await context.read<AuthState>().api.getObject(
          '/api/guests/$id',
        );
      } catch (e) {
        if (mounted) {
          showMessage(context, errorText(AppLocalizations.of(context), e));
        }
        return;
      }
    }
    if (!mounted) return;
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => GuestForm(guest: guest),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final canManage = context.watch<AuthState>().user!.can('MANAGE_GUESTS');
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('guestSearch'),
                  onChanged: _search,
                  decoration: InputDecoration(
                    labelText: l.searchGuests,
                    prefixIcon: const Icon(Icons.search),
                  ),
                ),
              ),
              if (canManage) ...[
                const SizedBox(width: 12),
                FilledButton.icon(
                  icon: const Icon(Icons.person_add_alt),
                  label: Text(l.addGuest),
                  onPressed: () => _open(),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: Loader<Map<String, dynamic>>(
            key: _loader,
            load: _load,
            builder: (context, data) {
              final items = (data['items'] as List)
                  .cast<Map<String, dynamic>>();
              final total = data['total'] as int;
              final page = data['page'] as int;
              final size = data['size'] as int;
              return Column(
                children: [
                  Expanded(
                    child: items.isEmpty
                        ? EmptyState(
                            icon: Icons.people_outline,
                            message: l.noGuests,
                          )
                        : ScrollingTable(
                            columns: [
                              DataColumn(label: Text(l.fullName)),
                              DataColumn(label: Text(l.phone)),
                              DataColumn(label: Text(l.email)),
                              DataColumn(label: Text(l.nationality)),
                              DataColumn(label: Text(l.history)),
                            ],
                            rows: [
                              for (final g in items)
                                DataRow(
                                  onSelectChanged: (_) => _open(g['id'] as int),
                                  cells: [
                                    DataCell(Text(g['fullName'] as String)),
                                    DataCell(
                                      Text(
                                        g['phone'] as String,
                                        textDirection: TextDirection.ltr,
                                      ),
                                    ),
                                    DataCell(
                                      Text(g['email'] as String? ?? '—'),
                                    ),
                                    DataCell(
                                      Text(g['nationality'] as String? ?? '—'),
                                    ),
                                    DataCell(
                                      IconButton(
                                        tooltip: l.history,
                                        icon: const Icon(Icons.history),
                                        onPressed: () => showDialog<void>(
                                          context: context,
                                          builder: (_) => GuestHistory(
                                            guestId: g['id'] as int,
                                            guestName: g['fullName'] as String,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                  ),
                  if (total > 0)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            l.pageInfo(
                              (page * size + 1).clamp(0, total),
                              (page * size + items.length),
                              total,
                            ),
                          ),
                          IconButton(
                            tooltip: l.previousPage,
                            icon: const Icon(Icons.chevron_left),
                            onPressed: page > 0 ? () => _goTo(page - 1) : null,
                          ),
                          IconButton(
                            tooltip: l.nextPage,
                            icon: const Icon(Icons.chevron_right),
                            onPressed: (page + 1) * size < total
                                ? () => _goTo(page + 1)
                                : null,
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
