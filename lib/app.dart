import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'l10n/app_localizations.dart';
import 'screens/app_shell.dart';
import 'screens/login_screen.dart';
import 'screens/portal/portal_screen.dart';
import 'state/auth_state.dart';
import 'state/locale_state.dart';
import 'theme/brand.dart';

class GuestApp extends StatelessWidget {
  const GuestApp({super.key});

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<LocaleState>().locale;
    final status = context.select<AuthState, AuthStatus>((a) => a.status);
    return MaterialApp(
      // A new navigator on sign-in and sign-out, so no dialog or menu survives it.
      key: ValueKey(status),
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: Brand.theme(locale.languageCode),
      home: switch (status) {
        AuthStatus.loading => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
        AuthStatus.signedOut => const LoginScreen(),
        // Guests who booked online get their own, phone-first app.
        AuthStatus.signedIn =>
          context.read<AuthState>().user?.role == 'GUEST'
              ? const PortalScreen()
              : const AppShell(),
        AuthStatus.unreachable => const _Unreachable(),
      },
    );
  }
}

class _Unreachable extends StatelessWidget {
  const _Unreachable();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.errorNetwork),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => context.read<AuthState>().restore(),
              child: Text(l.retry),
            ),
          ],
        ),
      ),
    );
  }
}
