import 'dart:async';

import 'package:dida_ui/dida_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'account_screens.dart';
import 'api.dart';
import 'app_settings.dart';
import 'l10n.dart';

enum _AuthMode {
  login,
  register,
  verifyRegister,
  forgotPassword,
  verifyReset,
  newPassword,
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.onAuth});

  final Future<void> Function(String, Map<String, dynamic>) onAuth;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  static const _resendCooldownSeconds = 60;

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController(text: 'passenger@dida.com');
  final _password = TextEditingController(text: 'password123');
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _otpFocus = FocusNode();

  _AuthMode _mode = _AuthMode.login;
  bool _busy = false;
  bool _obscure = true;
  String? _pendingEmail;
  String? _resetToken;
  String? _notice;
  String? _error;
  int _resendSeconds = 0;
  Timer? _resendTimer;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _phone.dispose();
    _code.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    _otpFocus.dispose();
    super.dispose();
  }

  bool _isEmail(String value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value);

  bool _isVerificationStep() =>
      _mode == _AuthMode.verifyRegister || _mode == _AuthMode.verifyReset;

  String get _subtitle {
    switch (_mode) {
      case _AuthMode.login:
        return tr('tagline');
      case _AuthMode.register:
        return tr('createAccountSubtitle');
      case _AuthMode.verifyRegister:
      case _AuthMode.verifyReset:
        return tr('verifyCodeSubtitle');
      case _AuthMode.forgotPassword:
        return tr('forgotPasswordSubtitle');
      case _AuthMode.newPassword:
        return tr('newPasswordSubtitle');
    }
  }

  String get _primaryLabel {
    switch (_mode) {
      case _AuthMode.login:
        return tr('signIn');
      case _AuthMode.register:
        return tr('sendVerificationCode');
      case _AuthMode.verifyRegister:
        return tr('verifyAndCreate');
      case _AuthMode.forgotPassword:
        return tr('sendResetCode');
      case _AuthMode.verifyReset:
        return tr('verifyCode');
      case _AuthMode.newPassword:
        return tr('resetPassword');
    }
  }

  void _goTo(_AuthMode mode, {String? notice}) {
    _resendTimer?.cancel();
    setState(() {
      _mode = mode;
      _notice = notice;
      _error = null;
      _resendSeconds = 0;
      _code.clear();
      _newPassword.clear();
      _confirmPassword.clear();
      if (mode != _AuthMode.newPassword) {
        _resetToken = null;
      }
    });
    if (mode == _AuthMode.verifyRegister || mode == _AuthMode.verifyReset) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _otpFocus.requestFocus();
      });
    }
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = _resendCooldownSeconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds -= 1);
      }
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      final message = errorMessage(e);
      setState(() => _error = message);
      showAppMessage(context, message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handlePrimary() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    switch (_mode) {
      case _AuthMode.login:
        await _run(() async {
          await widget.onAuth('/api/passenger/login', {
            'email': _email.text.trim(),
            'password': _password.text,
          });
        });
      case _AuthMode.register:
        await _requestRegistrationCode();
      case _AuthMode.verifyRegister:
        await _verifyRegistrationCode();
      case _AuthMode.forgotPassword:
        await _requestPasswordResetCode();
      case _AuthMode.verifyReset:
        await _verifyPasswordResetCode();
      case _AuthMode.newPassword:
        await _submitNewPassword();
    }
  }

  Future<void> _requestRegistrationCode() async {
    final email = _email.text.trim().toLowerCase();
    await _run(() async {
      await Api.request(
        'POST',
        '/api/passenger/register/request-otp',
        body: {
          'fullName': _name.text.trim(),
          'email': email,
          'phone': _phone.text.trim(),
          'password': _password.text,
        },
      );
      if (!mounted) return;
      _pendingEmail = email;
      _goTo(
        _AuthMode.verifyRegister,
        notice: tr('otpSentTo', {'email': email}),
      );
      _startResendCooldown();
    });
  }

  Future<void> _verifyRegistrationCode() async {
    final email = _pendingEmail;
    if (email == null) {
      _goTo(_AuthMode.register);
      return;
    }
    await _run(() async {
      await widget.onAuth('/api/passenger/register/verify-otp', {
        'email': email,
        'code': _code.text.trim(),
      });
    });
  }

  Future<void> _requestPasswordResetCode() async {
    final email = _email.text.trim().toLowerCase();
    await _run(() async {
      await Api.request(
        'POST',
        '/api/passenger/password/forgot',
        body: {'email': email},
      );
      if (!mounted) return;
      _pendingEmail = email;
      _goTo(
        _AuthMode.verifyReset,
        notice: tr('resetCodeSentTo', {'email': email}),
      );
      _startResendCooldown();
    });
  }

  Future<void> _verifyPasswordResetCode() async {
    final email = _pendingEmail;
    if (email == null) {
      _goTo(_AuthMode.forgotPassword);
      return;
    }
    await _run(() async {
      final result = await Api.request(
        'POST',
        '/api/passenger/password/verify-otp',
        body: {'email': email, 'code': _code.text.trim()},
      );
      final data = result['data'];
      final token = data is Map ? data['resetToken']?.toString() : null;
      if (!mounted) return;
      if (token == null || token.isEmpty) {
        throw const ApiException('Could not verify the code. Please try again.');
      }
      _resetToken = token;
      _goTo(_AuthMode.newPassword, notice: tr('codeVerified'));
    });
  }

  Future<void> _submitNewPassword() async {
    final token = _resetToken;
    if (token == null) {
      _goTo(_AuthMode.forgotPassword);
      return;
    }
    await _run(() async {
      await Api.request(
        'POST',
        '/api/passenger/password/reset',
        body: {'resetToken': token, 'password': _newPassword.text},
      );
      if (!mounted) return;
      final email = _pendingEmail;
      if (email != null) _email.text = email;
      _goTo(_AuthMode.login, notice: tr('passwordResetDone'));
    });
  }

  Future<void> _resendCode() async {
    if (_resendSeconds > 0 || _busy) return;
    final email = _pendingEmail;
    if (email == null) return;
    final path = _mode == _AuthMode.verifyRegister
        ? '/api/passenger/register/resend-otp'
        : '/api/passenger/password/resend-otp';
    await _run(() async {
      await Api.request('POST', path, body: {'email': email});
      if (!mounted) return;
      setState(() => _notice = tr('codeResentTo', {'email': email}));
      _startResendCooldown();
    });
  }

  String? _validateEmail(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return tr('fieldRequired');
    if (!_isEmail(text)) return tr('invalidEmail');
    return null;
  }

  String? _validatePassword(String? value) {
    if ((value ?? '').isEmpty) return tr('fieldRequired');
    if (_mode == _AuthMode.register && (value ?? '').length < 6) {
      return tr('passwordTooShort');
    }
    return null;
  }

  String? _validateCode(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return tr('fieldRequired');
    if (!RegExp(r'^\d{6}$').hasMatch(text)) return tr('invalidCode');
    return null;
  }

  String? _validateNewPassword(String? value) {
    if ((value ?? '').isEmpty) return tr('fieldRequired');
    if ((value ?? '').length < 6) return tr('passwordTooShort');
    return null;
  }

  String? _validateConfirm(String? value) {
    if ((value ?? '').isEmpty) return tr('fieldRequired');
    if (value != _newPassword.text) return tr('passwordsDoNotMatch');
    return null;
  }

  Widget _passwordField({
    required TextEditingController controller,
    required String label,
    String? Function(String?)? validator,
    TextInputAction textInputAction = TextInputAction.next,
    void Function(String)? onFieldSubmitted,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: _obscure,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(DidaIcons.lock),
        suffixIcon: IconButton(
          onPressed: () => setState(() => _obscure = !_obscure),
          icon: Icon(_obscure ? DidaIcons.info : DidaIcons.check, size: 20),
        ),
      ),
      validator: validator,
    );
  }

  List<Widget> _buildFields() {
    final fields = <Widget>[];

    switch (_mode) {
      case _AuthMode.login:
        fields.add(
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: tr('email'),
              prefixIcon: const Icon(DidaIcons.mail),
            ),
            validator: _validateEmail,
          ),
        );
        fields.add(const SizedBox(height: 12));
        fields.add(
          _passwordField(
            controller: _password,
            label: tr('password'),
            validator: _validatePassword,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _busy ? null : _handlePrimary(),
          ),
        );

      case _AuthMode.register:
        fields.add(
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
        );
        fields.add(const SizedBox(height: 12));
        fields.add(
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: tr('email'),
              prefixIcon: const Icon(DidaIcons.mail),
            ),
            validator: _validateEmail,
          ),
        );
        fields.add(const SizedBox(height: 12));
        fields.add(
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: tr('phoneOptional'),
              prefixIcon: const Icon(DidaIcons.phone),
            ),
          ),
        );
        fields.add(const SizedBox(height: 12));
        fields.add(
          _passwordField(
            controller: _password,
            label: tr('password'),
            validator: _validatePassword,
          ),
        );

      case _AuthMode.verifyRegister:
      case _AuthMode.verifyReset:
        fields.add(
          TextFormField(
            controller: _code,
            focusNode: _otpFocus,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: 10,
            ),
            textAlign: TextAlign.center,
            decoration: InputDecoration(
              labelText: tr('verificationCode'),
              hintText: '000000',
              prefixIcon: const Icon(DidaIcons.key),
            ),
            validator: _validateCode,
            onFieldSubmitted: (_) => _busy ? null : _handlePrimary(),
          ),
        );

      case _AuthMode.forgotPassword:
        fields.add(
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: tr('email'),
              prefixIcon: const Icon(DidaIcons.mail),
            ),
            validator: _validateEmail,
            onFieldSubmitted: (_) => _busy ? null : _handlePrimary(),
          ),
        );

      case _AuthMode.newPassword:
        fields.add(
          _passwordField(
            controller: _newPassword,
            label: tr('newPassword'),
            validator: _validateNewPassword,
          ),
        );
        fields.add(const SizedBox(height: 12));
        fields.add(
          _passwordField(
            controller: _confirmPassword,
            label: tr('confirmPassword'),
            validator: _validateConfirm,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _busy ? null : _handlePrimary(),
          ),
        );
    }

    return fields;
  }

  Widget _buildFooter() {
    switch (_mode) {
      case _AuthMode.login:
        return Column(
          children: [
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _goTo(_AuthMode.forgotPassword),
              child: Text(tr('forgotPassword')),
            ),
            TextButton(
              onPressed: _busy ? null : () => _goTo(_AuthMode.register),
              child: Text(tr('newToDida')),
            ),
          ],
        );
      case _AuthMode.register:
      case _AuthMode.forgotPassword:
        return TextButton(
          onPressed: _busy ? null : () => _goTo(_AuthMode.login),
          child: Text(tr('backToSignIn')),
        );
      case _AuthMode.verifyRegister:
        return TextButton(
          onPressed: _busy ? null : () => _goTo(_AuthMode.register),
          child: Text(tr('changeEmail')),
        );
      case _AuthMode.verifyReset:
        return TextButton(
          onPressed: _busy ? null : () => _goTo(_AuthMode.forgotPassword),
          child: Text(tr('changeEmail')),
        );
      case _AuthMode.newPassword:
        return TextButton(
          onPressed: _busy ? null : () => _goTo(_AuthMode.login),
          child: Text(tr('backToSignIn')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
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
                        _subtitle,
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
                              if (_notice != null) ...[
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
                                        _notice!,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                              ],
                              KeyedSubtree(
                                key: ValueKey(_mode),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: _buildFields(),
                                ),
                              ),
                              if (_isVerificationStep()) ...[
                                const SizedBox(height: 6),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed:
                                        _busy || _resendSeconds > 0
                                        ? null
                                        : _resendCode,
                                    child: Text(
                                      _resendSeconds > 0
                                          ? tr('resendCodeIn', {
                                              'seconds': '$_resendSeconds',
                                            })
                                          : tr('resendCode'),
                                    ),
                                  ),
                                ),
                              ],
                              if (_error != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _error!,
                                  style: TextStyle(
                                    color: DidaColors.error,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 20),
                              PrimaryButton(
                                label: _primaryLabel,
                                loading: _busy,
                                onPressed: _busy ? null : _handlePrimary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildFooter(),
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
