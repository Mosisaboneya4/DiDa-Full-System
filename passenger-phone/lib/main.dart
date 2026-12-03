import 'dart:async';
import 'dart:convert';

import 'package:dida_ui/dida_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'onboarding.dart';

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
    parts.add(
      hex.substring(index, index + 2 <= hex.length ? index + 2 : hex.length),
    );
  }
  return parts.join(':');
}

String normalizeCardUidInput(String value) {
  final hex = value.replaceAll(RegExp(r'[^0-9a-fA-F]'), '').toUpperCase();
  if (hex.isEmpty) return '';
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
    await _phonePayChannel.invokeMethod('openNfcSettings');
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

void main() => runApp(const PassengerApp());

class PassengerApp extends StatelessWidget {
  const PassengerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'DiDa Passenger',
    theme: DidaTheme.dark,
    darkTheme: DidaTheme.dark,
    themeMode: ThemeMode.dark,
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
  bool showIntro = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString('token');
    final introSeen = prefs.getBool('intro_seen') ?? false;
    setState(() {
      token = savedToken;
      user = prefs.getString('user') == null
          ? null
          : jsonDecode(prefs.getString('user')!);
      showIntro = savedToken == null && !introSeen;
      loading = false;
    });
  }

  Future<void> _finishIntro() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('intro_seen', true);
    if (mounted) setState(() => showIntro = false);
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
    await prefs.remove('token');
    await prefs.remove('user');
    setState(() {
      token = null;
      user = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (showIntro) {
      return PassengerIntro(onDone: _finishIntro);
    }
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

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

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
            : {'email': email.text.trim(), 'password': password.text},
      );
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
                        DidaIcons.nfc,
                        color: DidaColors.onAccent,
                        size: 30,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'DiDa',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.8,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    register
                        ? 'Create your passenger account'
                        : 'Tap. Ride. Done.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 28),
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (register) ...[
                          TextField(
                            controller: name,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Full name',
                              prefixIcon: Icon(DidaIcons.user),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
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
                          label: register ? 'Create account' : 'Sign in',
                          loading: busy,
                          onPressed: submit,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => setState(() => register = !register),
                    child: Text(
                      register
                          ? 'Already have an account? Sign in'
                          : 'New to DiDa? Create an account',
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
  NfcAvailability? nfcAvailability;

  @override
  void initState() {
    super.initState();
    _load();
    _checkNfc();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        Api.request(
          'GET',
          '/api/passenger/wallet/balance',
          token: widget.token,
        ),
        Api.request('GET', '/api/passenger/cards', token: widget.token),
        Api.request('GET', '/api/passenger/trips/history', token: widget.token),
        Api.request(
          'GET',
          '/api/passenger/wallet/transactions',
          token: widget.token,
        ),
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
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(e.toString())));
  }

  Future<bool> _topUp(double value) async {
    if (value <= 0) {
      _message('Enter a valid amount');
      return false;
    }
    try {
      await Api.request(
        'POST',
        '/api/passenger/wallet/topup',
        token: widget.token,
        body: {'amount': value},
      );
      await _load();
      return true;
    } catch (e) {
      _message(e);
      return false;
    }
  }

  Future<void> _openAddCard() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => NfcCardScanPage(token: widget.token)),
    );
    if (!mounted) return;
    if (result != null) {
      await _load();
      if (!mounted) return;
      setState(() => tab = 2);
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
            TextButton(
              onPressed: () => Navigator.pop(context, 'cancel'),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, 'settings'),
              child: const Text('Open settings'),
            ),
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

  Future<void> _openTopUp() async {
    await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => TopUpPage(onTopUp: _topUp)));
  }

  Future<void> _deleteCard(String id) async {
    try {
      await Api.request(
        'DELETE',
        '/api/passenger/cards/$id',
        token: widget.token,
      );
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

  double get _spentToday {
    final now = DateTime.now();
    return trips.fold<double>(0, (sum, trip) {
      final date = parseTripDate(trip['createdAt']);
      if (date == null ||
          date.year != now.year ||
          date.month != now.month ||
          date.day != now.day) {
        return sum;
      }
      final amount = trip['fareAmount'];
      return sum + (amount is num ? amount.toDouble() : 0);
    });
  }

  List<dynamic> get _recentTrips => trips.take(3).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DidaColors.background,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: tab,
          children: [
            _HomeView(
              user: widget.user,
              balance: balance,
              spentToday: _spentToday,
              cards: cards,
              trips: _recentTrips,
              onRefresh: _load,
              onTopUp: _openTopUp,
              onAddCard: _openAddCard,
              onPhonePay: _openPhonePay,
              showPhonePay: _showPhonePay,
              onViewTrips: () => setState(() => tab = 1),
              onMessage: _message,
            ),
            _TripsView(trips: trips, onRefresh: _load),
            _CardsView(
              cards: cards,
              onAddCard: _openAddCard,
              onDeleteCard: _deleteCard,
              onRefresh: _load,
            ),
            _ProfileView(
              user: widget.user,
              onLogout: widget.onLogout,
              onMessage: _message,
            ),
          ],
        ),
      ),
      bottomNavigationBar: DidaBottomNav(
        items: const [
          DidaNavItem(icon: DidaIcons.home, label: 'Home'),
          DidaNavItem(icon: DidaIcons.trips, label: 'Trips'),
          DidaNavItem(icon: DidaIcons.cards, label: 'Cards'),
          DidaNavItem(icon: DidaIcons.profile, label: 'Profile'),
        ],
        selectedIndex: tab,
        onSelected: (value) => setState(() => tab = value),
        onCenterTap: _showPhonePay ? _openPhonePay : null,
        centerLabel: 'Pay',
      ),
    );
  }
}

