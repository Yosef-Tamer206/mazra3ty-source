import '../../../../core/utils/permissions.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../shared/widgets/app_custom_app_bar.dart';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../data/datasources/remote/supabase_data_source.dart';
import '../../../../domain/entities/collection_entity.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_loading_indicator.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/confirmation_dialog.dart';
import '../../../../shared/widgets/payment_method_selector.dart';
import '../../../home/cubit/farm_cubit.dart';
import '../../../home/cubit/farm_state.dart';
import '../../cubit/collections_cubit.dart';
import '../../cubit/outgoings_cubit.dart';
import '../../cubit/outgoings_state.dart';
import '../../cubit/collections_state.dart';

class CollectionsScreen extends StatefulWidget {
  final VoidCallback? onGoToOutgoings;

  const CollectionsScreen({super.key, this.onGoToOutgoings});

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _isFabVisible = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadCollections();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.hasClients && _scrollController.position.pixels <= 0) {
      if (!_isFabVisible) {
        setState(() => _isFabVisible = true);
      }
    }
  }

  void _loadCollections() {
    final farmState = context.read<FarmCubit>().state;
    if (farmState is FarmLoaded) {
      context.read<CollectionsCubit>().loadCollections(farmState.farm.id);
    } else {
      context.read<CollectionsCubit>().loadCollections();
    }
  }

  void _showEditCollectionDialog(BuildContext context, CollectionEntity item) {
    final formKey = GlobalKey<FormState>();
    final traderController = TextEditingController(text: item.traderName);
    final amountController = TextEditingController(
      text: item.amount.truncate().toString(),
    );
    final remainingController = TextEditingController(
      text: item.remaining.truncate().toString(),
    );
    String selectedPaymentMethod = item.remainingPaymentMethod.isNotEmpty
        ? item.remainingPaymentMethod
        : AppStrings.cashAmount;
    final parentContext = context;
    final c = context.appColors;

    AppDialog.show(
      context: parentContext,
      title: AppStrings.editCollection,
      icon: Icons.edit_rounded,
      iconColor: c.primary,
      content: StatefulBuilder(
        builder: (context, setDialogState) => Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppTextField(
                label: AppStrings.traderNameLabel,
                controller: traderController,
                validator: AppValidators.validateRequired,
              ),
              const SizedBox(height: AppSizes.p12),
              AppTextField(
                label: AppStrings.receivedBeforeLoading,
                controller: amountController,
                keyboardType: TextInputType.number,
                validator: AppValidators.validateNumber,
              ),
              const SizedBox(height: AppSizes.p12),
              AppTextField(
                label: AppStrings.remaining,
                controller: remainingController,
                keyboardType: TextInputType.number,
                validator: AppValidators.validateNumber,
              ),
              const SizedBox(height: AppSizes.p12),
              Text(
                AppStrings.remainingMethod,
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.bold,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: AppSizes.p6),
              PaymentMethodSelector(
                selectedMethod: selectedPaymentMethod,
                onChanged: (val) {
                  setDialogState(() => selectedPaymentMethod = val);
                },
              ),
            ],
          ),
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
              if (!(formKey.currentState?.validate() ?? false)) return;
              final farmState = parentContext.read<FarmCubit>().state;
              final farmId =
                  farmState is FarmLoaded ? farmState.farm.id : item.farmId;
              final collectionsCubit = parentContext.read<CollectionsCubit>();

              final saved = await collectionsCubit.saveCollection(
                id: item.id,
                farmId: farmId,
                traderName: traderController.text.trim(),
                amount: AppFormatters.parseDouble(amountController.text),
                remaining: AppFormatters.parseDouble(
                  remainingController.text,
                ),
                remainingPaymentMethod: selectedPaymentMethod,
              );

              // Keep the dialog open when the write failed so the user can
              // retry instead of being told it worked.
              if (!saved || !parentContext.mounted) return;

              parentContext.read<OutgoingsCubit>().loadOutgoings(farmId);
              Navigator.pop(parentContext);
              AppNotification.showSuccess(
                parentContext,
                AppStrings.collectionUpdated,
              );
            },
          ),
        ),
      ],
    );
  }

  /// The amount of the automatic outgoing this collection created, if any.
  /// The database deletes that line together with the collection, so the
  /// confirmation has to name it before he taps delete.
  Future<double?> _linkedAutoOutgoingAmount(
    BuildContext context,
    CollectionEntity item,
  ) async {
    final state = context.read<OutgoingsCubit>().state;
    if (state is OutgoingsLoaded) {
      for (final outgoing in state.outgoings) {
        if (outgoing.isAutomatic && outgoing.sourceCollectionId == item.id) {
          return outgoing.amount;
        }
      }
      return null;
    }
    // The outgoings list is not loaded yet, so ask the server rather than
    // show a confirmation that leaves the linked line out.
    try {
      final row = await sl<SupabaseDataSource>().getAutoOutgoingFor(item.id);
      if (row == null) return null;
      return (row['amount'] as num?)?.toDouble() ?? 0;
    } catch (_) {
      return null;
    }
  }

  void _confirmDelete(BuildContext context, CollectionEntity item) async {
    final parentContext = context;
    final linkedAmountValue = await _linkedAutoOutgoingAmount(
      parentContext,
      item,
    );
    final linkedAmount = linkedAmountValue == null
        ? ''
        : AppFormatters.formatCurrency(linkedAmountValue);
    final confirm = await ConfirmationDialog.show(
      context: parentContext,
      title: AppStrings.deleteCollectionTitle,
      message: linkedAmountValue == null
          ? AppStrings.deleteCollectionConfirm.tr(
              namedArgs: {'title': item.traderName},
            )
          : '${AppStrings.deleteCollectionWithOutgoingConfirm.tr(namedArgs: {'title': item.traderName})} $linkedAmount',
      confirmText: AppStrings.delete,
      isDanger: true,
    );

    if (confirm == true && parentContext.mounted) {
      final farmState = parentContext.read<FarmCubit>().state;
      final farmId = farmState is FarmLoaded ? farmState.farm.id : item.farmId;
      final deleted = await parentContext
          .read<CollectionsCubit>()
          .deleteCollection(item.id, farmId);
      if (deleted && parentContext.mounted) {
        parentContext.read<OutgoingsCubit>().loadOutgoings(farmId);
        AppNotification.showSuccess(
          parentContext,
          linkedAmountValue == null
              ? AppStrings.collectionDeleted
              : '${AppStrings.collectionDeletedWithOutgoing} $linkedAmount',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppCustomAppBar(
        title: AppStrings.collectionsTitle,
        isRootTab: true,
      ),
      floatingActionButton: AnimatedSlide(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        offset: _isFabVisible ? Offset.zero : const Offset(0, 2),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          opacity: _isFabVisible ? 1.0 : 0.0,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            scale: _isFabVisible ? 1.0 : 0.8,
            child: IgnorePointer(
              ignoring: !_isFabVisible,
              child: !AppPermissions.canEditFarm(context)
                  ? const SizedBox.shrink()
                  : FloatingActionButton.extended(
                heroTag: 'collections_fab',
                onPressed: () async {
                  await Navigator.pushNamed(context, AppRoutes.addCollection);
                  if (mounted) _loadCollections();
                },
                icon: const Icon(Icons.add_rounded),
                label: Text(AppStrings.addCollection),
                backgroundColor: context.appColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ),
      ),
      body: BlocListener<CollectionsCubit, CollectionsState>(
        listener: (context, state) {
          if (state is CollectionsError) {
            AppNotification.showError(context, state.message);
          }
        },
        child: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    return BlocBuilder<CollectionsCubit, CollectionsState>(
      builder: (context, state) {
        if (state is CollectionsLoading) {
          return const Center(child: AppLoadingIndicator());
        }
        if (state is CollectionsError) {
          return AppErrorState(
            message: state.message,
            onRetry: _loadCollections,
          );
        }
        if (state is CollectionsLoaded && state.collections.isEmpty) {
          return Center(
            child: Padding(
              padding: EdgeInsets.all(AppSizes.p16),
              child: AppEmptyState(
                message: AppStrings.noCollections,
                icon: Icons.account_balance_wallet_outlined,
              ),
            ),
          );
        }
        return NotificationListener<UserScrollNotification>(
          onNotification: (notification) {
            if (notification.direction == ScrollDirection.reverse) {
              if (_isFabVisible &&
                  notification.metrics.pixels > 20 &&
                  notification.metrics.maxScrollExtent > 0) {
                setState(() => _isFabVisible = false);
              }
            } else if (notification.direction == ScrollDirection.forward) {
              if (!_isFabVisible) {
                setState(() => _isFabVisible = true);
              }
            }
            return false;
          },
          child: RefreshIndicator(
            onRefresh: () async => _loadCollections(),
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSizes.p16,
                AppSizes.p16,
                AppSizes.p16,
                96.0,
              ),
              child: _buildCollectionsList(context),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTableHeader(BuildContext context) {
    final c = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.p16,
        vertical: AppSizes.p12,
      ),
      decoration: BoxDecoration(
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(AppSizes.r8),
        border: Border.all(color: c.border, width: 0.8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
            AppStrings.traderNameLabel,
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.bold,
              color: c.textPrimary,
            ),
          ),
          ),
          Text(
            AppStrings.receivedBeforeLoading,
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.bold,
              color: c.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCollectionsList(BuildContext context) {
    final c = context.appColors;
    return BlocBuilder<CollectionsCubit, CollectionsState>(
      builder: (context, state) {
        if (state is CollectionsLoaded) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTableHeader(context),
              const SizedBox(height: AppSizes.p12),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: state.collections.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: AppSizes.p12),
                itemBuilder: (context, index) {
                  final item = state.collections[index];
                  final normName = item.traderName.trim().toLowerCase();
                  final remaining = item.remaining != 0.0
                      ? item.remaining
                      : (state.traderRemainingMap[normName] ?? 0.0);

                  return AppCard(
                    padding: const EdgeInsets.all(AppSizes.p12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                item.traderName,
                                style: AppTextStyles.titleMedium.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  AppFormatters.formatCurrency(item.amount),
                                  style: AppTextStyles.titleMedium.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: c.income,
                                  ),
                                ),
                                if (AppPermissions.canModifyRecord(
                                    context, item.createdBy)) ...[
                                  const SizedBox(width: AppSizes.p12),
                                  IconButton(
                                    style: IconButton.styleFrom(
                                      backgroundColor: c.primaryContainer,
                                      foregroundColor: c.primary,
                                      padding: const EdgeInsets.all(AppSizes.p8),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    icon: const Icon(
                                      Icons.edit_rounded,
                                      size: 18,
                                    ),
                                    onPressed: () =>
                                        _showEditCollectionDialog(context, item),
                                  ),
                                  const SizedBox(width: AppSizes.p8),
                                  IconButton(
                                    style: IconButton.styleFrom(
                                      backgroundColor: c.expenseContainer,
                                      foregroundColor: c.expense,
                                      padding: const EdgeInsets.all(AppSizes.p8),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 18,
                                    ),
                                    onPressed: () =>
                                        _confirmDelete(context, item),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                        Divider(height: AppSizes.p16, color: c.divider),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
            child: Text(
                              AppStrings.remainingForTrader.tr(namedArgs: {'name': item.traderName}),
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: c.textSecondary,
                              ),
                            ),
          ),
                            Text(
                              AppFormatters.formatCurrency(remaining),
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: c.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        if (remaining > 0 &&
                            item.remainingPaymentMethod.isNotEmpty) ...[
                          const SizedBox(height: AppSizes.p4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
            child: Text(
                                AppStrings.remainingMethod,
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: c.textSecondary,
                                ),
                              ),
          ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSizes.p8,
                                  vertical: AppSizes.p2,
                                ),
                                decoration: BoxDecoration(
                                  color: c.primaryContainer,
                                  borderRadius: BorderRadius.circular(
                                    AppSizes.r4,
                                  ),
                                ),
                                child: Text(
                                  item.remainingPaymentMethod,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: c.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSizes.p20),
              Container(
                padding: const EdgeInsets.all(AppSizes.p16),
                decoration: BoxDecoration(
                  color: c.primaryContainer,
                  borderRadius: BorderRadius.circular(AppSizes.r12),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
            child: Row(
                      children: [
                        Icon(
                          Icons.account_balance_wallet,
                          color: c.primary,
                        ),
                        const SizedBox(width: AppSizes.p8),
                        Flexible(child: Text(
                          AppStrings.totalReceived,
                          style: AppTextStyles.titleMedium.copyWith(
                            fontWeight: FontWeight.bold,
                            color: c.textPrimary,
                          ),
                        )),
                      ],
                    ),
          ),
                    Text(
                      AppFormatters.formatCurrency(state.totalCollections),
                      style: AppTextStyles.headlineMedium.copyWith(
                        fontWeight: FontWeight.bold,
                        color: c.income,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSizes.p16),
              AppButton(
                text: AppStrings.goToOutgoings,
                icon: Icons.arrow_back,
                onPressed: () {
                  if (widget.onGoToOutgoings != null) {
                    widget.onGoToOutgoings!();
                  }
                },
              ),
            ],
          );
        }

        return const SizedBox.shrink();
      },
    );
  }
}
