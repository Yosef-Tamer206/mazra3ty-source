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
  /// Filled when a voice command already said the trader's name.
  final String? initialName;

  /// Filled when he also said the car plate in the same sentence.
  final String? initialVehicle;

  const AddTraderScreen({
    super.key,
    this.initialName,
    this.initialVehicle,
  });

  @override
  State<AddTraderScreen> createState() => _AddTraderScreenState();
}

class _AddTraderScreenState extends State<AddTraderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _vehicleController = TextEditingController();
  // Set only when this screen asked for a save, so a plain refresh of the
  // list can never be mistaken for a successful add.
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final name = widget.initialName?.trim();
    if (name != null && name.isNotEmpty) _nameController.text = name;
    final vehicle = widget.initialVehicle?.trim();
    if (vehicle != null && vehicle.isNotEmpty) {
      _vehicleController.text = vehicle;
    }
  }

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
        setState(() => _saving = true);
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
          if (!_saving) return;
          if (state is TradersLoaded && state.traders.isNotEmpty) {
            final newTraderName = _nameController.text.trim();
            // Only the trader that was actually just typed. Falling back to
            // the first trader in the list opened the wrong account.
            final newlyAdded = state.traders
                .where((t) => t.name.trim() == newTraderName)
                .firstOrNull;
            _saving = false;
            AppNotification.showSuccess(context, AppStrings.operationSuccess);
            if (newlyAdded == null) {
              Navigator.pop(context);
              return;
            }
            Navigator.pushReplacementNamed(
              context,
              AppRoutes.traderAccounts,
              arguments: {
                'trader': newlyAdded,
                'isNewTraderFirstTransaction': true,
              },
            );
          } else if (state is TradersError) {
            _saving = false;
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
