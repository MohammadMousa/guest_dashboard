import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../utils/role_text.dart';
import '../../widgets/common.dart';
import 'user_forms.dart';

class UsersTab extends StatefulWidget {
  const UsersTab({super.key});

  @override
  State<UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<UsersTab> {
  final _loader = GlobalKey<LoaderState<List<StaffUser>>>();

  Future<void> _show(Widget dialog) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => dialog,
    );
    if (!mounted) return;
    if (saved == true) showMessage(context, AppLocalizations.of(context).saved);
    _loader.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final me = context.watch<AuthState>().user!.id;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.icon(
              icon: const Icon(Icons.person_add_alt),
              label: Text(l.addUser),
              onPressed: () => _show(const UserForm()),
            ),
          ),
        ),
        Expanded(
          child: Loader<List<StaffUser>>(
            key: _loader,
            load: () async => (await context.read<AuthState>().api.getList(
              '/api/users',
            )).map(StaffUser.fromJson).toList(),
            builder: (context, users) => ScrollingTable(
              columns: [
                DataColumn(label: Text(l.username)),
                DataColumn(label: Text(l.fullName)),
                DataColumn(label: Text(l.role)),
                DataColumn(label: Text(l.active)),
                DataColumn(label: Text(l.actions)),
              ],
              rows: [
                for (final u in users)
                  DataRow(
                    cells: [
                      DataCell(
                        Text(
                          u.id == me ? '${u.username} (${l.you})' : u.username,
                        ),
                      ),
                      DataCell(Text(u.fullName)),
                      DataCell(Text(roleText(l, u.role))),
                      DataCell(Text(u.active ? l.active : l.inactive)),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: l.editUser,
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () =>
                                  _show(UserForm(user: u, isMe: u.id == me)),
                            ),
                            if (u.id != me)
                              IconButton(
                                tooltip: l.resetPassword,
                                icon: const Icon(Icons.lock_reset),
                                onPressed: () =>
                                    _show(ResetPasswordForm(user: u)),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
