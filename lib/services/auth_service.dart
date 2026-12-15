import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_user.dart';
import 'api_client.dart';

enum AuthStatus { loading, signedOut, signedIn, noProfile }

/// Keeps the login token and the signed-in user, so the UI can route by role.
class AuthService extends ChangeNotifier {
  AuthService() {
    _restore();
  }

  static const _tokenKey = 'mesatrack_token';

  final ApiClient _api = ApiClient.instance;

  AuthStatus _status = AuthStatus.loading;
  AppUser? _user;

  AuthStatus get status => _status;
  AppUser? get user => _user;
  int? get uid => _user?.id;

  /// On app start: reuse the saved token if it is still valid.
  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_tokenKey);
      if (saved == null) {
        _setSignedOut();
        return;
      }
      _api.token = saved;
      final data = await _api.get('/auth/me');
      _setSignedIn(AppUser.fromJson(data['user'] as Map<String, dynamic>));
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await signOut();
      } else {
        // Server unreachable: let the person try logging in again.
        _setSignedOut();
      }
    } catch (_) {
      _setSignedOut();
    }
  }

  Future<void> signIn(String email, String password) async {
    final data = await _api.post('/auth/login', {
      'email': email.trim(),
      'password': password,
    });
    await _accept(data);
  }

  /// Creates the first account for a restaurant: the owner.
  Future<void> registerOwner({
    required String name,
    required String email,
    required String password,
  }) async {
    final data = await _api.post('/auth/register-owner', {
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
    });
    await _accept(data);
  }

  Future<void> signOut() async {
    _api.token = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
    } catch (_) {}
    _setSignedOut();
  }

  Future<void> _accept(dynamic data) async {
    final token = data['token'] as String;
    _api.token = token;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
    } catch (_) {}
    _setSignedIn(AppUser.fromJson(data['user'] as Map<String, dynamic>));
  }

  void _setSignedIn(AppUser u) {
    _user = u;
    _status = AuthStatus.signedIn;
    notifyListeners();
  }

  void _setSignedOut() {
    _user = null;
    _status = AuthStatus.signedOut;
    notifyListeners();
  }
}
