import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

const configuredApiUrl = String.fromEnvironment('API_URL');
String get apiBaseUrl => configuredApiUrl.isNotEmpty
    ? configuredApiUrl
    : (kIsWeb ? 'http://localhost:5000' : 'http://10.0.2.2:5000');

const _phonePayChannel = MethodChannel('com.dida.passenger_phone/phone_pay');
const _phonePayTokenLifetimeSeconds = 120;
const _phonePayRefreshAfterSeconds = 90;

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
    await _phonePayChannel.invokeMethod('openNfcSettings');
  } catch (_) {
    throw const ApiException('Could not open the NFC settings. Open Settings > NFC and turn it on.');
  }
}

void main() => runApp(const PassengerApp());

class PassengerApp extends StatelessWidget {
  const PassengerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'DiDa Passenger',
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        home: const PassengerHome(),
      );
}

class PassengerHome extends StatefulWidget {
  const PassengerHome({super.key});

  @override
  State<PassengerHome> createState() => _PassengerHomeState();
}

class _PassengerHomeState extends State<PassengerHome> {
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

  Future<void> _auth(String path, Map<String, dynamic> body) async {
    final result = await Api.request('POST', path, body: body);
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
        ? AuthPage(onAuth: _auth)
        : PassengerDashboard(token: token!, user: user!, onLogout: _logout);
  }
}

class AuthPage extends StatefulWidget {
  final Future<void> Function(String, Map<String, dynamic>) onAuth;

  const AuthPage({super.key, required this.onAuth});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final name = TextEditingController();
  final email = TextEditingController(text: 'passenger@dida.com');
  final password = TextEditingController(text: 'password123');
  bool register = false;
  bool busy = false;

  Future<void> submit() async {
    setState(() => busy = true);
    try {
      await widget.onAuth(
        register ? '/api/passenger/register' : '/api/passenger/login',
        register
            ? {
                'fullName': name.text.trim(),
                'email': email.text.trim(),
                'password': password.text,
              }
            : {
                'email': email.text.trim(),
                'password': password.text,
              },
      );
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
        appBar: AppBar(title: Text(register ? 'Create passenger account' : 'Passenger sign in')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (register)
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Full name'),
                ),
              TextField(
                controller: email,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              TextField(
                controller: password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: busy ? null : submit,
                child: Text(busy ? 'Please wait...' : register ? 'Register' : 'Sign in'),
              ),
              TextButton(
                onPressed: () => setState(() => register = !register),
                child: Text(register ? 'Already have an account? Sign in' : 'Create an account'),
              ),
            ],
          ),
        ),
      );
}

class PassengerDashboard extends StatefulWidget {
  final String token;
  final Map<String, dynamic> user;
  final VoidCallback onLogout;

  const PassengerDashboard({
    super.key,
    required this.token,
    required this.user,
    required this.onLogout,
  });

  @override
  State<PassengerDashboard> createState() => _PassengerDashboardState();
}

class _PassengerDashboardState extends State<PassengerDashboard> {
  int tab = 0;
  double balance = 0;
  List<dynamic> cards = [];
  List<dynamic> trips = [];
  List<dynamic> transactions = [];
  final amount = TextEditingController();
  NfcAvailability? nfcAvailability;

