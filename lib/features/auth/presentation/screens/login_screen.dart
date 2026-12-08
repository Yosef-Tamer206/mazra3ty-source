import 'dart:ui' as ui;
import 'reset_code_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/constants/app_strings.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../data/datasources/remote/supabase_data_source.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/themed_rooster.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../cubit/auth_cubit.dart';
import '../../cubit/auth_state.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  bool _isSignUp = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final cubit = context.read<AuthCubit>();
    final error = _isSignUp
        ? await cubit.signUp(
            email: _emailController.text,
            password: _passwordController.text,
            displayName: _nameController.text,
          )
        : await cubit.signIn(
            email: _emailController.text,
            password: _passwordController.text,
          );
    if (error == null) TextInput.finishAutofillContext();
    if (mounted) setState(() => _error = error);
  }

  /// Asks for the email and sends the recovery link, which opens the app on
  /// the new-password screen.
  Future<void> _forgotPassword() async {
    final emailController =
        TextEditingController(text: _emailController.text.trim());
    final formKey = GlobalKey<FormState>();
    String? error;
    var busy = false;

    final sent = await AppDialog.show<bool>(
      context: context,
      title: AppStrings.forgotPasswordTitle,
      icon: Icons.lock_reset_rounded,
      content: StatefulBuilder(
        builder: (ctx, setLocal) {
          Future<void> send() async {
            if (!(formKey.currentState?.validate() ?? false)) return;
            setLocal(() => busy = true);
            final err = await context
                .read<AuthCubit>()
                .sendPasswordResetLink(emailController.text);
            if (!ctx.mounted) return;
            setLocal(() {
              busy = false;
              error = err;
            });
            if (err == null) Navigator.of(ctx).pop(true);
          }

          return Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.forgotPasswordHint,
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSizes.p12),
                AppTextField(
                  label: AppStrings.emailLabel,
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) => (v == null || !v.contains('@'))
                      ? AppStrings.enterValidEmail
                      : null,
                ),
                if (error != null) ...[
                  const SizedBox(height: AppSizes.p12),
                  Text(
                    error!,
                    style: TextStyle(color: context.appColors.expense),
                  ),
                ],
                const SizedBox(height: AppSizes.p16),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed:
                            busy ? null : () => Navigator.of(ctx).pop(false),
                        child: Text(AppStrings.adminCancel),
                      ),
                    ),
                    const SizedBox(width: AppSizes.p12),
                    Expanded(
                      child: AppButton(
                        text: AppStrings.sendResetCode,
                        isLoading: busy,
                        onPressed: busy ? null : send,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );

    if (sent == true && mounted) {
      AppNotification.showSuccess(context, AppStrings.resetLinkSent);
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ResetCodeScreen(email: emailController.text.trim()),
      ));
    }
  }

  Widget build(BuildContext context) {
    final c = context.appColors;
    return BlocListener<AuthCubit, AuthState>(
      listener: (context, state) async {
        if (state is! AuthAuthenticated) return;
        // An admin account gets the admin console only - never the farm app.
        final isAdmin = await sl<SupabaseDataSource>().isCurrentUserAdmin();
        if (!mounted) return;
        Navigator.of(context).pushNamedAndRemoveUntil(
          isAdmin ? AppRoutes.admin : AppRoutes.home,
          (route) => false,
        );
      },
      child: Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSizes.p24),
            child: BlocBuilder<AuthCubit, AuthState>(
              builder: (context, state) {
                final loading = state is AuthLoading;
                return AutofillGroup(child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: ThemedRooster(width: 150)),
                      const SizedBox(height: AppSizes.p8),
                      Text(
                        AppStrings.appTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: c.primary,
                        ),
                      ),
                      const SizedBox(height: AppSizes.p24),
                      if (_isSignUp) ...[
                        _LineField(
                          label: AppStrings.nameLabel,
                          controller: _nameController,
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? AppStrings.requiredField : null,
                        ),
                        const SizedBox(height: AppSizes.p12),
                      ],
                      _LineField(
                        label: AppStrings.emailLabel,
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: [_isSignUp ? AutofillHints.newUsername : AutofillHints.username, AutofillHints.email],
                        validator: (v) => (v == null || !v.contains('@'))
                            ? AppStrings.enterValidEmail
                            : null,
                      ),
                      const SizedBox(height: AppSizes.p12),
                      _LineField(
                        label: AppStrings.passwordLabel,
                        controller: _passwordController,
                        obscureText: true,
                        autofillHints: [_isSignUp ? AutofillHints.newPassword : AutofillHints.password],
                        validator: (v) => (v == null || v.length < 6)
                            ? AppStrings.passwordMin6
                            : null,
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: AppSizes.p12),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: c.expense),
                        ),
                      ],
                      const SizedBox(height: AppSizes.p24),
                      SizedBox(
                        height: 50,
                        child: ElevatedButton(
                          onPressed: loading ? null : _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: c.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: const StadiumBorder(),
                          ),
                          child: loading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  _isSignUp ? AppStrings.createAccount : AppStrings.login,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                      if (!_isSignUp) ...[
                        TextButton(
                          onPressed: loading ? null : _forgotPassword,
                          child: Text(
                            AppStrings.forgotPassword,
                            style: TextStyle(color: c.textSecondary),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSizes.p12),
                      TextButton(
                        onPressed: loading
                            ? null
                            : () => setState(() {
                                  _isSignUp = !_isSignUp;
                                  _error = null;
                                }),
                        child: Text(
                          _isSignUp
                              ? AppStrings.haveAccountLogin
                              : AppStrings.newUserCreateAccount,
                          style: TextStyle(color: c.primary),
                        ),
                      ),
                    ],
                  ),
                ));
              },
            ),
          ),
        ),
      ),
    ),
    );
  }
}

/// Underlined text field used on the login screen (white background).
class _LineField extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final TextInputType keyboardType;
  final bool obscureText;
  final Iterable<String>? autofillHints;

  const _LineField({
    required this.label,
    required this.controller,
    this.validator,
    this.keyboardType = TextInputType.text,
    this.obscureText = false,
    this.autofillHints,
  });

  @override
  State<_LineField> createState() => _LineFieldState();
}

class _LineFieldState extends State<_LineField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return TextFormField(
      controller: widget.controller,
      validator: widget.validator,
      keyboardType: widget.keyboardType,
      obscureText: widget.obscureText && _hidden,
      autofillHints: widget.autofillHints,
      cursorColor: c.primary,
      textAlign: TextAlign.right,
      textDirection: ui.TextDirection.rtl,
      style: const TextStyle(color: Color(0xFF1B1B1B), fontSize: 16),
      decoration: InputDecoration(
        labelText: widget.label,
        labelStyle: const TextStyle(color: Color(0xFF8A8A8A)),
        floatingLabelStyle: TextStyle(color: c.primary),
        suffixIcon: widget.obscureText
            ? IconButton(
                icon: Icon(
                  _hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: const Color(0xFF8A8A8A),
                ),
                onPressed: () => setState(() => _hidden = !_hidden),
              )
            : null,
        enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: c.primary.withValues(alpha: 0.6), width: 1.5),
        ),
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: c.primary, width: 2),
        ),
        errorBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: c.expense, width: 1.5),
        ),
        focusedErrorBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: c.expense, width: 2),
        ),
      ),
    );
  }
}
