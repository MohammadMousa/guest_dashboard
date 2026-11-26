import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Arabic switches the whole layout to right-to-left. The choice is kept per browser;
/// on first visit the browser's language decides.
class LocaleState extends ChangeNotifier {
  static const _key = 'guest_locale';

  Locale _locale = const Locale('en');
  Locale get locale => _locale;

  Future<void> load([String? deviceLanguage]) async {
    final saved = (await SharedPreferences.getInstance()).getString(_key);
    final code = saved ?? deviceLanguage;
    _locale = Locale(code == 'ar' ? 'ar' : 'en');
    notifyListeners();
  }

  Future<void> toggle() async {
    _locale = Locale(_locale.languageCode == 'ar' ? 'en' : 'ar');
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString(
      _key,
      _locale.languageCode,
    );
  }
}
