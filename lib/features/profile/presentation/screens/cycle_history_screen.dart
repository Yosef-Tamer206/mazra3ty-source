import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/utils/error_messages.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/datasources/remote/supabase_data_source.dart';
import '../../../../domain/entities/farm_cycle.dart';
import '../../../../shared/widgets/app_custom_app_bar.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../financials/cubit/collections_cubit.dart';
import '../../../financials/cubit/outgoings_cubit.dart';
import '../../../home/cubit/farm_cubit.dart';
import '../../../home/cubit/farm_state.dart';
import '../../../records/cubit/records_cubit.dart';
import '../../../traders/cubit/traders_cubit.dart';

String _day(DateTime d) =>
    '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';

String cycleOpLabel(dynamic v) {
  switch (v?.toString()) {
    case 'addTrader':
      return AppStrings.opAddTrader;
    case 'enterAccounts':
      return AppStrings.opEnterAccounts;
    case 'updateTrader':
      return AppStrings.opUpdateTrader;
    case 'deleteTrader':
      return AppStrings.opDeleteTrader;
    case 'dailySettlement':
      return AppStrings.opDailySettlement;
    case 'collection':
      return AppStrings.opCollection;
    case 'outgoing':
      return AppStrings.opOutgoing;
  }
  return v?.toString() ?? '';
}

Widget _statCard(BuildContext context, String label, double v, Color color) {
  final c = context.appColors;
  return Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.p10),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppSizes.r12),
        border: Border.all(color: c.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: [
          Text(label,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: c.textSecondary)),
          const SizedBox(height: AppSizes.p4),
          Text(
            AppFormatters.formatCurrency(v),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
          ),
        ],
      ),
    ),
  );
}

Widget _statsRow(BuildContext context, FarmCycle cy) {
  final c = context.appColors;
  return Row(
    children: [
      _statCard(context, AppStrings.cycleSales, cy.totalSales, c.primary),
      const SizedBox(width: AppSizes.p8),
      _statCard(context, AppStrings.cycleCollected, cy.totalCollected, c.textPrimary),
      const SizedBox(width: AppSizes.p8),
      _statCard(context, AppStrings.cycleOutgoings, cy.totalOutgoings, c.expense),
    ],
  );
}

/// List of archived cycles of a farm, newest first.
class CycleHistoryScreen extends StatefulWidget {
  final String farmId;
  const CycleHistoryScreen({super.key, required this.farmId});

  @override
  State<CycleHistoryScreen> createState() => _CycleHistoryScreenState();
}

class _CycleHistoryScreenState extends State<CycleHistoryScreen> {
  late Future<List<FarmCycle>> _future;
  late Future<int?> _currentNo;

  @override
  void initState() {
    super.initState();
    _future = sl<SupabaseDataSource>().getFarmCycles(widget.farmId);
    _currentNo = sl<SupabaseDataSource>().getCurrentCycleNo(widget.farmId).catchError((_) => null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppCustomAppBar(title: AppStrings.cycleHistory),
      body: Column(
        children: [
          FutureBuilder<int?>(
            future: _currentNo,
            builder: (context, snapNo) {
              final n = snapNo.data;
              if (n == null) return const SizedBox.shrink();
              return Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(AppSizes.p16, AppSizes.p16, AppSizes.p16, 0),
                padding: const EdgeInsets.all(AppSizes.p12),
                decoration: BoxDecoration(
                  color: c.primaryContainer,
                  borderRadius: BorderRadius.circular(AppSizes.r12),
                  border: Border.all(color: c.primary.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.flag_rounded, color: c.primary),
                    const SizedBox(width: AppSizes.p8),
                    Text(
                      AppStrings.cycleCurrentNo.replaceAll('{n}', '$n'),
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              );
            },
          ),
          Expanded(
            child: FutureBuilder<List<FarmCycle>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text(friendlyErrorMessage(snap.error!)));
          }
          final cycles = snap.data ?? const [];
          if (cycles.isEmpty) {
            return Center(child: Text(AppStrings.cycleEmpty));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(AppSizes.p16),
            itemCount: cycles.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSizes.p12),
            itemBuilder: (context, i) {
              final cy = cycles[i];
              return Material(
                color: c.surface,
                borderRadius: BorderRadius.circular(AppSizes.r16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppSizes.r16),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => CycleDetailsScreen(cycle: cy),
                  )),
                  child: Container(
                    padding: const EdgeInsets.all(AppSizes.p16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppSizes.r16),
                      border: Border.all(color: c.border.withValues(alpha: 0.7)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
            child: Text(
                              AppStrings.cycleNumber
                                  .replaceAll('{n}', '${cy.cycleNo}'),
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
          ),
                            if (cy.wasCurrent) ...[
                              const SizedBox(width: AppSizes.p8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF3CD),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'cycleWasCurrent'.tr(),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                      color: const Color(0xFF5C4A00)),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: AppSizes.p4),
                        Text(
                          '${_day(cy.startedAt)} - ${_day(cy.endedAt)}',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: c.textMuted),
                        ),
                        const SizedBox(height: AppSizes.p12),
                        _statsRow(context, cy),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
            ),
          ),
        ],
      ),
    );
  }
}