  @override
  void initState() {
    super.initState();
    _load();
    _checkNfc();
  }

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        Api.request('GET', '/api/passenger/wallet/balance', token: widget.token),
        Api.request('GET', '/api/passenger/cards', token: widget.token),
        Api.request('GET', '/api/passenger/trips/history', token: widget.token),
        Api.request('GET', '/api/passenger/wallet/transactions', token: widget.token),
      ]);
      if (!mounted) return;
      setState(() {
        balance = (results[0]['data']['balance'] as num).toDouble();
        cards = List<dynamic>.from(results[1]['data'] as List);
        trips = List<dynamic>.from(results[2]['data'] as List);
        transactions = List<dynamic>.from(results[3]['data'] as List);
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

  void _message(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }

  Future<void> _topUp() async {
    final value = double.tryParse(amount.text);
    if (value == null || value <= 0) {
      _message('Enter a valid amount');
      return;
    }
    try {
      await Api.request(
        'POST',
        '/api/passenger/wallet/topup',
        token: widget.token,
        body: {'amount': value},
      );
      amount.clear();
      await _load();
    } catch (e) {
      _message(e);
    }
  }

  Future<void> _openAddCard() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => NfcCardScanPage(token: widget.token)),
    );
    if (!mounted) return;
    if (result != null) {
      await _load();
      _message('Card added to My Cards');
    }
  }

  Future<void> _openPhonePay() async {
    if (nfcAvailability == NfcAvailability.disabled) {
      final action = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('NFC is turned off'),
          content: const Text('Turn on NFC to pay with your phone.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, 'cancel'), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(context, 'settings'), child: const Text('Open settings')),
          ],
        ),
      );
      if (!mounted) return;
      if (action == 'settings') {
        try {
          await openNfcSettings();
        } catch (e) {
          _message(e);
        }
        await _checkNfc();
      }
      return;
    }

    if (nfcAvailability != NfcAvailability.enabled) {
      _message('Phone payments need an Android phone with NFC.');
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PhonePayPage(token: widget.token)),
    );
    if (mounted) await _checkNfc();
  }

  Future<void> _deleteCard(String id) async {
    try {
      await Api.request('DELETE', '/api/passenger/cards/$id', token: widget.token);
      await _load();
    } catch (e) {
      _message(e);
    }
  }

  bool get _showPhonePay =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      nfcAvailability != null &&
      nfcAvailability != NfcAvailability.unsupported;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(['Wallet', 'Cards', 'Trips', 'Profile'][tab]),
          actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: const EdgeInsets.all(16), children: [_body()]),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (value) => setState(() => tab = value),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.account_balance_wallet), label: 'Wallet'),
            NavigationDestination(icon: Icon(Icons.credit_card), label: 'Cards'),
            NavigationDestination(icon: Icon(Icons.history), label: 'Trips'),
            NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
          ],
        ),
      );

  Widget _body() {
    if (tab == 1) return _cards();
    if (tab == 2) return _trips();
    if (tab == 3) return _profile();
    return _wallet();
  }

  Widget _wallet() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Hello, ${widget.user['fullName']}', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              title: const Text('Available balance'),
              subtitle: Text(
                '${balance.toStringAsFixed(2)} ETB',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
          ),
          if (_showPhonePay) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.contactless),
                title: const Text('Pay with phone'),
                subtitle: const Text('Tap your phone on the driver\'s reader'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _openPhonePay,
              ),
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: amount,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Top-up amount',
              prefixText: 'ETB ',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: _topUp, icon: const Icon(Icons.add), label: const Text('Top up wallet')),
          const SizedBox(height: 24),
          const Text('Recent wallet activity', style: TextStyle(fontWeight: FontWeight.bold)),
          ...transactions.take(10).map(
                (tx) => ListTile(
                  title: Text('${tx['amount']} ETB'),
                  subtitle: Text(tx['description'] ?? ''),
                  trailing: Text(tx['type'] ?? ''),
                ),
              ),
        ],
      );

  Widget _cards() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('My cards', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text('Tap your card on the driver\'s reader to pay.'),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _openAddCard,
              icon: const Icon(Icons.nfc),
              label: const Text('Add new card'),
            ),
          ),
          const SizedBox(height: 16),
          if (cards.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(Icons.credit_card_off, size: 40, color: Theme.of(context).colorScheme.outline),
                    const SizedBox(height: 8),
                    const Text('No cards yet. Add a card to pay for your trips.'),
                  ],
                ),
              ),
            ),
          ...cards.map(
            (card) => Card(
              child: ListTile(
                leading: const Icon(Icons.nfc),
                title: Text(card['nickname']?.toString().isNotEmpty == true ? card['nickname'] : 'NFC card'),
                subtitle: Text(card['cardUID'] ?? ''),
                trailing: IconButton(
                  onPressed: () => _deleteCard(card['_id']),
                  icon: const Icon(Icons.delete_outline),
                ),
              ),
            ),
          ),
        ],
      );

  Widget _trips() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Trip history', style: Theme.of(context).textTheme.titleLarge),
          ...trips.map(
            (trip) => ListTile(
              leading: Icon(
                trip['paymentMethod'] == 'phone' ? Icons.contactless : Icons.directions_bus,
              ),
              title: Text(trip['routeId']?['routeName'] ?? 'Trip'),
              subtitle: Text(trip['createdAt'] ?? ''),
              trailing: Text('${trip['fareAmount']} ETB'),
            ),
          ),
        ],
      );

  Widget _profile() => Column(
        children: [
          ListTile(
            leading: const Icon(Icons.person),
            title: Text(widget.user['fullName'] ?? ''),
            subtitle: Text(widget.user['email'] ?? ''),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
        ],
      );
}

