import 'dart:async';
import 'package:easy_localization/easy_localization.dart';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../shared/widgets/app_custom_app_bar.dart';

import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../data/datasources/remote/supabase_data_source.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../domain/entities/collection_entity.dart';
import '../../../../domain/entities/outgoing_entity.dart';
import '../../../../shared/widgets/animated_title_text.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_loading_indicator.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../home/cubit/farm_cubit.dart';
import '../../../home/cubit/farm_state.dart';
import '../../cubit/collections_cubit.dart';
import '../../cubit/collections_state.dart';
import '../../cubit/outgoings_cubit.dart';
import '../../cubit/outgoings_state.dart';

import '../../../../domain/entities/activity_record_entity.dart';
import '../../../../domain/repositories/financials_repository.dart';
import '../../../../shared/widgets/confirmation_dialog.dart';
import '../../../records/cubit/records_cubit.dart';
import '../../../../core/utils/error_messages.dart';

class AccountSummaryScreen extends StatefulWidget {
  const AccountSummaryScreen({super.key});

  @override
  State<AccountSummaryScreen> createState() => _AccountSummaryScreenState();
}

class _AccountSummaryScreenState extends State<AccountSummaryScreen> {
  final GlobalKey _shareKey = GlobalKey();
  bool _isSharing = false;
  bool _isSavingDaily = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() {
    final farmState = context.read<FarmCubit>().state;
    final farmId = farmState is FarmLoaded ? farmState.farm.id : '';
    // Only fetch when there's no data yet; cubits are app-wide and already
    // refresh after every change, so revisiting this screen shouldn't reload.
    if (context.read<CollectionsCubit>().state is! CollectionsLoaded) {
      context.read<CollectionsCubit>().loadCollections(farmId);
    }
    if (context.read<OutgoingsCubit>().state is! OutgoingsLoaded) {
      context.read<OutgoingsCubit>().loadOutgoings(farmId);
    }
  }

  String _shareText(String farmName) {
    final sharer = sl<SupabaseDataSource>().currentAppUser?.displayName ?? '';
    final base =
        AppStrings.farmAccountSummary.tr(namedArgs: {'farm': farmName});
    return sharer.isEmpty ? base : '$base\n${AppStrings.sharedByLabel}: $sharer';
  }

