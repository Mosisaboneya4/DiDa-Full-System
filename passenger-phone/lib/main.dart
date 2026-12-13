import 'dart:async';
import 'dart:convert';

import 'package:dida_ui/dida_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_screens.dart';
import 'api.dart';
import 'app_lock.dart';
import 'app_settings.dart';
import 'driver_tracking.dart';
import 'format.dart';
import 'l10n.dart';
import 'onboarding.dart';

const _phonePayChannel = MethodChannel('com.dida.passenger_phone/phone_pay');
const _phonePayTokenLifetimeSeconds = 120;
const _phonePayRefreshAfterSeconds = 90;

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
    await _phonePayChannel.invokeMethod('openNfcSettings');
  } catch (_) {
    throw ApiException(tr('nfcSettingsFailed'));
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await appSettings.load();
  runApp(const PassengerApp());
}

class PassengerApp extends StatelessWidget {
  const PassengerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appSettings,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: tr('appTitle'),
        theme: DidaTheme.dark,
        darkTheme: DidaTheme.dark,
        themeMode: ThemeMode.dark,
        locale: localeFor(appSettings.languageCode),
        supportedLocales: const [Locale('en'), Locale('am')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const PassengerHome(),
      ),
    );
  }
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
    final savedToken = prefs.getString('token');
    final tokenValid = savedToken != null && !isTokenExpired(savedToken);
    if (savedToken != null && !tokenValid) {
      await prefs.remove('token');
      await prefs.remove('user');
    }
    final introSeen = prefs.getBool('intro_seen') ?? false;
    final savedUser = tokenValid ? prefs.getString('user') : null;
    Map<String, dynamic>? userMap;
    if (savedUser != null) {
      try {
        userMap = jsonDecode(savedUser) as Map<String, dynamic>;
      } catch (_) {
        userMap = null;
      }
    }
    if (!mounted) return;
    setState(() {
      token = tokenValid ? savedToken : null;
      user = userMap;
      showIntro = token == null && !introSeen;
      loading = false;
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
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('user');
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(tr('sessionExpired'))));
    });
  }

  Future<void> _finishIntro() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('intro_seen', true);
    if (mounted) setState(() => showIntro = false);
  }

  Future<void> _auth(String path, Map<String, dynamic> body) async {
    final result = await Api.request('POST', path, body: body);
    final authUser = Map<String, dynamic>.from(result['data']['user'] as Map);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', result['data']['token']);
    await prefs.setString('user', jsonEncode(authUser));
    if (!mounted) return;
    setState(() {
      token = result['data']['token'];
      user = authUser;
    });
  }

  Future<void> _updateUser(Map<String, dynamic> updated) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user', jsonEncode(updated));
    if (mounted) setState(() => user = updated);
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('user');
    if (!mounted) return;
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
    if (token == null) {
      return AuthPage(onAuth: _auth);
    }
    return AppLockGate(
      onLogout: _logout,
      child: PassengerDashboard(
        token: token!,
        user: user ?? const <String, dynamic>{},
        onLogout: _logout,
        onUserChanged: _updateUser,
      ),
    );
  }
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.onAuth});

  final Future<void> Function(String, Map<String, dynamic>) onAuth;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  static Future<void>? _googleInitialization;

  final _formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController(text: 'passenger@dida.com');
  final password = TextEditingController(text: 'password123');
  final phone = TextEditingController();
  bool register = false;
  bool busy = false;
  bool googleBusy = false;
  bool _obscure = true;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    phone.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => busy = true);
    try {
      await widget.onAuth(
        register ? '/api/passenger/register' : '/api/passenger/login',
        register
            ? {
                'fullName': name.text.trim(),
                'email': email.text.trim(),
                'phone': phone.text.trim(),
                'password': password.text,
              }
            : {'email': email.text.trim(), 'password': password.text},
      );
    } catch (e) {
      if (mounted) showAppMessage(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _continueWithGoogle() async {
    const clientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
    if (clientId.isEmpty) {
      showAppMessage(context, tr('googleNotConfigured'));
      return;
    }
    setState(() => googleBusy = true);
    try {
      await (_googleInitialization ??= GoogleSignIn.instance.initialize(
        serverClientId: clientId,
      ));
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw ApiException(tr('googleNoToken'));
      }
      await widget.onAuth('/api/auth/google', {'idToken': idToken});
    } on GoogleSignInException catch (e) {
      if (!mounted) return;
      showAppMessage(
        context,
        e.code == GoogleSignInExceptionCode.canceled
            ? tr('googleCancelled')
            : tr('googleFailed'),
      );
    } catch (e) {
      if (mounted) showAppMessage(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => googleBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBusy = busy || googleBusy;
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 56, 24, 24),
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
                        style: Theme.of(context).textTheme.displaySmall
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.8,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        register ? tr('createAccountSubtitle') : tr('tagline'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 28),
                      AppCard(
                        padding: const EdgeInsets.all(20),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (register) ...[
                                TextFormField(
                                  controller: name,
                                  textInputAction: TextInputAction.next,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: InputDecoration(
                                    labelText: tr('fullName'),
                                    prefixIcon: const Icon(DidaIcons.user),
                                  ),
                                  validator: (value) =>
                                      (value ?? '').trim().isEmpty
                                      ? tr('fieldRequired')
                                      : null,
                                ),
                                const SizedBox(height: 12),
                              ],
                              TextFormField(
                                controller: email,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autocorrect: false,
                                decoration: InputDecoration(
                                  labelText: tr('email'),
                                  prefixIcon: const Icon(DidaIcons.mail),
                                ),
                                validator: (value) {
                                  final text = (value ?? '').trim();
                                  if (text.isEmpty) return tr('fieldRequired');
                                  if (!RegExp(
                                    r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                  ).hasMatch(text)) {
                                    return tr('invalidEmail');
                                  }
                                  return null;
                                },
                              ),
                              if (register) ...[
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: phone,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  decoration: InputDecoration(
                                    labelText: tr('phoneOptional'),
                                    prefixIcon: const Icon(DidaIcons.phone),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: password,
                                obscureText: _obscure,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) =>
                                    isBusy ? null : submit(),
                                decoration: InputDecoration(
                                  labelText: tr('password'),
                                  prefixIcon: const Icon(DidaIcons.lock),
                                  suffixIcon: IconButton(
                                    onPressed: () =>
                                        setState(() => _obscure = !_obscure),
                                    icon: Icon(
                                      _obscure
                                          ? DidaIcons.info
                                          : DidaIcons.check,
                                      size: 20,
                                    ),
                                  ),
                                ),
                                validator: (value) {
                                  if ((value ?? '').isEmpty) {
                                    return tr('fieldRequired');
                                  }
                                  if (register && (value ?? '').length < 6) {
                                    return tr('passwordTooShort');
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 20),
                              PrimaryButton(
                                label: register
                                    ? tr('createAccount')
                                    : tr('signIn'),
                                loading: busy,
                                onPressed: isBusy ? null : submit,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Expanded(child: Divider()),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              tr('orContinueWith'),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ),
                          const Expanded(child: Divider()),
                        ],
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: isBusy ? null : _continueWithGoogle,
                        icon: googleBusy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Container(
                                width: 22,
                                height: 22,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Text(
                                  'G',
                                  style: TextStyle(
                                    color: Color(0xFF4285F4),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                        label: Text(tr('continueWithGoogle')),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: isBusy
                            ? null
                            : () => setState(() => register = !register),
                        child: Text(
                          register ? tr('alreadyHaveAccount') : tr('newToDida'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 6,
              right: 10,
              child: TextButton.icon(
                onPressed: () => appSettings.setLanguage(
                  appSettings.languageCode == 'en' ? 'am' : 'en',
                ),
                icon: const Icon(DidaIcons.globe, size: 18),
                label: Text(
                  appSettings.languageCode == 'en' ? 'አማርኛ' : 'English',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PassengerDashboard extends StatefulWidget {
  final String token;
  final Map<String, dynamic> user;
  final VoidCallback onLogout;
  final Future<void> Function(Map<String, dynamic>) onUserChanged;

  const PassengerDashboard({
    super.key,
    required this.token,
    required this.user,
    required this.onLogout,
    required this.onUserChanged,
  });

  @override
  State<PassengerDashboard> createState() => _PassengerDashboardState();
}

class _PassengerDashboardState extends State<PassengerDashboard>
    with WidgetsBindingObserver {
  int tab = 0;
  double balance = 0;
  List<dynamic> cards = [];
  List<dynamic> trips = [];
  List<dynamic> transactions = [];
  List<OnlineDriver> _onlineDrivers = const <OnlineDriver>[];
  NfcAvailability? nfcAvailability;
  Timer? _driverPollTimer;
  int _driverRequestId = 0;
  Position? _myPosition;
  bool _locationPrompted = false;
  bool _locationQuerying = false;
  late Map<String, dynamic> _user = Map<String, dynamic>.from(widget.user);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _loadProfile();
    _checkNfc();
    _driverPollTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) unawaited(_loadOnlineDrivers());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _driverPollTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_loadOnlineDrivers());
      unawaited(_refreshMyLocation());
    }
  }

  Future<void> _loadProfile() async {
    try {
      final result = await Api.request(
        'GET',
        '/api/passenger/profile',
        token: widget.token,
      );
      if (!mounted) return;
      final updated = Map<String, dynamic>.from(result['data'] as Map);
      setState(() => _user = updated);
      await widget.onUserChanged(updated);
    } catch (_) {
      // The cached profile is still usable if this request fails.
    }
  }

  Future<void> _applyUser(Map<String, dynamic> updated) async {
    setState(() => _user = updated);
    await widget.onUserChanged(updated);
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => NotificationsPage(token: widget.token)),
    );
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
    await _loadOnlineDrivers();
  }

  Future<void> _loadOnlineDrivers() async {
    final requestId = ++_driverRequestId;
    try {
      final drivers = await DriverTrackingService.fetchOnlineDrivers(
        token: widget.token,
      );
      if (!mounted || requestId != _driverRequestId) return;
      setState(() => _onlineDrivers = drivers);
      if (drivers.isNotEmpty) {
        unawaited(_refreshMyLocation());
      }
    } catch (_) {
      if (!mounted || requestId != _driverRequestId) return;
      // Keep the last known list on a transient network error. Online drivers
      // should only disappear when the backend stops returning them.
    }
  }

  Future<void> _refreshMyLocation() async {
    if (_locationQuerying) return;
    _locationQuerying = true;
    final requestPermission = !_locationPrompted;
    _locationPrompted = true;
    try {
      final position = await getPassengerPosition(
        requestPermission: requestPermission,
      );
      if (!mounted || position == null) return;
      setState(() => _myPosition = position);
    } finally {
      _locationQuerying = false;
    }
  }

  Future<void> _openTracking([String? driverId]) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            DriverTrackingMap(token: widget.token, followDriverId: driverId),
      ),
    );
    if (mounted) await _loadOnlineDrivers();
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
    ).showSnackBar(SnackBar(content: Text(errorMessage(e))));
  }

  Future<bool> _topUp(double value) async {
    if (value <= 0) {
      _message(tr('enterAmount'));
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
      _message(tr('cardAddedToCards'));
    }
  }

  Future<void> _openPhonePay() async {
    if (nfcAvailability == NfcAvailability.disabled) {
      final action = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(tr('nfcTurnedOff')),
          content: Text(tr('turnOnNfcToPay')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'cancel'),
              child: Text(tr('notNow')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, 'settings'),
              child: Text(tr('openSettings')),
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
      _message(tr('phonePayNeedsNfc'));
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
              user: _user,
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
              onOpenNotifications: _openNotifications,
              onMessage: _message,
              onlineDrivers: _onlineDrivers,
              myLocation: _myPosition,
              onOpenTracking: _openTracking,
            ),
            _TripsView(trips: trips, onRefresh: _load),
            _CardsView(
              cards: cards,
              onAddCard: _openAddCard,
              onDeleteCard: _deleteCard,
              onRefresh: _load,
            ),
            _ProfileView(
              token: widget.token,
              user: _user,
              onLogout: widget.onLogout,
              onUserChanged: _applyUser,
              onOpenNotifications: _openNotifications,
            ),
          ],
        ),
      ),
      bottomNavigationBar: DidaBottomNav(
        items: [
          DidaNavItem(icon: DidaIcons.home, label: tr('home')),
          DidaNavItem(icon: DidaIcons.trips, label: tr('trips')),
          DidaNavItem(icon: DidaIcons.cards, label: tr('cards')),
          DidaNavItem(icon: DidaIcons.profile, label: tr('profile')),
        ],
        selectedIndex: tab,
        onSelected: (value) => setState(() => tab = value),
        onCenterTap: _showPhonePay ? _openPhonePay : null,
        centerLabel: tr('pay'),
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
    required this.onOpenNotifications,
    required this.onMessage,
    required this.onOpenTracking,
    this.onlineDrivers = const <OnlineDriver>[],
    this.myLocation,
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
  final VoidCallback onOpenNotifications;
  final void Function(Object) onMessage;
  final List<OnlineDriver> onlineDrivers;
  final Position? myLocation;
  final void Function([String? driverId]) onOpenTracking;

  @override
  Widget build(BuildContext context) {
    final card = cards.isEmpty ? null : cards.first;
    final nickname = card?['nickname']?.toString() ?? '';
    final uid = card?['cardUID']?.toString() ?? '';
    final printNumber = card?['printNumber']?.toString() ?? '';
    final displayId = printNumber.isNotEmpty ? printNumber : uid;
    final me = myLocation;

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: DidaColors.accent,
      backgroundColor: DidaColors.surface,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 22),
        children: [
          AppTopBar(
            title: tr('home'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleIconButton(
                  icon: DidaIcons.mapPin,
                  onTap: () => onOpenTracking(),
                  tooltip: tr('liveTracking'),
                ),
                const SizedBox(width: 8),
                CircleIconButton(
                  icon: DidaIcons.bell,
                  onTap: onOpenNotifications,
                  tooltip: tr('notifications'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TransitCard(
                  nickname: card == null ? tr('addYourCard') : nickname,
                  uid: displayId,
                  uidLabel: printNumber.isNotEmpty
                      ? 'PRINT NUMBER'
                      : 'CARD UID',
                  active: card != null,
                  onTap: card == null ? onAddCard : null,
                ),
                const SizedBox(height: 14),
                BalanceCard(
                  balance: balance,
                  subtitle: spentToday > 0
                      ? '-${tr('spentToday', {'amount': moneyText(spentToday)})}'
                      : tr('noSpendToday'),
                  actions: [
                    CircleAction(
                      icon: DidaIcons.plus,
                      label: tr('topUp'),
                      onTap: onTopUp,
                    ),
                    CircleAction(
                      icon: DidaIcons.card,
                      label: tr('addCard'),
                      onTap: onAddCard,
                    ),
                    if (showPhonePay)
                      CircleAction(
                        icon: DidaIcons.nfc,
                        label: tr('payPhone'),
                        onTap: onPhonePay,
                        accent: true,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                AppCard(
                  padding: const EdgeInsets.all(18),
                  onTap: () => onOpenTracking(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            DidaIcons.mapPin,
                            size: 18,
                            color: DidaColors.accent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              tr('liveTracking'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          if (onlineDrivers.isNotEmpty)
                            PillBadge(
                              label: '${onlineDrivers.length} ${tr('live')}',
                              color: DidaColors.accent,
                            )
                          else
                            Icon(
                              Icons.chevron_right,
                              color: DidaColors.textSecondary,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        onlineDrivers.isEmpty
                            ? tr('noDriversOnline')
                            : tr('tapDriverToFollow'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (onlineDrivers.isNotEmpty && me == null) ...[
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.location_off,
                              size: 14,
                              color: DidaColors.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                tr('enableLocationForDistance'),
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(color: DidaColors.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (onlineDrivers.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        for (var i = 0; i < onlineDrivers.length; i++) ...[
                          _LiveDriverRow(
                            driver: onlineDrivers[i],
                            distanceMeters: me == null
                                ? null
                                : Geolocator.distanceBetween(
                                    me.latitude,
                                    me.longitude,
                                    onlineDrivers[i].latitude,
                                    onlineDrivers[i].longitude,
                                  ),
                            onTap: () => onOpenTracking(onlineDrivers[i].id),
                          ),
                          if (i != onlineDrivers.length - 1) const Divider(),
                        ],
                      ] else ...[
                        const SizedBox(height: 10),
                        Text(
                          tr('openMapHint'),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: DidaColors.accent),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SectionHeader(
                  title: tr('recentTrips'),
                  actionLabel: tr('viewAll'),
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
                          tr('noTripsYet'),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tr('ridesShowHere'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                else
                  ...trips.map(
                    (trip) => TripTile(
                      title:
                          trip['routeId']?['routeName']?.toString() ??
                          tr('trip'),
                      subtitle: tripTimeText(trip['createdAt']),
                      amount: '-${moneyText(trip['fareAmount'])} ${tr('etb')}',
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

class _LiveDriverRow extends StatelessWidget {
  const _LiveDriverRow({
    required this.driver,
    required this.onTap,
    this.distanceMeters,
  });

  final OnlineDriver driver;
  final VoidCallback? onTap;
  final double? distanceMeters;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: DidaColors.surface2,
                shape: BoxShape.circle,
                border: Border.all(color: DidaColors.border),
              ),
              child: Icon(DidaIcons.bus, size: 20, color: DidaColors.accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          driver.name.isEmpty ? tr('passenger') : driver.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      if (distanceMeters != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          formatDistance(distanceMeters!),
                          maxLines: 1,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: DidaColors.accent,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    '${tr('plate')} ${driver.plate}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(Icons.navigation, size: 20, color: DidaColors.accent),
          ],
        ),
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

  List<String> get _labels => [tr('monthly'), tr('weekly'), tr('daily')];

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
            title: tr('trips'),
            subtitle: tr('rideActivity'),
            trailing: CircleIconButton(
              icon: DidaIcons.refresh,
              onTap: widget.onRefresh,
              tooltip: tr('refresh'),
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
                        tr('totalSpent'),
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: DidaColors.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${moneyText(_total)} ${tr('etb')}',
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
                        label: tr('trips'),
                        value: '${filtered.length}',
                        icon: DidaIcons.bus,
                        data: _sparkline,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StatCard(
                        label: tr('averageFare'),
                        value: '${moneyText(_average)} ${tr('etb')}',
                        icon: DidaIcons.chartLine,
                        data: _sparkline,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SectionHeader(title: tr('allTrips')),
                if (filtered.isEmpty)
                  EmptyState(
                    icon: DidaIcons.receipt,
                    title: tr('noTripsInRange'),
                    message: tr('switchRange'),
                  )
                else
                  ...filtered.map(
                    (trip) => TripTile(
                      title:
                          trip['routeId']?['routeName']?.toString() ??
                          tr('trip'),
                      subtitle: tripTimeText(trip['createdAt']),
                      amount: '-${moneyText(trip['fareAmount'])} ${tr('etb')}',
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
          AppTopBar(title: tr('myCards'), subtitle: tr('tapCardToPay')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PrimaryButton(
                  label: tr('addCard'),
                  icon: DidaIcons.plus,
                  onPressed: onAddCard,
                ),
                const SizedBox(height: 16),
                if (cards.isEmpty)
                  EmptyState(
                    icon: DidaIcons.cards,
                    title: tr('noCardsYet'),
                    message: tr('addNfcCard'),
                  )
                else
                  ...cards.asMap().entries.map((entry) {
                    final card = entry.value;
                    final nickname = card['nickname']?.toString() ?? '';
                    final uid = card['cardUID']?.toString() ?? '';
                    final printNumber = card['printNumber']?.toString() ?? '';
                    final displayId = printNumber.isNotEmpty
                        ? printNumber
                        : uid;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child:
                          TransitCard(
                                nickname: nickname,
                                uid: displayId,
                                uidLabel: printNumber.isNotEmpty
                                    ? 'PRINT NUMBER'
                                    : 'CARD UID',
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

class _ProfileView extends StatefulWidget {
  const _ProfileView({
    required this.token,
    required this.user,
    required this.onLogout,
    required this.onUserChanged,
    required this.onOpenNotifications,
  });

  final String token;
  final Map<String, dynamic> user;
  final VoidCallback onLogout;
  final Future<void> Function(Map<String, dynamic>) onUserChanged;
  final VoidCallback onOpenNotifications;

  @override
  State<_ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<_ProfileView> {
  late bool _hasPassword = widget.user['hasPassword'] == true;

  @override
  void didUpdateWidget(covariant _ProfileView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.user['hasPassword'] != oldWidget.user['hasPassword']) {
      _hasPassword = widget.user['hasPassword'] == true;
    }
  }

  Future<void> _openEditProfile() async {
    final updated = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => EditProfilePage(token: widget.token, user: widget.user),
      ),
    );
    if (updated != null) {
      await widget.onUserChanged({...widget.user, ...updated});
    }
  }

  Future<void> _openPassword() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            ChangePasswordPage(token: widget.token, hasPassword: _hasPassword),
      ),
    );
    if (changed == true && mounted) {
      setState(() => _hasPassword = true);
      await widget.onUserChanged({...widget.user, 'hasPassword': true});
    }
  }

  Future<void> _openDeleteAccount() async {
    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => DeleteAccountPage(token: widget.token)),
    );
    if (deleted == true && mounted) {
      showAppMessage(context, tr('accountDeleted'));
      widget.onLogout();
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('logOut')),
        content: Text(tr('logOutConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('logOut')),
          ),
        ],
      ),
    );
    if (confirmed == true) widget.onLogout();
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.user['fullName']?.toString() ?? tr('passenger');
    final email = widget.user['email']?.toString() ?? '';
    final phone = widget.user['phone']?.toString() ?? '';

    return ListView(
      padding: const EdgeInsets.only(bottom: 22),
      children: [
        AppTopBar(title: tr('profile'), subtitle: tr('profileSubtitle')),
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
                    PillBadge(label: tr('passengerUpper')),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _ProfileSectionLabel(tr('account')),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ProfileRow(
                      icon: DidaIcons.edit,
                      label: tr('editProfile'),
                      onTap: _openEditProfile,
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.key,
                      label: _hasPassword
                          ? tr('changePassword')
                          : tr('setPassword'),
                      onTap: _openPassword,
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.trash,
                      label: tr('deleteAccount'),
                      danger: true,
                      onTap: _openDeleteAccount,
                    ),
                  ],
                ),
              ),
              _ProfileSectionLabel(tr('preferences')),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ProfileRow(
                      icon: DidaIcons.bell,
                      label: tr('notifications'),
                      onTap: widget.onOpenNotifications,
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.settings,
                      label: tr('notificationSettings'),
                      onTap: () => _push(const NotificationSettingsPage()),
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.globe,
                      label: tr('language'),
                      onTap: () => _push(const LanguagePage()),
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.shield,
                      label: tr('security'),
                      onTap: () => _push(
                        SecurityPage(
                          token: widget.token,
                          hasPassword: _hasPassword,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _ProfileSectionLabel(tr('more')),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ProfileRow(
                      icon: DidaIcons.fileText,
                      label: tr('privacyPolicy'),
                      onTap: () => _push(const PrivacyPolicyPage()),
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.question,
                      label: tr('helpSupport'),
                      onTap: () => _push(const HelpPage()),
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.info,
                      label: tr('about'),
                      onTap: () => _push(const AboutPage()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AppCard(
                padding: EdgeInsets.zero,
                child: ProfileRow(
                  icon: DidaIcons.signOut,
                  label: tr('logOut'),
                  danger: true,
                  trailing: const SizedBox.shrink(),
                  onTap: _confirmLogout,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                tr('appVersion'),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileSectionLabel extends StatelessWidget {
  const _ProfileSectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: DidaColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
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
              title: tr('topUpTitle'),
              subtitle: tr('addMoneyToWallet'),
              leading: CircleIconButton(
                icon: DidaIcons.arrowLeft,
                onTap: () => Navigator.of(context).pop(),
                tooltip: tr('back'),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: Column(
                  children: [
                    const SizedBox(height: 18),
                    Text(
                      tr('amount'),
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
                          tr('etb'),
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
                label: tr('topUp'),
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
  final _manualPrintNumber = TextEditingController();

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
    _manualPrintNumber.dispose();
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
        title: Text(tr('nfcTurnedOff')),
        content: Text(tr('turnOnNfcToScan')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'manual'),
            child: Text(tr('enterManually')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'settings'),
            child: Text(tr('openSettings')),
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
        _error = tr('noCardDetected');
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
        _error = tr('nfcStartFailed');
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
        _error = tr('tagReadFailed');
      });
      HapticFeedback.vibrate();
      return;
    }

    await _register(cardUID: formatNfcUid(androidTag.id));
  }

  Future<void> _register({String? cardUID, String? printNumber}) async {
    setState(() {
      _processing = true;
      _error = null;
    });

    try {
      final body = <String, String>{
        'nickname': _nickname.text.trim(),
      };
      if (cardUID != null) body['cardUID'] = cardUID;
      if (printNumber != null) body['printNumber'] = printNumber;

      final result = await Api.request(
        'POST',
        '/api/passenger/cards/register',
        token: widget.token,
        body: body,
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
        _error = e is ApiException ? e.toString() : tr('cardAddFailed');
      });
    }
  }

  Future<void> _submitManual() async {
    final printNumber = _manualPrintNumber.text.trim();
    if (printNumber.isEmpty) {
      setState(() => _error = tr('enterCardId'));
      return;
    }
    // Phones without an NFC reader claim the admin-registered card by the
    // print number printed on it.
    await _register(printNumber: printNumber);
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
    ).showSnackBar(SnackBar(content: Text(errorMessage(e))));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DidaColors.background,
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: tr('addCard'),
              subtitle: tr('linkNfcCard'),
              leading: CircleIconButton(
                icon: DidaIcons.arrowLeft,
                onTap: () => Navigator.of(context).pop(),
                tooltip: tr('back'),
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
    final printNumber = _successCard?['printNumber']?.toString() ?? '';
    final displayId = printNumber.isNotEmpty
        ? printNumber
        : _successCard?['cardUID']?.toString() ?? '';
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
                  tr('cardAdded'),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  displayId,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(letterSpacing: 0.8),
                ),
                const SizedBox(height: 8),
                Text(
                  tr('nowInMyCards'),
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
              ? tr('nfcUnsupportedManual')
              : tr('cardIdFallback'),
        ),
        const SizedBox(height: 20),
        Text(tr('cardDetails'), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        TextField(
          controller: _manualPrintNumber,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: tr('printNumber'),
            hintText: 'NFC-1A2B3C4D5E6F',
            prefixIcon: const Icon(DidaIcons.identification),
            helperText: tr('printNumberHelp'),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _nickname,
          decoration: InputDecoration(
            labelText: tr('nicknameOptional'),
            prefixIcon: const Icon(DidaIcons.card),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          _errorBanner(_error!),
        ],
        const SizedBox(height: 18),
        PrimaryButton(
          label: _processing ? tr('addingCard') : tr('addCard'),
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
            child: Text(tr('scanCardInstead')),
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
          tr('holdCardBack'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          _processing ? tr('readingCard') : tr('keepCardStill'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (_availability == NfcAvailability.disabled) ...[
          const SizedBox(height: 14),
          _infoBanner(tr('nfcOffScanOrManual')),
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
            label: Text(tr('openNfcSettings')),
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
              label: Text(tr('tryAgain')),
            ),
          ],
        ],
        const SizedBox(height: 16),
        TextField(
          controller: _nickname,
          decoration: InputDecoration(
            labelText: tr('nicknameOptional'),
            prefixIcon: const Icon(DidaIcons.card),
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
          child: Text(tr('enterIdManually')),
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
        setState(() => _refreshError = tr('refreshPassFailed'));
      } else {
        setState(() {
          _loading = false;
          _error = e is ApiException ? e.toString() : tr('startPhonePayFailed');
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
          _error = tr('passExpired');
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
              title: tr('payWithPhone'),
              subtitle: tr('oneTapNfc'),
              leading: CircleIconButton(
                icon: DidaIcons.arrowLeft,
                onTap: () => Navigator.of(context).pop(),
                tooltip: tr('back'),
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
          tr('holdPhoneNearDriver'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          tr('keepScreenOpen'),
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
                  '${tr('passActive')} · $_countdown',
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
            child: Text(tr('retryRefresh')),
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
                  tr('passInfo'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('done')),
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
              tr('passNotActive'),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? tr('createNewPassToPay'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: tr('createNewPass'),
              icon: DidaIcons.refresh,
              onPressed: () => _requestToken(),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(tr('done')),
            ),
          ],
        ),
      ),
    );
  }
}
