import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/history_pdf_generator.dart';
import '../../../../domain/entities/activity_record_entity.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_custom_app_bar.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_loading_indicator.dart';
import '../../../../shared/widgets/app_money_text.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/confirmation_dialog.dart';
import '../../../../shared/widgets/edited_badge.dart';
import '../../../auth/cubit/auth_cubit.dart';
import '../../../auth/cubit/auth_state.dart';
import '../../../financials/cubit/collections_cubit.dart';
import '../../../financials/cubit/collections_state.dart';
import '../../../financials/cubit/outgoings_cubit.dart';
import '../../../financials/cubit/outgoings_state.dart';
import '../../../home/cubit/farm_cubit.dart';
import '../../../home/cubit/farm_state.dart';
import '../../cubit/records_cubit.dart';
import '../../cubit/records_state.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  bool _isExportingPdf = false;
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    _refreshAll();
  }

  String? get _activeFarmId {
    final farmState = context.read<FarmCubit>().state;
    return farmState is FarmLoaded ? farmState.farm.id : null;
  }

  Future<void> _refreshAll() async {
    final farmId = _activeFarmId;
    await context.read<RecordsCubit>().loadRecords(farmId);
    if (!mounted) return;
    await context.read<CollectionsCubit>().loadCollections(farmId);
    if (!mounted) return;
    await context.read<OutgoingsCubit>().loadOutgoings(farmId);
  }

  Future<void> _shareHistoryAsPdf(
    List<ActivityRecordEntity> records, {
    bool mineOnly = false,
  }) async {
    final farmState = context.read<FarmCubit>().state;
    if (farmState is! FarmLoaded) return;

    var list = records;
    if (mineOnly) {
      final authState = context.read<AuthCubit>().state;
      final myId = authState is AuthAuthenticated ? authState.user.id : '';
      list = records.where((r) => r.createdBy == myId).toList();
      if (list.isEmpty) {
        AppNotification.showInfo(context, AppStrings.noDataAvailable);
        return;
      }
    }

    setState(() => _isExportingPdf = true);
    AppNotification.showInfo(context, AppStrings.generatingPdf);

    try {
      await HistoryPdfGenerator.generateAndShare(
        farm: farmState.farm,
        records: list,
      );
      if (mounted) {
        AppNotification.showSuccess(context, AppStrings.pdfGeneratedSuccess);
      }
    } catch (_) {
      if (mounted) {
        AppNotification.showError(context, AppStrings.pdfGenerationError);
      }
    } finally {
      if (mounted) {
        setState(() => _isExportingPdf = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<FarmCubit, FarmState>(
      listener: (context, farmState) {
        if (farmState is FarmLoaded) {
          _refreshAll();
        }
      },
      child: BlocBuilder<RecordsCubit, RecordsState>(
        builder: (context, state) {
          final List<ActivityRecordEntity> currentRecords = state is RecordsLoaded
              ? state.records.where((record) {
                  if (record.operationType == OperationType.dailySettlement) {
                    return false; // saved days live in the collections/outgoings log tab
                  }
                  return record.operationType == OperationType.enterAccounts ||
                      (record.transactionSnapshot != null &&
                          (record.transactionSnapshot!.containsKey('totalAmount') ||
                              record.transactionSnapshot!.containsKey('totalCollections')));
                }).toList()
              : [];

          final farmState = context.watch<FarmCubit>().state;
          final farm = farmState is FarmLoaded ? farmState.farm : null;

          return Scaffold(
            appBar: AppCustomAppBar(
              title: AppStrings.navHistory,
              isRootTab: true,
              actions: [
                _isExportingPdf
                    ? const Padding(
                        padding: EdgeInsets.all(AppSizes.p12),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                      )
                    : PopupMenuButton<String>(
                        icon: const Icon(
                          Icons.picture_as_pdf_outlined,
                          color: Colors.white,
                        ),
                        tooltip: AppStrings.shareHistoryPdf,
                        enabled: currentRecords.isNotEmpty,
                        onSelected: (value) {
                          if (value == 'all') {
                            _shareHistoryAsPdf(currentRecords);
                          } else {
                            _shareHistoryAsPdf(currentRecords, mineOnly: true);
                          }
                        },
                        itemBuilder: (context) => [
                          if (farm?.isOwner ?? false)
                            PopupMenuItem(
                              value: 'all',
                              child: Text(AppStrings.shareHistoryPdf),
                            ),
                          PopupMenuItem(
                            value: 'mine',
                            child: Text(AppStrings.shareMyOperations),
                          ),
                        ],
                      ),
              ],
            ),
            body: Column(
              children: [
                _buildTabToggle(context),
                Expanded(
                  child: _selectedTab == 0
                      ? _buildTraderRecordsTab(context, state, currentRecords, farm)
                      : _buildSavedDaysTab(context, state, farm),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTabToggle(BuildContext context) {
    final c = context.appColors;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSizes.p16,
        AppSizes.p12,
        AppSizes.p16,
        AppSizes.p4,
      ),
      padding: const EdgeInsets.all(AppSizes.p4),
      decoration: BoxDecoration(
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(AppSizes.r12),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          _tabButton(context, 0, AppStrings.traderRecords),
          _tabButton(context, 1, AppStrings.financialRecords),
        ],
      ),
    );
  }

  Widget _tabButton(BuildContext context, int index, String label) {
    final c = context.appColors;
    final selected = _selectedTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedTab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: AppSizes.p10),
          decoration: BoxDecoration(
            color: selected ? c.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(AppSizes.r8),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: AppTextStyles.titleMedium.copyWith(
              color: selected ? c.textOnPrimary : c.textSecondary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTraderRecordsTab(
    BuildContext context,
    RecordsState state,
    List<ActivityRecordEntity> currentRecords,
    dynamic farm,
  ) {
    if (state is RecordsLoading) {
      return const AppLoadingIndicator();
    }

    if (state is RecordsError) {
      return AppErrorState(
        message: state.message,
        onRetry: _refreshAll,
      );
    }

    if (state is RecordsEmpty || currentRecords.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refreshAll,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            AppEmptyState(
              message: AppStrings.noDataAvailable,
              icon: Icons.history_outlined,
            ),
          ],
        ),
      );
    }

    final farmName = farm?.farmName ?? AppStrings.defaultFarmName;
    final c = context.appColors;

    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSizes.p16),
        children: [
          Container(
            margin: const EdgeInsets.only(
              top: AppSizes.p8,
              bottom: AppSizes.p12,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.p16,
              vertical: AppSizes.p10,
            ),
            decoration: BoxDecoration(
              color: c.primaryContainer,
              borderRadius: BorderRadius.circular(AppSizes.r8),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Icon(
                  AppIcons.farmIcon,
                  color: c.primary,
                ),
                const SizedBox(width: AppSizes.p8),
                Text(
                  '${AppStrings.farmLabel}: $farmName',
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: c.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: currentRecords.length,
            separatorBuilder: (context, index) =>
                const SizedBox(height: AppSizes.p12),
            itemBuilder: (context, index) {
              final record = currentRecords[index];
              final isPositive = record.financialImpact >= 0;
              final isEdited = record.isEdited ||
                  (record.transactionSnapshot?['isEdited'] as bool? ?? false);

              final snap = record.transactionSnapshot;
              final double totalAmount =
                  (snap?['totalAmount'] as num?)?.toDouble() ??
                      record.financialImpact;
              final double receivedAmount =
                  (snap?['receivedAmount'] as num?)?.toDouble() ?? 0.0;
              final balance = snap != null && snap.containsKey('totalAmount')
                  ? AppFormatters.calculateBalanceStatus(
                      totalAmount, receivedAmount)
                  : null;
              final bool isSettled = balance?.isSettled ?? false;

              return AppCard(
                onTap: () {
                  Navigator.pushNamed(
                    context,
                    AppRoutes.historyDetails,
                    arguments: record,
                  );
                },
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSizes.p8),
                      decoration: BoxDecoration(
                        color: record.operationType == OperationType.dailySettlement
                            ? c.primaryContainer
                            : (isPositive ? c.income : c.expense)
                                .withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        record.operationType == OperationType.dailySettlement
                            ? Icons.assignment_outlined
                            : (isPositive
                                ? Icons.arrow_upward_rounded
                                : Icons.arrow_downward_rounded),
                        color: record.operationType == OperationType.dailySettlement
                            ? c.primary
                            : (isPositive ? c.income : c.expense),
                      ),
                    ),
                    const SizedBox(width: AppSizes.p12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            record.title,
                            style: AppTextStyles.titleMedium.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: AppSizes.p4),
                          Text(
                            AppDateUtils.formatDateTime(record.createdAt),
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: c.textSecondary,
                            ),
                          ),
                          if (record.createdByName.isNotEmpty) ...[
                            const SizedBox(height: AppSizes.p2),
                            Text(
                              '${AppStrings.addedBy}: ${record.createdByName}',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: c.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          children: [
                            if (isSettled) ...[
                              const SizedBox(width: AppSizes.p8),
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
                                  border: Border.all(
                                    color: c.income,
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  AppStrings.settledBadge,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: c.income,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                            if (isEdited) ...[
                              const SizedBox(width: AppSizes.p8),
                              EditedBadge(),
                            ],
                          ],
                        ),
                        if (record.financialImpact != 0) ...[
                          const SizedBox(width: AppSizes.p8),
                          Flexible(
                            child: AppMoneyText(
                              amount: record.financialImpact,
                              prefix: isPositive ? '+' : '',
                              color: isPositive ? c.income : c.expense,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: AppSizes.p16),
        ],
      ),
    );
  }

  Widget _buildSavedDaysTab(BuildContext context, RecordsState state, dynamic farm) {
    final c = context.appColors;
    if (state is RecordsError) {
      return AppErrorState(message: state.message, onRetry: _refreshAll);
    }
    if (state is RecordsLoading) {
      return const AppLoadingIndicator();
    }
    final days = state is RecordsLoaded
        ? (state.records
              .where((r) => r.operationType == OperationType.dailySettlement)
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt)))
        : <ActivityRecordEntity>[];
    if (days.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refreshAll,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            AppEmptyState(
              message: AppStrings.noSavedDays,
              icon: Icons.event_note_outlined,
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSizes.p16),
        itemCount: days.length,
        separatorBuilder: (context, index) => const SizedBox(height: AppSizes.p12),
        itemBuilder: (context, index) {
          final rec = days[index];
          final snap = rec.transactionSnapshot ?? const <String, dynamic>{};
          final cols = (snap['collections'] as List?) ?? const [];
          final outs = (snap['outgoings'] as List?) ?? const [];
          final totalCol = (snap['totalCollections'] as num?)?.toDouble() ?? 0.0;
          final totalOut = (snap['totalOutgoings'] as num?)?.toDouble() ?? 0.0;
          final net = (snap['netBalance'] as num?)?.toDouble() ?? (totalCol - totalOut);
          Widget line(IconData icon, Color color, String label, double amount, int n) {
            return Padding(
              padding: const EdgeInsets.only(top: AppSizes.p4),
              child: Row(
                children: [
                  Icon(icon, size: 18, color: color),
                  const SizedBox(width: AppSizes.p8),
                  Flexible(
                    child: Text(
                      '$label  (${AppStrings.opsCount.replaceAll('{n}', '$n')})',
                      style: AppTextStyles.bodyMedium.copyWith(color: c.textSecondary),
                    ),
                  ),
                  const SizedBox(width: AppSizes.p8),
                  Flexible(
                    child: AppMoneyText(amount: amount, color: color),
                  ),
                ],
              ),
            );
          }
          return AppCard(
            onTap: () => Navigator.pushNamed(
              context,
              AppRoutes.historyDetails,
              arguments: rec,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.event_note_rounded, color: c.primary),
                    const SizedBox(width: AppSizes.p8),
                    Expanded(
                      child: Text(
                        AppDateUtils.formatDateTime(rec.createdAt),
                        style: AppTextStyles.titleMedium.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (rec.isEdited) EditedBadge(),
                  ],
                ),
                line(Icons.arrow_downward_rounded, c.income, AppStrings.dayCollections, totalCol, cols.length),
                line(Icons.arrow_upward_rounded, c.expense, AppStrings.dayOutgoings, totalOut, outs.length),
                const Divider(height: AppSizes.p16),
                Row(
                  children: [
                    Flexible(
                      child: Text(AppStrings.dayNet,
                          style: AppTextStyles.titleMedium.copyWith(fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: AppSizes.p8),
                    Flexible(
                      child: AppMoneyText(amount: net, color: net >= 0 ? c.income : c.expense),
                    ),
                  ],
                ),
                if (rec.createdByName.isNotEmpty)
                  Text(
                    '${AppStrings.addedBy}: ${rec.createdByName}',
                    style: AppTextStyles.bodySmall.copyWith(color: c.textMuted),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFinancialTab(BuildContext context, dynamic farm) {
    final c = context.appColors;
    final authState = context.watch<AuthCubit>().state;
    final myId = authState is AuthAuthenticated ? authState.user.id : '';
    final isOwner = farm?.isOwner ?? false;

    return BlocBuilder<CollectionsCubit, CollectionsState>(
      builder: (context, colState) {
        return BlocBuilder<OutgoingsCubit, OutgoingsState>(
          builder: (context, outState) {
            if (colState is CollectionsLoading || outState is OutgoingsLoading) {
              return const AppLoadingIndicator();
            }

            final collections =
                colState is CollectionsLoaded ? colState.collections : [];
            final outgoings =
                outState is OutgoingsLoaded ? outState.outgoings : [];

            final items = <_FinItem>[
              for (final col in collections)
                _FinItem(
                  id: col.id,
                  isCollection: true,
                  title: col.traderName,
                  amount: col.amount + col.remaining,
                  date: col.createdAt,
                  createdBy: col.createdBy,
                  createdByName: col.createdByName,
                  subtitle: col.remainingPaymentMethod,
                ),
              for (final out in outgoings)
                _FinItem(
                  id: out.id,
                  isCollection: false,
                  title: out.title,
                  amount: out.amount,
                  date: out.createdAt,
                  createdBy: out.createdBy,
                  createdByName: out.createdByName,
                  subtitle: out.notes,
                ),
            ]..sort((a, b) => b.date.compareTo(a.date));

            if (items.isEmpty) {
              return RefreshIndicator(
                onRefresh: _refreshAll,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 120),
                    AppEmptyState(
                      message: AppStrings.noDataAvailable,
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                  ],
                ),
              );
            }

            return RefreshIndicator(
              onRefresh: _refreshAll,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSizes.p16),
                itemCount: items.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: AppSizes.p12),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final canDelete =
                      isOwner || (item.createdBy.isNotEmpty && item.createdBy == myId);
                  return AppCard(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(AppSizes.p8),
                          decoration: BoxDecoration(
                            color: (item.isCollection ? c.income : c.expense)
                                .withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            item.isCollection
                                ? Icons.arrow_downward_rounded
                                : Icons.arrow_upward_rounded,
                            color: item.isCollection ? c.income : c.expense,
                          ),
                        ),
                        const SizedBox(width: AppSizes.p12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: AppTextStyles.titleMedium.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: AppSizes.p4),
                              Text(
                                AppDateUtils.formatDateTime(item.date),
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: c.textSecondary,
                                ),
                              ),
                              if (item.subtitle.isNotEmpty)
                                Text(
                                  item.subtitle,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: c.textMuted,
                                  ),
                                ),
                              if (item.createdByName.isNotEmpty)
                                Text(
                                  '${AppStrings.addedBy}: ${item.createdByName}',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: c.textMuted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            AppMoneyText(
                              amount: item.amount,
                              color: item.isCollection ? c.income : c.expense,
                            ),
                            if (canDelete)
                              IconButton(
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  color: c.expense,
                                  size: 20,
                                ),
                                onPressed: () => _deleteFinItem(context, item),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _deleteFinItem(BuildContext context, _FinItem item) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: AppStrings.deleteConfirmationTitle,
      message: item.title,
      confirmText: AppStrings.delete,
      isDanger: true,
    );
    if (confirm != true || !mounted) return;
    final farmId = _activeFarmId ?? '';
    if (item.isCollection) {
      await context.read<CollectionsCubit>().deleteCollection(item.id, farmId);
    } else {
      await context.read<OutgoingsCubit>().deleteOutgoing(item.id, farmId);
    }
  }
}

class _FinItem {
  final String id;
  final bool isCollection;
  final String title;
  final double amount;
  final DateTime date;
  final String createdBy;
  final String createdByName;
  final String subtitle;

  const _FinItem({
    required this.id,
    required this.isCollection,
    required this.title,
    required this.amount,
    required this.date,
    required this.createdBy,
    required this.createdByName,
    required this.subtitle,
  });
}
