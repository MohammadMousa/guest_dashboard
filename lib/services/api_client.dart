import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models.dart';

class ApiException implements Exception {
  final int status;

  /// Stable code from the backend; the UI translates it.
  final String code;
  final int? retryAfterSeconds;

  const ApiException(this.status, this.code, {this.retryAfterSeconds});

  @override
  String toString() => 'ApiException($status, $code)';
}

class ApiClient {
  final http.Client _http;
  String? token;

  /// Called when the server no longer accepts our session.
  void Function()? onSessionEnded;

  ApiClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  Future<({String token, Profile user})> login(
    String username,
    String password,
  ) async {
    final json = await _send(
      'POST',
      '/api/auth/login',
      body: {'username': username, 'password': password},
    );
    return (
      token: json['token'] as String,
      user: Profile.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Future<Profile> me() async =>
      Profile.fromJson(await getObject('/api/auth/me'));

  Future<void> logout() => _send('POST', '/api/auth/logout');

  Future<void> changePassword(String current, String next) => _send(
    'POST',
    '/api/auth/password',
    body: {'currentPassword': current, 'newPassword': next},
  );

  Future<Map<String, dynamic>> getObject(String path) async =>
      (await _send('GET', path)) as Map<String, dynamic>;

  Future<List<Map<String, dynamic>>> getList(String path) async =>
      ((await _send('GET', path)) as List).cast<Map<String, dynamic>>();

  /// Returns what the server created or changed, if it sent anything.
  Future<dynamic> post(String path, Object body) =>
      _send('POST', path, body: body);

  Future<dynamic> put(String path, Object body) =>
      _send('PUT', path, body: body);

  Future<dynamic> _send(String method, String path, {Object? body}) async {
    final sentToken = token;
    final request = http.Request(
      method,
      Uri.parse('${AppConfig.apiBaseUrl}$path'),
    );
    if (sentToken != null) {
      request.headers['Authorization'] = 'Bearer $sentToken';
    }
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _http.send(request),
      ).timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const ApiException(0, 'NETWORK');
    } on http.ClientException {
      throw const ApiException(0, 'NETWORK');
    }

    dynamic json;
    if (response.bodyBytes.isNotEmpty) {
      try {
        json = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        // For example an HTML error page from a proxy.
      }
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.statusCode != 204 && json == null) {
        throw ApiException(response.statusCode, 'BAD_RESPONSE');
      }
      return json;
    }
    final code =
        (json is Map ? json['code'] as String? : null) ?? 'REQUEST_FAILED';
    if (code == 'UNAUTHORIZED' && sentToken != null && sentToken == token) {
      onSessionEnded?.call();
    }
    throw ApiException(
      response.statusCode,
      code,
      retryAfterSeconds: int.tryParse(response.headers['retry-after'] ?? ''),
    );
  }
}