class NfcCardScanPage extends StatefulWidget {
  final String token;

  const NfcCardScanPage({super.key, required this.token});

  @override
  State<NfcCardScanPage> createState() => _NfcCardScanPageState();
}

class _NfcCardScanPageState extends State<NfcCardScanPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _pulse;
  final _nickname = TextEditingController();
  final _manualUid = TextEditingController();

  NfcAvailability? _availability;
  bool _checking = true;
  bool _manualMode = false;
  bool _sessionActive = false;
  bool _processing = false;
  bool _disabledDialogOpen = false;
  String? _error;
  Map<String, dynamic>? _successCard;
  Timer? _timeout;
  Timer? _popTimer;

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
    _popTimer?.cancel();
    _pulse.dispose();
    _nickname.dispose();
    _manualUid.dispose();
    unawaited(stopNfcSession());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      unawaited(_stopSession());
    } else if (state == AppLifecycleState.resumed && _successCard == null) {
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
        _manualMode = true;
      }
    });

    if (availability == NfcAvailability.enabled && !_manualMode) {
      await _startScan();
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
        content: const Text('Turn on NFC to scan a card. You can also enter the card ID manually.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'manual'),
            child: const Text('Enter manually'),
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
        _message(e);
      }
    } else if (action == 'manual') {
      setState(() => _manualMode = true);
    }
  }

  Future<void> _startScan() async {
    if (_availability != NfcAvailability.enabled ||
        _sessionActive ||
        _processing ||
        _successCard != null ||
        _manualMode) {
      return;
    }

    setState(() {
      _error = null;
      _sessionActive = true;
    });

    _timeout?.cancel();
    _timeout = Timer(const Duration(seconds: 30), () async {
      if (!mounted || !_sessionActive) return;
      await _stopSession();
      if (!mounted) return;
      setState(() {
        _error = 'No card detected. Hold the card against the back of your phone and try again.';
      });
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
      setState(() {
        _error = 'Could not start the NFC reader. Check that NFC is on and try again.';
      });
    }
  }

  Future<void> _handleTag(NfcTag tag) async {
    if (!_sessionActive || _processing || _successCard != null) return;

    setState(() {
      _processing = true;
      _error = null;
    });
    await _stopSession();

    final androidTag = NfcTagAndroid.from(tag);
    if (androidTag == null || androidTag.id.isEmpty) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error = 'This tag could not be read. Try another card.';
      });
      HapticFeedback.vibrate();
      return;
    }

    await _register(formatNfcUid(androidTag.id));
  }

  Future<void> _register(String cardUID) async {
    setState(() {
      _processing = true;
      _error = null;
    });

    try {
      final result = await Api.request(
        'POST',
        '/api/passenger/cards/register',
        token: widget.token,
        body: {
          'cardUID': cardUID,
          'nickname': _nickname.text.trim(),
        },
      );
      if (!mounted) return;

      HapticFeedback.mediumImpact();
      setState(() {
        _processing = false;
        _successCard = result['data'] as Map<String, dynamic>;
      });

      _popTimer?.cancel();
      _popTimer = Timer(const Duration(milliseconds: 1400), () {
        if (mounted) Navigator.of(context).pop(_successCard);
      });
    } catch (e) {
      if (!mounted) return;
      HapticFeedback.vibrate();
      setState(() {
        _processing = false;
        _error = e is ApiException
            ? e.message
            : 'Could not add this card. Check your connection and try again.';
      });
    }
  }

  Future<void> _submitManual() async {
    final uid = normalizeCardUidInput(_manualUid.text);
    if (uid.isEmpty) {
      setState(() => _error = 'Enter the card ID printed on the card.');
      return;
    }
    await _register(uid);
  }

  Future<void> _stopSession() async {
    _timeout?.cancel();
    if (mounted) setState(() => _sessionActive = false);
    await stopNfcSession();
  }

  void _message(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Add card')),
      body: SafeArea(
        child: _checking
            ? const Center(child: CircularProgressIndicator())
            : _successCard != null
                ? _successView(colorScheme)
                : _manualMode
                    ? _manualView(colorScheme)
                    : _scanView(colorScheme),
      ),
    );
  }

  Widget _successView(ColorScheme colorScheme) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.check_circle, size: 96, color: Colors.green.shade600),
              const SizedBox(height: 16),
              Text('Card added', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(
                _successCard?['cardUID']?.toString() ?? '',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 8),
              const Text('You can now use this card on the driver\'s reader.'),
            ],
          ),
        ),
      );

  Widget _manualView(ColorScheme colorScheme) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (_availability == NfcAvailability.unsupported)
            _infoBanner(
              colorScheme,
              'NFC is not available on this phone. Enter the card ID printed on the card.',
            )
          else
            _infoBanner(
              colorScheme,
              'Enter the card ID printed on the card. This is the fallback when scanning is not possible.',
            ),
          const SizedBox(height: 16),
          Text('Card details', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          TextField(
            controller: _manualUid,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Card ID',
              hintText: '04:A3:B2:C1:D0:E5:F6',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nickname,
            decoration: const InputDecoration(
              labelText: 'Nickname (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            _errorBanner(colorScheme, _error!),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _processing ? null : _submitManual,
              icon: const Icon(Icons.add_card),
              label: Text(_processing ? 'Adding card...' : 'Add card'),
            ),
          ),
          if (_availability == NfcAvailability.enabled) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                setState(() {
                  _manualMode = false;
                  _error = null;
                });
                _startScan();
              },
              child: const Text('Scan card instead'),
            ),
          ],
        ],
      );

  Widget _scanView(ColorScheme colorScheme) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Scan your card', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          const Text('Hold the card flat against the back of your phone.'),
          const SizedBox(height: 16),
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
          if (_processing) ...[
            const SizedBox(height: 8),
            const Center(child: Text('Reading card...')),
          ],
          if (_availability == NfcAvailability.disabled) ...[
            const SizedBox(height: 12),
            _infoBanner(colorScheme, 'NFC is turned off. Turn it on to scan, or enter the card ID manually.'),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                try {
                  await openNfcSettings();
                } catch (e) {
                  _message(e);
                }
              },
              icon: const Icon(Icons.settings),
              label: const Text('Open NFC settings'),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 16),
            _errorBanner(colorScheme, _error!),
            const SizedBox(height: 8),
            if (_availability == NfcAvailability.enabled)
              OutlinedButton.icon(
                onPressed: _processing ? null : _startScan,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _nickname,
            decoration: const InputDecoration(
              labelText: 'Nickname (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _processing
                ? null
                : () {
                    setState(() {
                      _manualMode = true;
                      _error = null;
                    });
                  },
            child: const Text('Enter card ID manually'),
          ),
        ],
      );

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