  Future<void> _shareSummaryImage(
    String farmName,
    String ownerName,
    List<CollectionEntity> collections,
    double totalCollections,
    List<OutgoingEntity> outgoings,
    double totalOutgoings,
  ) async {
    if (_isSharing) return;

    setState(() => _isSharing = true);

    try {
      await Future.delayed(const Duration(milliseconds: 300));

      final completer = Completer<void>();
      WidgetsBinding.instance.addPostFrameCallback((_) => completer.complete());
      await completer.future;

      final boundary =
          _shareKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception(AppStrings.shareImageError);
      }

      // Pick the highest pixel ratio that keeps the bitmap under 12M pixels,
      // so the text stays sharp and a long summary still renders on a phone.
      double shareRatio = 4.0;
      final double cardArea =
          boundary.size.width * boundary.size.height;
      if (cardArea > 0) {
        final double fitRatio = math.sqrt(12.0e6 / cardArea);
        if (fitRatio < shareRatio) shareRatio = fitRatio;
      }
      if (shareRatio < 1.5) shareRatio = 1.5;

      ByteData? byteData;
      for (final double ratio in <double>[
        shareRatio,
        shareRatio * 0.8,
        1.5,
      ]) {
        try {
          final image = await boundary.toImage(pixelRatio: ratio);
          byteData = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          if (byteData != null) break;
        } catch (_) {
          byteData = null;
        }
      }

      if (byteData == null) {
        throw Exception(AppStrings.imageConvertFailed);
      }

      final pngBytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final filePath =
          '${tempDir.path}/account_summary_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File(filePath);
      await file.writeAsBytes(pngBytes);

      if (mounted) {
        await Share.shareXFiles([
          XFile(filePath),
        ], text: _shareText(farmName));
        if (mounted) {
          AppNotification.showSuccess(
            context,
            AppStrings.summaryImageShared,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        AppNotification.showError(
          context,
          'فشلت عملية المشاركة: ${friendlyErrorMessage(e)}',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  Future<void> _saveDaily({
    required String farmId,
    required String farmName,
    required String ownerName,
    required List<CollectionEntity> collections,
    required double totalCollections,
    required List<OutgoingEntity> outgoings,
    required double totalOutgoings,
    required double netBalance,
    required String sessionNote,
    required Map<String, double> traderRemainingMap,
    bool alreadyConfirmed = false,
  }) async {
    if (_isSavingDaily) return;
    if (farmId.isEmpty) {
      AppNotification.showError(context, AppStrings.noActiveFarm);
      return;
    }

    if (!alreadyConfirmed) {
      final confirm = await ConfirmationDialog.show(
        context: context,
        title: AppStrings.confirmSaveDaily,
        message: AppStrings.dailySaveConfirmMessage,
        confirmText: AppStrings.saveAndClear,
      );
      if (confirm != true || !mounted) return;
    }

    setState(() => _isSavingDaily = true);

    try {
      final now = DateTime.now();
      final snapshotMap = <String, dynamic>{
        'farmId': farmId,
        'farmName': farmName,
        'ownerName': ownerName,
        'timestamp': now.toIso8601String(),
        'collections': collections.map((c) {
          final amt = c.amount.truncateToDouble();
          final rem = c.remaining.truncateToDouble();
          return {
            'id': c.id,
            'traderName': c.traderName,
            'amount': amt,
            'remaining': rem,
            'remainingPaymentMethod': c.remainingPaymentMethod,
            'createdAt': c.createdAt.toIso8601String(),
          };
        }).toList(),
        'outgoings': outgoings
            .map(
              (o) => {
                'id': o.id,
                'title': o.title,
                'amount': o.amount,
                'notes': o.notes,
                'isAutomatic': o.isAutomatic,
                'sourceCollectionId': o.sourceCollectionId,
                'createdAt': o.createdAt.toIso8601String(),
              },
            )
            .toList(),
        'sessionNote': sessionNote,
        'totalCollections': totalCollections,
        'totalOutgoings': totalOutgoings,
        'netBalance': netBalance,
      };

      final record = ActivityRecordEntity(
        id: newId(),
        farmId: farmId,
        farmName: farmName,
        relatedTraderId: '',
        operationType: OperationType.dailySettlement,
        title: AppStrings.collectionsOutgoingsSummary,
        financialImpact: netBalance,
        createdAt: now,
        transactionSnapshot: snapshotMap,
      );

      await context.read<RecordsCubit>().addRecord(record);

      final financialsRepo = sl<FinancialsRepository>();
      await financialsRepo.clearWorkingFinancials(farmId);

      if (mounted) {
        context.read<CollectionsCubit>().loadCollections(farmId);
        context.read<OutgoingsCubit>().loadOutgoings(farmId);

        AppNotification.showSuccess(
          context,
          AppStrings.dailySummarySaved,
        );

        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (mounted) {
        AppNotification.showError(context, 'فشل حفظ اليومية: ${friendlyErrorMessage(e)}');
      }
    } finally {
      if (mounted) {
        setState(() => _isSavingDaily = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppCustomAppBar(
        titleWidget: AnimatedTitleText(AppStrings.accountSummary),
        actions: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSizes.p16),
            child: Icon(Icons.assessment_outlined, color: Colors.white),
          ),
        ],
      ),
      body: BlocBuilder<FarmCubit, FarmState>(
        builder: (context, farmState) {
          final farmName = farmState is FarmLoaded
              ? farmState.farm.farmName
              : AppStrings.defaultFarmName;
          final ownerName = farmState is FarmLoaded
              ? farmState.farm.ownerName
              : AppStrings.defaultOwnerName;

          return BlocBuilder<CollectionsCubit, CollectionsState>(
            builder: (context, colState) {
              return BlocBuilder<OutgoingsCubit, OutgoingsState>(
                builder: (context, outState) {
                  if (colState is CollectionsLoading ||
                      outState is OutgoingsLoading) {
                    return const AppLoadingIndicator();
                  }

                  final collections = colState is CollectionsLoaded
                      ? colState.collections
                      : <CollectionEntity>[];
                  final totalCollections = colState is CollectionsLoaded
                      ? colState.totalCollections
                      : 0.0;

                  final outgoings = outState is OutgoingsLoaded
                      ? outState.outgoings
                      : <OutgoingEntity>[];
                  final totalOutgoings = outState is OutgoingsLoaded
                      ? outState.totalOutgoings
                      : 0.0;

                  final sessionNote = outState is OutgoingsLoaded
                      ? outState.sessionNote
                      : '';
                  final netBalance = totalCollections - totalOutgoings;
                  final c = context.appColors;

                  return Stack(
                    children: [
                      SingleChildScrollView(
                        padding: const EdgeInsets.all(AppSizes.p16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildSummaryCard(
                              title: AppStrings.collectionsTitle,
                              subtitle: AppStrings.totalReceived,
                              amount: totalCollections,
                              icon: Icons.account_balance_wallet,
                              bgColor: c.primaryContainer,
                              borderColor: c.border,
                              textColor: c.primary,
                            ),
                            const SizedBox(height: AppSizes.p16),

                            _buildSummaryCard(
                              title: AppStrings.outgoingsTitle,
                              subtitle: AppStrings.totalOutgoings,
                              amount: totalOutgoings,
                              icon: Icons.remove_circle,
                              bgColor: c.expenseContainer,
                              borderColor: c.expense.withValues(alpha: 0.3),
                              textColor: c.expense,
                            ),
                            const SizedBox(height: AppSizes.p16),

                            _buildSummaryCard(
                              title: AppStrings.net,
                              subtitle: AppStrings.finalNetAccount,
                              amount: netBalance,
                              icon: Icons.calculate_outlined,
                              bgColor: c.infoContainer,
                              borderColor: c.info.withValues(alpha: 0.3),
                              textColor: c.info,
                            ),

                            if (collections.isNotEmpty) ...[
                              const SizedBox(height: AppSizes.p24),
                              Text(
                                AppStrings.traderCollectionsDetails,
                                style: AppTextStyles.titleMedium.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: AppSizes.p12),
                              ...collections.map((col) {
                                final amt = col.amount.truncateToDouble();
                                final rem = col.remaining.truncateToDouble();
                                final traderTotal = amt + rem;
                                return Container(
                                  margin: const EdgeInsets.only(
                                    bottom: AppSizes.p12,
                                  ),
                                  padding: const EdgeInsets.all(AppSizes.p12),
                                  decoration: BoxDecoration(
                                    color: c.surface,
                                    borderRadius: BorderRadius.circular(
                                      AppSizes.r12,
                                    ),
                                    border: Border.all(
                                      color: c.border,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            col.traderName,
                                            style: AppTextStyles.titleMedium
                                                .copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color: c.textPrimary,
                                                ),
                                          ),
                                          Text(
                                            AppFormatters.formatCurrency(
                                              amt,
                                            ),
                                            style: AppTextStyles.titleMedium
                                                .copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color: c.income,
                                                ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: AppSizes.p4),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            AppStrings.remaining,
                                            style: AppTextStyles.bodySmall
                                                .copyWith(
                                                  color:
                                                      c.textSecondary,
                                                ),
                                          ),
                                          Text(
                                            AppFormatters.formatCurrency(
                                              rem,
                                            ),
                                            style: AppTextStyles.bodyMedium
                                                .copyWith(
                                                  color:
                                                      c.textSecondary,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: AppSizes.p4),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            AppStrings.total,
                                            style: AppTextStyles.bodySmall
                                                .copyWith(
                                                  color: c.primary,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                          ),
                                          Text(
                                            AppFormatters.formatCurrency(
                                              traderTotal,
                                            ),
                                            style: AppTextStyles.bodyMedium
                                                .copyWith(
                                                  color: c.primary,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],

                            if (outgoings.isNotEmpty) ...[
                              const SizedBox(height: AppSizes.p20),
                              Text(
                                AppStrings.generalOutgoings,
                                style: AppTextStyles.titleMedium.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: c.expense,
                                ),
                              ),
                              const SizedBox(height: AppSizes.p12),
                              ...outgoings.map((o) {
                                return Container(
                                  margin: const EdgeInsets.only(
                                    bottom: AppSizes.p8,
                                  ),
                                  padding: const EdgeInsets.all(AppSizes.p12),
                                  decoration: BoxDecoration(
                                    color: c.surface,
                                    borderRadius: BorderRadius.circular(
                                      AppSizes.r12,
                                    ),
                                    border: Border.all(
                                      color: c.expense.withValues(
                                        alpha: 0.2,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        o.title,
                                        style: AppTextStyles.titleMedium.copyWith(
                                          color: c.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        AppFormatters.formatCurrency(o.amount),
                                        style: AppTextStyles.titleMedium
                                            .copyWith(
                                              fontWeight: FontWeight.bold,
                                              color: c.expense,
                                            ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],

                            if (sessionNote.trim().isNotEmpty) ...[
                              const SizedBox(height: AppSizes.p20),
                              Text(
                                AppStrings.notesLabel,
                                style: AppTextStyles.titleMedium.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: AppSizes.p8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(AppSizes.p12),
                                decoration: BoxDecoration(
                                  color: c.surface,
                                  borderRadius: BorderRadius.circular(
                                    AppSizes.r12,
                                  ),
                                  border: Border.all(
                                    color: c.border,
                                  ),
                                ),
                                child: Text(
                                  sessionNote,
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: c.textPrimary,
                                  ),
                                ),
                              ),
                            ],

                            const SizedBox(height: AppSizes.p24),

                            AppButton(
                              text: AppStrings.shareOnly,
                              icon: Icons.share,
                              isLoading: _isSharing,
                              onPressed: () => _shareSummaryImage(
                                farmName,
                                ownerName,
                                collections,
                                totalCollections,
                                outgoings,
                                totalOutgoings,
                              ),
                            ),
                            const SizedBox(height: AppSizes.p12),

                            AppButton(
                              text: AppStrings.saveAndShare,
                              icon: Icons.save,
                              isLoading: _isSavingDaily,
                              onPressed: () async {
                                if (collections.isEmpty && outgoings.isEmpty) {
                                  AppNotification.showInfo(context, AppStrings.nothingToSaveToday);
                                  return;
                                }
                                final ok = await ConfirmationDialog.show(
                                  context: context,
                                  title: AppStrings.confirmSaveDaily,
                                  message: AppStrings.dailySaveConfirmMessage,
                                  confirmText: AppStrings.saveAndClear,
                                );
                                if (ok != true || !mounted) return;
                                await _shareSummaryImage(farmName, ownerName, collections, totalCollections, outgoings, totalOutgoings);
                                if (!mounted) return;
                                await _saveDaily(
                                  alreadyConfirmed: true,
                                farmId: farmState is FarmLoaded
                                    ? farmState.farm.id
                                    : '',
                                farmName: farmName,
                                ownerName: ownerName,
                                collections: collections,
                                totalCollections: totalCollections,
                                outgoings: outgoings,
                                totalOutgoings: totalOutgoings,
                                netBalance: netBalance,
                                sessionNote: sessionNote,
                                traderRemainingMap:
                                    colState is CollectionsLoaded
                                    ? colState.traderRemainingMap
                                    : {},
                                );
                              },
                            ),
                          ],
                        ),
                      ),

                      // Offscreen Render Object for Image Generation
                      Transform.translate(
                        offset: const Offset(-9999, -9999),
                        child: UnconstrainedBox(
                          clipBehavior: Clip.none,
                          alignment: Alignment.topRight,
                          child: RepaintBoundary(
                            key: _shareKey,
                            child: _buildShareCard(
                              isDark: Theme.of(context).brightness == Brightness.dark,
                              farmName: farmName,
                              ownerName: ownerName,
                              collections: collections,
                              totalCollections: totalCollections,
                              outgoings: outgoings,
                              totalOutgoings: totalOutgoings,
                              netBalance: netBalance,
                              sessionNote: sessionNote,
                              colState: colState,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildShareCard({
    required bool isDark,
    required String farmName,
    required String ownerName,
    required List<CollectionEntity> collections,
    required double totalCollections,
    required List<OutgoingEntity> outgoings,
    required double totalOutgoings,
    required double netBalance,
    required String sessionNote,
    required CollectionsState colState,
  }) {
    final Color bg = isDark ? const Color(0xFF121C16) : const Color(0xFFFFFFFF);
    final Color surface = isDark ? const Color(0xFF1B2820) : const Color(0xFFF8FAF8);
    final Color textPrimary = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF111813);
    final Color textSecondary = isDark ? const Color(0xFFA8C7B4) : const Color(0xFF4B6354);
    final themeC = context.appColors;
    final Color greenDark = isDark ? themeC.primaryLight : themeC.primaryDark;
    final Color greenHeader = themeC.primary;
    final Color greenContainer = isDark ? themeC.primaryContainer : themeC.primaryContainer;
    final Color expenseColor = isDark ? const Color(0xFFF87171) : const Color(0xFFC5221F);
    final Color expenseContainer = isDark ? const Color(0xFF3B1D1D) : const Color(0xFFFCE8E6);
    final Color infoColor = isDark ? const Color(0xFF60A5FA) : const Color(0xFF1A56DB);
    final Color infoContainer = isDark ? const Color(0xFF1A2D42) : const Color(0xFFEBF2FE);
    final Color dividerColor = isDark ? const Color(0xFF2A3F32) : const Color(0xFFDDE8E0);
    final Color borderColor = isDark ? const Color(0xFF2A3F32) : const Color(0xFFE2E8E4);
    final Color noteContainer = isDark ? const Color(0xFF18261E) : const Color(0xFFF0F4F1);

    return MediaQuery(
      data: const MediaQueryData(
        textScaler: TextScaler.noScaling,
      ),
      child: Directionality(
        textDirection: ui.TextDirection.rtl,
        child: Material(
          color: bg,
          child: Container(
            width: 1080.0,
            color: bg,
            padding: const EdgeInsets.all(40.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(24.0),
                  decoration: BoxDecoration(
                    color: greenHeader,
                    borderRadius: BorderRadius.circular(16.0),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.accountSummaryReport,
                        style: TextStyle(
                          fontSize: 28.0,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFFFFFFF),
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 6.0),
                      Text(
                        'المزرعة: $farmName',
                        style: const TextStyle(
                          fontSize: 20.0,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFE8F4EC),
                        ),
                      ),
                      const SizedBox(height: 4.0),
                      Text(
                        AppStrings.ownerLineDate.tr(namedArgs: {'owner': ownerName, 'date': AppDateUtils.formatDateTime(DateTime.now())}),
                        style: const TextStyle(
                          fontSize: 16.0,
                          color: Color(0xFFC8E6D3),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28.0),

                if (collections.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                    decoration: BoxDecoration(
                      color: greenContainer,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(10.0),
                        topRight: Radius.circular(10.0),
                      ),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            AppStrings.traderNameLabel,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18.0,
                              color: greenDark,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            AppStrings.total,
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18.0,
                              color: greenDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...collections.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final col = entry.value;
                    final amt = col.amount.truncateToDouble();
                    final rem = col.remaining.truncateToDouble();
                    final traderTotal = amt + rem;
                    final isLast = idx == collections.length - 1;
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
                      decoration: BoxDecoration(
                        color: idx.isEven ? bg : surface,
                        borderRadius: isLast
                            ? const BorderRadius.only(
                                bottomLeft: Radius.circular(10.0),
                                bottomRight: Radius.circular(10.0),
                              )
                            : BorderRadius.zero,
                        border: Border(
                          left: BorderSide(color: borderColor),
                          right: BorderSide(color: borderColor),
                          bottom: BorderSide(color: borderColor),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Text(
                              col.traderName,
                              style: TextStyle(
                                fontSize: 17.0,
                                color: textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 2,
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              AppFormatters.formatCurrency(traderTotal),
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 17.0,
                                fontWeight: FontWeight.bold,
                                color: greenDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 16.0),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
                    decoration: BoxDecoration(
                      color: greenContainer,
                      borderRadius: BorderRadius.circular(10.0),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            AppStrings.totalReceived,
                            style: TextStyle(
                              fontSize: 19.0,
                              fontWeight: FontWeight.bold,
                              color: greenDark,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            AppFormatters.formatCurrency(totalCollections),
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 22.0,
                              fontWeight: FontWeight.bold,
                              color: greenDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28.0),
                ],

                if (outgoings.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                    decoration: BoxDecoration(
                      color: expenseContainer,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(10.0),
                        topRight: Radius.circular(10.0),
                      ),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            AppStrings.generalOutgoingsTitle,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18.0,
                              color: expenseColor,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            AppStrings.totalAmountLabel,
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18.0,
                              color: expenseColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...outgoings.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final o = entry.value;
                    final isLast = idx == outgoings.length - 1;
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
                      decoration: BoxDecoration(
                        color: idx.isEven ? bg : surface,
                        borderRadius: isLast
                            ? const BorderRadius.only(
                                bottomLeft: Radius.circular(10.0),
                                bottomRight: Radius.circular(10.0),
                              )
                            : BorderRadius.zero,
                        border: Border(
                          left: BorderSide(color: borderColor),
                          right: BorderSide(color: borderColor),
                          bottom: BorderSide(color: borderColor),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  o.title,
                                  style: TextStyle(
                                    fontSize: 17.0,
                                    color: textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (o.notes.trim().isNotEmpty) ...[
                                  const SizedBox(height: 2.0),
                                  Text(
                                    o.notes,
                                    style: TextStyle(
                                      fontSize: 13.0,
                                      color: textSecondary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 2,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              AppFormatters.formatCurrency(o.amount),
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 17.0,
                                fontWeight: FontWeight.bold,
                                color: expenseColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 16.0),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
                    decoration: BoxDecoration(
                      color: expenseContainer,
                      borderRadius: BorderRadius.circular(10.0),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            AppStrings.totalOutgoings,
                            style: TextStyle(
                              fontSize: 19.0,
                              fontWeight: FontWeight.bold,
                              color: expenseColor,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            AppFormatters.formatCurrency(totalOutgoings),
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 22.0,
                              fontWeight: FontWeight.bold,
                              color: expenseColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28.0),
                ],

                Container(
                  padding: const EdgeInsets.all(24.0),
                  decoration: BoxDecoration(
                    color: infoContainer,
                    borderRadius: BorderRadius.circular(14.0),
                    border: Border.all(color: infoColor.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          AppStrings.netReceivedMinusOutgoings,
                          style: TextStyle(
                            fontSize: 20.0,
                            fontWeight: FontWeight.bold,
                            color: infoColor,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          AppFormatters.formatCurrency(netBalance),
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 26.0,
                            fontWeight: FontWeight.bold,
                            color: infoColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                if (sessionNote.trim().isNotEmpty) ...[
                  const SizedBox(height: 24.0),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20.0),
                    decoration: BoxDecoration(
                      color: noteContainer,
                      borderRadius: BorderRadius.circular(10.0),
                      border: Border.all(color: dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ملاحظات:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18.0,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8.0),
                        Text(
                          sessionNote,
                          style: TextStyle(
                            fontSize: 16.0,
                            color: textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }


  Widget _buildSummaryCard({
    required String title,
    required String subtitle,
    required double amount,
    required IconData icon,
    required Color bgColor,
    required Color borderColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSizes.p20),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppSizes.r16),
        border: Border.all(color: borderColor, width: 1.2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSizes.p10),
                decoration: BoxDecoration(
                  color: textColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: textColor, size: AppSizes.iconMd),
              ),
              const SizedBox(width: AppSizes.p12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: AppSizes.p4),
                  Text(
                    subtitle,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: textColor.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ],
          ),
          Text(
            AppFormatters.formatCurrency(amount),
            style: AppTextStyles.headlineMedium.copyWith(
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
