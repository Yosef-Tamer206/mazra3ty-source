import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/utils/error_messages.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/app_text_field.dart';

/// Opened by the recovery link. The link already signed the user in with a
/// short-lived recovery session, so all that is left is choosing a new
/// password.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: _password.text),
      );
      await Supabase.instance.client.auth.signOut();
      if (!mounted) return;
      AppNotification.showSuccess(context, AppStrings.passwordChanged);
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
    } catch (e) {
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
                AppStrings.resetLinkHint,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: AppSizes.p20),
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
              const SizedBox(height: AppSizes.p24),
              AppButton(
                text: AppStrings.saveNewPassword,
                isLoading: _busy,
                onPressed: _busy ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