class PhonePayPage extends StatefulWidget {
  final String token;

  const PhonePayPage({super.key, required this.token});

  @override
  State<PhonePayPage> createState() => _PhonePayPageState();
}

class _PhonePayPageState extends State<PhonePayPage> with WidgetsBindingObserver {
  Timer? _countdownTimer;
  Timer? _refreshTimer;
  bool _loading = true;
  bool _refreshing = false;
  int _secondsLeft = 0;
  String? _error;
  String? _refreshError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _requestToken();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _refreshTimer?.cancel();
    unawaited(_clearNativeToken());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _countdownTimer?.cancel();
      _refreshTimer?.cancel();
      unawaited(_clearNativeToken());
    } else if (state == AppLifecycleState.resumed && !_loading) {
      _requestToken();
    }
  }

  Future<void> _requestToken({bool silent = false}) async {
    if (_refreshing) return;
    _refreshing = true;
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final result = await Api.request(
        'POST',
        '/api/passenger/phone-pay/token',
        token: widget.token,
      );
      final token = result['data']['token'] as String;
      await _phonePayChannel.invokeMethod('setToken', {'token': token});
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = null;
        _refreshError = null;
        _secondsLeft = _phonePayTokenLifetimeSeconds;
      });
      _startTimers();
    } catch (e) {
      if (!mounted) return;
      if (silent) {
        setState(() => _refreshError = 'Could not refresh the pass. Tap to try again.');
      } else {
        setState(() {
          _loading = false;
          _error = e is ApiException ? e.message : 'Could not start phone payment. Check your connection.';
        });
      }
    } finally {
      _refreshing = false;
    }
  }

  void _startTimers() {
    _countdownTimer?.cancel();
    _refreshTimer?.cancel();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() {
          _secondsLeft = 0;
          _error = 'This pass expired. Tap to create a new one.';
        });
        unawaited(_clearNativeToken());
        return;
      }
      setState(() => _secondsLeft -= 1);
    });

    _refreshTimer = Timer(const Duration(seconds: _phonePayRefreshAfterSeconds), () {
      if (mounted) unawaited(_requestToken(silent: true));
    });
  }

  Future<void> _clearNativeToken() async {
    try {
      await _phonePayChannel.invokeMethod('clearToken');
    } catch (_) {
      // The native service is unavailable outside Android.
    }
  }

  String get _countdown {
    final minutes = (_secondsLeft ~/ 60).toString().padLeft(1, '0');
    final seconds = (_secondsLeft % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Pay with phone')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null && _secondsLeft == 0)
              Column(
                children: [
                  Icon(Icons.timer_off, size: 72, color: colorScheme.error),
                  const SizedBox(height: 16),
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => _requestToken(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Create a new pass'),
                  ),
                ],
              )
            else ...[
              Center(
                child: Container(
                  width: 180,
                  height: 180,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.contactless, size: 88, color: colorScheme.onPrimaryContainer),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Hold your phone near the driver\'s reader',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'Keep this screen open until the driver confirms your fare.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Center(
                child: Chip(
                  avatar: Icon(Icons.check_circle, color: Colors.green.shade700),
                  label: Text('Pass active  •  $_countdown'),
                ),
              ),
              if (_refreshError != null) ...[
                const SizedBox(height: 12),
                Text(
                  _refreshError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colorScheme.error),
                ),
                TextButton(
                  onPressed: () => _requestToken(silent: true),
                  child: const Text('Retry refresh'),
                ),
              ],
              const SizedBox(height: 20),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'This pass can be used once. It refreshes automatically while this screen is open. '
                    'If the driver cannot read it, move your phone slowly over the back of the reader.',
                  ),
                ),
              ),
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Done'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
