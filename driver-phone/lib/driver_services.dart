import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shared preference keys for the driver app.
class DriverPrefs {
  const DriverPrefs._();

  static const token = 'token';
  static const user = 'user';
  static const biometricLogin = 'driver_biometric_login';
  static const biometricPrompted = 'driver_biometric_prompted';
}

/// Fingerprint / device-credential authentication for driver sign-in.
class BiometricAuth {
  static final LocalAuthentication _auth = LocalAuthentication();

  static bool get _supportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// True only when the phone has enrolled biometrics. Device PIN/pattern is
  /// still accepted by [authenticate] as a fallback.
  static Future<bool> isAvailable() async {
    if (!_supportedPlatform) return false;
    try {
      final supported = await _auth.isDeviceSupported();
      final biometrics = await _auth.canCheckBiometrics;
      return supported && biometrics;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate() async {
    if (!_supportedPlatform) return false;
    try {
      return await _auth.authenticate(
        localizedReason: 'Confirm it is you to sign in to DiDa Driver',
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}

/// Distinct, loud fare-result sounds played natively so they still work when
/// the app is in the background or the screen has turned off.
class PaymentSounds {
  const PaymentSounds._();

  static const _channel = MethodChannel('com.dida.driver_phone/feedback');

  static Future<void> success() async {
    await _play(true);
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {
      // Haptics are best effort.
    }
  }

  static Future<void> failure() async {
    await _play(false);
    try {
      await HapticFeedback.vibrate();
    } catch (_) {
      // Haptics are best effort.
    }
  }

  static Future<void> _play(bool valid) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      try {
        await SystemSound.play(
          valid ? SystemSoundType.click : SystemSoundType.alert,
        );
      } catch (_) {
        // Feedback is best effort.
      }
      return;
    }
    try {
      await _channel.invokeMethod(valid ? 'playSuccess' : 'playFailure');
    } catch (_) {
      // Feedback is best effort.
    }
  }
}

/// Keeps the driver app alive while online and, where possible, keeps the
/// screen awake so the NFC reader stays ready between fares.
class DriverBackground {
  const DriverBackground._();

  static const _channel = MethodChannel('com.dida.driver_phone/keepalive');

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> start() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod('start');
    } catch (_) {
      // The foreground service is a best-effort enhancement.
    }
  }

  static Future<void> stop() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod('stop');
    } catch (_) {
      // The foreground service is a best-effort enhancement.
    }
  }

  static Future<void> setScreenAwake(bool awake) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod('setScreenAwake', {'awake': awake});
    } catch (_) {
      // The wake flag is a best-effort enhancement.
    }
  }
}

/// Reads the saved driver session and biometric preference in one place.
class DriverSession {
  const DriverSession._();

  static Future<bool> biometricEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(DriverPrefs.biometricLogin) ?? false;
  }

  static Future<void> setBiometricEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(DriverPrefs.biometricLogin, enabled);
  }

  static Future<void> markBiometricPrompted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(DriverPrefs.biometricPrompted, true);
  }

  static Future<bool> biometricPrompted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(DriverPrefs.biometricPrompted) ?? false;
  }
}
