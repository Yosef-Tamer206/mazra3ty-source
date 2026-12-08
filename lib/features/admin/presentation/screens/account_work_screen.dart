import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/utils/error_messages.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/datasources/remote/supabase_data_source.dart';
import '../../../../shared/widgets/app_custom_app_bar.dart';
import '../../../profile/presentation/screens/cycle_history_screen.dart'
    show cycleOpLabel;

/// App admin only: read-only view of everything one account created.
class AccountWorkScreen extends StatefulWidget {
  final String userId;
  final String name;
  const AccountWorkScreen({super.key, required this.userId, required this.name});

  @override
  State<AccountWorkScreen> createState() => _AccountWorkScreenState();
}

class _AccountWorkScreenState extends State<AccountWorkScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await sl<SupabaseDataSource>().adminAccountWork(widget.userId);
      if (!mounted) return;
      setState(() {
        _data = d;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(e);
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> _list(String key) {
    final v = _data?[key];
    if (v is! List) return const [];
    return v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  int _count(String key) => (_data?[key] as num?)?.toInt() ?? 0;

  String _date(dynamic v) {
    final d = DateTime.tryParse(v?.toString() ?? '')?.toLocal();
    if (d == null) return '';
    return '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
  }

  Widget _stat(BuildContext context, int n, String label) {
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
            Text('$n',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: c.primary, fontWeight: FontWeight.bold)),
            Text(label,
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: c.textSecondary)),
          ],
        ),
      ),
    );
  }

  Widget _section(BuildContext context, String icon, String title, int total,
      List<Map<String, dynamic>> rows, Widget Function(Map<String, dynamic>) rowOf,
      {bool open = false}) {
    final c = context.appColors;
    final theme = Theme.of(context);
    final head = Text('$icon  $title ($total)',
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
                initiallyExpanded: open,
                shape: const Border(),
                collapsedShape: const Border(),
                tilePadding:
                    const EdgeInsets.symmetric(horizontal: AppSizes.p16),
                childrenPadding: const EdgeInsets.fromLTRB(
                    AppSizes.p16, 0, AppSizes.p16, AppSizes.p12),
                title: head,
                children: [
                  for (final r in rows) ...[
                    Divider(height: 1, color: c.divider),
                    Padding(
                      padding:
                          const EdgeInsets.symmetric(vertical: AppSizes.p8),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: rowOf(r),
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

  String _money(dynamic v) =>
      AppFormatters.formatCurrency(((v as num?) ?? 0).toDouble());

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppCustomAppBar(title: widget.name),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : ListView(
                  padding: const EdgeInsets.all(AppSizes.p16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSizes.p12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3CD),
                        borderRadius: BorderRadius.circular(AppSizes.r12),
                      ),
                      child: Text('👁  ${'workReadOnly'.tr()}',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: const Color(0xFF5C4A00))),
                    ),
                    const SizedBox(height: AppSizes.p12),
                    Row(
                      children: [
                        _stat(context, _list('farms').length, 'workFarms'.tr()),
                        const SizedBox(width: AppSizes.p6),
                        _stat(context, _count('trader_count'), AppStrings.cycleTraders),
                        const SizedBox(width: AppSizes.p6),
                        _stat(context, _count('record_count'), AppStrings.cycleRecords),
                        const SizedBox(width: AppSizes.p6),
                        _stat(context, _count('collection_count'), AppStrings.cycleCollections),
                        const SizedBox(width: AppSizes.p6),
                        _stat(context, _count('outgoing_count'), AppStrings.cycleExpensesList),
                      ],
                    ),
                    const SizedBox(height: AppSizes.p16),
                    _section(
                      context,
                      '🌾',
                      'workFarms'.tr(),
                      _list('farms').length,
                      _list('farms'),
                      (r) => _line(context, '${r['name'] ?? ''}', [
                        '${r['role'] == 'owner' ? AppStrings.farmAdminBadge : AppStrings.accountantBadge} • ${'workSince'.tr()} ${_date(r['since'])}',
                      ]),
                      open: true,
                    ),
                    _section(
                      context,
                      '👥',
                      'workTraders'.tr(),
                      _count('trader_count'),
                      _list('traders'),
                      (r) => _line(context, '${r['name'] ?? ''}', [
                        [
                          '${r['farm_name'] ?? ''}',
                          if ('${r['vehicle_number'] ?? ''}'.isNotEmpty)
                            '${'cycleVehicle'.tr()} ${r['vehicle_number']}',
                          _date(r['created_at']),
                        ].join(' • '),
                      ]),
                    ),
                    _section(
                      context,
                      '🧾',
                      AppStrings.cycleRecords,
                      _count('record_count'),
                      _list('records'),
                      (r) => _line(context, cycleOpLabel(r['operation_type']), [
                        if ('${r['trader_name'] ?? ''}'.trim().isNotEmpty)
                          '${'cycleTrader'.tr()}: ${r['trader_name']}',
                        '${r['farm_name'] ?? ''} • ${_date(r['created_at'])}',
                      ]),
                    ),
                    _section(
                      context,
                      '💰',
                      AppStrings.cycleCollections,
                      _count('collection_count'),
                      _list('collections'),
                      (r) => _line(context, '${r['title'] ?? ''}', [
                        '${_money(r['amount'])} • ${r['method'] ?? ''}',
                        '${r['farm_name'] ?? ''} • ${_date(r['created_at'])}',
                      ]),
                    ),
                    _section(
                      context,
                      '📤',
                      AppStrings.cycleExpensesList,
                      _count('outgoing_count'),
                      _list('outgoings'),
                      (r) => _line(context, '${r['title'] ?? ''}', [
                        '${_money(r['amount'])} • ${r['method'] ?? ''}',
                        '${r['farm_name'] ?? ''} • ${_date(r['created_at'])}',
                      ]),
                    ),
                    if (_count('record_count') > 100 ||
                        _count('trader_count') > 100)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSizes.p8),
                        child: Text('workLimit'.tr(),
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: c.textMuted)),
                      ),
                  ],
                ),
    );
  }
}
