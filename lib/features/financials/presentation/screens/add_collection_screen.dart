import 'package:flutter/material.dart';
import '../../../../shared/widgets/app_custom_app_bar.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/payment_method_selector.dart';
import '../../../home/cubit/farm_cubit.dart';
import '../../../home/cubit/farm_state.dart';
import '../../cubit/collections_cubit.dart';
import '../../cubit/outgoings_cubit.dart';
import '../../cubit/collections_state.dart';

class AddCollectionScreen extends StatefulWidget {
  /// Filled when a voice command already said the amount and the trader.
  final double? initialAmount;
  final String? initialTraderName;

  const AddCollectionScreen({
    super.key,
    this.initialAmount,
    this.initialTraderName,
  });

  @override
  State<AddCollectionScreen> createState() => _AddCollectionScreenState();
}

class _AddCollectionScreenState extends State<AddCollectionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _traderNameController = TextEditingController();
  final _amountController = TextEditingController();
  final _remainingController = TextEditingController();
  String _selectedPaymentMethod = AppStrings.cashAmount;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final name = widget.initialTraderName?.trim();
    if (name != null && name.isNotEmpty) {
      _traderNameController.text = name;
    }
    final amount = widget.initialAmount;
    if (amount != null && amount > 0) {
      _amountController.text = AppFormatters.formatNumber(amount);
    }
  }

  @override
  void dispose() {
    _traderNameController.dispose();
    _amountController.dispose();
    _remainingController.dispose();
    super.dispose();
  }

  void _saveCollection() async {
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
      final remaining = _remainingController.text.trim().isNotEmpty
          ? AppFormatters.parseDouble(_remainingController.text)
          : null;

      final saved = await context.read<CollectionsCubit>().saveCollection(
        farmId: farmId,
        traderName: _traderNameController.text.trim(),
        amount: amount,
        remaining: remaining,
        remainingPaymentMethod: _selectedPaymentMethod,
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      // The write failed: the listener already showed the error, so keep the
      // form filled and say nothing about success.
      if (!saved) return;

      // A wallet or InstaPay remaining writes an automatic outgoing, so the
      // outgoings tab must reload or it keeps showing the old list.
      context.read<OutgoingsCubit>().loadOutgoings(farmId);

      _traderNameController.clear();
      _amountController.clear();
      _remainingController.clear();
      setState(() => _selectedPaymentMethod = AppStrings.cashAmount);

      AppNotification.showSuccess(context, AppStrings.collectionAdded);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppCustomAppBar(title: AppStrings.addCollection),
      body: BlocListener<CollectionsCubit, CollectionsState>(
        listener: (context, state) {
          if (state is CollectionsError) {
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
                  label: AppStrings.traderNameLabel,
                  controller: _traderNameController,
                  validator: AppValidators.validateRequired,
                  hint: AppStrings.enterTraderNameHint,
                ),
                const SizedBox(height: AppSizes.p16),
                AppTextField(
                  label: AppStrings.receivedBeforeLoading,
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  validator: AppValidators.validateNumber,
                  hint: AppStrings.enterAmountHint,
                ),
                const SizedBox(height: AppSizes.p16),
                AppTextField(
                  label: AppStrings.remaining,
                  controller: _remainingController,
                  keyboardType: TextInputType.number,
                  hint: AppStrings.enterRemainingHint,
                ),
                const SizedBox(height: AppSizes.p16),
                Text(
                  AppStrings.remainingMethod,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSizes.p8),
                PaymentMethodSelector(
                  selectedMethod: _selectedPaymentMethod,
                  onChanged: (val) {
                    setState(() => _selectedPaymentMethod = val);
                  },
                ),
                const SizedBox(height: AppSizes.p24),
                AppButton(
                  text: AppStrings.save,
                  icon: Icons.save,
                  isLoading: _isLoading,
                  onPressed: _saveCollection,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
