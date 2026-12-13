import 'dart:async';

import 'package:dida_ui/dida_ui.dart';
import 'package:flutter/material.dart';
import 'package:nfc_manager/nfc_manager.dart';

import 'api.dart';
import 'nfc.dart';

void main() => runApp(const AdminPhoneApp());

class AdminPhoneApp extends StatelessWidget {
  const AdminPhoneApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'DiDa Admin',
      theme: DidaTheme.dark,
      darkTheme: DidaTheme.dark,
      themeMode: ThemeMode.dark,
      home: const AdminRoot(),
    );
  }
}

class AdminRoot extends StatefulWidget {
  const AdminRoot({super.key});

  @override
  State<AdminRoot> createState() => _AdminRootState();
}

class _AdminRootState extends State<AdminRoot> {
  AuthSession? _session;
  bool _loading = true;
  String? _startupError;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    AuthSession? session;
    String? error;
    try {
      await Api.loadBaseUrl();
      session = await Api.loadSession();
    } catch (e) {
      error = e.toString();
    }
    if (!mounted) return;
    setState(() {
      _session = session;
      _startupError = error;
      _loading = false;
    });
  }

  Future<void> _signedIn(AuthSession session) async {
    if (!mounted) return;
    setState(() {
      _session = session;
      _startupError = null;
    });
  }

  Future<void> _logout() async {
    await Api.clearSession();
    if (!mounted) return;
    setState(() => _session = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final session = _session;
    if (session == null) {
      return LoginPage(
        onLogin: _signedIn,
        startupError: _startupError,
      );
    }
    return AdminShell(session: session, onLogout: _logout);
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.onLogin, this.startupError});

  final Future<void> Function(AuthSession session) onLogin;
  final String? startupError;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController(text: 'admin@dida.com');
  final _password = TextEditingController(text: 'password123');
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = widget.startupError;
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Enter your email and password.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await Api.login(email, password);
      await widget.onLogin(session);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editServer() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (context) => const _ServerDialog(),
    );
    if (changed == true && mounted) {
      setState(() => _error = null);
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
                    'DiDa Admin',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.8,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pre-register cards. Keep the fleet moving.',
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
                          controller: _password,
                          obscureText: true,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _busy ? null : _submit(),
                          decoration: const InputDecoration(
                            labelText: 'Password',
                            prefixIcon: Icon(DidaIcons.lock),
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          _ErrorNote(_error!),
                        ],
                        const SizedBox(height: 20),
                        PrimaryButton(
                          label: 'Sign in',
                          loading: _busy,
                          onPressed: _submit,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: _editServer,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              DidaIcons.globe,
                              size: 18,
                              color: DidaColors.textSecondary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Server · ${Api.baseUrl}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ),
                            Text(
                              'Change',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: DidaColors.accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Sign in with an administrator account. The app only shows '
                    'the NFC card tools an admin needs.',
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

class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.session, required this.onLogout});

  final AuthSession session;
  final Future<void> Function() onLogout;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _tab = 0;
  List<Map<String, dynamic>> _cards = <Map<String, dynamic>>[];
  Map<String, dynamic> _stats = <String, dynamic>{};
  final _search = TextEditingController();
  bool _loading = true;
  bool _refreshing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      if (_cards.isEmpty) _loading = true;
      _refreshing = true;
      _error = null;
    });

    try {
      final cardsFuture = Api.getNfcCards(widget.session.token);
      final statsFuture = Api.getDashboardStats(widget.session.token)
          .catchError((_) => <String, dynamic>{});
      final cards = await cardsFuture;
      final stats = await statsFuture;
      if (!mounted) return;
      setState(() {
        _cards = cards;
        _stats = stats;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        await widget.onLogout();
        return;
      }
      setState(() => _error = error.toString());
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  Future<void> _openAddCard() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => AddCardDialog(token: widget.session.token),
    );
    if (created == true) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('NFC card added')),
        );
      }
      await _load();
    }
  }

  Future<void> _editServer() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (context) => const _ServerDialog(),
    );
    if (changed == true && mounted) {
      setState(() {});
    }
  }

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'DiDa Admin',
      applicationVersion: '1.0.0',
      applicationLegalese: 'DiDa Transit',
      children: const [
        SizedBox(height: 8),
        Text(
          'Pre-register NFC cards for passengers, review the fleet, and keep '
          'the DiDa card network ready.',
        ),
      ],
    );
  }

  List<Map<String, dynamic>> get _filteredCards {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return _cards;
    return _cards.where((card) {
      final passenger = card['passengerId'];
      final passengerName = passenger is Map
          ? passenger['fullName']?.toString().toLowerCase() ?? ''
          : '';
      return [
        card['cardUID']?.toString().toLowerCase() ?? '',
        card['nickname']?.toString().toLowerCase() ?? '',
        card['printNumber']?.toString().toLowerCase() ?? '',
        passengerName,
      ].any((value) => value.contains(query));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DidaColors.background,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _tab,
          children: [_homeView(), _cardsView(), _profileView()],
        ),
      ),
      bottomNavigationBar: DidaBottomNav(
        items: const [
          DidaNavItem(icon: DidaIcons.home, label: 'Home'),
          DidaNavItem(icon: DidaIcons.cards, label: 'Cards'),
          DidaNavItem(icon: DidaIcons.profile, label: 'Profile'),
        ],
        selectedIndex: _tab,
        onSelected: (index) => setState(() => _tab = index),
        onCenterTap: _openAddCard,
        centerIcon: DidaIcons.plus,
        centerLabel: 'Add',
      ),
    );
  }

  Widget _homeView() {
    final total = _cards.length;
    final active = _cards.where((card) => card['isActive'] != false).length;
    final name = widget.session.name;

    return RefreshIndicator(
      onRefresh: _load,
      color: DidaColors.accent,
      backgroundColor: DidaColors.surface,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Admin console',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'DiDa Transit · NFC operations',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                CircleIconButton(
                  icon: DidaIcons.refresh,
                  onTap: _refreshing ? null : _load,
                  tooltip: 'Refresh',
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => setState(() => _tab = 2),
                  child: AppAvatar(name: name, size: 44),
                ),
              ],
            ),
          ),
          if (_refreshing)
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 2, 20, 8),
              child: ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(999)),
                child: LinearProgressIndicator(minHeight: 3),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                const SizedBox(height: 8),
                AppCard(
                  gradient: DidaColors.gradient,
                  padding: const EdgeInsets.all(22),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'NFC CARDS',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: DidaColors.onAccent.withValues(
                                      alpha: 0.68,
                                    ),
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.1,
                                  ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '$total',
                              style: Theme.of(context).textTheme.displayLarge
                                  ?.copyWith(
                                    color: DidaColors.onAccent,
                                    fontSize: 52,
                                    height: 1,
                                  ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                PillBadge(
                                  label: '$active active',
                                  color: DidaColors.onAccent,
                                  background: DidaColors.onAccent.withValues(
                                    alpha: 0.12,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                PillBadge(
                                  label: '${total - active} inactive',
                                  color: DidaColors.onAccent,
                                  background: DidaColors.onAccent.withValues(
                                    alpha: 0.07,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: DidaColors.onAccent.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          DidaIcons.nfc,
                          size: 32,
                          color: DidaColors.onAccent,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _StatTile(
                        label: 'Users',
                        value: '${_stats['totalUsers'] ?? '—'}',
                        icon: DidaIcons.user,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatTile(
                        label: 'Drivers',
                        value: '${_stats['totalDrivers'] ?? '—'}',
                        icon: DidaIcons.identification,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _StatTile(
                        label: 'Buses',
                        value: '${_stats['totalBuses'] ?? '—'}',
                        icon: DidaIcons.bus,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatTile(
                        label: 'Routes',
                        value: '${_stats['totalRoutes'] ?? '—'}',
                        icon: DidaIcons.mapPin,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const SectionHeader(title: 'Quick actions'),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CircleAction(
                      icon: DidaIcons.scan,
                      label: 'Add card',
                      accent: true,
                      onTap: _openAddCard,
                    ),
                    CircleAction(
                      icon: DidaIcons.refresh,
                      label: 'Refresh',
                      onTap: _refreshing ? null : _load,
                    ),
                    CircleAction(
                      icon: DidaIcons.gear,
                      label: 'Server',
                      onTap: _editServer,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SectionHeader(
                  title: 'Recent cards',
                  actionLabel: 'View all',
                  onAction: () => setState(() => _tab = 1),
                ),
                const SizedBox(height: 6),
                if (_error != null) ...[
                  _ErrorNote(_error!),
                  const SizedBox(height: 10),
                ],
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_cards.isEmpty)
                  EmptyState(
                    icon: DidaIcons.nfc,
                    title: 'No cards yet',
                    message:
                        'Scan an NFC card or type its UID to pre-register it '
                        'for a passenger.',
                    action: PrimaryButton(
                      label: 'Add the first card',
                      icon: DidaIcons.plus,
                      expand: false,
                      onPressed: _openAddCard,
                    ),
                  )
                else
                  ..._cards.take(3).map(
                    (card) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _NfcCardTile(card: card),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardsView() {
    final filtered = _filteredCards;

    return RefreshIndicator(
      onRefresh: _load,
      color: DidaColors.accent,
      backgroundColor: DidaColors.surface,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          AppTopBar(
            title: 'NFC cards',
            subtitle: '${_cards.length} registered',
            trailing: CircleIconButton(
              icon: DidaIcons.refresh,
              onTap: _refreshing ? null : _load,
              tooltip: 'Refresh',
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: 'Search cards',
                    hintText: 'UID, print number, or passenger',
                    prefixIcon: const Icon(DidaIcons.scan),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(DidaIcons.close),
                            onPressed: () {
                              _search.clear();
                              setState(() {});
                            },
                          ),
                  ),
                ),
                const SizedBox(height: 14),
                if (_error != null) ...[
                  _ErrorNote(_error!),
                  const SizedBox(height: 10),
                ],
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (filtered.isEmpty)
                  EmptyState(
                    icon: DidaIcons.cards,
                    title: _cards.isEmpty ? 'No cards yet' : 'No matches',
                    message: _cards.isEmpty
                        ? 'Cards you pre-register appear here with their print '
                              'number and passenger.'
                        : 'Try a different UID, print number, or passenger name.',
                    action: _cards.isEmpty
                        ? PrimaryButton(
                            label: 'Add card',
                            icon: DidaIcons.plus,
                            expand: false,
                            onPressed: _openAddCard,
                          )
                        : null,
                  )
                else
                  ...filtered.map(
                    (card) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _NfcCardTile(card: card),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileView() {
    final session = widget.session;
    final uri = Uri.tryParse(Api.baseUrl);
    final server = uri != null && uri.host.isNotEmpty ? uri.host : Api.baseUrl;

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const AppTopBar(title: 'Profile', subtitle: 'Administrator account'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              AppCard(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    AppAvatar(name: session.name),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            session.name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            session.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    PillBadge(label: session.role.toUpperCase()),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ProfileRow(
                      icon: DidaIcons.globe,
                      label: 'Server',
                      trailing: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 150),
                        child: Text(
                          server,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                      onTap: _editServer,
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.refresh,
                      label: 'Refresh data',
                      onTap: _refreshing ? null : _load,
                    ),
                    const Divider(),
                    ProfileRow(
                      icon: DidaIcons.info,
                      label: 'About DiDa Admin',
                      onTap: _showAbout,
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
              const SizedBox(height: 16),
              Text(
                'DiDa Admin · 1.0.0',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: DidaColors.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: DidaColors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NfcCardTile extends StatelessWidget {
  const _NfcCardTile({required this.card});

  final Map<String, dynamic> card;

  @override
  Widget build(BuildContext context) {
    final uid = card['cardUID']?.toString() ?? 'Unknown UID';
    final nickname = card['nickname']?.toString().trim() ?? '';
    final printNumber = card['printNumber']?.toString().trim() ?? '';
    final passenger = card['passengerId'];
    final passengerName = passenger is Map
        ? passenger['fullName']?.toString().trim() ?? ''
        : '';
    final active = card['isActive'] != false;

    final details = <String>[
      if (nickname.isNotEmpty) nickname,
      if (passengerName.isNotEmpty) passengerName,
      if (printNumber.isNotEmpty) 'Print $printNumber',
    ];

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: active
                  ? DidaColors.accent.withValues(alpha: 0.12)
                  : DidaColors.surface2,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              DidaIcons.card,
              size: 22,
              color: active ? DidaColors.accent : DidaColors.textSecondary,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  uid,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 3),
                Text(
                  details.isEmpty
                      ? 'Ready to pair with a passenger'
                      : details.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PillBadge(
            label: active ? 'ACTIVE' : 'INACTIVE',
            color: active ? DidaColors.accent : DidaColors.textSecondary,
          ),
        ],
      ),
    );
  }
}

class _ErrorNote extends StatelessWidget {
  const _ErrorNote(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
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
          const Icon(DidaIcons.warning, size: 19, color: DidaColors.error),
          const SizedBox(width: 9),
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

class AddCardDialog extends StatefulWidget {
  const AddCardDialog({super.key, required this.token});

  final String token;

  @override
  State<AddCardDialog> createState() => _AddCardDialogState();
}

class _AddCardDialogState extends State<AddCardDialog> {
  final _cardUIDController = TextEditingController();
  final _printNumberController = TextEditingController();
  final _nicknameController = TextEditingController();
  bool _saving = false;
  bool _scanning = false;
  String? _error;

  @override
  void dispose() {
    unawaited(stopNfcSession());
    _cardUIDController.dispose();
    _printNumberController.dispose();
    _nicknameController.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final availability = await checkNfcAvailability();
    if (!mounted) return;

    if (availability != NfcAvailability.enabled) {
      setState(() {
        _error = availability == NfcAvailability.disabled
            ? 'NFC is turned off. Turn it on in Android settings, then scan '
                  'again or type the UID.'
            : 'This phone does not support NFC. Type the card UID instead.';
      });
      return;
    }

    setState(() {
      _scanning = true;
      _error = null;
    });
    try {
      await startNfcSession(
        onDiscovered: (cardUID) async {
          await stopNfcSession();
          if (!mounted) return;
          setState(() {
            _cardUIDController.text = cardUID;
            _scanning = false;
          });
        },
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _error = 'Could not start the NFC reader. Try again.';
      });
    }
  }

  Future<void> _submit() async {
    final cardUID = _cardUIDController.text.trim().toUpperCase();
    if (cardUID.isEmpty) {
      setState(() => _error = 'Card UID is required.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await Api.createNfcCard(widget.token, {
        'cardUID': cardUID,
        if (_printNumberController.text.trim().isNotEmpty)
          'printNumber': _printNumberController.text.trim(),
        'nickname': _nicknameController.text.trim(),
      });
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: AppCard(
        padding: const EdgeInsets.all(22),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: DidaColors.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      DidaIcons.nfc,
                      size: 23,
                      color: DidaColors.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add NFC card',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Pre-register a card for a passenger',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _cardUIDController,
                autocorrect: false,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'Card UID',
                  hintText: '04:A3:B2:C1:D0:E5:F6',
                  prefixIcon: const Icon(DidaIcons.nfc),
                  suffixIcon: IconButton(
                    onPressed: _scanning || _saving ? null : _scan,
                    icon: const Icon(DidaIcons.scan),
                    tooltip: 'Scan NFC card',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _printNumberController,
                autocorrect: false,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Print number',
                  hintText: 'Leave blank to auto-generate',
                  prefixIcon: Icon(DidaIcons.identification),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nicknameController,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _saving ? null : _submit(),
                decoration: const InputDecoration(
                  labelText: 'Nickname',
                  hintText: 'Optional label',
                  prefixIcon: Icon(DidaIcons.edit),
                ),
              ),
              if (_scanning) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Hold the card near the back of the phone…',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 14),
                _ErrorNote(_error!),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 160,
                    child: PrimaryButton(
                      label: 'Create card',
                      icon: DidaIcons.check,
                      loading: _saving,
                      onPressed: _submit,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServerDialog extends StatefulWidget {
  const _ServerDialog();

  @override
  State<_ServerDialog> createState() => _ServerDialogState();
}

class _ServerDialogState extends State<_ServerDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: Api.baseUrl,
  );
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await Api.setBaseUrl(_controller.text);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _useDefault() async {
    await Api.resetBaseUrl();
    if (!mounted) return;
    setState(() {
      _controller.text = Api.baseUrl;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(DidaIcons.globe, size: 22),
          SizedBox(width: 10),
          Text('Server address'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _controller,
            autocorrect: false,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'API URL',
              hintText: 'https://dida-api.onrender.com',
              prefixIcon: Icon(DidaIcons.globe),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Production: https://dida-api.onrender.com\n'
            'Emulator default: http://10.0.2.2:5000',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            _ErrorNote(_error!),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : _useDefault,
          child: const Text('Use default'),
        ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: DidaColors.onAccent,
                  ),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}
