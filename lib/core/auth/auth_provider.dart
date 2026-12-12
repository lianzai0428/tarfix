import 'package:flutter/foundation.dart';
import 'auth_repository.dart';
import 'user_profile.dart';

import '../../features/resources/models/campus.dart';

// Shared authentication state provider accessible across all modules.
class AuthProvider extends ChangeNotifier {
  final AuthRepository _repository = AuthRepository();

  UserProfile? _profile;
  bool _isLoading = false;
  bool _isInitializing = true;
  String? _errorMessage;

  UserProfile? get profile => _profile;
  bool get isLoading => _isLoading;
  bool get isInitializing => _isInitializing;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _profile != null;

  // Restore existing session on app startup.
  Future<void> restoreSession() async {
    _isInitializing = true;
    notifyListeners();

    try {
      final user = _repository.currentUser;
      if (user != null) {
        _profile = await _repository.fetchUserProfile(user.id);
      } else {
        _profile = null;
      }
    } catch (e) {
      _profile = null;
      _errorMessage = e.toString();
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  // Authenticate user and load profile.
  Future<bool> login(String email, String password) async {
    _setLoading(true);
    try {
      _profile = await _repository.signIn(email: email, password: password);
      _errorMessage = null;
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Register a new reporter account.
  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    String? affiliation,
    String? campusId,
  }) async {
    _setLoading(true);
    try {
      _profile = await _repository.registerReporter(
        fullName: fullName,
        email: email,
        password: password,
        affiliation: affiliation,
        campusId: campusId,
      );
      _errorMessage = null;
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Trigger password reset email.
  Future<bool> resetPassword(String email) async {
    _setLoading(true);
    try {
      await _repository.sendPasswordResetEmail(email);
      _errorMessage = null;
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Sign out and clear local profile state.
  Future<void> logout() async {
    _setLoading(true);
    try {
      await _repository.signOut();
      _profile = null;
      _errorMessage = null;
    } finally {
      _setLoading(false);
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  Future<List<Campus>> getActiveCampuses() {
    return _repository.getActiveCampuses();
  }

}