/// One archived cycle: read-only view, with a button (farm admin only) that
/// swaps it back in as the live data.
class CycleDetailsScreen extends StatefulWidget {
  final FarmCycle cycle;
  const CycleDetailsScreen({super.key, required this.cycle});

  @override
  State<CycleDetailsScreen> createState() => _CycleDetailsScreenState();
}

class _CycleDetailsScreenState extends State<CycleDetailsScreen> {
  bool _busy = false;

  FarmCycle get cycle => widget.cycle;

  String _date(dynamic v) {
    final d = DateTime.tryParse(v?.toString() ?? '')?.toLocal();
    return d == null ? '' : _day(d);
  }

  num _n(dynamic v) => (v as num?) ?? 0;

  String _kg(num v) => '${AppFormatters.formatNumber(v)} كجم';

  Widget _section(
    BuildContext context,
    String icon,
    String title,
    List<Map<String, dynamic>> rows,
    Widget Function(Map<String, dynamic>) rowOf,
  ) {
    final c = context.appColors;
    final theme = Theme.of(context);
    final head = Text('$icon  $title (${rows.length})',
        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold));
    return Container(
      margin: const EdgeInsets.only(bottom: AppSizes.p8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppSizes.r16),
        border: Border.all(color: c.border.withValues(alpha: 0.7)),
      ),
      clipBehavior: Clip.antiAlias,
      child: rows.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.p16, vertical: AppSizes.p14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  head,
                  Text(AppStrings.cycleNoData,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: c.textMuted)),
                ],
              ),
            )
          : Theme(
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                tilePadding: const EdgeInsets.symmetric(
                    horizontal: AppSizes.p16),
                childrenPadding: const EdgeInsets.fromLTRB(
                    AppSizes.p16, 0, AppSizes.p16, AppSizes.p12),
                title: head,
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    Divider(height: 1, color: c.divider),
                    Padding(
                      padding:
                          const EdgeInsets.symmetric(vertical: AppSizes.p8),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: rowOf(rows[i]),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _line(BuildContext context, String title, List<String> subs) {
    final theme = Theme.of(context);
    final c = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: theme.textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
        for (final t in subs.where((e) => e.trim().isNotEmpty))
          Text(t,
              style:
                  theme.textTheme.bodySmall?.copyWith(color: c.textSecondary)),
      ],
    );
  }

  Future<void> _restore() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('cycleRestoreTitle'
            .tr()
            .replaceAll('{n}', '${cycle.cycleNo}')),
        content: Text('cycleRestoreMsg'
            .tr()
            .replaceAll('{n}', '${cycle.cycleNo}')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('cycleCancel'.tr()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('cycleRestoreYes'.tr()),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await sl<SupabaseDataSource>()
          .restoreFarmCycle(cycle.farmId, cycle.id);
      if (!mounted) return;
      final farmCubit = context.read<FarmCubit>();
      final traders = context.read<TradersCubit>();
      final records = context.read<RecordsCubit>();
      final collections = context.read<CollectionsCubit>();
      final outgoings = context.read<OutgoingsCubit>();
      final nav = Navigator.of(context);
      final messenger = context;
      await farmCubit.loadFarm();
      traders.loadTraders(cycle.farmId);
      records.loadRecords(cycle.farmId);
      collections.loadCollections(cycle.farmId);
      outgoings.loadOutgoings(cycle.farmId);
      AppNotification.showSuccess(messenger, 'cycleRestored'.tr());
      nav.popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        AppNotification.showError(context, friendlyErrorMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.appColors;
    final note = (cycle.data['note'] as String?)?.trim() ?? '';
    final farmState = context.watch<FarmCubit>().state;
    final canRestore = farmState is FarmLoaded && farmState.farm.isOwner;
    return Scaffold(
      appBar: AppCustomAppBar(
        title: AppStrings.cycleNumber.replaceAll('{n}', '${cycle.cycleNo}'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSizes.p16),
        children: [
          if (_busy) const LinearProgressIndicator(),
          Container(
            padding: const EdgeInsets.all(AppSizes.p12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3CD),
              borderRadius: BorderRadius.circular(AppSizes.r12),
            ),
            child: Text(
              '🔒  ${AppStrings.cycleReadOnly}',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: const Color(0xFF5C4A00)),
            ),
          ),
          const SizedBox(height: AppSizes.p12),
          Text(
            '📅  ${'cycleFromTo'.tr().replaceAll('{from}', _day(cycle.startedAt)).replaceAll('{to}', _day(cycle.endedAt))}',
            style: theme.textTheme.bodySmall?.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: AppSizes.p12),
          _statsRow(context, cycle),
          const SizedBox(height: AppSizes.p16),
          _section(
            context,
            '🧾',
            AppStrings.cycleTransactions,
            cycle.list('trader_transactions'),
            (r) => _line(context, '${r['trader_name'] ?? ''}', [
              '${_date(r['created_at'])} • ${AppFormatters.formatCurrency(_n(r['total_amount']).toDouble())} • ${_kg(_n(r['net_weight']))}',
            ]),
          ),
          _section(
            context,
            '👥',
            AppStrings.cycleTraders,
            cycle.list('traders'),
            (r) => _line(context, '${r['name'] ?? ''}', [
              if ('${r['vehicle_number'] ?? ''}'.isNotEmpty)
                '${'cycleVehicle'.tr()}: ${r['vehicle_number']}',
            ]),
          ),
          _section(
            context,
            '💰',
            AppStrings.cycleCollections,
            cycle.list('collections'),
            (r) => _line(context, '${r['title'] ?? ''}', [
              '${AppFormatters.formatCurrency(_n(r['amount']).toDouble())} • ${_date(r['created_at'])}',
              '${r['method'] ?? ''}',
            ]),
          ),
          _section(
            context,
            '📤',
            AppStrings.cycleExpensesList,
            cycle.list('outgoings'),
            (r) => _line(context, '${r['title'] ?? ''}', [
              '${AppFormatters.formatCurrency(_n(r['amount']).toDouble())} • ${_date(r['created_at'])}',
              '${r['method'] ?? ''}',
            ]),
          ),
          _section(
            context,
            '📝',
            AppStrings.cycleRecords,
            cycle.list('activity_records'),
            (r) {
              final trader = '${r['trader_name'] ?? ''}'.trim();
              final by = '${r['created_by_name'] ?? ''}'.trim();
              return _line(
                context,
                cycleOpLabel(r['operation_type']),
                [
                  if (trader.isNotEmpty) '${'cycleTrader'.tr()}: $trader',
                  '${by.isNotEmpty ? '${'cycleBy'.tr()}: $by • ' : ''}${_date(r['created_at'])}',
                ],
              );
            },
          ),
          if (note.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(AppSizes.p12),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(AppSizes.r16),
                border: Border.all(color: c.border.withValues(alpha: 0.7)),
              ),
              child: Text('${AppStrings.cycleNotes}: $note'),
            ),
          if (canRestore) ...[
            const SizedBox(height: AppSizes.p12),
            FilledButton.icon(
              onPressed: _busy ? null : _restore,
              icon: const Icon(Icons.undo_rounded),
              label: Text('cycleRestoreBtn'.tr()),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: c.primary,
              ),
            ),
          ],
          const SizedBox(height: AppSizes.p16),
        ],
      ),
    );
  }
}

