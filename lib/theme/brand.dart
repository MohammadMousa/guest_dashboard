import 'package:flutter/material.dart';

/// The "Concierge Desk" identity: ivory paper, forest green and polished brass.
abstract final class Brand {
  static const ink = Color(0xFF10291F);
  static const inkDeep = Color(0xFF0B1E16);
  static const ink3 = Color(0xFF264B3C);
  static const paper = Color(0xFFF4EDDF);
  static const card = Color(0xFFFBF7EE);
  static const brass = Color(0xFFB98A3E);
  static const brass2 = Color(0xFFE2C48A);
  static const brassSoft = Color(0xFFF0E1BD);

  /// Brass dark enough to read as text on ivory. Plain [brass] is for decoration and large type.
  static const brassText = Color(0xFF855C1C);
  static const clay = Color(0xFFB5533A);
  static const clayText = Color(0xFF94402B);
  static const sage = Color(0xFF6B8F79);
  static const sageText = Color(0xFF2F6347);
  static const text = Color(0xFF1D2A24);
  static const muted = Color(0xFF5C645A);
  static const line = Color(0x2110291F);
  static const onInk = Color(0xFFE9E1CF);
  static const onInkMuted = Color(0xFFB9B29E);
  static const radius = 18.0;

  static const _fallback = [
    'ReadexPro',
    'NotoSansArabic',
    'NotoSans',
    'NotoSansSymbols',
    'Roboto',
  ];

  static bool isArabic(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'ar';

  /// Headings and large numbers: a serif in English, Readex Pro in Arabic.
  static TextStyle display(
    BuildContext context, {
    double size = 22,
    FontWeight weight = FontWeight.w500,
    Color color = text,
  }) => TextStyle(
    fontFamily: isArabic(context) ? 'ReadexPro' : 'Fraunces',
    fontFamilyFallback: _fallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.2,
  );

  /// Small spaced capitals. Arabic has no capitals, and letter spacing would break its joins.
  static TextStyle overline(BuildContext context, {Color color = muted}) =>
      TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: isArabic(context) ? 0 : 1.2,
        color: color,
      );

  static String caps(BuildContext context, String s) =>
      isArabic(context) ? s : s.toUpperCase();

  static ThemeData theme(String languageCode) {
    final arabic = languageCode == 'ar';
    final ui = arabic ? 'ReadexPro' : 'Manrope';
    final serif = arabic ? 'ReadexPro' : 'Fraunces';

    final scheme = ColorScheme.fromSeed(seedColor: ink3).copyWith(
      primary: ink,
      onPrimary: const Color(0xFFF6E7C4),
      primaryContainer: brassSoft,
      onPrimaryContainer: const Color(0xFF4A340B),
      secondary: brassText,
      onSecondary: Colors.white,
      secondaryContainer: brassSoft,
      onSecondaryContainer: const Color(0xFF4A340B),
      error: const Color(0xFF9B2C1A),
      errorContainer: const Color(0xFFF3D5CC),
      onErrorContainer: const Color(0xFF5A1F10),
      surface: paper,
      onSurface: text,
      onSurfaceVariant: muted,
      surfaceContainerLowest: card,
      surfaceContainerLow: card,
      surfaceContainer: card,
      surfaceContainerHigh: card,
      surfaceContainerHighest: const Color(0xFFEDE3CE),
      outline: const Color(0xFF8C8672),
      outlineVariant: const Color(0xFFDDD3BD),
      surfaceTint: Colors.transparent,
    );

    final base = ThemeData(
      colorScheme: scheme,
      fontFamily: ui,
      fontFamilyFallback: _fallback,
    );
    TextStyle? heading(TextStyle? s) => s?.copyWith(
      fontFamily: serif,
      fontFamilyFallback: _fallback,
      fontWeight: FontWeight.w500,
      color: text,
    );
    final textTheme = base.textTheme.copyWith(
      headlineLarge: heading(base.textTheme.headlineLarge),
      headlineMedium: heading(base.textTheme.headlineMedium),
      headlineSmall: heading(base.textTheme.headlineSmall),
      titleLarge: heading(base.textTheme.titleLarge),
      titleMedium: heading(base.textTheme.titleMedium)?.copyWith(fontSize: 18),
    );

    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: const BorderSide(color: line),
    );
    const pill = StadiumBorder();
    const buttonText = TextStyle(fontWeight: FontWeight.w700, fontSize: 14);
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      textTheme: textTheme,
      scaffoldBackgroundColor: paper,
      dividerTheme: const DividerThemeData(color: line),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        shape: cardShape,
        clipBehavior: Clip.antiAlias,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: ink,
        foregroundColor: brass2,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        shape: cardShape,
        titleTextStyle: textTheme.headlineSmall,
      ),
      popupMenuTheme: PopupMenuThemeData(color: card, shape: cardShape),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: pill,
          textStyle: buttonText.copyWith(
            fontFamily: ui,
            fontFamilyFallback: _fallback,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: pill,
          foregroundColor: ink,
          side: const BorderSide(color: Color(0x4D10291F)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: pill, foregroundColor: ink3),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: ink,
        foregroundColor: brass2,
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: card,
        selectedColor: ink,
        checkmarkColor: brass2,
        shape: pill,
        side: const BorderSide(color: line),
        // Only the colour may depend on the state: a chip ignores a state-dependent style.
        labelStyle: TextStyle(
          fontFamily: ui,
          fontFamilyFallback: _fallback,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected) ? brass2 : text,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        border: field(const Color(0x4010291F)),
        enabledBorder: field(const Color(0x4010291F)),
        focusedBorder: field(brass, 2),
        errorBorder: field(scheme.error),
        focusedErrorBorder: field(scheme.error, 2),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: ink,
        unselectedLabelColor: muted,
        indicatorColor: brass,
        dividerColor: line,
      ),
      dataTableTheme: DataTableThemeData(
        headingTextStyle: TextStyle(
          fontFamily: ui,
          fontFamilyFallback: _fallback,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: muted,
        ),
        dividerThickness: 0.6,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: brass,
        linearTrackColor: brassSoft,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: ink,
        contentTextStyle: TextStyle(color: onInk),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
