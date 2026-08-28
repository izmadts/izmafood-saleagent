import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../localization/app_strings.dart';

/// Holds the user's chosen display language (English/Urdu) and persists it
/// across app restarts - same storage mechanism ApiClient already uses for
/// the auth token (see services/api_client.dart), so no new dependency is
/// needed just for this. Every screen reads its text through `t(key)`
/// instead of hardcoding it directly, so toggling this rebuilds the whole
/// UI in the newly selected language.
class LocaleProvider extends ChangeNotifier {
  static const _storage = FlutterSecureStorage();
  static const _languageKey = 'app_language';

  // Urdu is the app's original/default language - anyone who hasn't picked
  // English yet keeps seeing exactly what they always have.
  bool _isEnglish = false;
  bool _isLoaded = false;

  bool get isEnglish => _isEnglish;
  bool get isLoaded => _isLoaded;

  LocaleProvider() {
    _load();
  }

  Future<void> _load() async {
    // Same defensive handling as ApiClient's token read - the Android
    // Keystore-backed encryption key this storage relies on can become
    // invalid on its own, and an unguarded read here would crash the app
    // on every launch. Falls back to the Urdu default if it can't be read.
    String? saved;
    try {
      saved = await _storage.read(key: _languageKey);
    } catch (_) {
      try {
        await _storage.deleteAll();
      } catch (_) {}
    }
    _isEnglish = saved == 'en';
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> setEnglish(bool value) async {
    _isEnglish = value;
    notifyListeners();
    try {
      await _storage.write(key: _languageKey, value: value ? 'en' : 'ur');
    } catch (_) {
      // Non-fatal - the toggle still works for this session, it just
      // won't persist across a restart if storage is broken.
    }
  }

  Future<void> toggle() => setEnglish(!_isEnglish);

  /// Looks up [key] in [AppStrings.map]. Falls back to Urdu if the English
  /// entry is somehow missing, and to the key itself if neither exists - a
  /// missing translation then shows up obviously (the raw key string) during
  /// testing instead of silently rendering blank.
  String t(String key) {
    final entry = AppStrings.map[key];
    if (entry == null) return key;
    if (_isEnglish) return entry['en'] ?? entry['ur'] ?? key;
    return entry['ur'] ?? entry['en'] ?? key;
  }
}
