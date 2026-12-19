import 'dart:async';
import 'dart:convert';

import 'package:dida_ui/dida_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'driver_services.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://10.0.2.2:5000',
);
const _nfcChannel = MethodChannel('com.dida.driver_phone/nfc');

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

/// True when a JWT has passed its `exp` claim. Opaque or malformed tokens are
/// left for the server to validate.
bool isTokenExpired(
  String token, {
  Duration clockSkew = const Duration(seconds: 30),
}) {
  final parts = token.split('.');
  if (parts.length != 3) return false;
  try {
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    if (payload is! Map<String, dynamic>) return false;
    final exp = payload['exp'];
    if (exp is! num) return false;
    final expiresAt = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
    return DateTime.now().add(clockSkew).isAfter(expiresAt);
  } catch (_) {
    return false;
  }
}

class Api {
  /// Called with the token that was rejected when an authenticated request
  /// returns 401. The app clears the saved session and returns to login.
  static void Function(String token)? onSessionExpired;

  static Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    final headers = {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final uri = Uri.parse('$apiBaseUrl$path');
    final response = switch (method) {
      'GET' => await http.get(uri, headers: headers),
      'DELETE' => await http.delete(uri, headers: headers),
      'PUT' => await http.put(uri, headers: headers, body: jsonEncode(body ?? {})),
      _ => await http.post(uri, headers: headers, body: jsonEncode(body ?? {})),
    };

    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      data = <String, dynamic>{};
    }

    if (response.statusCode == 401 && token != null) {
      onSessionExpired?.call(token);
    }

    if (response.statusCode >= 400) {
      throw ApiException(
        (data['message'] ?? 'Request failed').toString(),
        response.statusCode,
      );
    }

    return data;
  }
}

Future<NfcAvailability> checkNfcAvailability() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return NfcAvailability.unsupported;
  }
  try {
    return await NfcManager.instance.checkAvailability();
  } catch (_) {
    return NfcAvailability.unsupported;
  }
}

String formatNfcUid(Uint8List bytes) {
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join()
      .toUpperCase();
  final parts = <String>[];
  for (var index = 0; index < hex.length; index += 2) {
    parts.add(
      hex.substring(index, index + 2 <= hex.length ? index + 2 : hex.length),
    );
  }
  return parts.join(':');
}

Future<void> stopNfcSession() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await NfcManager.instance.stopSession();
  } catch (_) {
    // The session may already be stopped.
  }
}

Future<void> openNfcSettings() async {
  try {
    await _nfcChannel.invokeMethod('openNfcSettings');
  } catch (_) {
    throw const ApiException(
      'Could not open the NFC settings. Open Settings > NFC and turn it on.',
    );
  }
}

String moneyText(dynamic value) {
  final amount = value is num
      ? value.toDouble()
      : double.tryParse('$value') ?? 0;
  return amount.toStringAsFixed(2);
}

DateTime? parseTripDate(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString())?.toLocal();
}

String tripTimeText(dynamic value) {
  final date = parseTripDate(value);
  if (date == null) return 'Recently';
  final now = DateTime.now();
  final sameDay =
      date.year == now.year && date.month == now.month && date.day == now.day;
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  if (sameDay) return 'Today · $hour:$minute';
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$month/$day · $hour:$minute';
}

String firstNameText(dynamic value) {
  final name = value?.toString().trim() ?? '';
  if (name.isEmpty) return 'Passenger';
  return name.split(RegExp(r'\s+')).first;
}

void main() => runApp(const DriverApp());

class DriverApp extends StatelessWidget {
  const DriverApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'DiDa Driver',
    theme: DidaTheme.dark,
    darkTheme: DidaTheme.dark,
    themeMode: ThemeMode.dark,
    home: const DriverHome(),
  );
}

class DriverHome extends StatefulWidget {
  const DriverHome({super.key});

