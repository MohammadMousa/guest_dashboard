import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import '../services/api_client.dart';

enum AuthStatus { loading, signedOut, signedIn, unreachable }

/// The server decides what a user may do; the permissions here only shape the menu.
class AuthState extends ChangeNotifier {
  static const _tokenKey = 'guest_token';

  final ApiClient api;
  AuthStatus _status = AuthStatus.loading;
  Profile? _user;

  AuthState(this.api) {
    api.onSessionEnded = _clear;
  }

  AuthStatus get status => _status;
  Profile? get user => _user;

  Future<void> restore() async {
    _status = AuthStatus.loading;
    notifyListeners();
    api.token = (await SharedPreferences.getInstance()).getString(_tokenKey);
    if (api.token == null) return _clear();
    try {
      _user = await api.me();
      _status = AuthStatus.signedIn;
      notifyListeners();
    } on ApiException catch (e) {
      if (e.status == 401) return _clear();
      // Keep the token: the session may well be valid once the server is back.
      _status = AuthStatus.unreachable;
      notifyListeners();
    }
  }

  Future<void> signIn(String username, String password) async {
    api.token = null;
    final result = await api.login(username, password);
    await _signedIn(result.token, result.user);
  }

  /// Opens a guest account and signs the guest in.
  Future<void> signUp(Map<String, String> details) async {
    api.token = null;
    final json =
        await api.post('/api/auth/sign-up', details) as Map<String, dynamic>;
    await _signedIn(
      json['token'] as String,
      Profile.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Future<void> _signedIn(String token, Profile user) async {
    api.token = token;
    _user = user;
    await (await SharedPreferences.getInstance()).setString(_tokenKey, token);
    _status = AuthStatus.signedIn;
    notifyListeners();
  }

  Future<void> signOut() async {
    try {
      await api.logout();
    } on ApiException {
      // Sign out here even if the server cannot be told.
    }
    await _clear();
  }

  Future<void> _clear() async {
    api.token = null;
    _user = null;
    _status = AuthStatus.signedOut;
    notifyListeners();
    await (await SharedPreferences.getInstance()).remove(_tokenKey);
  }
}
