import 'dart:convert';

import 'package:http/http.dart' as http;

/// Read from web/config.json at start-up, so one build works for any server.
class AppConfig {
  static String apiBaseUrl = 'http://localhost:8083';

  static Future<void> load() async {
    try {
      final response = await http
          .get(
            Uri.parse('config.json?t=${DateTime.now().millisecondsSinceEpoch}'),
          )
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final url = (data as Map<String, dynamic>)['apiBaseUrl'];
        if (url is String && url.isNotEmpty) apiBaseUrl = url;
      }
    } catch (_) {
      // Keep the local default.
    }
  }
}