  @override
  State<DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<DriverHome> {
  String? token;
  Map<String, dynamic>? user;
  bool loading = true;

  bool _biometricEnabled = false;
  bool _biometricAvailable = false;
  bool _biometricLocked = false;
  bool _authenticating = false;
  bool _biometricFailed = false;
  bool _showPasswordLogin = false;

  @override
  void initState() {
    super.initState();
    Api.onSessionExpired = _handleSessionExpired;
    _restore();
  }

  @override
  void dispose() {
    Api.onSessionExpired = null;
    super.dispose();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString(DriverPrefs.token);
    final savedUser = prefs.getString(DriverPrefs.user);
    final biometricSaved = prefs.getBool(DriverPrefs.biometricLogin) ?? false;
    final available = await BiometricAuth.isAvailable();

    Map<String, dynamic>? savedUserMap;
    if (savedUser != null) {
      try {
        savedUserMap = jsonDecode(savedUser) as Map<String, dynamic>;
      } catch (_) {
        savedUserMap = null;
      }
    }

    final hasSession =
        savedToken != null &&
        savedUserMap != null &&
        !isTokenExpired(savedToken);
    if (!hasSession && savedToken != null) {
      await prefs.remove(DriverPrefs.token);
      await prefs.remove(DriverPrefs.user);
    }

    if (!mounted) return;
    setState(() {
      token = hasSession ? savedToken : null;
      user = hasSession ? savedUserMap : null;
      _biometricAvailable = available;
      _biometricEnabled = biometricSaved;
      _biometricLocked = hasSession && biometricSaved;
      loading = false;
    });

    if (_biometricLocked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _unlockWithBiometrics();
      });
    }
  }

  Future<void> _login(String email, String password) async {
    final result = await Api.request(
      'POST',
      '/api/driver/login',
      body: {'email': email, 'password': password},
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(DriverPrefs.token, result['data']['token']);
    await prefs.setString(DriverPrefs.user, jsonEncode(result['data']['user']));
    if (!mounted) return;
    setState(() {
      token = result['data']['token'];
      user = result['data']['user'];
      _biometricLocked = false;
      _showPasswordLogin = false;
      _biometricFailed = false;
    });
    unawaited(_offerBiometricLogin());
  }

  Future<void> _offerBiometricLogin() async {
    if (_biometricEnabled) return;
    if (!await BiometricAuth.isAvailable()) return;
    if (await DriverSession.biometricPrompted()) return;
    if (!mounted) return;

    final enable = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Use fingerprint to sign in?'),
        content: const Text(
          'Next time you open DiDa Driver, you can unlock with your '
          'fingerprint instead of typing your password.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Enable'),
          ),
        ],
      ),
    );
    await DriverSession.markBiometricPrompted();
    if (enable != true) return;

    final ok = await BiometricAuth.authenticate();
    if (!ok) return;
    await DriverSession.setBiometricEnabled(true);
    if (!mounted) return;
    setState(() => _biometricEnabled = true);
  }

  Future<void> _unlockWithBiometrics() async {
    if (_authenticating || token == null) return;
    if (!_biometricAvailable) {
      setState(() => _biometricFailed = true);
      return;
    }
    setState(() {
      _authenticating = true;
      _biometricFailed = false;
    });
    final ok = await BiometricAuth.authenticate();
    if (!mounted) return;
    setState(() {
      _authenticating = false;
      if (ok) {
        _biometricLocked = false;
        _showPasswordLogin = false;
      } else {
        _biometricFailed = true;
      }
    });
  }

  Future<void> _setBiometric(bool enabled) async {
    if (!enabled) {
      await DriverSession.setBiometricEnabled(false);
      if (mounted) setState(() => _biometricEnabled = false);
      return;
    }
    if (!_biometricAvailable) {
      _showMessage(
        'Fingerprint is not set up on this phone. Add a fingerprint in '
        'Android settings first.',
      );
      return;
    }
    final ok = await BiometricAuth.authenticate();
    if (!ok) return;
    await DriverSession.setBiometricEnabled(true);
    await DriverSession.markBiometricPrompted();
    if (!mounted) return;
    setState(() => _biometricEnabled = true);
  }

  void _usePasswordInstead() {
    setState(() {
      _showPasswordLogin = true;
      _biometricLocked = false;
      _biometricFailed = false;
    });
  }

  Future<void> _updateUser(Map<String, dynamic> updated) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(DriverPrefs.user, jsonEncode(updated));
    if (mounted) setState(() => user = updated);
  }

  Future<void> _logout() async {
    await DriverBackground.stop();
    await DriverBackground.setScreenAwake(false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    setState(() {
      token = null;
      user = null;
      _biometricEnabled = false;
      _biometricLocked = false;
      _showPasswordLogin = false;
      _biometricFailed = false;
    });
  }

  /// Called by [Api] when an authenticated request is rejected. Skipping
  /// callbacks from an older token avoids logging out a fresh session.
  void _handleSessionExpired(String rejectedToken) {
    if (rejectedToken != token || token == null) return;
    unawaited(_expireSession());
  }

  Future<void> _expireSession() async {
    if (!mounted || token == null) return;
    setState(() {
      token = null;
      user = null;
      _biometricLocked = false;
      _showPasswordLogin = false;
      _biometricFailed = false;
    });
    await DriverBackground.stop();
    await DriverBackground.setScreenAwake(false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(DriverPrefs.token);
    await prefs.remove(DriverPrefs.user);
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Session expired. Please sign in again.')),
      );
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (token == null) {
      return LoginPage(onLogin: _login);
    }
    if (_showPasswordLogin) {
      return LoginPage(
        onLogin: _login,
        onBiometricLogin: _biometricEnabled && _biometricAvailable
            ? _unlockWithBiometrics
            : null,
      );
    }
    if (_biometricLocked) {
      return BiometricLockPage(
        name: user?['fullName']?.toString() ?? 'Driver',
        busy: _authenticating,
        failed: _biometricFailed,
        canUseBiometrics: _biometricAvailable,
        onUnlock: _unlockWithBiometrics,
        onUsePassword: _usePasswordInstead,
        onLogout: _logout,
      );
    }
    return Dashboard(
      token: token!,
      user: user!,
      onLogout: _logout,
      onUserChanged: _updateUser,
      biometricEnabled: _biometricEnabled,
      onBiometricChanged: _setBiometric,
    );
  }
}

class LoginPage extends StatefulWidget {
  final Future<void> Function(String, String) onLogin;
  final Future<void> Function()? onBiometricLogin;

