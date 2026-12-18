import '../../../../core/utils/permissions.dart';
import 'package:easy_localization/easy_localization.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../data/datasources/remote/supabase_data_source.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/datasources/local/hive_service.dart';
import '../../../../domain/entities/activity_record_entity.dart';
import '../../../../domain/entities/trader_entity.dart';
import '../../../../domain/entities/trader_transaction_entity.dart';
import '../../../../shared/widgets/animated_title_text.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_custom_app_bar.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_money_text.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/confirmation_dialog.dart';
import '../../../../shared/widgets/edited_badge.dart';
import '../../../traders/cubit/traders_cubit.dart';
import '../../../../domain/repositories/records_repository.dart';
import '../../cubit/records_cubit.dart';
import '../../cubit/records_state.dart';
import '../widgets/edit_daily_summary_sheet.dart';

class HistoryDetailsScreen extends StatefulWidget {
  final ActivityRecordEntity record;

  const HistoryDetailsScreen({super.key, required this.record});

  @override
  State<HistoryDetailsScreen> createState() => _HistoryDetailsScreenState();
}

class _HistoryDetailsScreenState extends State<HistoryDetailsScreen> {
  final GlobalKey _repaintKey = GlobalKey();
  bool _isSharing = false;
  late ActivityRecordEntity _currentRecord;
  bool _isReceivedExpanded = false;

  @override
  void initState() {
    super.initState();
    _currentRecord = widget.record;
  }

