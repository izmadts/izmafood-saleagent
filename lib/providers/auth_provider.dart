import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

import '../models/agent_model.dart';
import '../navigation.dart';
import '../services/api_service.dart';
import '../services/fcm_service.dart';
import 'notification_provider.dart';

class AuthProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  Agent? _agent;
  bool _isLoading = false;
  bool _isCheckingSession = true;
  String? _error;

  Agent? get agent => _agent;
  bool get isLoading => _isLoading;
  bool get isCheckingSession => _isCheckingSession;
  String? get error => _error;
  bool get isAuthenticated => _agent != null;

  AuthProvider() {
    _apiService.onUnauthorized = _handleUnauthorized;
    _restoreSession();
  }

  void _handleUnauthorized() {
    if (_agent == null) return;
    _agent = null;
    _error = 'Your session ended. Please log in again.';
    notifyListeners();
    navigatorKey.currentState?.pushNamedAndRemoveUntil('/login', (route) => false);
  }

  Future<void> _restoreSession() async {
    _isCheckingSession = true;
    notifyListeners();

    if (await _apiService.isLoggedIn()) {
      try {
        _agent = await _apiService.getMe();
        if (_agent != null) {
          FcmService.instance.registerTokenWithBackend();
          NotificationProvider.instance?.refreshUnreadCount();
        }
      } catch (_) {
        _agent = null;
      }
    }

    _isCheckingSession = false;
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await _apiService.login(email, password, deviceName: _deviceName());
      _agent = result.agent;
      FcmService.instance.registerTokenWithBackend();
      NotificationProvider.instance?.refreshUnreadCount();
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required Map<String, String> fields,
    required RegisterImage cnicFrontImage,
    required RegisterImage cnicBackImage,
    required RegisterImage personalPhoto,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _apiService.registerAgent(
        fields: fields,
        cnicFrontImage: cnicFrontImage,
        cnicBackImage: cnicBackImage,
        personalPhoto: personalPhoto,
      );
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  String _deviceName() {
    if (kIsWeb) return 'Flutter Web';
    try {
      if (Platform.isAndroid) return 'Flutter Android';
      if (Platform.isIOS) return 'Flutter iOS';
      if (Platform.isWindows) return 'Flutter Windows';
    } catch (_) {}
    return 'Flutter App';
  }

  Future<void> refreshProfile() async {
    try {
      _agent = await _apiService.getMe();
      notifyListeners();
    } catch (_) {
      // Keep the last known profile if the refresh fails.
    }
  }

  Future<bool> updateProfile(Map<String, dynamic> fields) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _apiService.updateMe(fields);
      await refreshProfile();
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _apiService.changePassword(
        currentPassword: currentPassword,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    try {
      await _apiService.logout();
    } catch (_) {
      // Best-effort - token is cleared locally regardless.
    } finally {
      _agent = null;
      _error = null;
      notifyListeners();
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
