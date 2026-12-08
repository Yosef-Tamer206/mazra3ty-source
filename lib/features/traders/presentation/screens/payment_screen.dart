import 'package:flutter/material.dart';
import '../../../../shared/widgets/app_custom_app_bar.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../domain/entities/trader_entity.dart';
import '../../../../domain/entities/trader_transaction_entity.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_money_text.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../domain/repositories/farm_repository.dart';
import '../../../records/cubit/records_cubit.dart';
import '../../cubit/traders_cubit.dart';
import '../../cubit/traders_state.dart';

class PaymentScreen extends StatefulWidget {
  final TraderEntity trader;
  final String? vehicleNumber;
  final List<TraderAccountEntryEntity> entries;
  final int totalCages;
  final double totalWeight;
  final double cageWeight;
  final double netCageWeight;
  final double netWeight;
  final double pricePerKg;
  final double totalAmount;
  final TraderTransactionEntity? existingTransaction;
  final bool isNewTraderFirstTransaction;
  final bool isExistingTraderNewTransaction;
  final bool isEditingExistingTransaction;
  final String? previousRecordId;

  const PaymentScreen({
    super.key,
    required this.trader,
    this.vehicleNumber,
    required this.entries,
    required this.totalCages,
    required this.totalWeight,
    required this.cageWeight,
    required this.netCageWeight,
    required this.netWeight,
    required this.pricePerKg,
    required this.totalAmount,
    this.existingTransaction,
    this.isNewTraderFirstTransaction = false,
    this.isExistingTraderNewTransaction = false,
    this.isEditingExistingTransaction = false,
    this.previousRecordId,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _cashController;
  late TextEditingController _walletController;
  late TextEditingController _instapayController;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTransaction;
    if (existing != null) {
      if (existing.cashAmount > 0 ||
          existing.walletAmount > 0 ||
          existing.instapayAmount > 0) {
        _cashController = TextEditingController(
          text: existing.cashAmount > 0
              ? existing.cashAmount.truncate().toString()
              : '',
        );
        _walletController = TextEditingController(
          text: existing.walletAmount > 0
              ? existing.walletAmount.truncate().toString()
              : '',
        );
        _instapayController = TextEditingController(
          text: existing.instapayAmount > 0
              ? existing.instapayAmount.truncate().toString()
              : '',
        );
      } else if (existing.receivedAmount > 0) {
        _cashController = TextEditingController(
          text: existing.receivedAmount.truncate().toString(),
        );
        _walletController = TextEditingController(text: '');
        _instapayController = TextEditingController(text: '');
      } else {
        _cashController = TextEditingController(text: '');
        _walletController = TextEditingController(text: '');
        _instapayController = TextEditingController(text: '');
      }
    } else {
      _cashController = TextEditingController(text: '');
      _walletController = TextEditingController(text: '');
      _instapayController = TextEditingController(text: '');
    }

    _cashController.addListener(_onAmountsChanged);
    _walletController.addListener(_onAmountsChanged);
    _instapayController.addListener(_onAmountsChanged);
  }

  @override
  void dispose() {
    _cashController.dispose();
    _walletController.dispose();
    _instapayController.dispose();
    super.dispose();
  }

  void _onAmountsChanged() {
    setState(() {});
  }

  double get _cash =>
      AppFormatters.parseDouble(_cashController.text).truncateToDouble();
  double get _wallet =>
      AppFormatters.parseDouble(_walletController.text).truncateToDouble();
  double get _instapay =>
      AppFormatters.parseDouble(_instapayController.text).truncateToDouble();
  double get _receivedAmount => _cash + _wallet + _instapay;

  String? _validateComponent(String? val) {
    if (val == null || val.trim().isEmpty) return null;
    final n = AppFormatters.parseDouble(val);
    if (n < 0) {
      return AppStrings.invalidNumber;
    }
    return null;
  }

  void _saveTransaction() async {
    final hasAnyInput = _cashController.text.trim().isNotEmpty ||
        _walletController.text.trim().isNotEmpty ||
        _instapayController.text.trim().isNotEmpty;

    if (!hasAnyInput) {
      AppNotification.showError(context, AppStrings.enterOnePaymentMethod);
      return;
    }

    if (_formKey.currentState?.validate() ?? false) {
      final activeFarm = await sl<FarmRepository>().getActiveFarm();
      final farmId = activeFarm?.id ?? '';
      final farmName = activeFarm?.farmName ?? '';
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
      final now = DateTime.now();
      final finalVehicleNumber = (widget.vehicleNumber != null &&
              widget.vehicleNumber!.trim().isNotEmpty)
          ? widget.vehicleNumber!.trim()
          : widget.trader.vehicleNumber;

      final isEditMode = widget.isEditingExistingTransaction ||
          widget.existingTransaction != null;
      final txId = widget.existingTransaction?.id ??
          widget.previousRecordId ??
          newId();

      final balance = AppFormatters.calculateBalanceStatus(
        widget.totalAmount,
        _receivedAmount,
      );

      final transaction = TraderTransactionEntity(
        id: txId,
        traderId: widget.trader.id,
        farmId: farmId,
        vehicleNumber: finalVehicleNumber,
        entries: widget.entries,
        totalCages: widget.totalCages,
        totalWeight: widget.totalWeight,
        cageWeight: widget.cageWeight,
        netCageWeight: widget.netCageWeight,
        netWeight: widget.netWeight,
        pricePerKg: widget.pricePerKg,
        totalAmount: balance.normTotal,
        receivedAmount: balance.normReceived,
        remainingAmount: balance.remainingAmount,
        isDueToTrader: balance.isDueToTrader,
        cashAmount: _cash,
        walletAmount: _wallet,
        instapayAmount: _instapay,
        createdAt: widget.existingTransaction?.createdAt ?? now,
        updatedAt: now,
      );

      if (mounted) {
        final tradersCubit = context.read<TradersCubit>();
        final recordsCubit = context.read<RecordsCubit>();

        await tradersCubit.saveTransaction(
          transaction,
          farmId: farmId,
          farmName: farmName,
          isEdit: isEditMode,
          previousRecordId:
              widget.previousRecordId ?? widget.existingTransaction?.id,
          traderName: widget.trader.name,
        );

        await recordsCubit.loadRecords();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final balance = AppFormatters.calculateBalanceStatus(
      widget.totalAmount,
      _receivedAmount,
    );

    return Scaffold(
      appBar: AppCustomAppBar(
        title: AppStrings.paymentTitle,
      ),
      body: BlocListener<TradersCubit, TradersState>(
        listener: (context, state) {
          if (state is TradersLoaded) {
            AppNotification.showSuccess(context, AppStrings.operationSuccess);
            Navigator.of(context).popUntil(
              (route) =>
                  route.settings.name == AppRoutes.historyDetails ||
                  route.isFirst,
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
                          amount: widget.totalAmount,
                          color: c.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSizes.p16),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.receivedAmountLabel,
                        style: AppTextStyles.titleMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSizes.p12),
                      AppTextField(
                        label: AppStrings.cashAmount,
                        controller: _cashController,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        validator: _validateComponent,
                      ),
                      const SizedBox(height: AppSizes.p12),
                      AppTextField(
                        label: AppStrings.walletAmount,
                        controller: _walletController,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        validator: _validateComponent,
                      ),
                      const SizedBox(height: AppSizes.p12),
                      AppTextField(
                        label: AppStrings.instapayAmount,
                        controller: _instapayController,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        validator: _validateComponent,
                      ),
                      const SizedBox(height: AppSizes.p12),
                      Divider(color: c.divider),
                      const SizedBox(height: AppSizes.p8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppStrings.totalReceived,
                            style: AppTextStyles.bodyMedium.copyWith(
                              fontWeight: FontWeight.bold,
                              color: c.textSecondary,
                            ),
                          ),
                          const SizedBox(width: AppSizes.p8),
                          Expanded(
                            child: AppMoneyText(
                              amount: _receivedAmount,
                              color: c.income,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSizes.p16),
                AppCard(
                  backgroundColor: balance.isSettled
                      ? c.primaryContainer
                      : (balance.isDueToTrader
                          ? c.warningContainer
                          : c.surface),
                  borderColor: balance.isSettled
                      ? c.border
                      : (balance.isDueToTrader ? c.warning : c.border),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        balance.isSettled
                            ? AppStrings.accountStatus
                            : (balance.isDueToTrader
                                ? AppStrings.dueToTraderLabel
                                : AppStrings.remainingLabel),
                        style: AppTextStyles.titleMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: balance.isSettled
                              ? c.textPrimary
                              : (balance.isDueToTrader
                                  ? c.warning
                                  : c.textPrimary),
                        ),
                      ),
                      if (balance.isSettled)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSizes.p12,
                            vertical: AppSizes.p4,
                          ),
                          decoration: BoxDecoration(
                            color: c.primaryContainer,
                            borderRadius: BorderRadius.circular(AppSizes.r8),
                            border: Border.all(color: c.income, width: 0.8),
                          ),
                          child: Text(
                            AppStrings.settledBadge,
                            style: AppTextStyles.titleMedium.copyWith(
                              fontWeight: FontWeight.bold,
                              color: c.income,
                            ),
                          ),
                        )
                      else ...[
                        const SizedBox(width: AppSizes.p8),
                        Expanded(
                          child: AppMoneyText(
                            amount: balance.remainingAmount,
                            color: balance.isDueToTrader
                                ? c.warning
                                : c.expense,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSizes.p24),
                BlocBuilder<TradersCubit, TradersState>(
                  builder: (context, state) {
                    return AppButton(
                      text: AppStrings.save,
                      icon: Icons.save,
                      isLoading: state is TradersLoading,
                      onPressed: _saveTransaction,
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