  void _onEditAccounts(BuildContext context) async {
    if (!AppPermissions.canModifyRecord(context, _currentRecord.createdBy)) {
      AppNotification.showError(context, AppStrings.onlyOwnerEdits);
      return;
    }
    final record = _currentRecord;
    final snapshot = record.transactionSnapshot;
    final hiveService = sl<HiveService>();
    final traderModel = hiveService.getTraderById(record.relatedTraderId);

    final trader =
        traderModel?.toEntity() ??
        TraderEntity(
          id: record.relatedTraderId,
          farmId: record.farmId,
          name: snapshot?['traderName'] ?? '',
          vehicleNumber: snapshot?['vehicleNumber'] ?? '',
          createdAt: record.createdAt,
          updatedAt: DateTime.now(),
        );

    final entriesList = (snapshot?['entries'] as List?) ?? [];
    final parsedEntries = entriesList
        .map(
          (e) => TraderAccountEntryEntity.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();

    final canonicalTxId = (snapshot?['transactionId'] as String?) ?? record.id;

    final existingTx = TraderTransactionEntity(
      id: canonicalTxId,
      traderId: record.relatedTraderId,
      farmId: record.farmId,
      vehicleNumber: snapshot?['vehicleNumber'] ?? trader.vehicleNumber,
      entries: parsedEntries,
      totalCages: snapshot?['totalCages'] ?? 0,
      totalWeight: (snapshot?['totalWeight'] as num?)?.toDouble() ?? 0.0,
      cageWeight: (snapshot?['cageWeight'] as num?)?.toDouble() ?? 0.0,
      netCageWeight: (snapshot?['netCageWeight'] as num?)?.toDouble() ?? 0.0,
      netWeight: (snapshot?['netWeight'] as num?)?.toDouble() ?? 0.0,
      pricePerKg: (snapshot?['pricePerKg'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (snapshot?['totalAmount'] as num?)?.toDouble() ?? 0.0,
      receivedAmount: (snapshot?['receivedAmount'] as num?)?.toDouble() ?? 0.0,
      remainingAmount:
          (snapshot?['remainingAmount'] as num?)?.toDouble() ?? 0.0,
      cashAmount: (snapshot?['cashAmount'] as num?)?.toDouble() ?? (snapshot?['receivedAmount'] as num?)?.toDouble() ?? 0.0,
      walletAmount: (snapshot?['walletAmount'] as num?)?.toDouble() ?? 0.0,
      instapayAmount: (snapshot?['instapayAmount'] as num?)?.toDouble() ?? 0.0,
      isDueToTrader: snapshot?['isDueToTrader'] as bool? ?? false,
      createdAt: record.createdAt,
      updatedAt: DateTime.now(),
    );

    final recordsCubit = context.read<RecordsCubit>();
    await Navigator.pushNamed(
      context,
      AppRoutes.traderAccounts,
      arguments: {
        'trader': trader,
        'transaction': existingTx,
        'isEditingExistingTransaction': true,
        'previousRecordId': record.id,
      },
    );

    if (mounted) {
      await recordsCubit.loadRecords(record.farmId);
      final recordsState = recordsCubit.state;
      if (recordsState is RecordsLoaded && recordsState.records.isNotEmpty) {
        final updated = recordsState.records.firstWhere(
          (r) => r.id == record.id,
          orElse: () => recordsState.records.first,
        );
        setState(() {
          _currentRecord = updated;
        });
      }
    }
  }

  void _onEditReceivedBreakdown(BuildContext context) async {
    if (!AppPermissions.canModifyRecord(context, _currentRecord.createdBy)) {
      AppNotification.showError(context, AppStrings.onlyOwnerEdits);
      return;
    }
    final record = _currentRecord;
    final snapshot = record.transactionSnapshot;
    final currentReceived =
        (snapshot?['receivedAmount'] as num?)?.toDouble() ?? 0.0;
    final currentCash =
        (snapshot?['cashAmount'] as num?)?.toDouble() ?? currentReceived;
    final currentWallet =
        (snapshot?['walletAmount'] as num?)?.toDouble() ?? 0.0;
    final currentInstapay =
        (snapshot?['instapayAmount'] as num?)?.toDouble() ?? 0.0;

    final formKey = GlobalKey<FormState>();
    final cashController = TextEditingController(
      text: currentCash > 0 ? currentCash.truncate().toString() : '',
    );
    final walletController = TextEditingController(
      text: currentWallet > 0 ? currentWallet.truncate().toString() : '',
    );
    final instapayController = TextEditingController(
      text: currentInstapay > 0 ? currentInstapay.truncate().toString() : '',
    );
    final c = context.appColors;

    final result = await AppDialog.show<Map<String, double>>(
      context: context,
      title: AppStrings.editPaymentBreakdown,
      icon: Icons.payments_outlined,
      iconColor: c.primary,
      content: Form(
        key: formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                label: AppStrings.cashAmount,
                controller: cashController,
                keyboardType: TextInputType.number,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return null;
                  final numVal =
                      double.tryParse(AppFormatters.normalizeNumberString(val));
                  if (numVal == null || numVal < 0) return AppStrings.invalidNumber;
                  return null;
                },
              ),
              const SizedBox(height: AppSizes.p12),
              AppTextField(
                label: AppStrings.walletAmount,
                controller: walletController,
                keyboardType: TextInputType.number,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return null;
                  final numVal =
                      double.tryParse(AppFormatters.normalizeNumberString(val));
                  if (numVal == null || numVal < 0) return AppStrings.invalidNumber;
                  return null;
                },
              ),
              const SizedBox(height: AppSizes.p12),
              AppTextField(
                label: AppStrings.instapayAmount,
                controller: instapayController,
                keyboardType: TextInputType.number,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return null;
                  final numVal =
                      double.tryParse(AppFormatters.normalizeNumberString(val));
                  if (numVal == null || numVal < 0) return AppStrings.invalidNumber;
                  return null;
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
            onPressed: () => Navigator.pop(context),
          ),
        ),
        const SizedBox(width: AppSizes.p12),
        Expanded(
          child: AppButton(
            text: AppStrings.save,
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                final cash = AppFormatters.parseDouble(cashController.text).truncateToDouble();
                final wallet = AppFormatters.parseDouble(walletController.text).truncateToDouble();
                final instapay = AppFormatters.parseDouble(instapayController.text).truncateToDouble();
                Navigator.pop(context, {
                  'cash': cash,
                  'wallet': wallet,
                  'instapay': instapay,
                });
              }
            },
          ),
        ),
      ],
    );

    if (result != null && context.mounted) {
      await _saveUpdatedReceivedBreakdown(
        cash: result['cash'] ?? 0.0,
        wallet: result['wallet'] ?? 0.0,
        instapay: result['instapay'] ?? 0.0,
      );
    }
  }

  Future<void> _saveUpdatedReceivedBreakdown({
    required double cash,
    required double wallet,
    required double instapay,
  }) async {
    final record = _currentRecord;
    final snapshot = record.transactionSnapshot;
    if (snapshot == null) return;

    final hiveService = sl<HiveService>();
    final traderModel = hiveService.getTraderById(record.relatedTraderId);
    final trader =
        traderModel?.toEntity() ??
        TraderEntity(
          id: record.relatedTraderId,
          farmId: record.farmId,
          name: snapshot['traderName'] ?? '',
          vehicleNumber: snapshot['vehicleNumber'] ?? '',
          createdAt: record.createdAt,
          updatedAt: DateTime.now(),
        );

    final totalAmount = (snapshot['totalAmount'] as num?)?.toDouble() ?? 0.0;
    final totalReceived = (cash + wallet + instapay).truncateToDouble();
    final balance = AppFormatters.calculateBalanceStatus(
      totalAmount,
      totalReceived,
    );

    final entriesList = (snapshot['entries'] as List?) ?? [];
    final parsedEntries = entriesList
        .map(
          (e) => TraderAccountEntryEntity.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();

    final now = DateTime.now();
    final canonicalTxId = (snapshot['transactionId'] as String?) ?? record.id;
    final updatedTx = TraderTransactionEntity(
      id: canonicalTxId,
      traderId: record.relatedTraderId,
      farmId: record.farmId,
      vehicleNumber: snapshot['vehicleNumber'] ?? trader.vehicleNumber,
      entries: parsedEntries,
      totalCages: snapshot['totalCages'] ?? 0,
      totalWeight: (snapshot['totalWeight'] as num?)?.toDouble() ?? 0.0,
      cageWeight: (snapshot['cageWeight'] as num?)?.toDouble() ?? 0.0,
      netCageWeight: (snapshot['netCageWeight'] as num?)?.toDouble() ?? 0.0,
      netWeight: (snapshot['netWeight'] as num?)?.toDouble() ?? 0.0,
      pricePerKg: (snapshot['pricePerKg'] as num?)?.toDouble() ?? 0.0,
      totalAmount: balance.normTotal,
      receivedAmount: balance.normReceived,
      remainingAmount: balance.remainingAmount,
      isDueToTrader: balance.isDueToTrader,
      cashAmount: cash,
      walletAmount: wallet,
      instapayAmount: instapay,
      createdAt: record.createdAt,
      updatedAt: now,
    );

    final tradersCubit = context.read<TradersCubit>();
    final recordsCubit = context.read<RecordsCubit>();

    await tradersCubit.saveTransaction(
      updatedTx,
      farmId: record.farmId,
      farmName: record.farmName,
      isEdit: true,
      previousRecordId: record.id,
      editedFields: const [
        'receivedAmount',
        'remainingAmount',
        'cashAmount',
        'walletAmount',
        'instapayAmount',
      ],
    );

    await recordsCubit.loadRecords(record.farmId);

    final recordsState = recordsCubit.state;
    if (recordsState is RecordsLoaded && recordsState.records.isNotEmpty) {
      final latestEditedRecord = recordsState.records.firstWhere(
        (r) => r.id == record.id,
        orElse: () => recordsState.records.first,
      );

      if (mounted) {
        setState(() {
          _currentRecord = latestEditedRecord;
        });
        AppNotification.showSuccess(context, AppStrings.operationSuccess);
      }
    }
  }

  void _onEditDailySummary(BuildContext context) async {
    if (!AppPermissions.canModifyRecord(context, _currentRecord.createdBy)) {
      AppNotification.showError(context, AppStrings.onlyOwnerEdits);
      return;
    }
    final record = _currentRecord;
    final snapshot = record.transactionSnapshot;
    if (snapshot == null) return;

    final collections = ((snapshot['collections'] as List?) ?? [])
        .map((c) => Map<String, dynamic>.from(c as Map))
        .toList();
    final outgoings = ((snapshot['outgoings'] as List?) ?? [])
        .map((o) => Map<String, dynamic>.from(o as Map))
        .toList();

    final updatedData = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => EditDailySummarySheet(
        initialCollections: collections,
        initialOutgoings: outgoings,
      ),
    );

    if (updatedData != null && mounted) {
      await _saveEditedDailySummary(updatedData);
    }
  }

  Future<void> _saveEditedDailySummary(Map<String, dynamic> updatedData) async {
    final record = _currentRecord;
    final currentSnap = Map<String, dynamic>.from(record.transactionSnapshot ?? {});

    final List<Map<String, dynamic>> collections = updatedData['collections'];
    final List<Map<String, dynamic>> outgoings = updatedData['outgoings'];
    final double totalCollections = (updatedData['totalCollections'] as num).toDouble().truncateToDouble();
    final double totalOutgoings = (updatedData['totalOutgoings'] as num).toDouble().truncateToDouble();
    final double netBalance = (updatedData['netBalance'] as num).toDouble().truncateToDouble();

    currentSnap['collections'] = collections;
    currentSnap['outgoings'] = outgoings;
    currentSnap['totalCollections'] = totalCollections;
    currentSnap['totalOutgoings'] = totalOutgoings;
    currentSnap['netBalance'] = netBalance;
    currentSnap['isEdited'] = true;

    final updatedRecord = ActivityRecordEntity(
      id: record.id,
      farmId: record.farmId,
      farmName: record.farmName,
      relatedTraderId: record.relatedTraderId,
      operationType: record.operationType,
      title: record.title,
      financialImpact: netBalance,
      createdAt: record.createdAt,
      isEdited: true,
      transactionSnapshot: currentSnap,
    );

    final recordsCubit = context.read<RecordsCubit>();
    final recordsRepo = sl<RecordsRepository>();
    await recordsRepo.addRecord(updatedRecord);

    if (mounted) {
      await recordsCubit.loadRecords(record.farmId);
      if (!mounted) return;
      setState(() {
        _currentRecord = updatedRecord;
      });
      AppNotification.showSuccess(context, AppStrings.operationSuccess);
    }
  }

  void _onDeleteRecord(BuildContext context) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: AppStrings.deleteConfirmationTitle,
      message: AppStrings.deleteRecordConfirmation,
      confirmText: AppStrings.delete,
      isDanger: true,
    );

    if (confirm == true && context.mounted) {
      final recordsCubit = context.read<RecordsCubit>();
      final tradersCubit = context.read<TradersCubit>();
      final farmId = _currentRecord.farmId;

      await recordsCubit.deleteRecord(_currentRecord.id);
      if (!context.mounted) return;

      // deleteRecord swallows the error into the cubit state, so the record is
      // only gone when the state is not an error.
      final afterDelete = recordsCubit.state;
      if (afterDelete is RecordsError) {
        AppNotification.showError(context, afterDelete.message);
        return;
      }

      await tradersCubit.loadTraders(farmId);

      if (context.mounted) {
        AppNotification.showSuccess(context, AppStrings.deleteRecordSuccess);
        Navigator.pop(context);
      }
    }
  }

  String _shareText() {
    final sharer = sl<SupabaseDataSource>().currentAppUser?.displayName ?? '';
    final base = '${AppStrings.appTitle} - ${_currentRecord.title}';
    return sharer.isEmpty ? base : '$base\n${AppStrings.sharedByLabel}: $sharer';
  }

  Future<void> _shareRecordAsImage() async {
    final wasExpanded = _isReceivedExpanded;
    if (!_isReceivedExpanded) {
      setState(() {
        _isReceivedExpanded = true;
      });
      await Future.delayed(const Duration(milliseconds: 60));
    }

    setState(() {
      _isSharing = true;
    });

    try {
      final boundary =
          _repaintKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Render boundary not found');
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 4.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData?.buffer.asUint8List();

      if (pngBytes == null) {
        throw Exception('Failed to generate PNG bytes');
      }

      final tempDir = await getTemporaryDirectory();
      final filePath =
          '${tempDir.path}/history_${_currentRecord.id}_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File(filePath);
      await file.writeAsBytes(pngBytes);

      await Share.shareXFiles([
        XFile(file.path),
      ], text: _shareText());
    } catch (e) {
      if (mounted) {
        AppNotification.showError(context, AppStrings.sharingError);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSharing = false;
          _isReceivedExpanded = wasExpanded;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final record = _currentRecord;
    final snapshot = record.transactionSnapshot;
    final isDailySettlement =
        record.operationType == OperationType.dailySettlement;
    final farmName = record.farmName.isNotEmpty
        ? record.farmName
        : (snapshot?['farmName'] as String? ?? AppStrings.defaultFarmName);
    final traderName = snapshot?['traderName'] ?? '';
    final vehicleNumber = snapshot?['vehicleNumber'] ?? '';
    final isEdited =
        record.isEdited || (snapshot?['isEdited'] as bool? ?? false);

    final collectionsList = (snapshot?['collections'] as List?) ?? [];
    final outgoingsList = (snapshot?['outgoings'] as List?) ?? [];
    final sessionNote = (snapshot?['sessionNote'] as String?) ?? '';
    final totalCollectionsSnapshot =
        (snapshot?['totalCollections'] as num?)?.toDouble() ?? 0.0;
    final totalOutgoingsSnapshot =
        (snapshot?['totalOutgoings'] as num?)?.toDouble() ?? 0.0;
    final netBalanceSnapshot =
        (snapshot?['netBalance'] as num?)?.toDouble() ??
        (totalCollectionsSnapshot - totalOutgoingsSnapshot);

    final totalCages = snapshot?['totalCages'] ?? 0;
    final totalWeight = (snapshot?['totalWeight'] as num?)?.toDouble() ?? 0.0;
    final cageWeight = (snapshot?['cageWeight'] as num?)?.toDouble() ?? 0.0;
    final netCageWeight =
        (snapshot?['netCageWeight'] as num?)?.toDouble() ?? 0.0;
    final netWeight = (snapshot?['netWeight'] as num?)?.toDouble() ?? 0.0;
    final pricePerKg = (snapshot?['pricePerKg'] as num?)?.toDouble() ?? 0.0;
    final totalAmount = (snapshot?['totalAmount'] as num?)?.toDouble() ?? 0.0;
    final receivedAmount =
        (snapshot?['receivedAmount'] as num?)?.toDouble() ?? 0.0;
    final balance = AppFormatters.calculateBalanceStatus(totalAmount, receivedAmount);
    final isSettled = balance.isSettled;
    final isDueToTrader = balance.isDueToTrader;
    final remainingAmount = balance.remainingAmount;
    final entries = (snapshot?['entries'] as List?) ?? [];
    final hasValidTransaction =
        snapshot != null && snapshot.containsKey('totalAmount');

    return Scaffold(
      appBar: AppCustomAppBar(
        titleWidget: AnimatedTitleText(AppStrings.historyDetails),
        actions: [
          if (AppPermissions.canModifyRecord(context, _currentRecord.createdBy))
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.p12,
              vertical: AppSizes.p8,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _onDeleteRecord(context),
                borderRadius: BorderRadius.circular(AppSizes.r12),
                child: Container(
                  padding: const EdgeInsets.all(AppSizes.p8),
                  decoration: BoxDecoration(
                    color: c.expenseContainer,
                    borderRadius: BorderRadius.circular(AppSizes.r12),
                    border: Border.all(
                      color: c.expense.withValues(alpha: 0.35),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: c.expense.withValues(alpha: 0.08),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: c.expense,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: BlocListener<RecordsCubit, RecordsState>(
        listener: (context, state) {
          if (state is RecordsLoaded && state.records.isNotEmpty) {
            final updated = state.records.firstWhere(
              (r) => r.id == _currentRecord.id,
              orElse: () => _currentRecord,
            );
            if (mounted && updated != _currentRecord) {
              setState(() {
                _currentRecord = updated;
              });
            }
          }
        },
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSizes.p16),
                child: RepaintBoundary(
                  key: _repaintKey,
                  child: Container(
                    color: c.scaffoldBackground,
                    padding: const EdgeInsets.all(AppSizes.p8),
                    child: isDailySettlement
                        ? _buildDailySettlementDetails(
                            context: context,
                            record: record,
                            farmName: farmName,
                            collectionsList: collectionsList,
                            outgoingsList: outgoingsList,
                            sessionNote: sessionNote,
                            totalCollections: totalCollectionsSnapshot,
                            totalOutgoings: totalOutgoingsSnapshot,
                            netBalance: netBalanceSnapshot,
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AppCard(
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            record.title,
                                            style: AppTextStyles.titleMedium
                                                .copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color: c.primary,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: AppSizes.p8),
                                        Row(
                                          children: [
                                             if (isSettled) ...[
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
                                                   style: AppTextStyles.bodySmall
                                                       .copyWith(
                                                         color: c.income,
                                                         fontWeight: FontWeight.bold,
                                                       ),
                                                 ),
                                               ),
                                               const SizedBox(width: AppSizes.p8),
                                             ],
                                            Text(
                                              AppDateUtils.formatDateTime(
                                                record.createdAt,
                                              ),
                                              style: AppTextStyles.bodyMedium
                                                  .copyWith(
                                                    color: c.textSecondary,
                                                  ),
                                            ),
                                            if (isEdited) ...[
                                              const SizedBox(
                                                width: AppSizes.p8,
                                              ),
                                              EditedBadge(),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: AppSizes.p12),
                                    Divider(color: c.divider),
                                    const SizedBox(height: AppSizes.p8),
                                    _buildDetailRow(
                                      context,
                                      AppStrings.farmLabel,
                                      farmName,
                                    ),
                                    if (traderName.isNotEmpty) ...[
                                      const SizedBox(height: AppSizes.p4),
                                      _buildDetailRow(
                                        context,
                                        AppStrings.traderNameLabel,
                                        traderName,
                                      ),
                                      if (vehicleNumber.isNotEmpty) ...[
                                        const SizedBox(height: AppSizes.p4),
                                        _buildDetailRow(
                                          context,
                                          AppStrings.vehicleNumberLabel,
                                          vehicleNumber,
                                        ),
                                      ],
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSizes.p16),
                              if (hasValidTransaction) ...[
                                Text(
                                  AppStrings.recordedOperationDetails,
                                  style: AppTextStyles.titleMedium.copyWith(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: AppSizes.p8),
                                AppCard(
                                  child: Column(
                                    children: [
                                      _buildDetailRow(
                                        context,
                                        AppStrings.totalCages,
                                        AppFormatters.formatNumber(totalCages),
                                      ),
                                      const SizedBox(height: AppSizes.p8),
                                      _buildDetailRow(
                                        context,
                                        AppStrings.totalWeight,
                                        '${AppFormatters.formatNumber(totalWeight)} كجم',
                                      ),
                                      const SizedBox(height: AppSizes.p8),
                                      _buildDetailRow(
                                        context,
                                        AppStrings.cageWeightLabel,
                                        '${AppFormatters.formatNumber(cageWeight)} كجم',
                                      ),
                                      const SizedBox(height: AppSizes.p8),
                                      _buildDetailRow(
                                        context,
                                        AppStrings.netCageWeightLabel,
                                        '${AppFormatters.formatNumber(netCageWeight)} كجم',
                                      ),
                                      const SizedBox(height: AppSizes.p8),
                                      _buildDetailRow(
                                        context,
                                        AppStrings.netWeightLabel,
                                        '${AppFormatters.formatNumber(netWeight)} كجم',
                                      ),
                                      const SizedBox(height: AppSizes.p8),
                                      _buildMoneyRow(
                                        context,
                                        AppStrings.pricePerKgLabel,
                                        pricePerKg,
                                        unitPrice: true,
                                      ),
                                      const SizedBox(height: AppSizes.p12),
                                      Divider(color: c.divider),
                                      const SizedBox(height: AppSizes.p8),
                                      _buildMoneyRow(
                                        context,
                                        AppStrings.totalAmountLabel,
                                        totalAmount,
                                        color: c.primary,
                                      ),
                                      const SizedBox(height: AppSizes.p8),
                                      _buildExpandableReceivedSection(
                                        context,
                                        receivedAmount: receivedAmount,
                                        cashAmount: (snapshot['cashAmount'] as num?)?.toDouble() ?? receivedAmount,
                                        walletAmount: (snapshot['walletAmount'] as num?)?.toDouble() ?? 0.0,
                                        instapayAmount: (snapshot['instapayAmount'] as num?)?.toDouble() ?? 0.0,
                                        onEdit: () =>
                                            _onEditReceivedBreakdown(context),
                                      ),
                                      const SizedBox(height: AppSizes.p8),
                                      _buildRemainingBox(
                                        context,
                                        label: isDueToTrader
                                            ? AppStrings.dueToTraderLabel
                                            : AppStrings.remainingLabel,
                                        amount: remainingAmount,
                                        isSettled: isSettled,
                                        isDueToTrader: isDueToTrader,
                                      ),
                                    ],
                                  ),
                                ),
                                if (entries.isNotEmpty) ...[
                                  const SizedBox(height: AppSizes.p16),
                                  Text(
                                    AppStrings.cagesWeightsDetails,
                                    style: AppTextStyles.titleMedium.copyWith(
                                      color: c.textPrimary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: AppSizes.p8),
                                  AppCard(
                                    child: Column(
                                      children: [
                                        for (var index = 0;
                                            index < entries.length;
                                            index++) ...[
                                          if (index > 0)
                                            const SizedBox(height: AppSizes.p8),
                                          _cageRow(
                                            context,
                                            index: index,
                                            entry: entries[index] as Map,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ],
                          ),
                  ),
                ),
              ),
            ),
            if (isDailySettlement || hasValidTransaction)
              Container(
                padding: const EdgeInsets.all(AppSizes.p16),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppSizes.r20),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: c.shadow,
                      blurRadius: 16,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          text: AppStrings.shareHistoryRecord,
                          icon: Icons.share_rounded,
                          backgroundColor: isDailySettlement
                              ? c.primary
                              : c.primaryContainer,
                          textColor: isDailySettlement
                              ? c.textOnPrimary
                              : c.primary,
                          borderColor: isDailySettlement ? null : c.border,
                          isLoading: _isSharing,
                          onPressed: _shareRecordAsImage,
                        ),
                      ),
                      if (isDailySettlement) ...[
                        const SizedBox(width: AppSizes.p12),
                        Expanded(
                          child: AppButton(
                            text: AppStrings.editDailySummary,
                            icon: Icons.edit_note_rounded,
                            backgroundColor: c.primary,
                            textColor: c.textOnPrimary,
                            onPressed: () => _onEditDailySummary(context),
                          ),
                        ),
                      ] else ...[
                        const SizedBox(width: AppSizes.p12),
                        Expanded(
                          child: AppButton(
                            text: AppStrings.editAccounts,
                            icon: Icons.edit_note_rounded,
                            backgroundColor: c.primary,
                            textColor: c.textOnPrimary,
                            onPressed: () => _onEditAccounts(context),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpandableReceivedSection(
    BuildContext context, {
    required double receivedAmount,
    required double cashAmount,
    required double walletAmount,
    required double instapayAmount,
    required VoidCallback onEdit,
  }) {
    final c = context.appColors;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppSizes.r8),
        border: Border.all(color: c.border.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _isReceivedExpanded = !_isReceivedExpanded;
              });
            },
            borderRadius: BorderRadius.circular(AppSizes.r8),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizes.p8,
                vertical: AppSizes.p6,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        _isReceivedExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: c.textSecondary,
                      ),
                      const SizedBox(width: AppSizes.p4),
                      Text(
                        AppStrings.receivedAmountLabel,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                      const SizedBox(width: AppSizes.p6),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: onEdit,
                          borderRadius: BorderRadius.circular(AppSizes.r8),
                          child: Container(
                            padding: const EdgeInsets.all(AppSizes.p4),
                            decoration: BoxDecoration(
                              color: c.primaryContainer,
                              borderRadius: BorderRadius.circular(AppSizes.r8),
                              border: Border.all(
                                color: c.primaryLight,
                                width: 0.8,
                              ),
                            ),
                            child: Icon(
                              Icons.edit_rounded,
                              size: 16,
                              color: c.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: AppSizes.p8),
                  Expanded(
                    child: AppMoneyText(
                      amount: receivedAmount,
                      color: c.income,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_isReceivedExpanded) ...[
            Divider(color: c.divider, height: 1),
            Container(
              padding: const EdgeInsets.all(AppSizes.p10),
              color: c.primaryContainer.withValues(alpha: 0.3),
              child: Column(
                children: [
                  _buildSubMoneyRow(context, AppStrings.cashAmount, cashAmount),
                  const SizedBox(height: AppSizes.p4),
                  _buildSubMoneyRow(context, AppStrings.walletAmount, walletAmount),
                  const SizedBox(height: AppSizes.p4),
                  _buildSubMoneyRow(context, AppStrings.instapayAmount, instapayAmount),
                  const SizedBox(height: AppSizes.p6),
                  Divider(color: c.divider, height: 1),
                  const SizedBox(height: AppSizes.p6),
                  _buildSubMoneyRow(
                    context,
                    AppStrings.totalReceivedAmount,
                    receivedAmount,
                    isBold: true,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSubMoneyRow(
    BuildContext context,
    String label,
    double amount, {
    bool isBold = false,
  }) {
    final c = context.appColors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: isBold
              ? AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.bold,
                  color: c.textPrimary,
                )
              : AppTextStyles.bodySmall.copyWith(color: c.textSecondary),
        ),
        const SizedBox(width: AppSizes.p8),
        Expanded(
          child: AppMoneyText(
            amount: amount,
            color: isBold ? c.income : c.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(BuildContext context, String label, String value) {
    final c = context.appColors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
            child: Text(
          label,
          style: AppTextStyles.bodyMedium.copyWith(color: c.textSecondary),
        ),
          ),
        Text(
          value,
          style: AppTextStyles.bodyLarge.copyWith(
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
          ),
        ),
      ],
    );
  }

  /// Framed "remaining" box: red while an amount is left, green when fully
  /// paid, amber when the trader is owed money back.
  Widget _buildRemainingBox(
    BuildContext context, {
    required String label,
    required double amount,
    required bool isSettled,
    required bool isDueToTrader,
  }) {
    final Color tone = isSettled
        ? const Color(0xFF2E7D32)
        : isDueToTrader
            ? const Color(0xFFEF6C00)
            : const Color(0xFFD32F2F);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.p12,
        vertical: AppSizes.p10,
      ),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppSizes.r12),
        border: Border.all(color: tone, width: 2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
            label,
            style: AppTextStyles.bodyMedium.copyWith(color: tone),
          ),
          ),
          const SizedBox(width: AppSizes.p12),
          Text(
            '${AppFormatters.formatNumber(amount)} ${AppStrings.currencyEGP}${isSettled ? ' ✓' : ''}',
            style: AppTextStyles.titleLarge.copyWith(
              color: tone,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMoneyRow(
    BuildContext context,
    String label,
    double amount, {
    Color? color,
    VoidCallback? onEdit,
    bool unitPrice = false,
  }) {
    final c = context.appColors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Text(
              label,
              style: AppTextStyles.bodyMedium.copyWith(
                color: color ?? c.textSecondary,
              ),
            ),
            if (onEdit != null) ...[
              const SizedBox(width: AppSizes.p6),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onEdit,
                  borderRadius: BorderRadius.circular(AppSizes.r8),
                  child: Container(
                    padding: const EdgeInsets.all(AppSizes.p4),
                    decoration: BoxDecoration(
                      color: c.primaryContainer,
                      borderRadius: BorderRadius.circular(AppSizes.r8),
                      border: Border.all(
                        color: c.primaryLight,
                        width: 0.8,
                      ),
                    ),
                    child: Icon(
                      Icons.edit_rounded,
                      size: 16,
                      color: c.primary,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(width: AppSizes.p8),
        Expanded(
          child: AppMoneyText(
            amount: amount,
            color: color ?? c.textPrimary,
            unitPrice: unitPrice,
          ),
        ),
      ],
    );
  }

  Widget _buildDailySettlementDetails({
    required BuildContext context,
    required ActivityRecordEntity record,
    required String farmName,
    required List collectionsList,
    required List outgoingsList,
    required String sessionNote,
    required double totalCollections,
    required double totalOutgoings,
    required double netBalance,
  }) {
    final c = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      record.title,
                      style: AppTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.bold,
                        color: c.primary,
                      ),
                    ),
                  ),
                  Text(
                    AppDateUtils.formatDateTime(record.createdAt),
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.p12),
              Divider(color: c.divider),
              const SizedBox(height: AppSizes.p8),
              _buildDetailRow(context, AppStrings.farmLabel, farmName),
            ],
          ),
        ),
        const SizedBox(height: AppSizes.p16),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(AppSizes.p12),
                decoration: BoxDecoration(
                  color: c.successContainer,
                  borderRadius: BorderRadius.circular(AppSizes.r12),
                  border: Border.all(color: c.success.withValues(alpha: 0.3)),
                ),
                child: Column(
                  children: [
                    Text(
                      AppStrings.collectionsTitle,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: c.success,
                      ),
                    ),
                    const SizedBox(height: AppSizes.p4),
                    Text(
                      AppFormatters.formatCurrency(totalCollections),
                      style: AppTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.bold,
                        color: c.success,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSizes.p8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(AppSizes.p12),
                decoration: BoxDecoration(
                  color: c.expenseContainer,
                  borderRadius: BorderRadius.circular(AppSizes.r12),
                  border: Border.all(
                    color: c.expense.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      AppStrings.outgoingsTitle,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: c.expense,
                      ),
                    ),
                    const SizedBox(height: AppSizes.p4),
                    Text(
                      AppFormatters.formatCurrency(totalOutgoings),
                      style: AppTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.bold,
                        color: c.expense,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSizes.p8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(AppSizes.p12),
                decoration: BoxDecoration(
                  color: c.infoContainer,
                  borderRadius: BorderRadius.circular(AppSizes.r12),
                  border: Border.all(color: c.info.withValues(alpha: 0.3)),
                ),
                child: Column(
                  children: [
                    Text(
                      AppStrings.net,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: c.info,
                      ),
                    ),
                    const SizedBox(height: AppSizes.p4),
                    Text(
                      AppFormatters.formatCurrency(netBalance),
                      style: AppTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.bold,
                        color: c.info,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (collectionsList.isNotEmpty) ...[
          const SizedBox(height: AppSizes.p16),
          Text(
            AppStrings.traderCollectionsDetails,
            style: AppTextStyles.titleMedium.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: AppSizes.p8),
          AppCard(
            child: Column(
              children: collectionsList.map((cItem) {
                final map = Map<String, dynamic>.from(cItem as Map);
                final name = map['traderName'] ?? '';
                final amount = (map['amount'] as num?)?.toDouble() ?? 0.0;
                final remaining = (map['remaining'] as num?)?.toDouble() ?? 0.0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSizes.p8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
            child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: AppTextStyles.bodyLarge.copyWith(
                              fontWeight: FontWeight.bold,
                              color: c.textPrimary,
                            ),
                          ),
                          Text(
                            'واصل: ${amount.truncate()} | باقٍ: ${remaining.truncate()} | إجمالي: ${(amount + remaining).truncate()} ${AppStrings.currencyEGP}',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
          ),
                      Text(
                        AppFormatters.formatCurrency(amount),
                        style: AppTextStyles.titleMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: c.income,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        if (outgoingsList.isNotEmpty) ...[
          const SizedBox(height: AppSizes.p16),
          Text(
            AppStrings.generalOutgoings,
            style: AppTextStyles.titleMedium.copyWith(
              color: c.expense,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: AppSizes.p8),
          AppCard(
            child: Column(
              children: outgoingsList.map((o) {
                final map = Map<String, dynamic>.from(o as Map);
                final title = map['title'] ?? '';
                final amount = (map['amount'] as num?)?.toDouble() ?? 0.0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSizes.p8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
            child: Text(
                        title,
                        style: AppTextStyles.bodyLarge.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
          ),
                      Text(
                        AppFormatters.formatCurrency(amount),
                        style: AppTextStyles.titleMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: c.expense,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        if (sessionNote.trim().isNotEmpty) ...[
          const SizedBox(height: AppSizes.p16),
          Text(
            AppStrings.notesLabel,
            style: AppTextStyles.titleMedium.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: AppSizes.p8),
          AppCard(
            child: Container(
              width: double.infinity,
              alignment: Alignment.centerRight,
              child: Text(
                sessionNote,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: c.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// One cage/weight line, drawn as its own chip so consecutive rows read as
  /// separate items instead of one block of text.
  Widget _cageRow(
    BuildContext context, {
    required int index,
    required Map entry,
  }) {
    final c = context.appColors;
    final count = entry['cageCount'] ?? 0;
    final weight = (entry['weight'] as num?)?.toDouble() ?? 0.0;
    final tinted = index.isEven;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.p12,
        vertical: AppSizes.p10,
      ),
      decoration: BoxDecoration(
        color: tinted ? c.primary.withValues(alpha: 0.06) : c.surface,
        borderRadius: BorderRadius.circular(AppSizes.r12),
        border: Border.all(color: c.border.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
            AppStrings.rowCagesCount.tr(
              namedArgs: {'row': '${index + 1}', 'count': '$count'},
            ),
            style: AppTextStyles.bodyMedium.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          ),
          Text(
            '${AppFormatters.formatNumber(weight)} كجم',
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.bold,
              color: c.primary,
            ),
          ),
        ],
      ),
    );
  }
}
