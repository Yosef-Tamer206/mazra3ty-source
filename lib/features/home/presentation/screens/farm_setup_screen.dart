import 'package:flutter/material.dart';
import '../../../../shared/widgets/app_custom_app_bar.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../cubit/farm_cubit.dart';
import '../../cubit/farm_state.dart';

class FarmSetupScreen extends StatefulWidget {
  const FarmSetupScreen({super.key});

  @override
  State<FarmSetupScreen> createState() => _FarmSetupScreenState();
}

class _FarmSetupScreenState extends State<FarmSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _farmNameController = TextEditingController();
  final _ownerNameController = TextEditingController();
  bool _hasNavigated = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _farmNameController.addListener(_onTextChanged);
    _ownerNameController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    setState(() {});
  }

  @override
  void dispose() {
    _farmNameController.dispose();
    _ownerNameController.dispose();
    super.dispose();
  }

  bool get _isValid =>
      _farmNameController.text.trim().isNotEmpty &&
      _ownerNameController.text.trim().isNotEmpty;

  void _submit() {
    if (_isSubmitting || _hasNavigated || !_isValid) return;
    if (_formKey.currentState?.validate() ?? false) {
      setState(() {
        _isSubmitting = true;
      });
      context.read<FarmCubit>().createOrSwitchFarm(
            farmName: _farmNameController.text.trim(),
            ownerName: _ownerNameController.text.trim(),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppCustomAppBar(
          title: AppStrings.farmSetupTitle,
          isRootTab: true,
        ),
        body: BlocListener<FarmCubit, FarmState>(
          listener: (context, state) {
            if (state is FarmLoaded && !_hasNavigated) {
              _hasNavigated = true;
              Navigator.pushNamedAndRemoveUntil(
                context,
                AppRoutes.home,
                (route) => false,
              );
            } else if (state is FarmError) {
              setState(() {
                _isSubmitting = false;
              });
              AppNotification.showError(context, state.message);
            }
          },
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSizes.p16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    backgroundColor: context.appColors.primaryContainer,
                    borderColor: context.appColors.primaryLight,
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(AppSizes.p12),
                          decoration: BoxDecoration(
                            color: context.appColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            AppIcons.farmIcon,
                            color: context.appColors.textOnPrimary,
                            size: AppSizes.iconLg,
                          ),
                        ),
                        const SizedBox(height: AppSizes.p12),
                        Text(
                          AppStrings.farmSetupTitle,
                          style: AppTextStyles.titleLarge.copyWith(
                            color: context.appColors.primaryDark,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: AppSizes.p4),
                        Text(
                          AppStrings.farmSetupSubtitle,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: context.appColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSizes.p24),
                  AppTextField(
                    label: AppStrings.farmNameLabel,
                    controller: _farmNameController,
                    validator: AppValidators.validateRequired,
                  ),
                  const SizedBox(height: AppSizes.p16),
                  AppTextField(
                    label: AppStrings.ownerNameLabel,
                    controller: _ownerNameController,
                    validator: AppValidators.validateRequired,
                  ),
                  const SizedBox(height: AppSizes.p24),
                  BlocBuilder<FarmCubit, FarmState>(
                    builder: (context, state) {
                      final isBusy = state is FarmLoading || _isSubmitting || _hasNavigated;
                      final canSubmit = _isValid && !isBusy;
                      return AppButton(
                        text: AppStrings.startApp,
                        icon: Icons.check_circle_outline,
                        isLoading: isBusy,
                        onPressed: canSubmit ? _submit : null,
                      );
                    },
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
