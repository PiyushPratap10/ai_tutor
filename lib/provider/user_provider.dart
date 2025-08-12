import 'package:flutter/material.dart';
import '../models/user.dart';
import '../api/auth_service.dart';

class UserProvider with ChangeNotifier {
  User? _user;
  bool _isLoading = false;

  User? get user => _user;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _user != null;

  /// Set user and notify
  void _setUser(User? user) {
    _user = user;
    notifyListeners();
  }

  /// Login and set state
  Future<void> login(String email, String password) async {
    _isLoading = true;
    notifyListeners();
    try {
      final loggedInUser = await AuthService.login(email: email, password: password);
      _setUser(loggedInUser);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Signup then login immediately
  Future<void> signup({
    required String username,
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      await AuthService.signup(
        username: username,
        firstName: firstName,
        lastName: lastName,
        email: email,
        password: password,
      );
      await login(email, password); // Auto-login after signup
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Load user from token on app start
  Future<void> loadUserFromToken() async {
    _isLoading = true;
    notifyListeners();
    try {
      final currentUser = await AuthService.getCurrentUser();
      _setUser(currentUser);
    } catch (e) {
      _setUser(null);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Logout
  Future<void> logout() async {
    await AuthService.logout();
    _setUser(null);
  }
}
