import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/utils/error_messages.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/datasources/remote/supabase_data_source.dart';
import '../../../../shared/widgets/app_custom_app_bar.dart';

/// One accountant's page: their account, when they joined this farm, who added
/// them, and what they have done in the farm so far.
class MemberProfileScreen extends StatefulWidget {
  final String farmId;
  final String userId;
  final String name;

  const MemberProfileScreen({
    super.key,
    required this.farmId,
    required this.userId,
    required this.name,
  });

  @override
  State<MemberProfileScreen> createState() => _MemberProfileScreenState();
}

class _MemberProfileScreenState extends State<MemberProfileScreen> {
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
      final data = await sl<SupabaseDataSource>().getMemberProfile(
        farmId: widget.farmId,
        userId: widget.userId,
      );
      if (!mounted) return;
      setState(() {
        _data = data;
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

  String _date(dynamic raw) {
    if (raw is! String || raw.isEmpty) return '—';
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return '—';
    final local = parsed.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final data = _data;
    final name = (data?['display_name'] as String?)?.trim().isNotEmpty == true
        ? data!['display_name'] as String
        : widget.name;
    final number = data?['display_id'];
    final role = data?['role'] as String? ?? 'accountant';

    return Scaffold(
      appBar: AppCustomAppBar(
        title: name.isEmpty ? AppStrings.accountantProfile : name,
        subtitleWidget: const SizedBox.shrink(),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSizes.p24),
                    child: Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: c.textSecondary),
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(AppSizes.p16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSizes.p16),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(AppSizes.r20),
                        border: Border.all(color: c.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              color: c.primary,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              name.trim().isEmpty
                                  ? ''
                                  : name.trim().substring(0, 1),
                              style: AppTextStyles.titleLarge.copyWith(
                                color: c.textOnPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSizes.p16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.titleLarge.copyWith(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: AppSizes.p4),
                                Text(
                                  AppStrings.accountNumberLine.tr(
                                    namedArgs: {'number': '${number ?? '—'}'},
                                  ),
                                  style: AppTextStyles.bodySmall
                                      .copyWith(color: c.textSecondary),
                                ),
                                const SizedBox(height: AppSizes.p6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSizes.p10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.primary.withValues(alpha: 0.12),
                                    borderRadius:
                                        BorderRadius.circular(AppSizes.r20),
                                  ),
                                  child: Text(
                                    role == 'owner'
                                        ? AppStrings.ownerBadge
                                        : AppStrings.accountantBadge,
                                    style: AppTextStyles.labelSmall.copyWith(
                                      color: c.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSizes.p16),
                    _section(context, AppStrings.memberDetailsSection),
                    const SizedBox(height: AppSizes.p8),
                    _card(context, [
                      _row(context, AppStrings.joinedAtLabel,
                          _date(data?['joined_at'])),
                      _row(
                        context,
                        AppStrings.addedByLabel,
                        (data?['added_by_name'] as String?)?.isNotEmpty == true
                            ? data!['added_by_name'] as String
                            : '—',
                      ),
                      _row(context, AppStrings.accountCreatedLabel,
                          _date(data?['account_created_at'])),
                    ]),
                    const SizedBox(height: AppSizes.p16),
                    _section(context, AppStrings.memberActivitySection),
                    const SizedBox(height: AppSizes.p8),
                    Row(
                      children: [
                        _stat(context, '${data?['traders'] ?? 0}',
                            AppStrings.statTraders),
                        const SizedBox(width: AppSizes.p8),
                        _stat(
                          context,
                          '${data?['collections'] ?? 0}',
                          AppStrings.statCollections,
                          onTap: _showCollections,
                        ),
                      ],
                    ),
                  ],
                ),
    );
  }

  Widget _section(BuildContext context, String title) {
    final c = context.appColors;
    return Text(
      title,
      style: AppTextStyles.titleSmall
          .copyWith(color: c.textPrimary, fontWeight: FontWeight.bold),
    );
  }

  Widget _card(BuildContext context, List<Widget> children) {
    final c = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.p16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppSizes.r16),
        border: Border.all(color: c.border),
      ),
      child: Column(children: children),
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    final c = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.p12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.bodySmall.copyWith(color: c.textSecondary),
            ),
          ),
          Text(
            value,
            style: AppTextStyles.bodyMedium.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(
    BuildContext context,
    String value,
    String label, {
    VoidCallback? onTap,
  }) {
    final c = context.appColors;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSizes.p14),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(AppSizes.r16),
          border: Border.all(color: c.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: AppTextStyles.titleLarge.copyWith(
                color: c.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTextStyles.labelSmall.copyWith(color: c.textSecondary),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Future<void> _showCollections() async {
    final data = _data;
    if (data == null) return;
    final c = context.appColors;
    List<Map<String, dynamic>>? rows;
    String? error;
    var loading = true;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: c.surface,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            rows ??= const [];
            if (rows!.isEmpty && error == null) {
              // first frame: kick off the load once
              if (data['_collections_loaded'] != true) {
                data['_collections_loaded'] = true;
                sl<SupabaseDataSource>()
                    .getMemberCollections(
                      farmId: widget.farmId,
                      userId: widget.userId,
                    )
                    .then((value) {
                  if (ctx.mounted) {
                    setSheet(() {
                      rows = value;
                      loading = false;
                    });
                  }
                }).catchError((Object e) {
                  if (ctx.mounted) {
                    setSheet(() {
                      error = friendlyErrorMessage(e);
                      loading = false;
                    });
                  }
                });
              }
            }
            final items = rows ?? const <Map<String, dynamic>>[];
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.p16,
                  vertical: AppSizes.p8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      AppStrings.memberCollectionsTitle,
                      style: AppTextStyles.titleMedium.copyWith(
                        color: c.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppSizes.p12),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.all(AppSizes.p16),
                        child: Text(
                          error!,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodySmall
                              .copyWith(color: c.textSecondary),
                        ),
                      )
                    else if (loading && items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(AppSizes.p24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(AppSizes.p24),
                        child: Text(
                          AppStrings.memberCollectionsEmpty,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodySmall
                              .copyWith(color: c.textSecondary),
                        ),
                      )
                    else
                      SizedBox(
                        height: 320,
                        child: ListView.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSizes.p8),
                          itemBuilder: (_, i) {
                            final row = items[i];
                            final amount =
                                (row['amount'] as num?)?.toDouble() ?? 0;
                            return Container(
                              padding: const EdgeInsets.all(AppSizes.p12),
                              decoration: BoxDecoration(
                                color: c.surfaceElevated,
                                borderRadius:
                                    BorderRadius.circular(AppSizes.r12),
                                border: Border.all(color: c.border),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          (row['title'] as String?) ?? '',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyles.bodyMedium
                                              .copyWith(
                                            color: c.textPrimary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _date(row['created_at']),
                                          style: AppTextStyles.labelSmall
                                              .copyWith(
                                                  color: c.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    AppFormatters.formatCurrency(amount),
                                    style: AppTextStyles.bodyMedium.copyWith(
                                      color: c.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
