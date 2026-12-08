import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/utils/error_messages.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/app_text_field.dart';

/// Password reset by a 6-digit code sent by email. The code signs the user in
/// with a short recovery session, then the new password is saved.
/// While true, the recovery event from verifying the typed code must not open the link-based reset screen.
bool resetCodeInProgress = false;

class ResetCodeScreen extends StatefulWidget {
  final String email;
  const ResetCodeScreen({super.key, required this.email});

  @override
  State<ResetCodeScreen> createState() => _ResetCodeScreenState();
}

class _ResetCodeScreenState extends State<ResetCodeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;
  int _wait = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _wait = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {
        if (_wait > 0) _wait--;
        if (_wait == 0) t.cancel();
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _resend() async {
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(widget.email);
      if (!mounted) return;
      AppNotification.showSuccess(context, AppStrings.resetCodeResent);
      _startTimer();
    } catch (e) {
      if (!mounted) return;
      AppNotification.showError(context, friendlyErrorMessage(e));
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final client = Supabase.instance.client;
    resetCodeInProgress = true;
    try {
      await client.auth.verifyOTP(
        email: widget.email,
        token: _code.text.trim(),
        type: OtpType.recovery,
      );
    } catch (e) {
      resetCodeInProgress = false;
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = AppStrings.resetCodeInvalid;
      });
      return;
    }
    try {
      await client.auth.updateUser(UserAttributes(password: _password.text));
      await client.auth.signOut();
      resetCodeInProgress = false;
      if (!mounted) return;
      AppNotification.showSuccess(context, AppStrings.passwordChanged);
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
    } catch (e) {
      resetCodeInProgress = false;
      if (!mounted) return;
      setState(() => _busy = false);
      AppNotification.showError(context, friendlyErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.forgotPasswordTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSizes.p20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppStrings.resetCodeSent.replaceAll('{email}', widget.email),
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: AppSizes.p20),
              AppTextField(
                label: AppStrings.resetCodeLabel,
                controller: _code,
                keyboardType: TextInputType.number,
                validator: (v) => (v == null || v.trim().length != 6)
                    ? AppStrings.resetCodeRequired
                    : null,
              ),
              const SizedBox(height: AppSizes.p12),
              AppTextField(
                label: AppStrings.newPasswordLabel,
                controller: _password,
                obscureText: true,
                validator: (v) =>
                    (v == null || v.length < 6) ? AppStrings.passwordMin6 : null,
              ),
              const SizedBox(height: AppSizes.p12),
              AppTextField(
                label: AppStrings.confirmPasswordLabel,
                controller: _confirm,
                obscureText: true,
                validator: (v) => v != _password.text
                    ? AppStrings.passwordsDoNotMatch
                    : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSizes.p12),
                Text(_error!, style: TextStyle(color: c.expense)),
              ],
              const SizedBox(height: AppSizes.p24),
              AppButton(
                text: AppStrings.saveNewPassword,
                isLoading: _busy,
                onPressed: _busy ? null : _save,
              ),
              const SizedBox(height: AppSizes.p12),
              TextButton(
                onPressed: (_busy || _wait > 0) ? null : _resend,
                child: Text(_wait > 0
                    ? AppStrings.resetCodeResendIn
                        .replaceAll('{s}', '$_wait')
                    : AppStrings.resetCodeResend),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
