import 'package:flutter/material.dart';

import '../../../../shared/widgets/app_custom_app_bar.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/validators.dart';
import '../../../../domain/entities/trader_entity.dart';
import '../../../../domain/entities/trader_transaction_entity.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_money_text.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/app_text_field.dart';

class CalculationResultScreen extends StatefulWidget {
  final TraderEntity trader;
  final String? vehicleNumber;
  final List<TraderAccountEntryEntity> entries;
  final int totalCages;
  final double totalWeight;
  final TraderTransactionEntity? existingTransaction;
  final bool isNewTraderFirstTransaction;
  final bool isExistingTraderNewTransaction;
  final bool isEditingExistingTransaction;
  final String? previousRecordId;

  const CalculationResultScreen({
    super.key,
    required this.trader,
    this.vehicleNumber,
    required this.entries,
    required this.totalCages,
    required this.totalWeight,
    this.existingTransaction,
    this.isNewTraderFirstTransaction = false,
    this.isExistingTraderNewTransaction = false,
    this.isEditingExistingTransaction = false,
    this.previousRecordId,
  });

  @override
  State<CalculationResultScreen> createState() =>
      _CalculationResultScreenState();
}

class _CalculationResultScreenState extends State<CalculationResultScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _cageWeightController;
  late TextEditingController _pricePerKgController;

  double _cageWeight = 0.0;
  double _pricePerKg = 0.0;

  @override
  void initState() {
    super.initState();
    _cageWeightController = TextEditingController(
      text:
          widget.existingTransaction != null &&
              widget.existingTransaction!.cageWeight > 0
          ? AppFormatters.formatNumber(widget.existingTransaction!.cageWeight)
          : '',
    );
    _pricePerKgController = TextEditingController(
      text:
          widget.existingTransaction != null &&
              widget.existingTransaction!.pricePerKg > 0
          ? AppFormatters.formatNumber(widget.existingTransaction!.pricePerKg)
          : '',
    );

    _cageWeight = AppFormatters.parseDouble(_cageWeightController.text);
    _pricePerKg = AppFormatters.parseDouble(_pricePerKgController.text);

    _cageWeightController.addListener(_onCalculationsChanged);
    _pricePerKgController.addListener(_onCalculationsChanged);
  }

  @override
  void dispose() {
    _cageWeightController.dispose();
    _pricePerKgController.dispose();
    super.dispose();
  }

  void _onCalculationsChanged() {
    setState(() {
      _cageWeight = AppFormatters.parseDouble(_cageWeightController.text);
      _pricePerKg = AppFormatters.parseDouble(_pricePerKgController.text);
    });
  }

  double get _netCageWeight => widget.totalCages * _cageWeight;
  double get _netWeight => widget.totalWeight - _netCageWeight;
  double get _totalAmount => _netWeight * _pricePerKg;

  void _proceedToPayment() {
    if (_formKey.currentState?.validate() ?? false) {
      if (_netWeight < 0) {
        AppNotification.showWarning(
          context,
          AppStrings.cagesWeightExceeds,
        );
        return;
      }

      Navigator.pushNamed(
        context,
        AppRoutes.payment,
        arguments: {
          'trader': widget.trader,
          'vehicleNumber': widget.vehicleNumber,
          'entries': widget.entries,
          'totalCages': widget.totalCages,
          'totalWeight': widget.totalWeight,
          'cageWeight': _cageWeight,
          'netCageWeight': _netCageWeight,
          'netWeight': _netWeight,
          'pricePerKg': _pricePerKg,
          'totalAmount': _totalAmount,
          'existingTransaction': widget.existingTransaction,
          'isNewTraderFirstTransaction': widget.isNewTraderFirstTransaction,
          'isExistingTraderNewTransaction':
              widget.isExistingTraderNewTransaction,
          'isEditingExistingTransaction': widget.isEditingExistingTransaction,
          'previousRecordId': widget.previousRecordId,
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Scaffold(
      appBar: AppCustomAppBar(title: AppStrings.calculationResultTitle),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSizes.p16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                backgroundColor: c.primaryContainer,
                borderColor: c.border,
                child: Column(
                  children: [
                    _buildSummaryRow(
                      context,
                      AppStrings.totalCages,
                      AppFormatters.formatNumber(widget.totalCages),
                    ),
                    const SizedBox(height: AppSizes.p8),
                    _buildSummaryRow(
                      context,
                      AppStrings.totalWeight,
                      '${AppFormatters.formatNumber(widget.totalWeight)} كجم',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSizes.p16),
              AppTextField(
                label: AppStrings.cageWeightLabel,
                controller: _cageWeightController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: AppValidators.validateNumber,
              ),
              const SizedBox(height: AppSizes.p16),
              AppCard(
                backgroundColor: c.surface,
                borderColor: c.border,
                child: Column(
                  children: [
                    _buildSummaryRow(
                      context,
                      AppStrings.netCageWeightLabel,
                      '${AppFormatters.formatNumber(_netCageWeight)} كجم',
                    ),
                    const SizedBox(height: AppSizes.p8),
                    _buildSummaryRow(
                      context,
                      AppStrings.netWeightLabel,
                      '${AppFormatters.formatNumber(_netWeight)} كجم',
                      isBold: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSizes.p16),
              AppTextField(
                label: AppStrings.pricePerKgLabel,
                controller: _pricePerKgController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: AppValidators.validateNumber,
              ),
              const SizedBox(height: AppSizes.p16),
              AppCard(
                backgroundColor: c.primaryContainer,
                borderColor: c.border,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppStrings.totalAmountLabel,
                      style: AppTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.bold,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(width: AppSizes.p8),
                    Expanded(
                      child: AppMoneyText(
                        amount: _totalAmount,
                        color: c.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSizes.p24),
              AppButton(
                text: AppStrings.goToPayment,
                icon: Icons.payment,
                onPressed: _proceedToPayment,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryRow(
    BuildContext context,
    String title,
    String value, {
    bool isBold = false,
    Color? color,
  }) {
    final c = context.appColors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
            child: Text(
          title,
          style: isBold
              ? AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color ?? c.textPrimary,
                )
              : AppTextStyles.bodyLarge.copyWith(
                  color: c.textSecondary,
                ),
        ),
          ),
        Text(
          value,
          style: isBold
              ? AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color ?? c.primary,
                )
              : AppTextStyles.titleSmall.copyWith(
                  fontWeight: FontWeight.w600,
                  color: color ?? c.textPrimary,
                ),
        ),
      ],
    );
  }
}
