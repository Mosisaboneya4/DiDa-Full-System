import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

const apiBaseUrl = String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:5000');
const _nfcChannel = MethodChannel('com.dida.driver_phone/nfc');

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class Api {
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
      _ => await http.post(uri, headers: headers, body: jsonEncode(body ?? {})),
    };

    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      data = <String, dynamic>{};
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
    parts.add(hex.substring(index, index + 2 <= hex.length ? index + 2 : hex.length));
  }
  return parts.join(':');
}

String normalizeCardUidInput(String value) {
  final hex = value.replaceAll(RegExp(r'[^0-9a-fA-F]'), '').toUpperCase();
  if (hex.isEmpty) return '';
  final parts = <String>[];
  for (var index = 0; index < hex.length; index += 2) {
    parts.add(hex.substring(index, index + 2 <= hex.length ? index + 2 : hex.length));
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
    throw const ApiException('Could not open the NFC settings. Open Settings > NFC and turn it on.');
  }
}

void main() => runApp(const DriverApp());

class DriverApp extends StatelessWidget {
  const DriverApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'DiDa Driver',
        theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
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

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      token = prefs.getString('token');
      user = prefs.getString('user') == null ? null : jsonDecode(prefs.getString('user')!);
      loading = false;
    });
  }

  Future<void> _login(String email, String password) async {
    final result = await Api.request('POST', '/api/driver/login', body: {'email': email, 'password': password});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', result['data']['token']);
    await prefs.setString('user', jsonEncode(result['data']['user']));
    setState(() {
      token = result['data']['token'];
      user = result['data']['user'];
    });
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    setState(() {
      token = null;
      user = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return token == null
        ? LoginPage(onLogin: _login)
        : Dashboard(token: token!, user: user!, onLogout: _logout);
  }
}

class LoginPage extends StatefulWidget {
  final Future<void> Function(String, String) onLogin;

  const LoginPage({super.key, required this.onLogin});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(text: 'john.driver@dida.com');
  final password = TextEditingController(text: 'password123');
  bool busy = false;

  Future<void> submit() async {
    setState(() => busy = true);
    try {
      await widget.onLogin(email.text.trim(), password.text);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Driver sign in')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')),
              TextField(
                controller: password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: busy ? null : submit,
                child: Text(busy ? 'Signing in...' : 'Sign in'),
              ),
            ],
          ),
        ),
      );
}

class Dashboard extends StatefulWidget {
  final String token;
  final Map<String, dynamic> user;
  final VoidCallback onLogout;

  const Dashboard({super.key, required this.token, required this.user, required this.onLogout});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  Map<String, dynamic>? assignment;
  Map<String, dynamic>? summary;
  bool online = false;
  bool busy = false;
  NfcAvailability? nfcAvailability;

  @override
  void initState() {
    super.initState();
    _load();
    _checkNfc();
  }

  Future<void> _load() async {
    try {
      final a = await Api.request('GET', '/api/driver/assigned-route', token: widget.token);
      final s = await Api.request('GET', '/api/driver/trip-summary', token: widget.token);
      if (!mounted) return;
      setState(() {
        assignment = a['data'] as Map<String, dynamic>?;
        summary = s['data'] as Map<String, dynamic>?;
        online = assignment?['isOnline'] == true;
      });
    } catch (e) {
      _message(e);
    }
  }

  Future<void> _checkNfc() async {
    final availability = await checkNfcAvailability();
    if (!mounted) return;
    setState(() => nfcAvailability = availability);
  }

