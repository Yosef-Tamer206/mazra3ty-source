import '../../../../core/utils/permissions.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../shared/widgets/app_custom_app_bar.dart';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../domain/entities/trader_entity.dart';
import '../../../../domain/entities/trader_transaction_entity.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_money_text.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/confirmation_dialog.dart';
import '../../../records/cubit/records_cubit.dart';
import '../../cubit/traders_cubit.dart';
import '../../cubit/traders_state.dart';

class TraderDetailsScreen extends StatelessWidget {
  final TraderEntity trader;

  const TraderDetailsScreen({super.key, required this.trader});

  void _confirmDelete(BuildContext context) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: AppStrings.deleteConfirmationTitle,
      message: AppStrings.deleteConfirmationMessage,
      confirmText: AppStrings.delete,
      isDanger: true,
    );

    if (confirm == true && context.mounted) {
      final farmId = trader.farmId;
      final tradersCubit = context.read<TradersCubit>();
      final recordsCubit = context.read<RecordsCubit>();

      await tradersCubit.deleteTrader(trader.id, farmId);
      if (context.mounted) {
        recordsCubit.loadRecords();
        AppNotification.showSuccess(context, AppStrings.operationSuccess);
        Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppCustomAppBar(
        title: AppStrings.traderDetails,
        actions: [
          if (AppPermissions.canModifyRecord(context, trader.createdBy))
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.p12,
              vertical: AppSizes.p8,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _confirmDelete(context),
                borderRadius: BorderRadius.circular(AppSizes.r12),
                child: Container(
                  padding: const EdgeInsets.all(AppSizes.p8),
                  decoration: BoxDecoration(
                    color: AppColors.expenseContainer,
                    borderRadius: BorderRadius.circular(AppSizes.r12),
                    border: Border.all(
                      color: AppColors.expense.withValues(alpha: 0.35),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.expense.withValues(alpha: 0.08),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: AppColors.expense,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: BlocBuilder<TradersCubit, TradersState>(
        builder: (context, state) {
          final c = context.appColors;
          List<TraderTransactionEntity> traderTxList = [];
          if (state is TradersLoaded) {
            traderTxList = state.allTransactions
                .where((t) => t.traderId == trader.id)
                .toList();
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppSizes.p16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  backgroundColor: c.primaryContainer,
                  borderColor: c.border,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trader.name,
                        style: AppTextStyles.titleLarge.copyWith(
                          color: c.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppSizes.p4),
                      if (trader.vehicleNumber.isNotEmpty)
                        Text(
                          AppStrings.vehicleNumberLine.tr(namedArgs: {'num': trader.vehicleNumber}),
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSizes.p16),
                AppButton(
                  text: AppStrings.enterAccounts,
                  icon: Icons.add_card,
                  onPressed: () {
                    Navigator.pushNamed(
                      context,
                      AppRoutes.traderAccounts,
                      arguments: trader,
                    );
                  },
                ),
                const SizedBox(height: AppSizes.p24),
                Text(
                  AppStrings.recordedTransactions,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSizes.p8),
                if (traderTxList.isEmpty)
                  AppCard(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSizes.p16),
                        child: Text(
                          AppStrings.noDataAvailable,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: traderTxList.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: AppSizes.p12),
                    itemBuilder: (context, index) {
                      final tx = traderTxList[index];
                      return AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  AppDateUtils.formatDateTime(tx.createdAt),
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: c.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: AppSizes.p8),
                                Expanded(
                                  child: AppMoneyText(
                                    amount: tx.totalAmount,
                                    color: c.primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSizes.p8),
                            const Divider(),
                            const SizedBox(height: AppSizes.p8),
                            _buildInfoRow(
                              AppStrings.totalCages,
                              AppFormatters.formatNumber(tx.totalCages),
                            ),
                            const SizedBox(height: AppSizes.p4),
                            _buildInfoRow(
                              AppStrings.totalWeight,
                              '${AppFormatters.formatNumber(tx.totalWeight)} كجم',
                            ),
                            const SizedBox(height: AppSizes.p4),
                            _buildInfoRow(
                              AppStrings.cageWeightLabel,
                              '${AppFormatters.formatNumber(tx.cageWeight)} كجم',
                            ),
                            const SizedBox(height: AppSizes.p4),
                            _buildInfoRow(
                              AppStrings.netWeightLabel,
                              '${AppFormatters.formatNumber(tx.netWeight)} كجم',
                            ),
                            const SizedBox(height: AppSizes.p4),
                            _buildMoneyRow(
                              AppStrings.pricePerKgLabel,
                              tx.pricePerKg,
                              unitPrice: true,
                            ),
                            const SizedBox(height: AppSizes.p4),
                            _buildMoneyRow(
                              AppStrings.receivedAmountLabel,
                              tx.receivedAmount,
                            ),
                            const SizedBox(height: AppSizes.p4),
                            _buildMoneyRow(
                              tx.isDueToTrader
                                  ? AppStrings.dueToTraderLabel
                                  : AppStrings.remainingLabel,
                              tx.remainingAmount,
                              color: tx.isDueToTrader
                                  ? c.warning
                                  : c.expense,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(label, style: AppTextStyles.bodyMedium),
        ),
        const SizedBox(width: AppSizes.p8),
        Flexible(
          child: Text(
            value,
            style:
                AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildMoneyRow(
    String label,
    double amount, {
    Color? color,
    bool unitPrice = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTextStyles.bodyMedium.copyWith(color: color)),
        const SizedBox(width: AppSizes.p8),
        Expanded(
          child: AppMoneyText(
            amount: amount,
            color: color,
            unitPrice: unitPrice,
          ),
        ),
      ],
    );
  }
}