class _HomeView extends StatelessWidget {
  const _HomeView({
    required this.user,
    required this.balance,
    required this.spentToday,
    required this.cards,
    required this.trips,
    required this.onRefresh,
    required this.onTopUp,
    required this.onAddCard,
    required this.onPhonePay,
    required this.showPhonePay,
    required this.onViewTrips,
    required this.onMessage,
  });

  final Map<String, dynamic> user;
  final double balance;
  final double spentToday;
  final List<dynamic> cards;
  final List<dynamic> trips;
  final Future<void> Function() onRefresh;
  final VoidCallback onTopUp;
  final VoidCallback onAddCard;
  final VoidCallback onPhonePay;
  final bool showPhonePay;
  final VoidCallback onViewTrips;
  final void Function(Object) onMessage;

  @override
  Widget build(BuildContext context) {
    final card = cards.isEmpty ? null : cards.first;
    final nickname = card?['nickname']?.toString() ?? '';
    final uid = card?['cardUID']?.toString() ?? '';

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: DidaColors.accent,
      backgroundColor: DidaColors.surface,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 22),
        children: [
          AppTopBar(
            title: 'Home',
            trailing: CircleIconButton(
              icon: DidaIcons.bell,
              onTap: () => onMessage('Notifications are coming soon'),
              tooltip: 'Notifications',
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TransitCard(
                  nickname: card == null ? 'Add your card' : nickname,
                  uid: uid,
                  active: card != null,
                  onTap: card == null ? onAddCard : null,
                ),
                const SizedBox(height: 14),
                BalanceCard(
                  balance: balance,
                  subtitle: spentToday > 0
                      ? '-${moneyText(spentToday)} ETB spent today'
                      : 'No spend today',
                  actions: [
                    CircleAction(
                      icon: DidaIcons.plus,
                      label: 'Top up',
                      onTap: onTopUp,
                    ),
                    CircleAction(
                      icon: DidaIcons.card,
                      label: 'Add card',
                      onTap: onAddCard,
                    ),
                    if (showPhonePay)
                      CircleAction(
                        icon: DidaIcons.nfc,
                        label: 'Pay phone',
                        onTap: onPhonePay,
                        accent: true,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                SectionHeader(
                  title: 'Recent trips',
                  actionLabel: 'View all',
                  onAction: onViewTrips,
                ),
                if (trips.isEmpty)
                  AppCard(
                    padding: const EdgeInsets.symmetric(
                      vertical: 22,
                      horizontal: 16,
                    ),
                    child: Column(
                      children: [
                        Icon(
                          DidaIcons.bus,
                          size: 28,
                          color: DidaColors.textSecondary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No trips yet',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Your rides will show up here.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                else
                  ...trips.map(
                    (trip) => TripTile(
                      title:
                          trip['routeId']?['routeName']?.toString() ?? 'Trip',
                      subtitle: tripTimeText(trip['createdAt']),
                      amount: '-${moneyText(trip['fareAmount'])} ETB',
                      icon: trip['paymentMethod'] == 'phone'
                          ? DidaIcons.nfc
                          : DidaIcons.bus,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TripsView extends StatefulWidget {
  const _TripsView({required this.trips, required this.onRefresh});

  final List<dynamic> trips;
  final Future<void> Function() onRefresh;

  @override
  State<_TripsView> createState() => _TripsViewState();
}

class _TripsViewState extends State<_TripsView> {
  int _range = 1;

  static const _labels = ['Monthly', 'Weekly', 'Daily'];

  List<dynamic> get _filtered {
    final now = DateTime.now();
    final cutoff = switch (_range) {
      0 => now.subtract(const Duration(days: 30)),
      1 => now.subtract(const Duration(days: 7)),
      _ => DateTime(now.year, now.month, now.day),
    };
    return widget.trips.where((trip) {
      final date = parseTripDate(trip['createdAt']);
      return date != null && !date.isBefore(cutoff);
    }).toList();
  }

  double get _total => _filtered.fold<double>(0, (sum, trip) {
    final value = trip['fareAmount'];
    return sum + (value is num ? value.toDouble() : 0);
  });

  double get _average {
    final count = _filtered.length;
    return count == 0 ? 0 : _total / count;
  }

  List<double> get _sparkline {
    final buckets = switch (_range) {
      0 => 6,
      1 => 7,
      _ => 6,
    };
    final values = List<double>.filled(buckets, 0);
    final now = DateTime.now();
    for (final trip in _filtered) {
      final date = parseTripDate(trip['createdAt']);
      if (date == null) continue;
      final index = switch (_range) {
        0 => (buckets - 1 - (now.difference(date).inDays / 5).floor()).clamp(
          0,
          buckets - 1,
        ),
        1 => (buckets - 1 - now.difference(date).inDays).clamp(0, buckets - 1),
        _ => (date.hour / 4).floor().clamp(0, buckets - 1),
      };
      final value = trip['fareAmount'];
      values[index] += value is num ? value.toDouble() : 0;
    }
    return values;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      color: DidaColors.accent,
      backgroundColor: DidaColors.surface,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 22),
        children: [
          AppTopBar(
            title: 'Trips',
            subtitle: 'Your ride activity',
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
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total spent',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: DidaColors.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${moneyText(_total)} ETB',
                        style: Theme.of(
                          context,
                        ).textTheme.displaySmall?.copyWith(fontSize: 34),
                      ),
                      const SizedBox(height: 10),
                      Sparkline(data: _sparkline, height: 76),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: StatCard(
                        label: 'Trips',
                        value: '${filtered.length}',
                        icon: DidaIcons.bus,
                        data: _sparkline,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StatCard(
                        label: 'Average fare',
                        value: '${moneyText(_average)} ETB',
                        icon: DidaIcons.chartLine,
                        data: _sparkline,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SectionHeader(title: 'All trips'),
                if (filtered.isEmpty)
                  EmptyState(
                    icon: DidaIcons.receipt,
                    title: 'No trips in this range',
                    message: 'Switch the range or take a ride to see it here.',
                  )
                else
                  ...filtered.map(
                    (trip) => TripTile(
                      title:
                          trip['routeId']?['routeName']?.toString() ?? 'Trip',
                      subtitle: tripTimeText(trip['createdAt']),
                      amount: '-${moneyText(trip['fareAmount'])} ETB',
                      icon: trip['paymentMethod'] == 'phone'
                          ? DidaIcons.nfc
                          : DidaIcons.bus,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardsView extends StatelessWidget {
  const _CardsView({
    required this.cards,
    required this.onAddCard,
    required this.onDeleteCard,
    required this.onRefresh,
  });

  final List<dynamic> cards;
  final VoidCallback onAddCard;
  final Future<void> Function(String) onDeleteCard;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: DidaColors.accent,
      backgroundColor: DidaColors.surface,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 22),
        children: [
          const AppTopBar(
            title: 'My cards',
            subtitle: 'Tap a card on the driver reader to pay',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PrimaryButton(
                  label: 'Add card',
                  icon: DidaIcons.plus,
                  onPressed: onAddCard,
                ),
                const SizedBox(height: 16),
                if (cards.isEmpty)
                  EmptyState(
                    icon: DidaIcons.cards,
                    title: 'No cards yet',
                    message:
                        'Add an NFC card to pay for your trips without typing.',
                  )
                else
                  ...cards.asMap().entries.map((entry) {
                    final card = entry.value;
                    final nickname = card['nickname']?.toString() ?? '';
                    final uid = card['cardUID']?.toString() ?? '';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child:
                          TransitCard(
                                nickname: nickname,
                                uid: uid,
                                onDelete: () => onDeleteCard(card['_id']),
                              )
                              .animate()
                              .fadeIn(
                                duration: 260.ms,
                                delay: (entry.key * 45).ms,
                              )
                              .slideY(begin: 0.08, end: 0, duration: 260.ms),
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

class _ProfileView extends StatelessWidget {
  const _ProfileView({
    required this.user,
    required this.onLogout,
    required this.onMessage,
  });

  final Map<String, dynamic> user;
  final VoidCallback onLogout;
  final void Function(Object) onMessage;

  @override
  Widget build(BuildContext context) {
    final name = user['fullName']?.toString() ?? 'Passenger';
    final email = user['email']?.toString() ?? '';
    final phone = user['phone']?.toString() ?? '';

    return ListView(
      padding: const EdgeInsets.only(bottom: 22),
      children: [
        const AppTopBar(title: 'Profile', subtitle: 'Account and preferences'),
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
                    const PillBadge(label: 'PASSENGER'),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ProfileRow(
                      icon: DidaIcons.bell,
                      label: 'Notifications',
                      onTap: () => onMessage('Notifications are coming soon'),
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.question,
                      label: 'Help',
                      onTap: () => onMessage('Help is coming soon'),
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.userCircle,
                      label: 'Account',
                      onTap: () =>
                          onMessage('Account settings are coming soon'),
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.translate,
                      label: 'Language',
                      onTap: () =>
                          onMessage('Language settings are coming soon'),
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.signOut,
                      label: 'Log out',
                      danger: true,
                      trailing: const SizedBox.shrink(),
                      onTap: onLogout,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'DiDa Passenger · 1.0.0',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class TopUpPage extends StatefulWidget {
  const TopUpPage({super.key, required this.onTopUp});

  final Future<bool> Function(double) onTopUp;

  @override
  State<TopUpPage> createState() => _TopUpPageState();
}

class _TopUpPageState extends State<TopUpPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _cursor = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  )..repeat(reverse: true);

  String _amount = '';
  bool _busy = false;

  @override
  void dispose() {
    _cursor.dispose();
    super.dispose();
  }

  double? get _value => double.tryParse(_amount);

  void _digit(String digit) {
    if (_amount.length >= 7) return;
    setState(() {
      if (_amount == '0') {
        _amount = digit;
      } else {
        _amount += digit;
      }
    });
  }

  void _decimal() {
    if (_amount.contains('.')) return;
    setState(() => _amount = _amount.isEmpty ? '0.' : '$_amount.');
  }

  void _backspace() {
    if (_amount.isEmpty) return;
    setState(() => _amount = _amount.substring(0, _amount.length - 1));
  }

  void _chip(int amount) {
    setState(() => _amount = '$amount');
  }

  Future<void> _submit() async {
    final value = _value;
    if (value == null || value <= 0 || _busy) return;
    setState(() => _busy = true);
    final ok = await widget.onTopUp(value);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final selectedChip = int.tryParse(_amount);
    final display = _amount.isEmpty ? '0' : _amount;

    return Scaffold(
      backgroundColor: DidaColors.background,
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Top up',
              subtitle: 'Add money to your wallet',
              leading: CircleIconButton(
                icon: DidaIcons.arrowLeft,
                onTap: () => Navigator.of(context).pop(),
                tooltip: 'Back',
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: Column(
                  children: [
                    const SizedBox(height: 18),
                    Text(
                      'Amount',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          display,
                          style: Theme.of(context).textTheme.displayLarge
                              ?.copyWith(fontSize: 54, letterSpacing: -2),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'ETB',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: DidaColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                        const SizedBox(width: 3),
                        FadeTransition(
                          opacity: _cursor,
                          child: Container(
                            width: 2,
                            height: 40,
                            color: DidaColors.accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final amount in const [50, 100, 200, 500])
                          AmountChip(
                            amount: amount,
                            selected:
                                selectedChip == amount && _amount == '$amount',
                            onTap: () => _chip(amount),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    AmountKeypad(
                      onDigit: _digit,
                      onDecimal: _decimal,
                      onBackspace: _backspace,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
              child: PrimaryButton(
                label: 'Top up',
                loading: _busy,
                onPressed: _value == null || _value! <= 0 ? null : _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NfcCardScanPage extends StatefulWidget {
  final String token;

  const NfcCardScanPage({super.key, required this.token});

  @override
  State<NfcCardScanPage> createState() => _NfcCardScanPageState();
}

class _NfcCardScanPageState extends State<NfcCardScanPage>
    with WidgetsBindingObserver {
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
    _checkAvailability();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timeout?.cancel();
    _popTimer?.cancel();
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
        content: const Text(
          'Turn on NFC to scan a card. You can also enter the card ID manually.',
        ),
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
        _error =
            'No card detected. Hold the card against the back of your phone and try again.';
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
        _error =
            'Could not start the NFC reader. Check that NFC is on and try again.';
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
        body: {'cardUID': cardUID, 'nickname': _nickname.text.trim()},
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
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(e.toString())));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DidaColors.background,
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Add card',
              subtitle: 'Link an NFC transit card',
              leading: CircleIconButton(
                icon: DidaIcons.arrowLeft,
                onTap: () => Navigator.of(context).pop(),
                tooltip: 'Back',
              ),
            ),
            Expanded(
              child: _checking
                  ? const Center(child: CircularProgressIndicator())
                  : AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _successCard != null
                          ? _successView()
                          : _manualMode
                          ? _manualView()
                          : _scanView(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _successView() {
    return Center(
          key: const ValueKey('success'),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 110,
                  height: 110,
                  decoration: const BoxDecoration(
                    color: DidaColors.accent,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    DidaIcons.check,
                    size: 58,
                    color: DidaColors.onAccent,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Card added',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  _successCard?['cardUID']?.toString() ?? '',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(letterSpacing: 0.8),
                ),
                const SizedBox(height: 8),
                Text(
                  'It is now in My Cards.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        )
        .animate()
        .fadeIn(duration: 220.ms)
        .scale(
          begin: const Offset(0.92, 0.92),
          duration: 260.ms,
          curve: Curves.easeOutBack,
        );
  }

  Widget _manualView() {
    return ListView(
      key: const ValueKey('manual'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        _infoBanner(
          _availability == NfcAvailability.unsupported
              ? 'NFC is not available on this phone. Enter the card ID printed on the card.'
              : 'Enter the card ID printed on the card. This is the fallback when scanning is not possible.',
        ),
        const SizedBox(height: 20),
        Text('Card details', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        TextField(
          controller: _manualUid,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Card ID',
            hintText: '04:A3:B2:C1:D0:E5:F6',
            prefixIcon: Icon(DidaIcons.identification),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _nickname,
          decoration: const InputDecoration(
            labelText: 'Nickname (optional)',
            prefixIcon: Icon(DidaIcons.card),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          _errorBanner(_error!),
        ],
        const SizedBox(height: 18),
        PrimaryButton(
          label: _processing ? 'Adding card...' : 'Add card',
          loading: _processing,
          onPressed: _submitManual,
        ),
        if (_availability == NfcAvailability.enabled) ...[
          const SizedBox(height: 6),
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
  }

  Widget _scanView() {
    final active = _availability == NfcAvailability.enabled && _sessionActive;

    return ListView(
      key: const ValueKey('scan'),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        const SizedBox(height: 6),
        Center(
          child: NfcPulseRing(
            icon: DidaIcons.card,
            size: 280,
            active: active,
            color: DidaColors.accent,
            center: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  DidaIcons.card,
                  size: 42,
                  color: active ? DidaColors.accent : DidaColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Icon(
                  DidaIcons.mobile,
                  size: 34,
                  color: active ? DidaColors.accent : DidaColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Hold your card to the back of your phone',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          _processing
              ? 'Reading card...'
              : 'Keep the card still until it is read.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (_availability == NfcAvailability.disabled) ...[
          const SizedBox(height: 14),
          _infoBanner(
            'NFC is turned off. Turn it on to scan, or enter the card ID manually.',
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              try {
                await openNfcSettings();
              } catch (e) {
                _message(e);
              }
            },
            icon: const Icon(DidaIcons.gear),
            label: const Text('Open NFC settings'),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 14),
          _errorBanner(_error!),
          if (_availability == NfcAvailability.enabled) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _processing ? null : _startScan,
              icon: const Icon(DidaIcons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ],
        const SizedBox(height: 16),
        TextField(
          controller: _nickname,
          decoration: const InputDecoration(
            labelText: 'Nickname (optional)',
            prefixIcon: Icon(DidaIcons.card),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _processing
              ? null
              : () {
                  setState(() {
                    _manualMode = true;
                    _error = null;
                  });
                },
          child: const Text('Enter ID manually'),
        ),
      ],
    );
  }

  Widget _infoBanner(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DidaColors.surface2,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DidaColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(DidaIcons.info, color: DidaColors.textSecondary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }

  Widget _errorBanner(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DidaColors.error.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DidaColors.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(DidaIcons.warning, color: DidaColors.error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: DidaColors.error),
            ),
          ),
        ],
      ),
    );
  }
}

class PhonePayPage extends StatefulWidget {
  final String token;

  const PhonePayPage({super.key, required this.token});

  @override
  State<PhonePayPage> createState() => _PhonePayPageState();
}

class _PhonePayPageState extends State<PhonePayPage>
    with WidgetsBindingObserver {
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
        setState(
          () => _refreshError = 'Could not refresh the pass. Tap to try again.',
        );
      } else {
        setState(() {
          _loading = false;
          _error = e is ApiException
              ? e.message
              : 'Could not start phone payment. Check your connection.';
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

    _refreshTimer = Timer(
      const Duration(seconds: _phonePayRefreshAfterSeconds),
      () {
        if (mounted) unawaited(_requestToken(silent: true));
      },
    );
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
    return Scaffold(
      backgroundColor: DidaColors.background,
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Pay with phone',
              subtitle: 'One-tap NFC fare payment',
              leading: CircleIconButton(
                icon: DidaIcons.arrowLeft,
                onTap: () => Navigator.of(context).pop(),
                tooltip: 'Back',
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: _loading
                    ? const Center(
                        key: ValueKey('loading'),
                        child: CircularProgressIndicator(),
                      )
                    : _error != null && _secondsLeft == 0
                    ? _failureView()
                    : _activeView(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _activeView() {
    final progress = (_secondsLeft / _phonePayTokenLifetimeSeconds).clamp(
      0.0,
      1.0,
    );

    return ListView(
      key: const ValueKey('active'),
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
      children: [
        const SizedBox(height: 8),
        Center(
          child: SizedBox(
            width: 300,
            height: 300,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const NfcPulseRing(
                  icon: DidaIcons.nfc,
                  size: 300,
                  active: true,
                  color: DidaColors.accent,
                ),
                SizedBox(
                  width: 264,
                  height: 264,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: progress),
                    duration: const Duration(milliseconds: 900),
                    builder: (context, value, child) =>
                        CircularProgressIndicator(
                          value: value,
                          strokeWidth: 3,
                          backgroundColor: DidaColors.surface2,
                          color: DidaColors.accent,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          "Hold your phone near the driver's phone",
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          'Keep this screen open until the driver confirms your fare.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: DidaColors.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: DidaColors.accent.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  DidaIcons.checkCircle,
                  size: 17,
                  color: DidaColors.accent,
                ),
                const SizedBox(width: 7),
                Text(
                  'PASS ACTIVE · $_countdown',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: DidaColors.accent,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_refreshError != null) ...[
          const SizedBox(height: 12),
          Text(
            _refreshError!,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: DidaColors.error),
          ),
          TextButton(
            onPressed: () => _requestToken(silent: true),
            child: const Text('Retry refresh'),
          ),
        ],
        const SizedBox(height: 18),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                DidaIcons.info,
                size: 20,
                color: DidaColors.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'This pass can be used once. It refreshes automatically while this screen is open. '
                  'If the driver cannot read it, move your phone slowly over the back of the reader.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }

  Widget _failureView() {
    return Center(
      key: const ValueKey('failure'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: DidaColors.error.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: DidaColors.error.withValues(alpha: 0.35),
                ),
              ),
              child: const Icon(
                DidaIcons.close,
                size: 46,
                color: DidaColors.error,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Pass not active',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? 'Create a new pass to pay.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Create a new pass',
              icon: DidaIcons.refresh,
              onPressed: () => _requestToken(),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}
