import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../state/locale_state.dart';

class LanguageButton extends StatelessWidget {
  /// Set where the button sits on a dark background.
  final Color? color;
  const LanguageButton({super.key, this.color});

  @override
  Widget build(BuildContext context) => TextButton.icon(
    style: color == null ? null : TextButton.styleFrom(foregroundColor: color),
    onPressed: () => context.read<LocaleState>().toggle(),
    icon: const Icon(Icons.translate, size: 18),
    label: Text(AppLocalizations.of(context).otherLanguage),
  );
}
