import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'config/app_config.dart';
import 'services/api_client.dart';
import 'state/auth_state.dart';
import 'state/locale_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppConfig.load();
  final locale = LocaleState();
  await locale.load(
    WidgetsBinding.instance.platformDispatcher.locale.languageCode,
  );
  final auth = AuthState(ApiClient())..restore();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: locale),
        ChangeNotifierProvider.value(value: auth),
      ],
      child: const GuestApp(),
    ),
  );
}
