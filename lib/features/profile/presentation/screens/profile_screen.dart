import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/theme_picker.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../data/datasources/remote/supabase_data_source.dart';
import '../../../admin/presentation/screens/admin_screen.dart';
import 'cycle_history_screen.dart';
import 'my_account_screen.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/utils/validators.dart';
import '../../../../domain/entities/farm_entity.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_custom_app_bar.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../domain/entities/app_user.dart';
import '../../../../shared/widgets/confirmation_dialog.dart';
import '../../../auth/cubit/auth_cubit.dart';
import '../../../auth/cubit/auth_state.dart';
import '../../../home/cubit/farm_cubit.dart';
import '../../../home/cubit/farm_state.dart';
import '../../../records/cubit/records_cubit.dart';
import '../../../traders/cubit/traders_cubit.dart';
import '../../../../core/theme/theme_cubit.dart';
import '../../../../core/utils/error_messages.dart';


class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _showEditFarmDialog(BuildContext context, FarmEntity farm) {
    final formKey = GlobalKey<FormState>();
    final farmController = TextEditingController(text: farm.farmName);
    final ownerController = TextEditingController(text: farm.ownerName);
    final parentContext = context;
    final c = context.appColors;

    AppDialog.show(
      context: parentContext,
      title: AppStrings.editFarmTitle,
      icon: AppIcons.farmIcon,
      iconColor: c.primary,
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              label: AppStrings.farmNameLabel,
              controller: farmController,
              validator: AppValidators.validateRequired,
            ),
            const SizedBox(height: AppSizes.p12),
            AppTextField(
              label: AppStrings.ownerNameLabel,
              controller: ownerController,
              validator: AppValidators.validateRequired,
            ),
          ],
        ),
      ),
      actions: [
        Expanded(
          child: AppButton(
            text: AppStrings.cancel,
            isOutlined: true,
            onPressed: () => Navigator.pop(parentContext),
          ),
        ),
        const SizedBox(width: AppSizes.p12),
        Expanded(
          child: AppButton(
            text: AppStrings.save,
            onPressed: () async {
              if (formKey.currentState?.validate() ?? false) {
                final farmCubit = parentContext.read<FarmCubit>();
                final tradersCubit = parentContext.read<TradersCubit>();
                final recordsCubit = parentContext.read<RecordsCubit>();

                Navigator.pop(parentContext);

                await farmCubit.updateActiveFarm(
                  farmName: farmController.text,
                  ownerName: ownerController.text,
                );

                final state = farmCubit.state;
                if (state is FarmLoaded && parentContext.mounted) {
                  tradersCubit.loadTraders(state.farm.id);
                  recordsCubit.loadRecords();
                  AppNotification.showSuccess(
                    parentContext,
                    AppStrings.operationSuccess,
                  );
                }
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAdminEntry(BuildContext context) {
    return const _AdminEntry();
  }

  void _showAboutDialog(BuildContext context) {
    final c = context.appColors;
    AppDialog.show(
      context: context,
      title: AppStrings.aboutApp,
      icon: Icons.info_outline_rounded,
      iconColor: c.primary,
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: AppSizes.p8),
              _buildDeveloperCard(
                context: context,
                name: 'Ahmed Walied',
                title: 'Mobile App Developer',
                imagePath: 'assets/images/ahmed_image2.png',
                description: AppStrings.devMobileBio,
              ),
              const SizedBox(height: AppSizes.p16),
              _buildDeveloperCard(
                context: context,
                name: 'Yosef Tamer',
                title: 'Frontend Developer - Angular',
                imagePath: 'assets/images/yosef_image.png',
                description: AppStrings.devWebBio,
              ),
            ],
          ),
        ),
      ),
      actions: [
        Expanded(
          child: AppButton(
            text: AppStrings.confirm,
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ],
    );
  }

  Widget _buildDeveloperCard({
    required BuildContext context,
    required String name,
    required String title,
    required String imagePath,
    required String description,
  }) {
    final c = context.appColors;
    return Container(
      padding: const EdgeInsets.all(AppSizes.p16),
      decoration: BoxDecoration(
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(AppSizes.r16),
        border: Border.all(
          color: c.border,
          width: 1.0,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSizes.p2),
            decoration: BoxDecoration(
              color: c.primary,
              shape: BoxShape.circle,
            ),
            child: CircleAvatar(
              radius: 28,
              backgroundColor: c.surface,
              backgroundImage: AssetImage(imagePath),
            ),
          ),
          const SizedBox(width: AppSizes.p14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSizes.p2),
                Text(
                  title,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: c.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSizes.p8),
                Text(
                  description,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: c.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppCustomAppBar(
        title: AppStrings.profileTitle,
        subtitleWidget: Text(AppStrings.profileSubtitle),
        isRootTab: true,
      ),
      body: BlocBuilder<FarmCubit, FarmState>(
        builder: (context, state) {
          String farmName = '';
          String ownerName = '';
          FarmEntity? currentFarm;
          final loaded = state is FarmLoaded;

          if (state is FarmLoaded) {
            farmName = state.farm.farmName;
            ownerName = state.farm.ownerName;
            currentFarm = state.farm;
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.p16,
              vertical: AppSizes.p20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (loaded)
                  _buildProfileTopCard(context, currentFarm, farmName, ownerName)
                else if (state is FarmEmpty || state is FarmError)
                  const SizedBox.shrink()
                else
                  _profileSkeleton(context),
                const SizedBox(height: AppSizes.p24),
                _buildAccountCard(context),
                const SizedBox(height: AppSizes.p8),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MyAccountScreen()),
                  ),
                  icon: const Icon(Icons.person_outline_rounded),
                  label: Text('myAccountBtn'.tr()),
                ),
                _buildAdminEntry(context),
                const SizedBox(height: AppSizes.p24),
                _buildSectionTitle(
                  context: context,
                  title: AppStrings.farmInfoSection,
                  icon: AppIcons.farmIcon,
                ),
                const SizedBox(height: AppSizes.p14),
                _buildFarmInfoCard(context, farmName, ownerName),
                if (currentFarm != null && currentFarm.isMember) ...[
                  const SizedBox(height: AppSizes.p12),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.history_rounded),
                      title: Text(AppStrings.cycleHistory),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              CycleHistoryScreen(farmId: currentFarm!.id),
                        ),
                      ),
                    ),
                  ),
                ],
                if (currentFarm != null && currentFarm.isOwner) ...[
                  const SizedBox(height: AppSizes.p12),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.swap_horiz_rounded),
                      title: Text('cycleSwitch'.tr()),
                      subtitle: Text('cycleSwitchHint'.tr()),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => showCycleSwitcher(context, currentFarm!.id),
                    ),
                  ),
                ],
                if (currentFarm != null && currentFarm.isOwner) ...[
                  const SizedBox(height: AppSizes.p24),
                  _buildSectionTitle(
                    context: context,
                    title: AppStrings.accountants,
                    icon: Icons.group_outlined,
                  ),
                  const SizedBox(height: AppSizes.p14),
                  _buildAccountantsCard(context, currentFarm),
                ],
                const SizedBox(height: AppSizes.p24),
                _buildSectionTitle(
                  context: context,
                  title: AppStrings.appSettingsSection,
                  icon: Icons.settings_outlined,
                ),
                const SizedBox(height: AppSizes.p14),
                _buildAppSettingsCard(context),
                const SizedBox(height: AppSizes.p24),
                _buildSignOutButton(context),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildProfileTopCard(
    BuildContext context,
    FarmEntity? farm,
    String farmName,
    String ownerName,
  ) {
    final c = context.appColors;
    Future<void> changeImage(bool cover) async {
      try {
        final picker = ImagePicker();
        final pickedFile = await picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: cover ? 1600 : 1024,
          maxHeight: cover ? 1000 : 1024,
          imageQuality: 85,
        );
        if (pickedFile == null) return;
        if (context.mounted) {
          await context
              .read<FarmCubit>()
              .setFarmImage(cover: cover, localPath: pickedFile.path);
          if (context.mounted) {
            AppNotification.showSuccess(context, AppStrings.profileImageSuccess);
          }
        }
      } on PlatformException catch (e) {
        if (context.mounted) {
          AppNotification.showError(
            context,
            '${AppStrings.profileImageError}: ${e.message ?? e.code}',
          );
        }
      } catch (e) {
        if (context.mounted) {
          AppNotification.showError(
            context,
            '${AppStrings.profileImageError}: ${friendlyErrorMessage(e)}',
          );
        }
      }
    }

    Future<void> removeImage(bool cover) async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text((cover ? 'coverDeleteTitle' : 'photoDeleteTitle').tr()),
          content: Text('photoDeleteMsg'.tr()),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('photoCancel'.tr()),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                'photoDelete'.tr(),
                style: const TextStyle(color: Colors.red),
              ),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
      try {
        await context.read<FarmCubit>().setFarmImage(cover: cover);
        if (context.mounted) {
          AppNotification.showSuccess(context, 'photoDeleted'.tr());
        }
      } catch (e) {
        if (context.mounted) {
          AppNotification.showError(
            context,
            '${AppStrings.profileImageError}: ${friendlyErrorMessage(e)}',
          );
        }
      }
    }

    void imageSheet(bool cover, bool has) {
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
              Text(
                (cover ? 'coverSheetTitle' : 'photoSheetTitle').tr(),
                style: AppTextStyles.titleMedium
                    .copyWith(fontWeight: FontWeight.bold),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(
                  (has
                          ? (cover ? 'coverChange' : 'photoChange')
                          : 'photoChoose')
                      .tr(),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  changeImage(cover);
                },
              ),
              if (has)
                ListTile(
                  leading:
                      const Icon(Icons.delete_outline_rounded, color: Colors.red),
                  title: Text(
                    (cover ? 'coverDelete' : 'photoDelete').tr(),
                    style: const TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    removeImage(cover);
                  },
                ),
            ],
          ),
        ),
      );
    }

    final avatarPath = farm?.avatarPath;
    final isRemotePhoto = avatarPath != null && avatarPath.startsWith('http');
    final hasPhoto = avatarPath != null &&
        avatarPath.isNotEmpty &&
        (isRemotePhoto || File(avatarPath).existsSync());
    ImageProvider avatarProvider() => isRemotePhoto
        ? NetworkImage(avatarPath!)
        : FileImage(File(avatarPath!)) as ImageProvider;
    final coverPath = farm?.coverPath;
    final hasCover = coverPath != null && coverPath.startsWith('http');
    final trimmedFarmName = farmName.trim();
    final initial =
        trimmedFarmName.isEmpty ? '' : trimmedFarmName.characters.first;

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSizes.r20),
      child: Container(
        color: c.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 164,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: hasCover
                        ? Image.network(coverPath!, fit: BoxFit.cover)
                        : Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: AlignmentDirectional.topStart,
                                end: AlignmentDirectional.bottomEnd,
                                colors: [
                                  c.primary,
                                  c.primary.withValues(alpha: 0.70),
                                ],
                              ),
                            ),
                          ),
                  ),
                  if (farm?.isOwner ?? false)
                    PositionedDirectional(
                      end: AppSizes.p12,
                      top: AppSizes.p12,
                      child: GestureDetector(
                        onTap: () => imageSheet(true, hasCover),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSizes.p12,
                            vertical: AppSizes.p4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(AppSizes.r20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.edit_rounded,
                                  size: 14, color: Colors.white),
                              const SizedBox(width: 4),
                              Text(
                                'coverPill'.tr(),
                                style: AppTextStyles.labelSmall
                                    .copyWith(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  PositionedDirectional(
                    end: AppSizes.p16,
                    bottom: AppSizes.p12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSizes.p12,
                        vertical: AppSizes.p4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(AppSizes.r20),
                      ),
                      child: Text(
                        farm == null
                            ? AppStrings.farmOwnerRole
                            : farm.isOwner
                                ? AppStrings.ownerBadge
                                : farm.myRole == 'accountant'
                                    ? AppStrings.accountantBadge
                                    : AppStrings.viewerBadge,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    start: AppSizes.p16,
                    bottom: -32,
                    child: GestureDetector(
                      onTap: () {
                        // Never a dead tap: the owner gets the picker, anyone
                        // else is told why they cannot change it.
                        if (farm?.isOwner ?? false) {
                          imageSheet(false, hasPhoto);
                        } else {
                          AppNotification.showError(
                            context,
                            AppStrings.farmPhotoOwnerOnly,
                          );
                        }
                      },
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: c.surface,
                              shape: BoxShape.circle,
                              border: Border.all(color: c.surface, width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.18),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: hasPhoto
                                  ? Image(
                                      image: avatarProvider(),
                                      width: 72,
                                      height: 72,
                                      fit: BoxFit.cover,
                                    )
                                  : Container(
                                      color: c.primary,
                                      alignment: Alignment.center,
                                      child: Text(
                                        initial,
                                        style: AppTextStyles.titleLarge
                                            .copyWith(
                                          color: c.textOnPrimary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                          PositionedDirectional(
                            bottom: 0,
                            end: 0,
                            child: Container(
                              padding: const EdgeInsets.all(AppSizes.p4),
                              decoration: BoxDecoration(
                                color: c.surface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: c.primary,
                                  width: 1.5,
                                ),
                              ),
                              child: Icon(
                                Icons.camera_alt_rounded,
                                size: 12,
                                color: c.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSizes.p16,
                44,
                AppSizes.p16,
                0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          farmName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.titleLarge.copyWith(
                            color: c.textPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: AppSizes.p4),
                        Row(
                          children: [
                            Icon(
                              Icons.person_outline_rounded,
                              size: 15,
                              color: c.textSecondary,
                            ),
                            const SizedBox(width: AppSizes.p4),
                            Expanded(
                              child: Text(
                                AppStrings.ownerLine.tr(
                                  namedArgs: {'owner': ownerName},
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: c.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (farm != null && farm.isOwner)
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _showEditFarmDialog(context, farm),
                        borderRadius: BorderRadius.circular(AppSizes.r12),
                        child: Container(
                          padding: const EdgeInsets.all(AppSizes.p10),
                          decoration: BoxDecoration(
                            color: c.surfaceElevated,
                            borderRadius: BorderRadius.circular(AppSizes.r12),
                            border: Border.all(color: c.border),
                          ),
                          child: Icon(
                            Icons.edit_outlined,
                            size: 20,
                            color: c.primary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSizes.p16,
                AppSizes.p12,
                AppSizes.p16,
                AppSizes.p16,
              ),
              child: _FarmStatsStrip(farm: farm),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle({
    required BuildContext context,
    required String title,
    required IconData icon,
  }) {
    final c = context.appColors;
    return Row(
      children: [
        Icon(icon, size: 22, color: c.primary),
        const SizedBox(width: AppSizes.p8),
        Text(
          title,
          style: AppTextStyles.titleMedium.copyWith(
            fontWeight: FontWeight.bold,
            color: c.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildFarmInfoCard(BuildContext context, String farmName, String ownerName) {
    final c = context.appColors;
    return AppCard(
      child: Column(
        children: [
          _buildInfoRowItem(
            context: context,
            icon: Icons.home_outlined,
            label: AppStrings.farmNameLabel,
            value: farmName,
          ),
          Divider(
            height: 1,
            color: c.divider,
            indent: AppSizes.p12,
            endIndent: AppSizes.p12,
          ),
          _buildInfoRowItem(
            context: context,
            icon: Icons.person_outline_rounded,
            label: AppStrings.ownerNameLabel,
            value: ownerName,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRowItem({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String value,
  }) {
    final c = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSizes.p12,
        horizontal: AppSizes.p8,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSizes.p8),
                decoration: BoxDecoration(
                  color: c.primaryContainer,
                  borderRadius: BorderRadius.circular(AppSizes.r8),
                ),
                child: Icon(icon, size: 20, color: c.primary),
              ),
              const SizedBox(width: AppSizes.p12),
              Flexible(child: Text(
                label,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: c.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              )),
            ],
          ),
          ),
          Text(
            value,
            style: AppTextStyles.titleMedium.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppSettingsCard(BuildContext context) {
    final themeCubit = context.watch<ThemeCubit>();
    final palette = themeCubit.state;
    final c = context.appColors;

    return AppCard(
      child: Column(
        children: [
          InkWell(
            onTap: () => ThemePicker.show(context),
            borderRadius: BorderRadius.circular(AppSizes.r12),
            child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: AppSizes.p10,
              horizontal: AppSizes.p8,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSizes.p8),
                      decoration: BoxDecoration(
                        color: c.primaryContainer,
                        borderRadius: BorderRadius.circular(AppSizes.r8),
                      ),
                      child: Icon(
                        Icons.palette_outlined,
                        size: 20,
                        color: c.primary,
                      ),
                    ),
                    const SizedBox(width: AppSizes.p12),
                    Text(
                      'themeSetting'.tr(),
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: palette.swatch,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.chevron_right_rounded, color: c.textMuted),
                  ],
                ),
              ],
            ),
          ),
          ),
          Divider(
            height: 1,
            color: c.divider,
            indent: AppSizes.p12,
            endIndent: AppSizes.p12,
          ),
          InkWell(
            onTap: () => _showLanguageDialog(context),
            borderRadius: BorderRadius.circular(AppSizes.r12),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppSizes.p14,
                horizontal: AppSizes.p8,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
            child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppSizes.p8),
                        decoration: BoxDecoration(
                          color: c.primaryContainer,
                          borderRadius: BorderRadius.circular(AppSizes.r8),
                        ),
                        child: Icon(
                          Icons.language_rounded,
                          size: 20,
                          color: c.primary,
                        ),
                      ),
                      const SizedBox(width: AppSizes.p12),
                      Flexible(child: Text(
                        AppStrings.languageSetting,
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w500,
                          color: c.textPrimary,
                        ),
                      )),
                    ],
                  ),
          ),
                  Row(
                    children: [
                      Text(
                        context.locale.languageCode == 'ar'
                            ? AppStrings.arabicLanguage
                            : AppStrings.languageEnglish,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: c.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: AppSizes.p4),
                      Icon(
                        Icons.chevron_left_rounded,
                        size: 20,
                        color: c.textMuted,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Divider(
            height: 1,
            color: c.divider,
            indent: AppSizes.p12,
            endIndent: AppSizes.p12,
          ),
          InkWell(
            onTap: () => _showAboutDialog(context),
            borderRadius: BorderRadius.circular(AppSizes.r12),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppSizes.p14,
                horizontal: AppSizes.p8,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppSizes.p8),
                        decoration: BoxDecoration(
                          color: c.primaryContainer,
                          borderRadius: BorderRadius.circular(AppSizes.r8),
                        ),
                        child: Icon(
                          Icons.info_outline_rounded,
                          size: 20,
                          color: c.primary,
                        ),
                      ),
                      const SizedBox(width: AppSizes.p12),
                      Text(
                        AppStrings.aboutApp,
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w500,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  Icon(
                    Icons.chevron_left_rounded,
                    size: 20,
                    color: c.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountCard(BuildContext context) {
    final c = context.appColors;
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, state) {
        if (state is! AuthAuthenticated) return const SizedBox.shrink();
        final user = state.user;
        return AppCard(
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.p12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSizes.p10),
                  decoration: BoxDecoration(
                    color: c.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.badge_outlined, color: c.primary),
                ),
                const SizedBox(width: AppSizes.p12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.displayName.isNotEmpty
                            ? user.displayName
                            : user.email,
                        style: AppTextStyles.titleMedium.copyWith(
                          color: c.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppSizes.p4),
                      Text(
                        user.email,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () {
                    Clipboard.setData(
                      ClipboardData(text: user.displayId.toString()),
                    );
                    AppNotification.showSuccess(
                      context,
                      '${AppStrings.myAccountId}: ${user.displayId}',
                    );
                  },
                  borderRadius: BorderRadius.circular(AppSizes.r12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSizes.p12,
                      vertical: AppSizes.p8,
                    ),
                    decoration: BoxDecoration(
                      color: c.primaryContainer,
                      borderRadius: BorderRadius.circular(AppSizes.r12),
                      border: Border.all(color: c.primary),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${AppStrings.myAccountId}: ${user.displayId}',
                          style: AppTextStyles.titleMedium.copyWith(
                            color: c.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: AppSizes.p4),
                        Icon(Icons.copy_rounded, size: 16, color: c.primary),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAccountantsCard(BuildContext context, FarmEntity farm) {
    final c = context.appColors;
    return AppCard(
      child: _AccountantsManager(farm: farm),
    );
  }

  Widget _buildSignOutButton(BuildContext context) {
    final c = context.appColors;
    return Center(
      child: TextButton.icon(
        onPressed: () async {
          final confirm = await ConfirmationDialog.show(
            context: context,
            title: AppStrings.signOut,
            message: AppStrings.signOut,
            confirmText: AppStrings.confirm,
            isDanger: false,
          );
          if (confirm == true && context.mounted) {
            await context.read<AuthCubit>().signOut();
          }
        },
        icon: Icon(Icons.logout_rounded, color: c.expense),
        label: Text(
          AppStrings.signOut,
          style: TextStyle(color: c.expense),
        ),
      ),
    );
  }

  void _showLanguageDialog(BuildContext context) {
    final c = context.appColors;
    AppDialog.show(
      context: context,
      title: AppStrings.languageSetting,
      icon: Icons.language_rounded,
      iconColor: c.primary,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _languageOption(context, const Locale('ar'), AppStrings.arabicLanguage),
          const SizedBox(height: AppSizes.p8),
          _languageOption(context, const Locale('en'), AppStrings.languageEnglish),
        ],
      ),
      actions: [
        Expanded(
          child: AppButton(
            text: AppStrings.cancel,
            isOutlined: true,
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ],
    );
  }

  Widget _languageOption(BuildContext context, Locale locale, String label) {
    final c = context.appColors;
    final selected = context.locale.languageCode == locale.languageCode;
    return InkWell(
      onTap: () {
        context.setLocale(locale);
        Navigator.pop(context);
      },
      borderRadius: BorderRadius.circular(AppSizes.r12),
      child: Container(
        padding: const EdgeInsets.all(AppSizes.p12),
        decoration: BoxDecoration(
          color: selected ? c.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(AppSizes.r12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.titleMedium.copyWith(
                  color: selected ? c.primary : c.textPrimary,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
            if (selected) Icon(Icons.check_circle_rounded, color: c.primary),
          ],
        ),
      ),
    );
  }
}


class _AccountantsManager extends StatefulWidget {
  final FarmEntity farm;

  const _AccountantsManager({required this.farm});

  @override
  State<_AccountantsManager> createState() => _AccountantsManagerState();
}

class _AccountantsManagerState extends State<_AccountantsManager> {
  List<FarmMemberInfo>? _members;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_AccountantsManager oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Switching farm reuses this widget, so the member list must be reloaded.
    if (oldWidget.farm.id != widget.farm.id) {
      setState(() {
        _members = null;
        _error = null;
      });
      _load();
    }
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);
    try {
      final members = await context
          .read<FarmCubit>()
          .farmRepository
          .getFarmMembers(widget.farm.id);
      if (mounted) {
        setState(() {
          _members = members;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    }
  }

  Future<void> _addAccountant() async {
    final c = context.appColors;
    final controller = TextEditingController();
    String? dialogError;
    await AppDialog.show(
      context: context,
      title: AppStrings.addAccountantById,
      icon: Icons.person_add_alt_rounded,
      iconColor: c.primary,
      content: StatefulBuilder(
        builder: (context, setDialogState) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                label: AppStrings.accountantIdHint,
                controller: controller,
                keyboardType: TextInputType.number,
              ),
            ],
          );
        },
      ),
      actions: [
        Expanded(
          child: AppButton(
            text: AppStrings.cancel,
            isOutlined: true,
            onPressed: () => Navigator.pop(context),
          ),
        ),
        const SizedBox(width: AppSizes.p12),
        Expanded(
          child: AppButton(
            text: AppStrings.add,
            onPressed: () async {
              final id = int.tryParse(controller.text.trim());
              if (id == null || id <= 0) {
                AppNotification.showError(
                  context,
                  AppStrings.errorEnterValidNumber,
                );
                return;
              }
              try {
                await context
                    .read<FarmCubit>()
                    .farmRepository
                    .addAccountantByDisplayId(widget.farm.id, id);
                if (context.mounted) {
                  Navigator.pop(context);
                  AppNotification.showSuccess(
                    context,
                    AppStrings.operationSuccess,
                  );
                }
                _load();
              } catch (e) {
                if (context.mounted) {
                  AppNotification.showError(
                    context,
                    friendlyErrorMessage(e).replaceFirst('Exception: ', ''),
                  );
                }
              }
            },
          ),
        ),
      ],
    );
  }

  Future<void> _remove(FarmMemberInfo member) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: AppStrings.removeAccountant,
      message: AppStrings.removeAccountantConfirm,
      confirmText: AppStrings.removeAccountant,
      isDanger: true,
    );
    if (confirm != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await context
          .read<FarmCubit>()
          .farmRepository
          .removeAccountant(widget.farm.id, member.userId);
      if (mounted) {
        AppNotification.showSuccess(context, AppStrings.operationSuccess);
      }
    } catch (e) {
      if (mounted) {
        AppNotification.showError(
          context,
          friendlyErrorMessage(e).replaceFirst('Exception: ', ''),
        );
      }
    }
    if (mounted) {
      setState(() => _busy = false);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final members = _members;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (members == null && _error != null)
          Padding(
            padding: const EdgeInsets.all(AppSizes.p16),
            child: Column(
              children: [
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMedium.copyWith(color: c.expense),
                ),
                const SizedBox(height: AppSizes.p8),
                TextButton(
                  onPressed: _load,
                  child: Text(
                    AppStrings.retry,
                    style: TextStyle(color: c.primary),
                  ),
                ),
              ],
            ),
          )
        else if (members == null)
          const Padding(
            padding: EdgeInsets.all(AppSizes.p16),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (members.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSizes.p16),
            child: Text(
              AppStrings.noDataAvailable,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium.copyWith(color: c.textSecondary),
            ),
          )
        else
          ...members.map((m) {
            final isOwnerRow = m.role == 'owner';
            return Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppSizes.p8,
                horizontal: AppSizes.p8,
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppSizes.r12),
                onTap: () => Navigator.of(context).pushNamed(
                  AppRoutes.memberProfile,
                  arguments: {
                    'farmId': widget.farm.id,
                    'userId': m.userId,
                    'name': m.displayName,
                  },
                ),
                child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSizes.p8),
                    decoration: BoxDecoration(
                      color: c.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isOwnerRow
                          ? Icons.workspace_premium_outlined
                          : Icons.person_outline_rounded,
                      size: 20,
                      color: c.primary,
                    ),
                  ),
                  const SizedBox(width: AppSizes.p12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.displayName.isNotEmpty
                              ? m.displayName
                              : '#${m.displayId}',
                          style: AppTextStyles.titleMedium.copyWith(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${AppStrings.myAccountId}: ${m.displayId} • ${isOwnerRow ? AppStrings.ownerBadge : AppStrings.accountantBadge}',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isOwnerRow)
                    IconButton(
                      onPressed: _busy ? null : () => _remove(m),
                      icon: Icon(Icons.person_remove_outlined, color: c.expense),
                      tooltip: AppStrings.removeAccountant,
                    ),
                ],
                ),
              ),
            );
          }),
        const SizedBox(height: AppSizes.p8),
        Padding(
          padding: const EdgeInsets.all(AppSizes.p8),
          child: AppButton(
            text: AppStrings.addAccountantById,
            icon: Icons.person_add_alt_rounded,
            onPressed: _addAccountant,
          ),
        ),
      ],
    );
  }


}

/// The three small numbers under the farm header: members, accountants and the
/// year the farm was created.
class _FarmStatsStrip extends StatefulWidget {
  final FarmEntity? farm;

  const _FarmStatsStrip({required this.farm});

  @override
  State<_FarmStatsStrip> createState() => _FarmStatsStripState();
}

class _FarmStatsStripState extends State<_FarmStatsStrip> {
  int? _members;
  int? _accountants;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_FarmStatsStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Switching farm reuses this widget, so the counts have to be read again.
    if (oldWidget.farm?.id != widget.farm?.id) {
      setState(() {
        _members = null;
        _accountants = null;
      });
      _load();
    }
  }

  Future<void> _load() async {
    final farm = widget.farm;
    if (farm == null) return;
    try {
      final members = await context
          .read<FarmCubit>()
          .farmRepository
          .getFarmMembers(farm.id);
      if (!mounted) return;
      setState(() {
        _members = members.length;
        _accountants = members.where((m) => m.role != 'owner').length;
      });
    } catch (_) {
      // The numbers are decoration; the header still works without them.
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final since = widget.farm?.createdAt.year;
    final items = [
      ('${_members ?? '—'}', AppStrings.statMembers),
      ('${_accountants ?? '—'}', AppStrings.statAccountants),
      (since == null ? '—' : '$since', AppStrings.statSince),
    ];
    return Row(
      children: List.generate(items.length, (i) {
        return Expanded(
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              start: i == 0 ? 0 : AppSizes.p8,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: AppSizes.p10),
              decoration: BoxDecoration(
                color: c.surfaceElevated,
                borderRadius: BorderRadius.circular(AppSizes.r16),
              ),
              child: Column(
                children: [
                  Text(
                    items[i].$1,
                    style: AppTextStyles.titleSmall.copyWith(
                      color: c.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    items[i].$2,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// Loading placeholder for the profile header: the farm photo circle plus two
/// grey bars, so the screen never shows a fake farm or owner name.
Widget _profileSkeleton(BuildContext context) {
  final c = context.appColors;
  return AppCard(
    backgroundColor: c.primaryContainer,
    borderColor: c.border,
    child: Padding(
      padding: const EdgeInsets.all(AppSizes.p4),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: c.border.withValues(alpha: 0.8),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppSizes.p16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 150,
                  height: 20,
                  decoration: BoxDecoration(
                    color: c.border.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: AppSizes.p8),
                Container(
                  width: 110,
                  height: 12,
                  decoration: BoxDecoration(
                    color: c.border.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Admin console entry: the admin check runs once, not on every rebuild of the
/// profile screen.
class _AdminEntry extends StatefulWidget {
  const _AdminEntry();

  @override
  State<_AdminEntry> createState() => _AdminEntryState();
}

class _AdminEntryState extends State<_AdminEntry> {
  late final Future<bool> _isAdmin = sl<SupabaseDataSource>().isCurrentUserAdmin();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _isAdmin,
      builder: (context, snapshot) {
        if (snapshot.data != true) return const SizedBox.shrink();
        final c = context.appColors;
        return Padding(
          padding: const EdgeInsets.only(top: AppSizes.p24),
          child: AppCard(
            child: ListTile(
              leading: Icon(Icons.admin_panel_settings_outlined, color: c.primary),
              title: Text(AppStrings.adminPanel),
              subtitle: Text(AppStrings.adminPanelSubtitle),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AdminScreen()),
              ),
            ),
          ),
        );
      },
    );
  }
}
