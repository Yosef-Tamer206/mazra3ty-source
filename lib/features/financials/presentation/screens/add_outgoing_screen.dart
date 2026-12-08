import 'package:flutter/material.dart';
import '../../../../shared/widgets/app_custom_app_bar.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../home/cubit/farm_cubit.dart';
import '../../../home/cubit/farm_state.dart';
import '../../cubit/outgoings_cubit.dart';
import '../../cubit/outgoings_state.dart';

class AddOutgoingScreen extends StatefulWidget {
  const AddOutgoingScreen({super.key});

  @override
  State<AddOutgoingScreen> createState() => _AddOutgoingScreenState();
}

class _AddOutgoingScreenState extends State<AddOutgoingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _saveOutgoing() async {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() => _isLoading = true);

      final farmState = context.read<FarmCubit>().state;
      final farmId = farmState is FarmLoaded ? farmState.farm.id : '';

      if (farmId.isEmpty) {
        AppNotification.showError(context, AppStrings.noActiveFarm);
        setState(() => _isLoading = false);
        return;
      }

      final amount = AppFormatters.parseDouble(_amountController.text);

      await context.read<OutgoingsCubit>().saveOutgoing(
            farmId: farmId,
            title: _titleController.text.trim(),
            amount: amount,
          );

      if (mounted) {
        setState(() => _isLoading = false);
        AppNotification.showSuccess(context, AppStrings.outgoingAdded);
        Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppCustomAppBar(
        title: AppStrings.addOutgoing,
      ),
      body: BlocListener<OutgoingsCubit, OutgoingsState>(
        listener: (context, state) {
          if (state is OutgoingsError) {
            AppNotification.showError(context, state.message);
            setState(() => _isLoading = false);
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
                  label: AppStrings.itemLabel,
                  controller: _titleController,
                  validator: AppValidators.validateRequired,
                  hint: AppStrings.enterOutgoingTitleHint,
                ),
                const SizedBox(height: AppSizes.p16),
                AppTextField(
                  label: AppStrings.totalAmountLabel,
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  validator: AppValidators.validateNumber,
                  hint: AppStrings.enterAmountHint,
                ),
                const SizedBox(height: AppSizes.p24),
                AppButton(
                  text: AppStrings.save,
                  icon: Icons.save,
                  isLoading: _isLoading,
                  onPressed: _saveOutgoing,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
