import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../../shared/widgets/app_custom_app_bar.dart';
import '../../../../shared/widgets/typewriter_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/validators.dart';
import '../../../../domain/entities/farm_entity.dart';
import '../../../../domain/entities/trader_entity.dart';
import '../../../../shared/widgets/animated_title_text.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_loading_indicator.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/app_stat_card.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/confirmation_dialog.dart';
import '../../../financials/cubit/collections_cubit.dart';
import '../../../financials/cubit/outgoings_cubit.dart';
import '../../../records/cubit/records_cubit.dart';
import '../../../traders/cubit/traders_cubit.dart';
import '../../../traders/cubit/traders_state.dart';
import '../../cubit/farm_cubit.dart';
import '../../cubit/farm_state.dart';
import '../../../notifications/notification_bell.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// One draft lookup per trader. Building the future inside the list item
  /// fired a fresh query on every rebuild, so the label flickered and the home
  /// screen hit the database once per trader each time it repainted.
  final Map<String, Future<Map<String, dynamic>?>> _draftFutures = {};

  Future<Map<String, dynamic>?> _draftFuture(TraderEntity trader) {
    return _draftFutures.putIfAbsent(
      trader.id,
      () => context
          .read<TradersCubit>()
          .loadTraderDraft(trader.farmId, trader.id),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() async {
    _draftFutures.clear();
    final farmCubit = context.read<FarmCubit>();
    await farmCubit.loadFarm(silent: true);
    final state = farmCubit.state;
    if (state is FarmLoaded) {
      if (mounted) {
        context.read<TradersCubit>().loadTraders(state.farm.id, true);
      }
    }
  }

  Widget _errorBox(BuildContext context, String message) {
    final c = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message, style: TextStyle(color: c.expense, fontSize: 13)),
        TextButton.icon(
          onPressed: _loadData,
          icon: Icon(Icons.refresh_rounded, color: c.primary, size: 18),
          label: Text(AppStrings.retry, style: TextStyle(color: c.primary)),
        ),
      ],
    );
  }

  void _showCreateFarmDialog(BuildContext context) {
    final formKey = GlobalKey<FormState>();
    final farmController = TextEditingController();
    final ownerController = TextEditingController();
    final parentContext = context;
    final c = context.appColors;

    AppDialog.show(
      context: parentContext,
      title: AppStrings.createOrSwitchFarm,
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
                final collectionsCubit = parentContext.read<CollectionsCubit>();
                final outgoingsCubit = parentContext.read<OutgoingsCubit>();
                final existing =
                    await farmCubit.findExistingFarm(farmController.text);
                var startNewCycle = false;
                if (existing != null && existing.isOwner) {
                  if (!parentContext.mounted) return;
                  final ok = await ConfirmationDialog.show(
                    context: parentContext,
                    title: AppStrings.cycleConfirmTitle,
                    message: AppStrings.cycleConfirmMsg
                        .replaceAll('{name}', existing.farmName),
                    confirmText: AppStrings.cycleStart,
                    isDanger: false,
                  );
                  if (ok != true) return;
                  startNewCycle = true;
                }
                if (parentContext.mounted) Navigator.pop(parentContext);
                await farmCubit.createOrSwitchFarm(
                      farmName: farmController.text,
                      ownerName: ownerController.text,
                      startNewCycle: startNewCycle,
                    );
                final state = farmCubit.state;
                if (state is FarmLoaded) {
                  // Only now is it true that the farm was created and the new
                  // cycle started, so only now is the success said.
                  if (startNewCycle && parentContext.mounted) {
                    AppNotification.showSuccess(
                        parentContext, AppStrings.cycleStarted);
                  }
                  tradersCubit.loadTraders(state.farm.id);
                  recordsCubit.loadRecords();
                  collectionsCubit.loadCollections(state.farm.id);
                  outgoingsCubit.loadOutgoings(state.farm.id);
                } else if (state is FarmError && parentContext.mounted) {
                  AppNotification.showError(parentContext, state.message);
                }
              }
            },
          ),
        ),
      ],
    );
  }

  void _confirmDeleteFarm(BuildContext context, FarmEntity farmToDelete) async {
    final parentContext = context;
    final confirm = await ConfirmationDialog.show(
      context: parentContext,
      title: AppStrings.deleteFarmConfirmationTitle,
      message: AppStrings.deleteFarmConfirmationMessage,
      confirmText: AppStrings.delete,
      isDanger: true,
    );

    if (confirm == true && parentContext.mounted) {
      final farmCubit = parentContext.read<FarmCubit>();
      final tradersCubit = parentContext.read<TradersCubit>();
      final recordsCubit = parentContext.read<RecordsCubit>();
      final collectionsCubit = parentContext.read<CollectionsCubit>();
      final outgoingsCubit = parentContext.read<OutgoingsCubit>();

      await farmCubit.deleteFarm(farmToDelete.id);

      if (parentContext.mounted) {
        final state = farmCubit.state;
        if (state is FarmLoaded) {
          tradersCubit.loadTraders(state.farm.id);
          recordsCubit.loadRecords();
          collectionsCubit.loadCollections(state.farm.id);
          outgoingsCubit.loadOutgoings(state.farm.id);
          AppNotification.showSuccess(parentContext, AppStrings.deleteFarmSuccess);
        } else if (state is FarmEmpty) {
          AppNotification.showSuccess(parentContext, AppStrings.deleteFarmSuccess);
          Navigator.pushNamedAndRemoveUntil(
            parentContext,
            AppRoutes.farmSetup,
            (route) => false,
          );
        } else if (state is FarmError) {
          // The delete failed: say so instead of leaving the button looking dead.
          AppNotification.showError(parentContext, state.message);
        }
      }
    }
  }

  void _showSwitchFarmDialog(
      BuildContext context, List<FarmEntity> allFarms, String activeFarmId) {
    final parentContext = context;
    final c = context.appColors;
    AppDialog.show(
      context: parentContext,
      title: AppStrings.switchFarm,
      icon: Icons.swap_horiz_rounded,
      iconColor: c.primary,
      content: SizedBox(
        width: double.maxFinite,
        child: ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: allFarms.length,
          separatorBuilder: (context, index) => const Divider(height: AppSizes.p16),
          itemBuilder: (context, index) {
            final farm = allFarms[index];
            final isSelected = farm.id == activeFarmId;
            return Container(
              decoration: BoxDecoration(
                color: isSelected
                    ? c.primaryContainer
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(AppSizes.r12),
              ),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSizes.r12),
                ),
                title: Text(
                  farm.farmName,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    color: isSelected ? c.primary : c.textPrimary,
                  ),
                ),
                subtitle: Text(
                  AppStrings.ownerLine.tr(namedArgs: {'owner': farm.ownerName}),
                  style: AppTextStyles.bodySmall.copyWith(color: c.textSecondary),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSelected)
                      Icon(Icons.check_circle_rounded, color: c.primary),
                    const SizedBox(width: AppSizes.p4),
                    if (farm.isOwner)
                      IconButton(
                        icon: Icon(Icons.delete_outline_rounded, color: c.expense),
                        tooltip: AppStrings.deleteFarm,
                        onPressed: () {
                          Navigator.pop(parentContext);
                          _confirmDeleteFarm(parentContext, farm);
                        },
                      )
                    else if (!farm.isMember)
                      Icon(Icons.visibility_outlined,
                          color: c.textMuted, size: 18),
                  ],
                ),
                onTap: () async {
                  Navigator.pop(parentContext);
                  await parentContext.read<FarmCubit>().switchFarm(farm.id);
                  if (parentContext.mounted) {
                    parentContext.read<TradersCubit>().loadTraders(farm.id);
                    parentContext.read<RecordsCubit>().loadRecords();
                    parentContext.read<CollectionsCubit>().loadCollections(farm.id);
                    parentContext.read<OutgoingsCubit>().loadOutgoings(farm.id);
                  }
                },
              ),
            );
          },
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
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppCustomAppBar(
        title: AppStrings.homeTitle,
        subtitleWidget: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.eco_rounded,
              size: 14,
              color: Colors.white70,
            ),
            const SizedBox(width: 4),
            TypewriterText(AppStrings.welcomeToMazra3ty),
          ],
        ),
        isRootTab: true,
        actions: const [NotificationBell()],
      ),
      body: BlocBuilder<FarmCubit, FarmState>(
        builder: (context, farmState) {
          if (farmState is FarmEmpty) {
            return RefreshIndicator(
              onRefresh: () async {
                _loadData();
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSizes.p16),
                child: _buildNoFarmState(context, farmState.allFarms),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              _loadData();
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSizes.p16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeaderSection(context),
                  const SizedBox(height: AppSizes.p16),
                  _buildStatCardsSection(context),
                  const SizedBox(height: AppSizes.p24),
                  _buildTradersSectionHeader(context),
                  const SizedBox(height: AppSizes.p8),
                  _buildTradersListOrEmpty(context),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildNoFarmState(BuildContext context, List<FarmEntity> allFarms) {
    final c = context.appColors;
    return Column(
      children: [
        const SizedBox(height: AppSizes.p32),
        AppEmptyState(
          message: '${AppStrings.notInFarmTitle}\n${AppStrings.notInFarmBody}',
          icon: AppIcons.farmIcon,
        ),
        const SizedBox(height: AppSizes.p16),
        Center(
          child: SizedBox(
            width: 240,
            child: AppButton(
              text: AppStrings.createOrSwitchFarm,
              icon: AppIcons.farmIcon,
              onPressed: () => _showCreateFarmDialog(context),
            ),
          ),
        ),
        if (allFarms.isNotEmpty) ...[
          const SizedBox(height: AppSizes.p12),
          Center(
            child: TextButton.icon(
              onPressed: () => _showSwitchFarmDialog(context, allFarms, ''),
              icon: Icon(Icons.visibility_outlined, color: c.primary),
              label: Text(
                AppStrings.viewOnlyFarm,
                style: TextStyle(color: c.primary),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHeaderSection(BuildContext context) {
    final c = context.appColors;
    return BlocBuilder<FarmCubit, FarmState>(
      builder: (context, state) {
        String farmName = '';
        String ownerName = '';
        String activeFarmId = '';
        List<FarmEntity> allFarms = [];
        final loaded = state is FarmLoaded;

        if (state is FarmLoaded) {
          farmName = state.farm.farmName;
          ownerName = state.farm.ownerName;
          activeFarmId = state.farm.id;
          allFarms = state.allFarms;
        }

        return AppCard(
          backgroundColor: c.primaryContainer,
          borderColor: c.border,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSizes.p12),
                decoration: BoxDecoration(
                  color: c.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  AppIcons.farmIcon,
                  color: c.textOnPrimary,
                  size: AppSizes.iconLg,
                ),
              ),
              const SizedBox(width: AppSizes.p16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (state is FarmError)
                      _errorBox(context, state.message)
                    else if (!loaded) ...[
                      _skeletonBar(context, width: 150, height: 20),
                      const SizedBox(height: AppSizes.p8),
                      _skeletonBar(context, width: 110, height: 12),
                    ] else ...[
                      AnimatedTitleText(
                        farmName,
                        key: ValueKey(farmName),
                        style: AppTextStyles.titleLarge.copyWith(
                          color: c.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppSizes.p4),
                      Text(
                        AppStrings.ownerLine.tr(namedArgs: {'owner': ownerName}),
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.add_circle_outline_rounded, color: c.primary),
                tooltip: AppStrings.createFarm,
                onPressed: () => _showCreateFarmDialog(context),
              ),
              IconButton(
                icon: Icon(Icons.swap_horiz, color: c.primary),
                tooltip: AppStrings.switchFarm,
                onPressed: () =>
                    _showSwitchFarmDialog(context, allFarms, activeFarmId),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatCardsSection(BuildContext context) {
    final c = context.appColors;
    return BlocBuilder<TradersCubit, TradersState>(
      builder: (context, state) {
        int tradersCount = 0;
        double totalCalculated = 0.0;
        double totalReceived = 0.0;
        double totalRemaining = 0.0;
        double totalDue = 0.0;
        double totalNetWeight = 0.0;

        if (state is TradersLoaded) {
          tradersCount = state.traders.length;
          totalCalculated = state.totalCalculatedAmount;
          totalReceived = state.totalReceivedAmount;
          totalRemaining = state.totalRemainingAmount;
          totalDue = state.totalDueAmount;
          totalNetWeight = state.totalNetWeight;
        }

        return Column(
          children: [
            AppStatCard(
              title: AppStrings.totalNetWeight,
              value: AppFormatters.formatWeight(totalNetWeight),
              icon: Icons.scale_outlined,
              iconColor: c.primary,
            ),
            const SizedBox(height: AppSizes.p12),
            _responsiveStatPair(
              context,
              AppStatCard(
                title: AppStrings.tradersCount,
                value: AppFormatters.formatNumber(tradersCount),
                icon: Icons.people_outline,
                iconColor: c.primary,
              ),
              AppStatCard(
                title: AppStrings.totalCalculatedAmount,
                value: AppFormatters.formatCurrency(totalCalculated),
                icon: Icons.account_balance_wallet_outlined,
                iconColor: c.info,
              ),
            ),
            const SizedBox(height: AppSizes.p12),
            _responsiveStatPair(
              context,
              AppStatCard(
                title: AppStrings.totalReceivedAmount,
                value: AppFormatters.formatCurrency(totalReceived),
                icon: Icons.arrow_downward,
                iconColor: c.income,
              ),
              AppStatCard(
                title: AppStrings.totalRemainingAmount,
                value: AppFormatters.formatCurrency(totalRemaining),
                icon: Icons.arrow_upward,
                iconColor: c.expense,
              ),
            ),
            if (totalDue > 0) ...[
              const SizedBox(height: AppSizes.p12),
              AppStatCard(
                title: AppStrings.totalDueAmount,
                value: AppFormatters.formatCurrency(totalDue),
                icon: Icons.assignment_return,
                iconColor: c.warning,
              ),
            ],
          ],
        );
      },
    );
  }

  // Two stat cards side by side leave each card too narrow to read on a
  // 320dp phone, so they stack there and stay side by side on wider screens.
  Widget _responsiveStatPair(
    BuildContext context,
    Widget first,
    Widget second,
  ) {
    if (MediaQuery.sizeOf(context).width < 360) {
      return Column(
        children: [
          first,
          const SizedBox(height: AppSizes.p12),
          second,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: first),
        const SizedBox(width: AppSizes.p12),
        Expanded(child: second),
      ],
    );
  }

  Widget _buildTradersSectionHeader(BuildContext context) {
    final c = context.appColors;
    final farmState = context.watch<FarmCubit>().state;
    final canEdit = farmState is FarmLoaded && farmState.farm.canEdit;
    return BlocBuilder<TradersCubit, TradersState>(
      builder: (context, state) {
        final hasTraders = state is TradersLoaded && state.traders.isNotEmpty;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
            child: Text(
              AppStrings.navTraders,
              style: AppTextStyles.titleMedium.copyWith(
                fontWeight: FontWeight.bold,
                color: c.textPrimary,
              ),
            ),
          ),
            if (hasTraders && canEdit)
              TextButton.icon(
                onPressed: () {
                  Navigator.pushNamed(context, AppRoutes.addTrader);
                },
                icon: Icon(Icons.person_add, color: c.primary),
                label: Text(
                  AppStrings.addTrader,
                  style: TextStyle(color: c.primary),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildTradersListOrEmpty(BuildContext context) {
    final c = context.appColors;
    final farmState = context.watch<FarmCubit>().state;
    final canEdit = farmState is FarmLoaded && farmState.farm.canEdit;
    return BlocBuilder<TradersCubit, TradersState>(
      builder: (context, state) {
        if (state is TradersLoading) {
          return const AppLoadingIndicator();
        }
        if (state is TradersError) {
          return _errorBox(context, state.message);
        }

        if (state is TradersEmpty ||
            (state is TradersLoaded && state.traders.isEmpty)) {
          return Column(
            children: [
              AppEmptyState(
                message: AppStrings.noTradersAvailable,
                icon: Icons.person_off_outlined,
              ),
              if (canEdit) ...[
                const SizedBox(height: AppSizes.p16),
                Center(
                  child: SizedBox(
                    width: 200,
                    child: AppButton(
                      text: AppStrings.addTrader,
                      icon: Icons.person_add,
                      onPressed: () {
                        Navigator.pushNamed(context, AppRoutes.addTrader);
                      },
                    ),
                  ),
                ),
              ],
            ],
          );
        }

        if (state is TradersLoaded) {
          final sortedTraders = List<TraderEntity>.from(state.traders)
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: sortedTraders.length,
            separatorBuilder: (context, index) =>
                const SizedBox(height: AppSizes.p12),
            itemBuilder: (context, index) {
              final trader = sortedTraders[index];
              return AppCard(
                onTap: () {
                  Navigator.pushNamed(
                    context,
                    AppRoutes.traderDetails,
                    arguments: trader,
                  );
                },
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSizes.p8),
                      decoration: BoxDecoration(
                        color: c.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.person,
                        color: c.primary,
                      ),
                    ),
                    const SizedBox(width: AppSizes.p12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            trader.name,
                            style: AppTextStyles.titleMedium.copyWith(
                              fontWeight: FontWeight.bold,
                              color: c.textPrimary,
                            ),
                          ),
                          if (trader.vehicleNumber.isNotEmpty) ...[
                            const SizedBox(height: AppSizes.p4),
                            Text(
                              AppStrings.vehicleNumberLine.tr(namedArgs: {'num': trader.vehicleNumber}),
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (canEdit)
                      FutureBuilder<Map<String, dynamic>?>(
                        future: _draftFuture(trader),
                        builder: (context, snap) {
                          final hasDraft =
                              snap.hasData && snap.data != null;
                          return TextButton.icon(
                            onPressed: () async {
                              await Navigator.pushNamed(
                                context,
                                AppRoutes.traderAccounts,
                                arguments: trader,
                              );
                              if (!mounted) return;
                              // The draft may have been saved or cleared there.
                              _draftFutures.remove(trader.id);
                              setState(() {});
                            },
                            icon: hasDraft
                                ? Icon(
                                    Icons.play_circle_outline_rounded,
                                    color: c.warning,
                                    size: 18,
                                  )
                                : const SizedBox.shrink(),
                            label: Text(
                              hasDraft
                                  ? AppStrings.resumeCart
                                  : AppStrings.enterAccounts,
                              style: TextStyle(
                                color: hasDraft ? c.warning : c.primary,
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              );
            },
          );
        }

        return const SizedBox.shrink();
      },
    );
  }

  /// Neutral grey bar shown while the farm is still loading, so no placeholder
  /// name ever flashes on screen.
  Widget _skeletonBar(
    BuildContext context, {
    required double width,
    required double height,
  }) {
    final c = context.appColors;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: c.border.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(height / 2),
      ),
    );
  }
}
