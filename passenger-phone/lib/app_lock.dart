import 'package:dida_ui/dida_ui.dart';
import 'package:flutter/material.dart';

import 'app_settings.dart';
import 'l10n.dart';

/// Requires device authentication before showing the signed-in app when the
/// biometric lock is enabled.
class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.child, this.onLogout});

  final Widget child;
  final VoidCallback? onLogout;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  static const _relockAfter = Duration(seconds: 20);

  bool _unlocked = false;
  bool _authenticating = false;
  bool _failed = false;
  bool _wasEnabled = false;
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _wasEnabled = appSettings.biometricLock;
    _unlocked = !_wasEnabled;
    appSettings.addListener(_onSettingsChanged);
    if (!_unlocked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _authenticate());
    }
  }

  @override
  void dispose() {
    appSettings.removeListener(_onSettingsChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    final enabled = appSettings.biometricLock;
    if (!enabled) {
      _unlocked = true;
      _failed = false;
    } else if (!_wasEnabled) {
      // The user just turned the lock on from Security after confirming
      // their identity, so do not immediately prompt a second time.
      _unlocked = true;
    }
    _wasEnabled = enabled;
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _backgroundedAt = DateTime.now();
      return;
    }
    if (state == AppLifecycleState.resumed &&
        appSettings.biometricLock &&
        _backgroundedAt != null &&
        DateTime.now().difference(_backgroundedAt!) > _relockAfter) {
      setState(() {
        _unlocked = false;
        _failed = false;
      });
      _authenticate();
    }
  }

  Future<void> _authenticate() async {
    if (_authenticating) return;
    setState(() {
      _authenticating = true;
      _failed = false;
    });
    final ok = await BiometricService.authenticate();
    if (!mounted) return;
    setState(() {
      _authenticating = false;
      _unlocked = ok;
      _failed = !ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!appSettings.biometricLock || _unlocked) return widget.child;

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
                    width: 86,
                    height: 86,
                    decoration: BoxDecoration(
                      color: DidaColors.accent.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: DidaColors.accent.withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Icon(
                      DidaIcons.fingerprint,
                      size: 42,
                      color: DidaColors.accent,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    tr('lockedTitle'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr('lockedBody'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (_failed) ...[
                    const SizedBox(height: 14),
                    Text(
                      tr('biometricFailed'),
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: DidaColors.error),
                    ),
                  ],
                  const SizedBox(height: 26),
                  PrimaryButton(
                    label: tr('unlock'),
                    icon: DidaIcons.fingerprint,
                    loading: _authenticating,
                    onPressed: _authenticate,
                  ),
                  if (widget.onLogout != null) ...[
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: widget.onLogout,
                      child: Text(tr('logOut')),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
