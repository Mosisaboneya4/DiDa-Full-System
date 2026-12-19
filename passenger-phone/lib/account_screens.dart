import 'dart:async';

import 'package:dida_ui/dida_ui.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'app_settings.dart';
import 'format.dart';
import 'l10n.dart';
import 'notification_store.dart';

void showAppMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

class _PageShell extends StatelessWidget {
  const _PageShell({
    required this.title,
    this.subtitle,
    required this.children,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DidaColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            AppTopBar(
              title: title,
              subtitle: subtitle,
              trailing: trailing,
              leading: CircleIconButton(
                icon: DidaIcons.arrowLeft,
                onTap: () => Navigator.of(context).pop(),
                tooltip: tr('back'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 14),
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

// ---------------------------------------------------------------------------
// Profile
// ---------------------------------------------------------------------------

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key, required this.token, required this.user});

  final String token;
  final Map<String, dynamic> user;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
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
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await Api.request(
        'PUT',
        '/api/passenger/profile',
        token: widget.token,
        body: {
          'fullName': _name.text.trim(),
          'email': _email.text.trim(),
          'phone': _phone.text.trim(),
        },
      );
      if (!mounted) return;
      final updated = Map<String, dynamic>.from(result['data'] as Map);
      showAppMessage(context, tr('profileUpdated'));
      Navigator.of(context).pop(updated);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _PageShell(
      title: tr('editProfile'),
      subtitle: tr('editProfileSubtitle'),
      children: [
        const SizedBox(height: 4),
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr('personalInfo'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: tr('fullName'),
                    prefixIcon: const Icon(DidaIcons.user),
                  ),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? tr('fieldRequired') : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: tr('email'),
                    prefixIcon: const Icon(DidaIcons.mail),
                  ),
                  validator: (value) {
                    final email = (value ?? '').trim();
                    if (email.isEmpty) return tr('fieldRequired');
                    if (!RegExp(
                      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                    ).hasMatch(email)) {
                      return tr('invalidEmail');
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: tr('phoneOptional'),
                    hintText: tr('phoneHint'),
                    prefixIcon: const Icon(DidaIcons.phone),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      DidaIcons.info,
                      size: 18,
                      color: DidaColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tr('editProfileHint'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                if (_error != null) _InlineError(_error!),
                const SizedBox(height: 20),
                PrimaryButton(
                  label: _saving ? tr('saving') : tr('save'),
                  loading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({
    super.key,
    required this.token,
    required this.hasPassword,
  });

  final String token;
  final bool hasPassword;

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.request(
        'POST',
        '/api/passenger/profile/change-password',
        token: widget.token,
        body: {
          if (widget.hasPassword) 'currentPassword': _current.text,
          'newPassword': _new.text,
        },
      );
      if (!mounted) return;
      showAppMessage(context, tr('passwordChanged'));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _PageShell(
      title: widget.hasPassword ? tr('changePassword') : tr('setPassword'),
      subtitle: tr('changePasswordSubtitle'),
      children: [
        const SizedBox(height: 4),
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.hasPassword) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        DidaIcons.info,
                        size: 18,
                        color: DidaColors.accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tr('passwordNotSet'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                if (widget.hasPassword) ...[
                  TextFormField(
                    controller: _current,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: tr('currentPassword'),
                      prefixIcon: const Icon(DidaIcons.lock),
                    ),
                    validator: (value) => (value ?? '').isEmpty
                        ? tr('currentPasswordRequired')
                        : null,
                  ),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  controller: _new,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: tr('newPassword'),
                    prefixIcon: const Icon(DidaIcons.key),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure ? DidaIcons.info : DidaIcons.check,
                        size: 20,
                      ),
                    ),
                  ),
                  validator: (value) =>
                      (value ?? '').length < 6 ? tr('passwordTooShort') : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _confirm,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _busy ? null : _submit(),
                  decoration: InputDecoration(
                    labelText: tr('confirmNewPassword'),
                    prefixIcon: const Icon(DidaIcons.checkCircle),
                  ),
                  validator: (value) =>
                      value != _new.text ? tr('passwordsDoNotMatch') : null,
                ),
                if (_error != null) _InlineError(_error!),
                const SizedBox(height: 20),
                PrimaryButton(
                  label: _busy ? tr('saving') : tr('save'),
                  loading: _busy,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key, required this.token});

  final String token;

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  bool get _canDelete => _confirm.text.trim() == 'DELETE';

  Future<void> _delete() async {
    if (!_canDelete || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.request(
        'DELETE',
        '/api/passenger/account',
        token: widget.token,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _PageShell(
      title: tr('deleteAccount'),
      subtitle: tr('deleteAccountSubtitle'),
      children: [
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: DidaColors.error.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: DidaColors.error.withValues(alpha: 0.3)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(DidaIcons.warning, color: DidaColors.error, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr('deleteAccountBody'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: DidaColors.error,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr('deleteAccountTitle'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirm,
                autocorrect: false,
                textCapitalization: TextCapitalization.characters,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: tr('typeDelete'),
                  prefixIcon: const Icon(DidaIcons.trash),
                ),
              ),
              if (_confirm.text.isNotEmpty && !_canDelete)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Text(
                    tr('deleteMismatch'),
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: DidaColors.error),
                  ),
                ),
              if (_error != null) _InlineError(_error!),
              const SizedBox(height: 18),
              PrimaryButton(
                label: _busy ? tr('deleting') : tr('deleteAccount'),
                loading: _busy,
                onPressed: _canDelete ? _delete : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------

class NotificationSettingsPage extends StatelessWidget {
  const NotificationSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appSettings,
      builder: (context, _) {
        final master = appSettings.pushNotifications;
        return _PageShell(
          title: tr('notificationSettings'),
          subtitle: tr('notificationsSubtitle'),
          children: [
            const SizedBox(height: 4),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  SwitchListTile(
                    value: master,
                    onChanged: appSettings.setPushNotifications,
                    secondary: const Icon(
                      DidaIcons.bell,
                      color: DidaColors.textSecondary,
                    ),
                    title: Text(tr('pushNotifications')),
                  ),
                  const Divider(height: 1),
                  _NotificationSwitch(
                    icon: DidaIcons.bus,
                    label: tr('tripUpdates'),
                    value: appSettings.tripUpdates,
                    enabled: master,
                    onChanged: appSettings.setTripUpdates,
                  ),
                  _NotificationSwitch(
                    icon: DidaIcons.wallet,
                    label: tr('paymentAlerts'),
                    value: appSettings.paymentAlerts,
                    enabled: master,
                    onChanged: appSettings.setPaymentAlerts,
                  ),
                  _NotificationSwitch(
                    icon: DidaIcons.sparkle,
                    label: tr('promotions'),
                    value: appSettings.promotions,
                    enabled: master,
                    onChanged: appSettings.setPromotions,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  DidaIcons.info,
                  size: 18,
                  color: DidaColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr('notificationsNote'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _NotificationSwitch extends StatelessWidget {
  const _NotificationSwitch({
    required this.icon,
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      value: value,
      onChanged: enabled ? onChanged : null,
      secondary: Icon(icon, color: DidaColors.textSecondary),
      title: Text(
        label,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
          color: enabled ? DidaColors.textPrimary : DidaColors.textSecondary,
        ),
      ),
    );
  }
}

class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appSettings,
      builder: (context, _) {
        return _PageShell(
          title: tr('language'),
          subtitle: tr('languageSubtitle'),
          children: [
            const SizedBox(height: 4),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  _LanguageTile(
                    label: 'English',
                    code: 'en',
                    selected: appSettings.languageCode == 'en',
                  ),
                  const Divider(height: 1),
                  _LanguageTile(
                    label: 'አማርኛ',
                    code: 'am',
                    selected: appSettings.languageCode == 'am',
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LanguageTile extends StatelessWidget {
  const _LanguageTile({
    required this.label,
    required this.code,
    required this.selected,
  });

  final String label;
  final String code;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        await appSettings.setLanguage(code);
        if (context.mounted) showAppMessage(context, tr('languageChanged'));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: DidaColors.surface2,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(
                code.toUpperCase(),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: DidaColors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
            if (selected)
              const Icon(DidaIcons.checkCircle, color: DidaColors.accent)
            else
              const Icon(
                DidaIcons.caretRight,
                size: 18,
                color: DidaColors.textSecondary,
              ),
          ],
        ),
      ),
    );
  }
}

class SecurityPage extends StatefulWidget {
  const SecurityPage({
    super.key,
    required this.token,
    required this.hasPassword,
  });

  final String token;
  final bool hasPassword;

  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  late bool _hasPassword = widget.hasPassword;
  bool _busy = false;

  Future<void> _toggleBiometric(bool value) async {
    if (_busy) return;
    if (!value) {
      await appSettings.setBiometricLock(false);
      return;
    }

    setState(() => _busy = true);
    final available = await BiometricService.isAvailable();
    if (!available) {
      if (mounted) {
        showAppMessage(context, tr('biometricUnavailable'));
        setState(() => _busy = false);
      }
      return;
    }

    final ok = await BiometricService.authenticate();
    if (!mounted) return;
    if (ok) {
      await appSettings.setBiometricLock(true);
    } else {
      showAppMessage(context, tr('biometricFailed'));
    }
    if (mounted) setState(() => _busy = false);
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
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appSettings,
      builder: (context, _) {
        return _PageShell(
          title: tr('security'),
          subtitle: tr('securitySubtitle'),
          children: [
            const SizedBox(height: 4),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  SwitchListTile(
                    value: appSettings.biometricLock,
                    onChanged: _busy ? null : _toggleBiometric,
                    secondary: const Icon(
                      DidaIcons.fingerprint,
                      color: DidaColors.textSecondary,
                    ),
                    title: Text(tr('biometricLock')),
                    subtitle: Text(
                      tr('biometricLockSubtitle'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const Divider(height: 1),
                  ProfileRow(
                    icon: DidaIcons.key,
                    label: _hasPassword
                        ? tr('changePassword')
                        : tr('setPassword'),
                    onTap: _openPassword,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  DidaIcons.shield,
                  size: 18,
                  color: DidaColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr('securityNote'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Legal & information
// ---------------------------------------------------------------------------

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _PageShell(
      title: tr('privacyPolicy'),
      subtitle: tr('privacySubtitle'),
      children: [
        const SizedBox(height: 4),
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Text(
            tr('privacyBody'),
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(height: 1.65),
          ),
        ),
      ],
    );
  }
}

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _PageShell(
      title: tr('helpSupport'),
      subtitle: tr('helpSubtitle'),
      children: [
        const SizedBox(height: 4),
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Text(
            tr('helpBody'),
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(height: 1.6),
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              _FaqTile(question: tr('faq1Q'), answer: tr('faq1A')),
              const Divider(height: 1),
              _FaqTile(question: tr('faq2Q'), answer: tr('faq2A')),
              const Divider(height: 1),
              _FaqTile(question: tr('faq3Q'), answer: tr('faq3A')),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: DidaColors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  DidaIcons.mail,
                  color: DidaColors.accent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('contactSupport'),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tr('supportEmail'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      iconColor: DidaColors.accent,
      collapsedIconColor: DidaColors.textSecondary,
      title: Text(question, style: Theme.of(context).textTheme.bodyLarge),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            answer,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(height: 1.55),
          ),
        ),
      ],
    );
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _PageShell(
      title: tr('about'),
      subtitle: tr('aboutSubtitle'),
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 88,
            height: 88,
            decoration: const BoxDecoration(
              color: DidaColors.accent,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              DidaIcons.bus,
              color: DidaColors.onAccent,
              size: 42,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'DiDa',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          tr('madeIn'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 20),
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('aboutBody'),
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(height: 1.6),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    tr('versionLabel'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const Spacer(),
                  Text(
                    '1.0.0',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 16),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            iconColor: DidaColors.accent,
            collapsedIconColor: DidaColors.textSecondary,
            title: Text(
              tr('terms'),
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  tr('termsBody'),
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(height: 1.55),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Notification inbox
// ---------------------------------------------------------------------------

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required this.token});

  final String token;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<dynamic> _items = [];
  int _unread = 0;
  bool _loading = true;
  bool _syncing = false;
  bool _offline = false;
  bool _pendingRead = false;
  List<String> _pendingReadIds = const [];
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _restore();
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && !_syncing) unawaited(_refresh(silent: true));
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  NotificationSnapshot get _snapshot => NotificationSnapshot(
    items: _items,
    unreadCount: _unread,
    pendingRead: _pendingRead,
    pendingReadIds: _pendingReadIds,
    offline: _offline,
  );

  void _apply(NotificationSnapshot snapshot) {
    if (!mounted) return;
    setState(() {
      _items = snapshot.items;
      _unread = snapshot.unreadCount;
      _offline = snapshot.offline;
      _pendingRead = snapshot.pendingRead;
      _pendingReadIds = snapshot.pendingReadIds;
      _loading = false;
    });
  }

  Future<void> _restore() async {
    final cached = await NotificationStore.loadCached(widget.token);
    if (!mounted) return;
    if (cached.hasCache) {
      _apply(cached);
    }
    await _refresh(silent: cached.hasCache);
  }

  Future<void> _refresh({bool silent = false}) async {
    if (_syncing) return;
    if (mounted) {
      setState(() {
        _syncing = true;
        if (!silent) _loading = _items.isEmpty;
      });
    }
    final snapshot = await NotificationStore.sync(widget.token);
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _items = snapshot.items;
      _unread = snapshot.unreadCount;
      _offline = snapshot.offline;
      _pendingRead = snapshot.pendingRead;
      _pendingReadIds = snapshot.pendingReadIds;
      _loading = false;
    });
  }

  Future<void> _markAllRead() async {
    final snapshot = await NotificationStore.markAllRead(
      widget.token,
      _snapshot,
    );
    _apply(snapshot);
    if (!mounted) return;
    showAppMessage(
      context,
      snapshot.pendingRead ? tr('notificationsQueued') : tr('allRead'),
    );
  }

  Future<void> _openNotification(Map<String, dynamic> item) async {
    final id = item['_id']?.toString();
    if (id != null && item['isRead'] != true) {
      final snapshot = await NotificationStore.markRead(
        widget.token,
        _snapshot,
        id,
      );
      _apply(snapshot);
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: DidaColors.surface,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['title']?.toString() ?? '',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                Text(
                  item['message']?.toString() ?? '',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Text(
                  tripTimeText(item['createdAt']),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: Text(tr('close')),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _offlineBanner() {
    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: DidaColors.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DidaColors.accent.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(DidaIcons.wifiSlash, size: 18, color: DidaColors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              tr('notificationsOffline'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _PageShell(
      title: tr('notifications'),
      subtitle: tr('notificationsSubtitle'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_unread > 0)
            TextButton(
              onPressed: _markAllRead,
              child: Text(tr('markAllRead')),
            ),
          IconButton(
            onPressed: _syncing ? null : () => _refresh(),
            tooltip: tr('tryAgain'),
            icon: _syncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(DidaIcons.refresh),
          ),
        ],
      ),
      children: [
        if (_offline) _offlineBanner(),
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(top: 60),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 30),
            child: EmptyState(
              icon: _offline ? DidaIcons.wifiSlash : DidaIcons.bell,
              title: _offline
                  ? tr('notificationsOfflineEmpty')
                  : tr('notificationsEmpty'),
              message: tr('notificationsNote'),
            ),
          )
        else
          ..._items.map((item) {
            final map = item is Map
                ? Map<String, dynamic>.from(item)
                : <String, dynamic>{};
            final read = map['isRead'] == true;
            final type = map['type']?.toString() ?? 'system';
            final icon = switch (type) {
              'fare' => DidaIcons.wallet,
              'complaint' => DidaIcons.warning,
              _ => DidaIcons.bell,
            };
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openNotification(map),
                child: AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: read
                              ? DidaColors.surface2
                              : DidaColors.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          icon,
                          size: 20,
                          color: read
                              ? DidaColors.textSecondary
                              : DidaColors.accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    map['title']?.toString() ?? '',
                                    style: Theme.of(context).textTheme.titleSmall,
                                  ),
                                ),
                                if (!read)
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: DidaColors.accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              map['message']?.toString() ?? '',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              tripTimeText(map['createdAt']),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}
