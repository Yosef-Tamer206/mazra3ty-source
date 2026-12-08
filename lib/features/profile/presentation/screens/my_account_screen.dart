import '../../../../core/theme/theme_picker.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/theme/theme_cubit.dart';
import '../../../../core/utils/error_messages.dart';
import '../../../../data/datasources/remote/supabase_data_source.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../auth/cubit/auth_cubit.dart';
import '../../../auth/cubit/auth_state.dart';

/// The signed-in user's own account page: photo, name, phone, password,
/// language and theme.
class MyAccountScreen extends StatefulWidget {
  const MyAccountScreen({super.key});

  @override
  State<MyAccountScreen> createState() => _MyAccountScreenState();
}

class _MyAccountScreenState extends State<MyAccountScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() job, {String? okMessage}) async {
    setState(() => _busy = true);
    try {
      await job();
      await context.read<AuthCubit>().refreshUser();
      if (mounted && okMessage != null) {
        AppNotification.showSuccess(context, okMessage);
      }
    } catch (e) {
      if (mounted) AppNotification.showError(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) return;
      await _run(
        () => sl<SupabaseDataSource>().setMyAvatar(picked.path),
        okMessage: 'accSaved'.tr(),
      );
    } on PlatformException catch (e) {
      if (mounted) {
        AppNotification.showError(context, e.message ?? e.code);
      }
    }
  }

  Future<void> _deletePhoto() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('accPhotoDelete'.tr()),
        content: Text('accPhotoDeleteMsg'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('accCancel'.tr()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('accPhotoDelete'.tr(),
                style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(
      () => sl<SupabaseDataSource>().setMyAvatar(null),
      okMessage: 'accSaved'.tr(),
    );
  }

  void _photoSheet(bool hasPhoto) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Text('accPhotoTitle'.tr(),
                style: AppTextStyles.titleMedium
                    .copyWith(fontWeight: FontWeight.bold)),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text((hasPhoto ? 'accPhotoChange' : 'accPhotoChoose').tr()),
              onTap: () {
                Navigator.pop(ctx);
                _pickPhoto();
              },
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: Colors.red),
                title: Text('accPhotoDelete'.tr(),
                    style: const TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(ctx);
                  _deletePhoto();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _editText({
    required String title,
    required String initial,
    required Future<void> Function(String value) save,
    TextInputType keyboard = TextInputType.text,
    bool allowEmpty = false,
  }) async {
    final ctrl = TextEditingController(text: initial);
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          keyboardType: keyboard,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('accCancel'.tr()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text('accSave'.tr()),
          ),
        ],
      ),
    );
    if (value == null) return;
    if (value.isEmpty && !allowEmpty) {
      if (mounted) AppNotification.showError(context, 'accNameEmpty'.tr());
      return;
    }
    await _run(() => save(value), okMessage: 'accSaved'.tr());
  }

  Future<void> _changePassword() async {
    final p1 = TextEditingController();
    final p2 = TextEditingController();
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('accPassword'.tr()),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: p1,
                obscureText: true,
                decoration: InputDecoration(labelText: 'accNewPassword'.tr()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: p2,
                obscureText: true,
                decoration:
                    InputDecoration(labelText: 'accConfirmPassword'.tr()),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(error!,
                      style: const TextStyle(color: Colors.red, fontSize: 12)),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('accCancel'.tr()),
            ),
            TextButton(
              onPressed: () {
                if (p1.text.length < 6) {
                  setS(() => error = 'accPasswordShort'.tr());
                } else if (p1.text != p2.text) {
                  setS(() => error = 'accPasswordMismatch'.tr());
                } else {
                  Navigator.pop(ctx, true);
                }
              },
              child: Text('accSave'.tr()),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final pass = p1.text;
    await _run(
      () async {
        await Supabase.instance.client.auth
            .updateUser(UserAttributes(password: pass));
      },
      okMessage: 'accPasswordDone'.tr(),
    );
  }

  Widget _row(BuildContext context, String label, String value,
      {VoidCallback? onTap, bool muted = false, bool last = false}) {
    final c = context.appColors;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.p16, vertical: AppSizes.p12),
        decoration: BoxDecoration(
          border: last
              ? null
              : Border(bottom: BorderSide(color: c.divider)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: AppTextStyles.bodyMedium
                    .copyWith(color: c.textSecondary)),
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      value,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: muted ? c.textMuted : c.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.chevron_right_rounded,
                        size: 18, color: c.textMuted),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final theme = context.watch<ThemeCubit>();
    return Scaffold(
      appBar: AppBar(title: Text('myAccountTitle'.tr())),
      body: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, state) {
          if (state is! AuthAuthenticated) {
            return const SizedBox.shrink();
          }
          final user = state.user;
          final url = user.avatarUrl;
          final hasPhoto = url != null && url.isNotEmpty;
          final name = user.displayName.isNotEmpty
              ? user.displayName
              : user.email;
          return ListView(
            padding: const EdgeInsets.all(AppSizes.p16),
            children: [
              if (_busy) const LinearProgressIndicator(),
              const SizedBox(height: AppSizes.p12),
              Center(
                child: GestureDetector(
                  onTap: () => _photoSheet(hasPhoto),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CircleAvatar(
                        radius: 48,
                        backgroundColor: c.primary,
                        backgroundImage: hasPhoto ? NetworkImage(url) : null,
                        child: hasPhoto
                            ? null
                            : Text(
                                name.isEmpty ? '' : name.substring(0, 1),
                                style: AppTextStyles.titleLarge.copyWith(
                                  color: c.textOnPrimary,
                                  fontSize: 36,
                                ),
                              ),
                      ),
                      PositionedDirectional(
                        bottom: 0,
                        end: 0,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: c.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: c.primary, width: 1.5),
                          ),
                          child: Icon(Icons.camera_alt_rounded,
                              size: 16, color: c.primary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSizes.p8),
              Center(
                child: Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => _photoSheet(hasPhoto),
                      child: Text(
                          (hasPhoto ? 'accPhotoChange' : 'accPhotoChoose')
                              .tr()),
                    ),
                    if (hasPhoto)
                      TextButton(
                        onPressed: _deletePhoto,
                        child: Text('accPhotoDelete'.tr(),
                            style: const TextStyle(color: Colors.red)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSizes.p8),
              Container(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(AppSizes.r16),
                  border: Border.all(color: c.border.withValues(alpha: 0.7)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    _row(
                      context,
                      'accName'.tr(),
                      name,
                      onTap: () => _editText(
                        title: 'accName'.tr(),
                        initial: user.displayName,
                        save: sl<SupabaseDataSource>().updateDisplayName,
                      ),
                    ),
                    _row(context, 'accEmail'.tr(), user.email),
                    _row(
                      context,
                      'accId'.tr(),
                      '${user.displayId}',
                      onTap: () {
                        Clipboard.setData(
                            ClipboardData(text: user.displayId.toString()));
                        AppNotification.showSuccess(
                            context, '${user.displayId}');
                      },
                    ),
                    _row(
                      context,
                      'accPhone'.tr(),
                      user.phone.isEmpty ? 'accPhoneAdd'.tr() : user.phone,
                      muted: user.phone.isEmpty,
                      onTap: () => _editText(
                        title: 'accPhone'.tr(),
                        initial: user.phone,
                        keyboard: TextInputType.phone,
                        allowEmpty: true,
                        save: sl<SupabaseDataSource>().updateMyPhone,
                      ),
                    ),
                    _row(context, 'accPassword'.tr(), '',
                        onTap: _changePassword),
                    _row(
                      context,
                      'accLanguage'.tr(),
                      context.locale.languageCode == 'ar'
                          ? 'العربية'
                          : 'English',
                      onTap: () => context.setLocale(
                        context.locale.languageCode == 'ar'
                            ? const Locale('en')
                            : const Locale('ar'),
                      ),
                    ),
                    ListTile(
                      title: Text('themeSetting'.tr(),
                          style: AppTextStyles.bodyMedium
                              .copyWith(color: c.textSecondary)),
                      trailing: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: theme.state.swatch,
                          shape: BoxShape.circle,
                        ),
                      ),
                      onTap: () => ThemePicker.show(context),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
