import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../state/auth_state.dart';
import '../../theme/brand.dart';
import '../../utils/error_text.dart';
import '../../widgets/brand_widgets.dart';
import '../../widgets/language_button.dart';

/// A hotel guest opens an account to book online. Staff accounts are made in Settings.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  Object? _error;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _username, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      await context.read<AuthState>().signUp({
        'fullName': _name.text.trim(),
        'phone': _phone.text.trim(),
        'email': _email.text.trim(),
        'username': _username.text.trim(),
        'password': _password.text,
      });
      // Signing in replaces the whole app; nothing is left to close.
      if (navigator.mounted && navigator.canPop()) navigator.pop();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    String? required(String? v) => (v ?? '').trim().isEmpty ? l.required : null;
    Widget field(
      TextEditingController c,
      String label,
      IconData icon, {
      String? Function(String?)? validator,
      TextInputType? keyboard,
      bool ltr = false,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: c,
        validator: validator,
        keyboardType: keyboard,
        textDirection: ltr ? TextDirection.ltr : null,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      ),
    );

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Brand.ink, Brand.inkDeep],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(26, 26, 26, 18),
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(child: BrandMark(size: 44)),
                          const SizedBox(height: 6),
                          Text(
                            l.signUpTitle,
                            textAlign: TextAlign.center,
                            style: Brand.display(context, size: 30),
                          ),
                          Text(
                            l.signUpNote,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Brand.muted),
                          ),
                          const SizedBox(height: 22),
                          field(
                            _name,
                            l.fullName,
                            Icons.badge_outlined,
                            validator: required,
                          ),
                          field(
                            _phone,
                            l.phone,
                            Icons.phone_outlined,
                            validator: required,
                            keyboard: TextInputType.phone,
                            ltr: true,
                          ),
                          field(
                            _email,
                            l.optional(l.email),
                            Icons.alternate_email,
                            keyboard: TextInputType.emailAddress,
                            ltr: true,
                          ),
                          field(
                            _username,
                            l.username,
                            Icons.person_outline,
                            validator: required,
                            ltr: true,
                          ),
                          TextFormField(
                            controller: _password,
                            obscureText: _obscure,
                            validator: required,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: l.password,
                              prefixIcon: const Icon(Icons.key_outlined),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                              ),
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              errorText(l, _error!),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: _busy ? null : _submit,
                            child: Text(l.createAccount),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text(l.haveAccount),
                          ),
                          const LanguageButton(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
