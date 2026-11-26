import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../utils/role_text.dart';
import '../../widgets/common.dart';

class UserForm extends StatefulWidget {
  final StaffUser? user;
  final bool isMe;
  const UserForm({super.key, this.user, this.isMe = false});

  @override
  State<UserForm> createState() => _UserFormState();
}

class _UserFormState extends State<UserForm> {
  late final _username = TextEditingController(text: widget.user?.username);
  late final _name = TextEditingController(text: widget.user?.fullName);
  final _password = TextEditingController();
  late String _role = widget.user?.role ?? 'RECEPTIONIST';
  late bool _active = widget.user?.active ?? true;

  @override
  void dispose() {
    for (final c in [_username, _name, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final user = widget.user;
    return FormDialog(
      title: user == null ? l.addUser : l.editUser,
      beforeSave: () async {
        if (user != null && (user.role != _role || user.active != _active)) {
          return confirm(context, l.confirmUserAccess(user.username));
        }
        return true;
      },
      onSave: () {
        final api = context.read<AuthState>().api;
        return user == null
            ? api.post('/api/users', {
                'username': _username.text.trim(),
                'fullName': _name.text.trim(),
                'role': _role,
                'password': _password.text,
              })
            : api.put('/api/users/${user.id}', {
                'fullName': _name.text.trim(),
                'role': _role,
                'active': _active,
              });
      },
      fields: (_) => [
        if (user == null)
          TextFormField(
            controller: _username,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(labelText: l.username),
            validator: (v) =>
                RegExp(r'^[A-Za-z0-9._-]{3,60}$').hasMatch((v ?? '').trim())
                ? null
                : l.invalidUsername,
          ),
        TextFormField(
          controller: _name,
          maxLength: 150,
          decoration: InputDecoration(labelText: l.fullName, counterText: ''),
          validator: (v) => (v ?? '').trim().isEmpty ? l.required : null,
        ),
        DropdownButtonFormField<String>(
          initialValue: _role,
          decoration: InputDecoration(labelText: l.role),
          items: [
            for (final r in roles)
              DropdownMenuItem(value: r, child: Text(roleText(l, r))),
          ],
          onChanged: widget.isMe ? null : (v) => _role = v!,
        ),
        if (user == null)
          TextFormField(
            controller: _password,
            obscureText: true,
            decoration: InputDecoration(labelText: l.password),
            validator: (v) => (v ?? '').length < 8 ? l.errorWeakPassword : null,
          ),
        if (user != null)
          SwitchListTile(
            title: Text(l.active),
            value: _active,
            onChanged: widget.isMe ? null : (v) => setState(() => _active = v),
          ),
        if (widget.isMe) Text(l.errorOwnAccess),
      ],
    );
  }
}

class ResetPasswordForm extends StatefulWidget {
  final StaffUser user;
  const ResetPasswordForm({super.key, required this.user});

  @override
  State<ResetPasswordForm> createState() => _ResetPasswordFormState();
}

class _ResetPasswordFormState extends State<ResetPasswordForm> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FormDialog(
      title: l.resetPassword,
      onSave: () => context.read<AuthState>().api.post(
        '/api/users/${widget.user.id}/password',
        {'newPassword': _password.text},
      ),
      fields: (_) => [
        Text(l.resetPasswordFor(widget.user.username)),
        TextFormField(
          controller: _password,
          obscureText: true,
          decoration: InputDecoration(labelText: l.newPassword),
          validator: (v) => (v ?? '').length < 8 ? l.errorWeakPassword : null,
        ),
        TextFormField(
          controller: _confirm,
          obscureText: true,
          decoration: InputDecoration(labelText: l.confirmPassword),
          validator: (v) => v != _password.text ? l.passwordMismatch : null,
        ),
      ],
    );
  }
}