/// Quick switch from the profile screen: pick a saved cycle, confirm, and the
/// farm swaps to it (the current cycle is saved first by the database).
Future<void> showCycleSwitcher(BuildContext context, String farmId) async {
  final ds = sl<SupabaseDataSource>();
  List<FarmCycle> cycles;
  try {
    cycles = await ds.getFarmCycles(farmId);
  } catch (e) {
    if (context.mounted) {
      AppNotification.showError(context, friendlyErrorMessage(e));
    }
    return;
  }
  if (!context.mounted) return;
  if (cycles.isEmpty) {
    AppNotification.showError(context, AppStrings.cycleEmpty);
    return;
  }
  final picked = await showModalBottomSheet<FarmCycle>(
    context: context,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSizes.p16),
            child: Text('cycleSwitch'.tr(),
                style: Theme.of(ctx)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
          ),
          for (final cy in cycles)
            ListTile(
              leading: const Icon(Icons.swap_horiz_rounded),
              title: Text(AppStrings.cycleNumber.replaceAll('{n}', '${cy.cycleNo}')),
              subtitle: Text('${_day(cy.startedAt)} - ${_day(cy.endedAt)}'),
              onTap: () => Navigator.pop(ctx, cy),
            ),
        ],
      ),
    ),
  );
  if (picked == null || !context.mounted) return;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('cycleRestoreTitle'.tr().replaceAll('{n}', '${picked.cycleNo}')),
      content: Text('cycleRestoreMsg'.tr().replaceAll('{n}', '${picked.cycleNo}')),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('cycleCancel'.tr())),
        TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('cycleRestoreYes'.tr())),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    await ds.restoreFarmCycle(picked.farmId, picked.id);
    if (!context.mounted) return;
    final farmCubit = context.read<FarmCubit>();
    final traders = context.read<TradersCubit>();
    final records = context.read<RecordsCubit>();
    final collections = context.read<CollectionsCubit>();
    final outgoings = context.read<OutgoingsCubit>();
    await farmCubit.loadFarm();
    traders.loadTraders(picked.farmId);
    records.loadRecords(picked.farmId);
    collections.loadCollections(picked.farmId);
    outgoings.loadOutgoings(picked.farmId);
    if (context.mounted) {
      AppNotification.showSuccess(context, 'cycleRestored'.tr());
    }
  } catch (e) {
    if (context.mounted) {
      AppNotification.showError(context, friendlyErrorMessage(e));
    }
  }
}
