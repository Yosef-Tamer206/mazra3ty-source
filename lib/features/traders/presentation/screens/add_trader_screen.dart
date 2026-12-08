import 'package:flutter/material.dart';
import '../../../../shared/widgets/app_custom_app_bar.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../domain/repositories/farm_repository.dart';
import '../../cubit/traders_cubit.dart';
import '../../cubit/traders_state.dart';

class AddTraderScreen extends StatefulWidget {
  const AddTraderScreen({super.key});

  @override
  State<AddTraderScreen> createState() => _AddTraderScreenState();
}

class _AddTraderScreenState extends State<AddTraderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _vehicleController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _vehicleController.dispose();
    super.dispose();
  }

  void _submit() async {
    if (_formKey.currentState?.validate() ?? false) {
      final activeFarm = await sl<FarmRepository>().getActiveFarm();
      final farmId = activeFarm?.id ?? '';
      if (farmId.isEmpty) {
        if (mounted) {
          AppNotification.showError(context, AppStrings.noActiveFarm);
        }
        return;
      }
      if (activeFarm != null && !activeFarm.isMember) {
        if (mounted) {
          AppNotification.showError(context, AppStrings.notAFarmMember);
        }
        return;
      }
      if (mounted) {
        context.read<TradersCubit>().addTrader(
              farmId: farmId,
              name: _nameController.text,
              vehicleNumber: _vehicleController.text,
            );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppCustomAppBar(
        title: AppStrings.addTraderTitle,
      ),
      body: BlocListener<TradersCubit, TradersState>(
        listener: (context, state) {
          if (state is TradersLoaded && state.traders.isNotEmpty) {
            final newTraderName = _nameController.text.trim();
            final newlyAdded = state.traders.firstWhere(
              (t) => t.name == newTraderName,
              orElse: () => state.traders.first,
            );

            AppNotification.showSuccess(context, AppStrings.operationSuccess);

            Navigator.pushReplacementNamed(
              context,
              AppRoutes.traderAccounts,
              arguments: {
                'trader': newlyAdded,
                'isNewTraderFirstTransaction': true,
              },
            );
          } else if (state is TradersError) {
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
                AppTextField(
                  label: AppStrings.traderNameLabel,
                  controller: _nameController,
                  validator: AppValidators.validateRequired,
                ),
                const SizedBox(height: AppSizes.p16),
                AppTextField(
                  label: AppStrings.vehicleNumberLabel,
                  controller: _vehicleController,
                ),
                const SizedBox(height: AppSizes.p24),
                BlocBuilder<TradersCubit, TradersState>(
                  builder: (context, state) {
                    return AppButton(
                      text: AppStrings.save,
                      icon: Icons.save,
                      isLoading: state is TradersLoading,
                      onPressed: _submit,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