  const LoginPage({super.key, required this.onLogin, this.onBiometricLogin});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(text: 'john.driver@dida.com');
  final password = TextEditingController(text: 'password123');
  bool busy = false;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() => busy = true);
    try {
      await widget.onLogin(email.text.trim(), password.text);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        color: DidaColors.accent,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        DidaIcons.bus,
                        color: DidaColors.onAccent,
                        size: 30,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'DiDa Driver',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.8,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Collect fares. Keep the bus moving.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 28),
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: email,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            prefixIcon: Icon(DidaIcons.mail),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: password,
                          obscureText: true,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => busy ? null : submit(),
                          decoration: const InputDecoration(
                            labelText: 'Password',
                            prefixIcon: Icon(DidaIcons.lock),
                          ),
                        ),
                        const SizedBox(height: 20),
                        PrimaryButton(
                          label: 'Sign in',
                          loading: busy,
                          onPressed: submit,
                        ),
                        if (widget.onBiometricLogin != null) ...[
                          const SizedBox(height: 4),
                          TextButton.icon(
                            onPressed: busy ? null : widget.onBiometricLogin,
                            icon: const Icon(DidaIcons.fingerprint, size: 19),
                            label: const Text('Sign in with fingerprint'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BiometricLockPage extends StatelessWidget {
  const BiometricLockPage({
    super.key,
    required this.name,
    required this.busy,
    required this.failed,
    required this.canUseBiometrics,
    required this.onUnlock,
    required this.onUsePassword,
    required this.onLogout,
  });

  final String name;
  final bool busy;
  final bool failed;
  final bool canUseBiometrics;
  final VoidCallback onUnlock;
  final VoidCallback onUsePassword;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DidaColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                      color: DidaColors.accent.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: DidaColors.accent.withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Icon(
                      DidaIcons.fingerprint,
                      size: 46,
                      color: DidaColors.accent,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Welcome back',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.titleLarge?.copyWith(color: DidaColors.accent),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    canUseBiometrics
                        ? 'Unlock with your fingerprint to start collecting fares.'
                        : 'Fingerprint unlock is not available right now. '
                              'Use your password instead.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (failed) ...[
                    const SizedBox(height: 14),
                    Text(
                      canUseBiometrics
                          ? 'Fingerprint was not recognized. Try again.'
                          : 'Use your password to continue.',
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: DidaColors.error),
                    ),
                  ],
                  const SizedBox(height: 28),
                  PrimaryButton(
                    label: canUseBiometrics
                        ? 'Unlock with fingerprint'
                        : 'Fingerprint unavailable',
                    icon: DidaIcons.fingerprint,
                    loading: busy,
                    onPressed: canUseBiometrics && !busy ? onUnlock : null,
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: busy ? null : onUsePassword,
                    child: const Text('Use password instead'),
                  ),
                  TextButton(
                    onPressed: busy ? null : onLogout,
                    child: const Text('Log out'),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'DiDa keeps running while you are online.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Dashboard extends StatefulWidget {
  final String token;
  final Map<String, dynamic> user;
  final VoidCallback onLogout;
  final Future<void> Function(Map<String, dynamic>) onUserChanged;
  final bool biometricEnabled;
  final Future<void> Function(bool enabled) onBiometricChanged;

  const Dashboard({
    super.key,
    required this.token,
    required this.user,
    required this.onLogout,
    required this.onUserChanged,
    required this.biometricEnabled,
    required this.onBiometricChanged,
  });

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> with WidgetsBindingObserver {
  static final _selectAid = Uint8List.fromList(const [
    0x00,
    0xA4,
    0x04,
    0x00,
    0x08,
    0xF0,
    0x44,
    0x49,
    0x44,
    0x41,
    0x50,
    0x41,
    0x59,
    0x00,
  ]);

  int _tab = 0;
  Map<String, dynamic>? assignment;
  Map<String, dynamic>? summary;
  late Map<String, dynamic> _user = Map<String, dynamic>.from(widget.user);
  bool online = false;
  bool busy = false;
  NfcAvailability? nfcAvailability;

  final _externalController = TextEditingController();
  final _externalFocus = FocusNode();
  final List<Map<String, dynamic>> _sessionTrips = [];

  bool _checking = true;
  bool _sessionActive = false;
  bool _processing = false;
  bool _externalMode = false;
  bool _disabledDialogOpen = false;
  Map<String, dynamic>? _result;
  bool _resultValid = false;
  String? _readerMessage;
  Timer? _restartTimer;
  bool _backgroundActive = false;
  Timer? _locationTimer;
  bool _locationSyncing = false;
  StreamSubscription<Position>? _locationStream;
  Position? _latestPosition;
  DateTime? _latestPositionAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _loadProfile();
    _checkNfc();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _restartTimer?.cancel();
    _externalController.dispose();
    _externalFocus.dispose();
    unawaited(stopNfcSession());
    unawaited(DriverBackground.stop());
    unawaited(DriverBackground.setScreenAwake(false));
    unawaited(_stopLocationTracking());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // Keep the reader session alive while the app is in the background so a
      // tap can still be processed.
      return;
    }
    if (state == AppLifecycleState.resumed) {
      if (online) {
        unawaited(_startLocationTracking());
      }
    }
    if (state == AppLifecycleState.resumed && _result == null && !_processing) {
      if (nfcAvailability == NfcAvailability.enabled &&
          !_externalMode &&
          _tab == 0 &&
          _sessionActive) {
        unawaited(_restartReader());
      } else {
        _checkNfc();
      }
    }
  }

  Future<void> _load() async {
    try {
      final a = await Api.request(
        'GET',
        '/api/driver/assigned-route',
        token: widget.token,
      );
      final s = await Api.request(
        'GET',
        '/api/driver/trip-summary',
        token: widget.token,
      );
      if (!mounted) return;
      setState(() {
        assignment = a['data'] as Map<String, dynamic>?;
        summary = s['data'] as Map<String, dynamic>?;
        online = assignment?['isOnline'] == true;
      });
      if (online) {
        await _startLocationTracking();
      }
      await _syncBackgroundMode();
      if (!online) {
        await _stopLocationTracking();
      }
    } catch (e) {
      _showMessage(e);
    }
  }

  Future<void> _syncBackgroundMode() async {
    if (online == _backgroundActive) return;
    _backgroundActive = online;
    if (online) {
      await DriverBackground.start();
      await DriverBackground.setScreenAwake(true);
    } else {
      await DriverBackground.setScreenAwake(false);
      await DriverBackground.stop();
    }
  }

  Future<void> _checkNfc() async {
    if (!mounted) return;
    setState(() => _checking = true);
    final availability = await checkNfcAvailability();
    if (!mounted) return;

    setState(() {
      nfcAvailability = availability;
      _checking = false;
      if (availability == NfcAvailability.unsupported) {
        _externalMode = true;
      }
    });

    if (availability == NfcAvailability.enabled &&
        !_externalMode &&
        _result == null &&
        _tab == 0) {
      await _startReader();
    } else if (availability == NfcAvailability.disabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showDisabledDialog();
      });
    }
  }

  Future<void> _showDisabledDialog() async {
    if (_disabledDialogOpen || !mounted) return;
    _disabledDialogOpen = true;
    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('NFC is turned off'),
        content: const Text(
          'Turn on NFC to read passenger cards and phones, or use an external reader.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'external'),
            child: const Text('Use external reader'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'settings'),
            child: const Text('Open settings'),
          ),
        ],
      ),
    );
    _disabledDialogOpen = false;
    if (!mounted) return;

    if (action == 'settings') {
      try {
        await openNfcSettings();
      } catch (e) {
        _showMessage(e);
      }
    } else if (action == 'external') {
      setState(() => _externalMode = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _externalFocus.requestFocus();
      });
    }
  }

  Future<void> _startReader() async {
    if (nfcAvailability != NfcAvailability.enabled ||
        _sessionActive ||
        _processing ||
        _result != null ||
        _externalMode ||
        _tab != 0) {
      return;
    }

    setState(() {
      _readerMessage = null;
      _sessionActive = true;
    });

    try {
      await NfcManager.instance.startSession(
        pollingOptions: {NfcPollingOption.iso14443},
        onDiscovered: (tag) {
          unawaited(_handleTag(tag));
        },
      );
    } catch (e) {
      await _stopSession();
      if (!mounted) return;
      setState(
        () => _readerMessage =
            'Could not start the NFC reader. Check that NFC is on and try again.',
      );
    }
  }

  Future<void> _restartReader() async {
    await _stopSession();
    if (!mounted) return;
    await _startReader();
  }

  Future<void> _handleTag(NfcTag tag) async {
    if (!_sessionActive || _processing) return;

    setState(() {
      _processing = true;
      _readerMessage = null;
    });
    await _stopSession();

    try {
      final isoDep = IsoDepAndroid.from(tag);
      if (isoDep != null) {
        try {
          final response = await isoDep.transceive(_selectAid);
          final phoneToken = _parsePhoneToken(response);
          if (phoneToken != null) {
            await _submit({'token': phoneToken, 'source': 'phone'});
            return;
          }
        } catch (_) {
          // Not a DiDa phone pass; fall back to the card UID.
        }
      }

      final androidTag = NfcTagAndroid.from(tag);
      if (androidTag == null || androidTag.id.isEmpty) {
        if (!mounted) return;
        setState(() {
          _processing = false;
          _readerMessage = 'Could not read this card. Try again.';
        });
        _scheduleRestart();
        return;
      }

      await _submit({'cardUID': formatNfcUid(androidTag.id), 'source': 'card'});
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _readerMessage = 'Could not read this card. Try again.';
      });
      _scheduleRestart();
    }
  }

  String? _parsePhoneToken(Uint8List response) {
    if (response.length < 3) return null;
    final sw1 = response[response.length - 2];
    final sw2 = response[response.length - 1];
    if (sw1 != 0x90 || sw2 != 0x00) return null;

    final payload = response.sublist(0, response.length - 2);
    final token = String.fromCharCodes(payload).trim().toLowerCase();
    return RegExp(r'^[a-f0-9]{32}$').hasMatch(token) ? token : null;
  }

  Future<void> _submit(Map<String, dynamic> body) async {
    setState(() {
      _processing = true;
      _readerMessage = null;
    });

    try {
      final result = await Api.request(
        'POST',
        '/api/driver/verify-card',
        token: widget.token,
        body: body,
      );
      final valid = result['valid'] == true;
      await _feedback(valid);
      if (!mounted) return;

      if (valid) {
        final route = assignment?['assignedBusId']?['assignedRouteId'];
        _sessionTrips.insert(0, {
          'passengerName': result['passengerName'],
          'fareAmount': result['fareAmount'],
          'createdAt': DateTime.now().toIso8601String(),
          'routeName': route?['routeName'],
          'paymentMethod': body.containsKey('token') ? 'phone' : 'card',
        });
        unawaited(_load());
      }

      setState(() {
        _processing = false;
        _result = result;
        _resultValid = valid;
      });
      _scheduleRestart();
    } catch (e) {
      await _feedback(false);
      if (!mounted) return;

      setState(() {
        _processing = false;
        _result = {
          'valid': false,
          'reason': e is ApiException
              ? e.message
              : 'Could not reach the server. Try again.',
        };
        _resultValid = false;
      });
      _scheduleRestart();
    }
  }

  Future<void> _feedback(bool valid) async {
    if (valid) {
      await PaymentSounds.success();
    } else {
      await PaymentSounds.failure();
    }
  }

  void _scheduleRestart() {
    _restartTimer?.cancel();
    _restartTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() {
        _result = null;
        _resultValid = false;
        _readerMessage = null;
        _processing = false;
      });
      if (_externalMode) {
        _externalFocus.requestFocus();
      } else {
        _startReader();
      }
    });
  }

  Future<void> _submitExternal() async {
    final uid = _externalController.text.trim();
    if (uid.isEmpty) return;
    _externalController.clear();
    await _submit({'cardUID': uid, 'source': 'card'});
  }

  Future<void> _toggleExternal(bool value) async {
    _restartTimer?.cancel();
    setState(() {
      _externalMode = value;
      _result = null;
      _readerMessage = null;
    });

    if (value) {
      await _stopSession();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _externalFocus.requestFocus();
      });
    } else {
      await _startReader();
    }
  }

  Future<void> _stopSession() async {
    if (mounted) setState(() => _sessionActive = false);
    await stopNfcSession();
  }

  Future<void> _status() async {
    setState(() => busy = true);
    try {
      final goingOnline = !online;
      await Api.request(
        'POST',
        goingOnline ? '/api/driver/go-online' : '/api/driver/go-offline',
        token: widget.token,
      );
      setState(() => online = goingOnline);
      if (goingOnline) {
        await _startLocationTracking();
      }
      await _syncBackgroundMode();
      if (!goingOnline) {
        await _stopLocationTracking();
      }
    } catch (e) {
      _showMessage(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> _ensureLocationPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  Future<void> _startLocationTracking() async {
    final granted = await _ensureLocationPermission();
    if (granted) {
      // Upgrade the keep-alive service so the heartbeat keeps running while
      // the app is backgrounded or the screen is locked.
      await DriverBackground.start();
      // A stream gives us every fix the phone produces, including a fresh fix
      // immediately after the driver goes online. We still post on a timer so
      // a stationary bus keeps refreshing its heartbeat.
      _locationStream ??=
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 0,
            ),
          ).listen(
            (position) {
              _latestPosition = position;
              _latestPositionAt = DateTime.now();
            },
            onError: (_) {},
            cancelOnError: false,
          );
    }
    await _syncDriverLocation();
    _locationTimer ??= Timer.periodic(const Duration(seconds: 10), (_) {
      unawaited(_syncDriverLocation());
    });
  }

  Future<void> _stopLocationTracking() async {
    _locationTimer?.cancel();
    _locationTimer = null;
    final stream = _locationStream;
    _locationStream = null;
    await stream?.cancel();
    _latestPosition = null;
    _latestPositionAt = null;
  }

  bool _positionIsFresh(Position position) {
    final age = DateTime.now().difference(position.timestamp).abs();
    return age <= const Duration(seconds: 20);
  }

  Future<void> _syncDriverLocation() async {
    if (_locationSyncing) return;
    _locationSyncing = true;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return;
      }

      var position = _latestPosition;
      final receivedAt = _latestPositionAt;
      final cachedIsFresh =
          position != null &&
          receivedAt != null &&
          DateTime.now().difference(receivedAt) <= const Duration(seconds: 20);

      if (!cachedIsFresh) {
        try {
          position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
            ),
          ).timeout(const Duration(seconds: 8));
        } catch (_) {
          // Never fall back to a cached "last known" position here. Posting an
          // old fix would stamp it with a new server time and make a stopped
          // bus look live.
          return;
        }
        if (_positionIsFresh(position)) {
          _latestPosition = position;
          _latestPositionAt = DateTime.now();
        }
      }

      if (!_positionIsFresh(position)) return;

      // Send every heartbeat even when the bus is stationary so passengers do
      // not hide the driver after the freshness window expires.
      await Api.request(
        'POST',
        '/api/driver/location',
        token: widget.token,
        body: {'latitude': position.latitude, 'longitude': position.longitude},
      );
    } catch (_) {
      // Location tracking is best effort.
    } finally {
      _locationSyncing = false;
    }
  }

  void _selectTab(int index) {
    if (index == _tab) return;
    setState(() => _tab = index);
    if (index == 0) {
      _checkNfc();
    } else {
      unawaited(_stopSession());
    }
  }

  void _showMessage(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(e.toString())));
  }

  String get _routeName {
    final route = assignment?['assignedBusId']?['assignedRouteId'];
    return route?['routeName']?.toString() ?? 'No route assigned';
  }

  String get _plateNumber {
    return assignment?['assignedBusId']?['plateNumber']?.toString() ?? 'No bus';
  }

  List<double> get _sparkline {
    final recent = (summary?['recentTrips'] as List?) ?? const [];
    final values = recent
        .map(
          (trip) => trip['fareAmount'] is num
              ? (trip['fareAmount'] as num).toDouble()
              : 0.0,
        )
        .toList()
        .reversed
        .toList();
    if (values.isEmpty) return const [0, 0];
    if (values.length == 1) return [values.first, values.first];
    return values;
  }

  String get _readerHeadline {
    if (_checking) return 'Checking reader...';
    if (nfcAvailability == NfcAvailability.unsupported) {
      return 'External reader ready';
    }
    if (nfcAvailability == NfcAvailability.disabled) return 'NFC is turned off';
    if (_externalMode) return 'External reader';
    if (_processing) return 'Reading...';
    if (!online) return "You're offline";
    if (!_sessionActive) return 'Reader paused';
    return 'Ready. Tap card or phone';
  }

  String get _readerSubtitle {
    if (_checking) return 'Checking this phone for NFC support.';
    if (nfcAvailability == NfcAvailability.unsupported) {
      return 'Use a USB or OTG keyboard-wedge reader.';
    }
    if (nfcAvailability == NfcAvailability.disabled) {
      return 'Turn on NFC in settings to read cards and phones.';
    }
    if (_externalMode) return 'Scan the card or type its ID, then press Enter.';
    if (_processing) return 'Reading the passenger pass.';
    if (!online) return 'Slide to go online to start accepting fares.';
    if (!_sessionActive) {
      return 'The reader is paused. Tap retry to start again.';
    }
    return 'Hold the passenger card or phone near the back of this phone.';
  }

  @override
  Widget build(BuildContext context) {
    if (_result != null) return _resultOverlay();

    return Scaffold(
      backgroundColor: DidaColors.background,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _tab,
          children: [
            _homeView(),
            _HistoryView(
              recentTrips: (summary?['recentTrips'] as List?) ?? const [],
              sessionTrips: _sessionTrips,
              onRefresh: _load,
            ),
            _profileView(),
          ],
        ),
      ),
      bottomNavigationBar: DidaBottomNav(
        items: const [
          DidaNavItem(icon: DidaIcons.home, label: 'Home'),
          DidaNavItem(icon: DidaIcons.trips, label: 'History'),
          DidaNavItem(icon: DidaIcons.profile, label: 'Profile'),
        ],
        selectedIndex: _tab,
        onSelected: _selectTab,
      ),
    );
  }

  Widget _homeView() {
    final tripsToday = summary?['totalTrips'] ?? 0;
    final revenue = summary?['totalRevenue'] ?? 0;
    final ringColor = online ? DidaColors.accent : DidaColors.textSecondary;
    final ringActive =
        online &&
        _sessionActive &&
        nfcAvailability == NfcAvailability.enabled &&
        !_externalMode;

    return RefreshIndicator(
      onRefresh: _load,
      color: DidaColors.accent,
      backgroundColor: DidaColors.surface,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: DidaColors.surface2,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: DidaColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          DidaIcons.bus,
                          size: 16,
                          color: DidaColors.textSecondary,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            '$_routeName · $_plateNumber',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: DidaColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                CircleIconButton(
                  icon: DidaIcons.bell,
                  onTap: () => _showMessage('Notifications are coming soon'),
                  tooltip: 'Notifications',
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _selectTab(2),
                  child: AppAvatar(
                    name: widget.user['fullName']?.toString() ?? 'Driver',
                    size: 44,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                const SizedBox(height: 8),
                SlideToGoOnline(
                  value: online,
                  busy: busy,
                  onChanged: (_) => _status(),
                ),
                const SizedBox(height: 14),
                Center(
                  child: NfcPulseRing(
                    icon: DidaIcons.nfc,
                    size: 286,
                    active: ringActive,
                    color: ringColor,
                    iconSize: 58,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _readerHeadline,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: online
                        ? DidaColors.textPrimary
                        : DidaColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _readerSubtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (_readerMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: DidaColors.error.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: DidaColors.error.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          DidaIcons.warning,
                          size: 19,
                          color: DidaColors.error,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            _readerMessage!,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: DidaColors.error),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (nfcAvailability == NfcAvailability.enabled)
                    TextButton(
                      onPressed: _processing ? null : _startReader,
                      child: const Text('Try again'),
                    ),
                ],
                if (nfcAvailability == NfcAvailability.disabled) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        await openNfcSettings();
                      } catch (e) {
                        _showMessage(e);
                      }
                    },
                    icon: const Icon(DidaIcons.gear),
                    label: const Text('Open NFC settings'),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: StatCard(
                        label: 'Trips today',
                        value: '$tripsToday',
                        data: _sparkline,
                        icon: DidaIcons.bus,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StatCard(
                        label: 'Revenue (ETB)',
                        value: moneyText(revenue),
                        data: _sparkline,
                        icon: DidaIcons.coins,
                      ),
                    ),
                  ],
                ),
                if (nfcAvailability != NfcAvailability.unsupported)
                  TextButton.icon(
                    onPressed: _checking
                        ? null
                        : () => _toggleExternal(!_externalMode),
                    icon: Icon(
                      _externalMode ? DidaIcons.close : DidaIcons.scan,
                      size: 17,
                    ),
                    label: Text(
                      _externalMode
                          ? 'Hide external reader'
                          : 'Use external reader',
                    ),
                  ),
                if (_externalMode) ...[
                  const SizedBox(height: 6),
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _externalController,
                          focusNode: _externalFocus,
                          autofocus: true,
                          textInputAction: TextInputAction.done,
                          textCapitalization: TextCapitalization.characters,
                          onSubmitted: (_) => _submitExternal(),
                          decoration: const InputDecoration(
                            labelText: 'Card ID',
                            hintText:
                                'Scan the card or type its ID, then press Enter',
                            prefixIcon: Icon(DidaIcons.identification),
                          ),
                        ),
                        const SizedBox(height: 10),
                        PrimaryButton(
                          label: 'Verify card',
                          icon: DidaIcons.check,
                          loading: _processing,
                          onPressed: _submitExternal,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'The field stays focused so a keyboard-wedge reader can submit card IDs without tapping.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultOverlay() {
    final valid = _resultValid;
    final background = valid ? DidaColors.accent : DidaColors.error;
    final foreground = valid ? DidaColors.onAccent : Colors.white;

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child:
                Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 144,
                          height: 144,
                          decoration: BoxDecoration(
                            color: foreground.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            valid ? DidaIcons.check : DidaIcons.close,
                            size: 88,
                            color: foreground,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          valid ? 'Fare paid' : 'Payment declined',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(
                                color: foreground,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 14),
                        if (valid) ...[
                          Text(
                            _result?['passengerName']?.toString() ??
                                'Passenger',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(color: foreground),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '-${moneyText(_result?['fareAmount'])} ETB',
                            style: Theme.of(context).textTheme.displayMedium
                                ?.copyWith(color: foreground, fontSize: 42),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Remaining ${moneyText(_result?['remainingBalance'])} ETB',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: foreground.withValues(alpha: 0.68),
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ] else
                          Text(
                            _result?['reason']?.toString() ??
                                'Payment was not accepted.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  color: foreground,
                                  fontSize: 26,
                                  height: 1.25,
                                ),
                          ),
                        const SizedBox(height: 28),
                        Text(
                          'Reader restarts automatically...',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: foreground.withValues(alpha: 0.62),
                              ),
                        ),
                      ],
                    )
                    .animate()
                    .fadeIn(duration: 200.ms)
                    .scale(
                      begin: const Offset(0.94, 0.94),
                      duration: 220.ms,
                      curve: Curves.easeOutCubic,
                    ),
          ),
        ),
      ),
    );
  }

  Future<void> _loadProfile() async {
    try {
      final result = await Api.request(
        'GET',
        '/api/driver/profile',
        token: widget.token,
      );
      if (!mounted) return;
      final updated = Map<String, dynamic>.from(result['data'] as Map);
      setState(() => _user = updated);
      await widget.onUserChanged(updated);
    } catch (_) {
      // The cached profile stays usable while offline.
    }
  }

  Future<void> _openEditProfile() async {
    final updated = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _EditProfilePage(token: widget.token, user: _user),
      ),
    );
    if (updated == null || !mounted) return;
    setState(() => _user = updated);
    await widget.onUserChanged(updated);
    if (mounted) _showMessage('Profile updated successfully');
  }

  Future<void> _openComplaint() async {
    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => _ComplaintPage(token: widget.token)),
    );
    if (submitted == true && mounted) {
      _showMessage('Complaint submitted successfully');
    }
  }

  Widget _profileView() {
    final name = _user['fullName']?.toString() ?? 'Driver';
    final email = _user['email']?.toString() ?? '';
    final phone = _user['phone']?.toString() ?? '';

    return ListView(
      padding: const EdgeInsets.only(bottom: 22),
      children: [
        const AppTopBar(title: 'Profile', subtitle: 'Driver account'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              AppCard(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    AppAvatar(name: name),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            phone.isNotEmpty ? phone : email,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const PillBadge(label: 'DRIVER'),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ProfileRow(
                      icon: DidaIcons.edit,
                      label: 'Edit profile',
                      onTap: _openEditProfile,
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.bus,
                      label: 'Assigned route',
                      trailing: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 150),
                        child: Text(
                          _routeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                      onTap: () => _selectTab(0),
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.bell,
                      label: 'Notifications',
                      onTap: () =>
                          _showMessage('Notifications are coming soon'),
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.fileText,
                      label: 'Give complaint',
                      onTap: _openComplaint,
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.question,
                      label: 'Help',
                      onTap: () => _showMessage('Help is coming soon'),
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.signOut,
                      label: 'Log out',
                      danger: true,
                      trailing: const SizedBox.shrink(),
                      onTap: widget.onLogout,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ProfileRow(
                      icon: DidaIcons.fingerprint,
                      label: 'Fingerprint login',
                      onTap: () => unawaited(
                        widget.onBiometricChanged(!widget.biometricEnabled),
                      ),
                      trailing: Switch(
                        value: widget.biometricEnabled,
                        activeThumbColor: DidaColors.accent,
                        onChanged: (value) =>
                            unawaited(widget.onBiometricChanged(value)),
                      ),
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.checkCircle,
                      label: 'Test fare paid sound',
                      onTap: () => unawaited(PaymentSounds.success()),
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.warning,
                      label: 'Test payment declined sound',
                      onTap: () => unawaited(PaymentSounds.failure()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'DiDa Driver · 1.0.0',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HistoryView extends StatefulWidget {
  const _HistoryView({
    required this.recentTrips,
    required this.sessionTrips,
    required this.onRefresh,
  });

  final List<dynamic> recentTrips;
  final List<Map<String, dynamic>> sessionTrips;
  final Future<void> Function() onRefresh;

  @override
  State<_HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<_HistoryView> {
  int _range = 0;

  static const _labels = ['Daily', 'Weekly'];

  List<Map<String, dynamic>> get _combined {
    final combined = <Map<String, dynamic>>[...widget.sessionTrips];

    for (final trip in widget.recentTrips) {
      if (trip is! Map) continue;
      final map = Map<String, dynamic>.from(trip);
      final date = parseTripDate(map['createdAt']);
      final duplicate = widget.sessionTrips.any((local) {
        final localDate = parseTripDate(local['createdAt']);
        if (localDate == null || date == null) return false;
        final sameMinute =
            localDate.year == date.year &&
            localDate.month == date.month &&
            localDate.day == date.day &&
            localDate.hour == date.hour &&
            localDate.minute == date.minute;
        return sameMinute &&
            moneyText(local['fareAmount']) == moneyText(map['fareAmount']);
      });
      if (!duplicate) combined.add(map);
    }

    combined.sort((a, b) {
      final aDate = parseTripDate(a['createdAt']);
      final bDate = parseTripDate(b['createdAt']);
      return (bDate ?? DateTime(2000)).compareTo(aDate ?? DateTime(2000));
    });
    return combined;
  }

  List<Map<String, dynamic>> get _filtered {
    final now = DateTime.now();
    final cutoff = _range == 0
        ? DateTime(now.year, now.month, now.day)
        : now.subtract(const Duration(days: 7));
    return _combined.where((trip) {
      final date = parseTripDate(trip['createdAt']);
      return date != null && !date.isBefore(cutoff);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final trips = _filtered;
    final total = trips.fold<double>(0, (sum, trip) {
      final value = trip['fareAmount'];
      return sum + (value is num ? value.toDouble() : 0);
    });

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      color: DidaColors.accent,
      backgroundColor: DidaColors.surface,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 22),
        children: [
          AppTopBar(
            title: 'History',
            subtitle: 'Fares collected',
            trailing: CircleIconButton(
              icon: DidaIcons.refresh,
              onTap: widget.onRefresh,
              tooltip: 'Refresh',
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedTabs(
                  labels: _labels,
                  selectedIndex: _range,
                  onChanged: (value) => setState(() => _range = value),
                ),
                const SizedBox(height: 14),
                AppCard(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Collected',
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${moneyText(total)} ETB',
                              style: Theme.of(
                                context,
                              ).textTheme.displaySmall?.copyWith(fontSize: 32),
                            ),
                          ],
                        ),
                      ),
                      PillBadge(label: '${trips.length} trips'),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SectionHeader(title: 'Payments'),
                if (trips.isEmpty)
                  EmptyState(
                    icon: DidaIcons.receipt,
                    title: 'No payments yet',
                    message:
                        'Completed taps will appear here with the passenger name.',
                  )
                else
                  ...trips.map((trip) {
                    final name = firstNameText(trip['passengerName']);
                    final route =
                        trip['routeName']?.toString() ??
                        trip['routeId']?['routeName']?.toString() ??
                        'Trip';
                    return TripTile(
                      title: name,
                      subtitle: '$route · ${tripTimeText(trip['createdAt'])}',
                      amount: '${moneyText(trip['fareAmount'])} ETB',
                      icon: trip['paymentMethod'] == 'phone'
                          ? DidaIcons.nfc
                          : DidaIcons.bus,
                      amountColor: DidaColors.textPrimary,
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EditProfilePage extends StatefulWidget {
  const _EditProfilePage({required this.token, required this.user});

  final String token;
  final Map<String, dynamic> user;

  @override
  State<_EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<_EditProfilePage> {
  late final TextEditingController _name = TextEditingController(
    text: widget.user['fullName']?.toString() ?? '',
  );
  late final TextEditingController _email = TextEditingController(
    text: widget.user['email']?.toString() ?? '',
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.user['phone']?.toString() ?? '',
  );

  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final fullName = _name.text.trim();
    final email = _email.text.trim();

    if (fullName.isEmpty) {
      setState(() => _error = 'Full name is required.');
      return;
    }

    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final result = await Api.request(
        'PUT',
        '/api/driver/profile',
        token: widget.token,
        body: {
          'fullName': fullName,
          'email': email,
          'phone': _phone.text.trim(),
        },
      );
      if (!mounted) return;
      Navigator.of(context).pop(
        Map<String, dynamic>.from(result['data'] as Map),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e is ApiException ? e.message : 'Could not update your profile.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DidaColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            AppTopBar(
              title: 'Edit profile',
              subtitle: 'Driver account',
              leading: CircleIconButton(
                icon: DidaIcons.arrowLeft,
                onTap: () => Navigator.of(context).pop(),
                tooltip: 'Back',
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        TextField(
                          controller: _name,
                          textInputAction: TextInputAction.next,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Full name',
                            prefixIcon: Icon(DidaIcons.user),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            prefixIcon: Icon(DidaIcons.mail),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.done,
                          decoration: const InputDecoration(
                            labelText: 'Phone number',
                            prefixIcon: Icon(DidaIcons.phone),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: DidaColors.error.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: DidaColors.error.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        _error!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: DidaColors.error,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: 'Save changes',
                    loading: _saving,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComplaintPage extends StatefulWidget {
  const _ComplaintPage({required this.token});

  final String token;

  @override
  State<_ComplaintPage> createState() => _ComplaintPageState();
}

class _ComplaintPageState extends State<_ComplaintPage> {
  final _description = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final description = _description.text.trim();

    if (description.length < 5) {
      setState(() {
        _error = 'Please describe the complaint in at least 5 characters.';
      });
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await Api.request(
        'POST',
        '/api/driver/complaint',
        token: widget.token,
        body: {'description': description},
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e is ApiException ? e.message : 'Could not submit the complaint.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DidaColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            AppTopBar(
              title: 'Give complaint',
              subtitle: 'Report an operational issue',
              leading: CircleIconButton(
                icon: DidaIcons.arrowLeft,
                onTap: () => Navigator.of(context).pop(),
                tooltip: 'Back',
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              DidaIcons.warning,
                              size: 20,
                              color: DidaColors.accent,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tell us what went wrong',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Your complaint is sent to the bus operator for review.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _description,
                          maxLines: 6,
                          maxLength: 1000,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Complaint details',
                            hintText: 'Describe what happened...',
                            alignLabelWithHint: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: DidaColors.error.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: DidaColors.error.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        _error!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: DidaColors.error,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: 'Submit complaint',
                    loading: _saving,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
