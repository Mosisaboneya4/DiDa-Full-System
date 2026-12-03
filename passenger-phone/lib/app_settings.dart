import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n.dart';

/// Device-local preferences for the passenger app.
///
/// Language, notification preferences, and the biometric lock are stored on
/// the device only. Account data itself lives on the server.
class AppSettings extends ChangeNotifier {
  static const _languageKey = 'settings_language';
  static const _pushKey = 'settings_push_notifications';
  static const _tripUpdatesKey = 'settings_trip_updates';
  static const _paymentAlertsKey = 'settings_payment_alerts';
  static const _promotionsKey = 'settings_promotions';
  static const _biometricKey = 'settings_biometric_lock';

  String _languageCode = 'en';
  bool _pushNotifications = true;
  bool _tripUpdates = true;
  bool _paymentAlerts = true;
  bool _promotions = false;
  bool _biometricLock = false;
  bool _loaded = false;

  String get languageCode => _languageCode;
  bool get pushNotifications => _pushNotifications;
  bool get tripUpdates => _tripUpdates;
  bool get paymentAlerts => _paymentAlerts;
  bool get promotions => _promotions;
  bool get biometricLock => _biometricLock;
  bool get loaded => _loaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLanguage = prefs.getString(_languageKey);
    _languageCode = supportedLanguageCodes.contains(savedLanguage)
        ? savedLanguage!
        : 'en';
    _pushNotifications = prefs.getBool(_pushKey) ?? true;
    _tripUpdates = prefs.getBool(_tripUpdatesKey) ?? true;
    _paymentAlerts = prefs.getBool(_paymentAlertsKey) ?? true;
    _promotions = prefs.getBool(_promotionsKey) ?? false;
    _biometricLock = prefs.getBool(_biometricKey) ?? false;
    currentLanguageCode = _languageCode;
    _loaded = true;
  }

  Future<void> setLanguage(String code) async {
    if (!supportedLanguageCodes.contains(code) || code == _languageCode) {
      return;
    }
    _languageCode = code;
    currentLanguageCode = code;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_languageKey, code);
    notifyListeners();
  }

  Future<void> setPushNotifications(bool value) async {
    _pushNotifications = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pushKey, value);
    notifyListeners();
  }

  Future<void> setTripUpdates(bool value) async {
    _tripUpdates = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_tripUpdatesKey, value);
    notifyListeners();
  }

  Future<void> setPaymentAlerts(bool value) async {
    _paymentAlerts = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_paymentAlertsKey, value);
    notifyListeners();
  }

  Future<void> setPromotions(bool value) async {
    _promotions = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_promotionsKey, value);
    notifyListeners();
  }

  Future<void> setBiometricLock(bool value) async {
    _biometricLock = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_biometricKey, value);
    notifyListeners();
  }
}

final appSettings = AppSettings();

/// Thin wrapper around local_auth so screens and the app lock share the same
/// configuration.
class BiometricService {
  static final LocalAuthentication _auth = LocalAuthentication();

  static Future<bool> isAvailable() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final biometrics = await _auth.canCheckBiometrics;
      return supported || biometrics;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(
        localizedReason: tr('biometricPrompt'),
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}