  Future<void> _status() async {
    setState(() => busy = true);
    try {
      await Api.request(
        'POST',
        online ? '/api/driver/go-offline' : '/api/driver/go-online',
        token: widget.token,
      );
      setState(() => online = !online);
    } catch (e) {
      _message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _openReader() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => VerifyPage(token: widget.token)),
    );
    if (mounted) await _load();
  }

  void _message(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }

  String get _nfcLabel => switch (nfcAvailability) {
        NfcAvailability.enabled => 'NFC reader ready',
        NfcAvailability.disabled => 'NFC is turned off',
        NfcAvailability.unsupported => 'No NFC on this phone',
        null => 'Checking NFC...',
      };

  IconData get _nfcIcon => switch (nfcAvailability) {
        NfcAvailability.enabled => Icons.nfc,
        NfcAvailability.disabled => Icons.nfc_outlined,
        NfcAvailability.unsupported => Icons.nfc_outlined,
        null => Icons.nfc_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final bus = assignment?['assignedBusId'];
    final route = bus?['assignedRouteId'];
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver dashboard'),
        actions: [IconButton(onPressed: widget.onLogout, icon: const Icon(Icons.logout))],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Welcome, ${widget.user['fullName']}', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: Icon(online ? Icons.wifi : Icons.wifi_off),
                title: Text(online ? 'Online' : 'Offline'),
                trailing: Switch(value: online, onChanged: busy ? null : (_) => _status()),
              ),
            ),
            Card(
              child: ListTile(
                title: Text(route?['routeName'] ?? 'No assigned route'),
                subtitle: Text(bus?['plateNumber'] ?? 'No assigned bus'),
                leading: const Icon(Icons.directions_bus),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Card(
                    child: ListTile(
                      title: Text('${summary?['totalTrips'] ?? 0}'),
                      subtitle: const Text('Trips'),
                    ),
                  ),
                ),
                Expanded(
                  child: Card(
                    child: ListTile(
                      title: Text('${summary?['totalRevenue'] ?? 0} ETB'),
                      subtitle: const Text('Revenue'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              color: colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(_nfcIcon, size: 56, color: colorScheme.onPrimaryContainer),
                    const SizedBox(height: 8),
                    Text(
                      _nfcLabel,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: colorScheme.onPrimaryContainer,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tap a passenger card or phone to charge the fare for this bus.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colorScheme.onPrimaryContainer),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _openReader,
                      icon: const Icon(Icons.nfc),
                      label: const Text('Start card reader'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VerifyPage extends StatefulWidget {
  final String token;

  const VerifyPage({super.key, required this.token});

  @override
  State<VerifyPage> createState() => _VerifyPageState();
}

class _VerifyPageState extends State<VerifyPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static final _selectAid = Uint8List.fromList(const [
    0x00, 0xA4, 0x04, 0x00, 0x08,
    0xF0, 0x44, 0x49, 0x44, 0x41, 0x50, 0x41, 0x59,
    0x00,
  ]);

  late final AnimationController _pulse;
  final _externalController = TextEditingController();
  final _externalFocus = FocusNode();

  NfcAvailability? _availability;
  bool _checking = true;
  bool _sessionActive = false;
  bool _processing = false;
  bool _externalMode = false;
  bool _disabledDialogOpen = false;
  Map<String, dynamic>? _result;
  bool _resultValid = false;
  String? _message;
  Timer? _timeout;
  Timer? _restartTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pulse = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();
    _checkAvailability();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timeout?.cancel();
    _restartTimer?.cancel();
    _pulse.dispose();
    _externalController.dispose();
    _externalFocus.dispose();
    unawaited(stopNfcSession());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      unawaited(_stopSession());
    } else if (state == AppLifecycleState.resumed && _result == null) {
      _checkAvailability();
    }
  }

  Future<void> _checkAvailability() async {
    if (!mounted) return;
    setState(() => _checking = true);
    final availability = await checkNfcAvailability();
    if (!mounted) return;

    setState(() {
      _availability = availability;
      _checking = false;
      if (availability == NfcAvailability.unsupported) {
        _externalMode = true;
      }
    });

    if (availability == NfcAvailability.enabled && !_externalMode && _result == null) {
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
        content: const Text('Turn on NFC to read passenger cards and phones, or use an external reader.'),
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
    if (_availability != NfcAvailability.enabled ||
        _sessionActive ||
        _processing ||
        _result != null ||
        _externalMode) {
      return;
    }

    setState(() {
      _message = null;
      _sessionActive = true;
    });

    _timeout?.cancel();
    _timeout = Timer(const Duration(seconds: 45), () async {
      if (!mounted || !_sessionActive) return;
      await _stopSession();
      if (!mounted) return;
      setState(() => _message = 'No tap detected. Ask the passenger to try again.');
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
      setState(() => _message = 'Could not start the NFC reader. Check that NFC is on and try again.');
    }
  }

  Future<void> _handleTag(NfcTag tag) async {
    if (!_sessionActive || _processing) return;

    setState(() {
      _processing = true;
      _message = null;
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
          _message = 'Could not read this card. Try again.';
        });
        _scheduleRestart();
        return;
      }

      await _submit({'cardUID': formatNfcUid(androidTag.id), 'source': 'card'});
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _message = 'Could not read this card. Try again.';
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
      _message = null;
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
          'reason': e is ApiException ? e.message : 'Could not reach the server. Try again.',
        };
        _resultValid = false;
      });
      _scheduleRestart();
    }
  }

  Future<void> _feedback(bool valid) async {
    try {
      if (valid) {
        await HapticFeedback.heavyImpact();
        await SystemSound.play(SystemSoundType.click);
      } else {
        await HapticFeedback.vibrate();
        await SystemSound.play(SystemSoundType.alert);
      }
    } catch (_) {
      // Feedback is best effort.
    }
  }

  void _scheduleRestart() {
    _restartTimer?.cancel();
    _restartTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() {
        _result = null;
        _resultValid = false;
        _message = null;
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
    final uid = normalizeCardUidInput(_externalController.text);
    if (uid.isEmpty) return;
    _externalController.clear();
    await _submit({'cardUID': uid, 'source': 'card'});
  }

  Future<void> _toggleExternal(bool value) async {
    _restartTimer?.cancel();
    setState(() {
      _externalMode = value;
      _result = null;
      _message = null;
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
    _timeout?.cancel();
    if (mounted) setState(() => _sessionActive = false);
    await stopNfcSession();
  }

  void _showMessage(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }

  String _money(dynamic value) => value is num ? value.toStringAsFixed(2) : '--';

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (_result != null) {
      return Scaffold(
        backgroundColor: _resultValid ? Colors.green.shade700 : Colors.red.shade700,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _resultValid ? Icons.check_circle : Icons.cancel,
                    size: 120,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _resultValid ? 'Fare paid' : 'Payment declined',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  if (_resultValid) ...[
                    Text(
                      _result?['passengerName']?.toString() ?? 'Passenger',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Fare  ${_money(_result?['fareAmount'])} ETB',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Remaining  ${_money(_result?['remainingBalance'])} ETB',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white),
                    ),
                  ] else
                    Text(
                      _result?['reason']?.toString() ?? 'Payment was not accepted.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white),
                    ),
                  const SizedBox(height: 24),
                  const Text(
                    'Reader restarts automatically...',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Verify fare')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_checking)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_availability == NfcAvailability.unsupported) ...[
              _infoBanner(
                colorScheme,
                'NFC is not available on this phone. Use an external USB or OTG reader to verify cards.',
              ),
              const SizedBox(height: 20),
            ] else if (_availability == NfcAvailability.disabled) ...[
              _infoBanner(colorScheme, 'NFC is turned off. Turn it on to read passenger cards and phones.'),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  try {
                    await openNfcSettings();
                  } catch (e) {
                    _showMessage(e);
                  }
                },
                icon: const Icon(Icons.settings),
                label: const Text('Open NFC settings'),
              ),
              const SizedBox(height: 20),
            ] else if (!_externalMode) ...[
              Center(
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (context, child) => SizedBox(
                    width: 250,
                    height: 250,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        for (var ring = 0; ring < 3; ring++)
                          Transform.scale(
                            scale: 0.7 + ((_pulse.value + ring / 3) % 1) * 0.5,
                            child: Container(
                              width: 230,
                              height: 230,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colorScheme.primary.withValues(
                                    alpha: 1 - ((_pulse.value + ring / 3) % 1),
                                  ),
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        Container(
                          width: 112,
                          height: 112,
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.nfc, size: 58, color: colorScheme.onPrimaryContainer),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _processing ? 'Reading...' : 'Waiting for tap...',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'Hold the passenger\'s card or phone near the back of this phone.',
                textAlign: TextAlign.center,
              ),
              if (_message != null) ...[
                const SizedBox(height: 16),
                _errorBanner(colorScheme, _message!),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _processing ? null : _startReader,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                ),
              ],
              const SizedBox(height: 20),
            ],
            if (_availability != NfcAvailability.unsupported) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Use external reader'),
                subtitle: const Text('USB or OTG keyboard-wedge scanner'),
                value: _externalMode,
                onChanged: _checking ? null : _toggleExternal,
              ),
              if (_externalMode) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _externalController,
                  focusNode: _externalFocus,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  textCapitalization: TextCapitalization.characters,
                  onSubmitted: (_) => _submitExternal(),
                  decoration: const InputDecoration(
                    labelText: 'Card ID',
                    hintText: 'Scan the card or type its ID, then press Enter',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _processing ? null : _submitExternal,
                  icon: const Icon(Icons.check),
                  label: const Text('Verify card'),
                ),
                const SizedBox(height: 8),
                const Text(
                  'The field stays focused so a keyboard-wedge reader can submit card IDs without tapping.',
                  textAlign: TextAlign.center,
                ),
              ],
            ] else if (_availability == NfcAvailability.unsupported) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _externalController,
                focusNode: _externalFocus,
                autofocus: true,
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.characters,
                onSubmitted: (_) => _submitExternal(),
                decoration: const InputDecoration(
                  labelText: 'Card ID',
                  hintText: 'Scan the card or type its ID, then press Enter',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _processing ? null : _submitExternal,
                icon: const Icon(Icons.check),
                label: const Text('Verify card'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _infoBanner(ColorScheme colorScheme, String message) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, color: colorScheme.onSecondaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: TextStyle(color: colorScheme.onSecondaryContainer)),
            ),
          ],
        ),
      );

  Widget _errorBanner(ColorScheme colorScheme, String message) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, color: colorScheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: TextStyle(color: colorScheme.onErrorContainer)),
            ),
          ],
        ),
      );
}
