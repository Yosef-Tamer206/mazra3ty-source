import 'dart:convert';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/input_formatters.dart';
import '../../../../domain/entities/trader_entity.dart';
import '../../../../domain/entities/trader_transaction_entity.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_custom_app_bar.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/confirmation_dialog.dart';
import '../../cubit/traders_cubit.dart';
import '../../../voice/domain/voice_intent.dart';
import '../../../voice/presentation/voice_actions.dart';

class AccountRowControllers {
  final TextEditingController cageController;
  final TextEditingController weightController;
  final FocusNode cageFocusNode;
  final FocusNode weightFocusNode;
  Timer? debounceTimer;

  AccountRowControllers({String cageText = '', String weightText = ''})
    : cageController = TextEditingController(text: cageText),
      weightController = TextEditingController(text: weightText),
      cageFocusNode = FocusNode(),
      weightFocusNode = FocusNode();

  void dispose() {
    debounceTimer?.cancel();
    cageController.dispose();
    weightController.dispose();
    cageFocusNode.dispose();
    weightFocusNode.dispose();
  }
}

class TraderAccountsScreen extends StatefulWidget {
  final TraderEntity trader;
  final TraderTransactionEntity? existingTransaction;
  final bool isNewTraderFirstTransaction;
  final bool isExistingTraderNewTransaction;
  final bool isEditingExistingTransaction;
  final String? previousRecordId;

  /// Filled when a voice command already said the weight in kilograms.
  final double? initialWeightKg;

  const TraderAccountsScreen({
    super.key,
    required this.trader,
    this.existingTransaction,
    this.isNewTraderFirstTransaction = false,
    this.isExistingTraderNewTransaction = false,
    this.isEditingExistingTransaction = false,
    this.previousRecordId,
    this.initialWeightKg,
  });

  @override
  State<TraderAccountsScreen> createState() => _TraderAccountsScreenState();
}

class _TraderAccountsScreenState extends State<TraderAccountsScreen>
    with WidgetsBindingObserver {
  final List<AccountRowControllers> _rows = [];
  late TextEditingController _vehicleController;
  late TextEditingController _nameController;
  Timer? _draftSaveTimer;
  bool _hasRestoredDraft = false;
  String? _lastSavedDraft;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _nameController = TextEditingController(text: widget.trader.name);
    _vehicleController = TextEditingController(
      text:
          widget.existingTransaction?.vehicleNumber ??
          widget.trader.vehicleNumber,
    );
    _vehicleController.addListener(_scheduleDraftSave);

    if (widget.existingTransaction != null &&
        widget.existingTransaction!.entries.isNotEmpty) {
      for (final entry in widget.existingTransaction!.entries) {
        final controllers = AccountRowControllers(
          cageText: entry.cageCount.toString(),
          weightText: AppFormatters.formatNumber(entry.weight),
        );
        _attachRowListeners(controllers);
        _rows.add(controllers);
      }
      _addNewRow();
    } else {
      _loadDraftIfAvailable();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _saveDraftNow();
    }
  }

  Future<void> _loadDraftIfAvailable() async {
    final cubit = context.read<TradersCubit>();
    final draft = await cubit.loadTraderDraft(
      widget.trader.farmId,
      widget.trader.id,
    );
    if (!mounted) return;

    if (draft != null) {
      final entriesData = draft['entries'] as List?;
      final vehicle = draft['vehicleNumber'] as String?;

      if (vehicle != null && vehicle.isNotEmpty) {
        _vehicleController.text = vehicle;
      }

      if (entriesData != null && entriesData.isNotEmpty) {
        setState(() {
          for (final row in _rows) {
            row.dispose();
          }
          _rows.clear();

          for (final item in entriesData) {
            final map = item as Map<String, dynamic>;
            final rawCage = map['cage']?.toString() ?? '';
            final cageNumber = AppFormatters.parseInt(rawCage);
            final cageText = cageNumber > 0 ? cageNumber.toString() : '';
            final weightText = map['weight']?.toString() ?? '';
            final controllers = AccountRowControllers(
              cageText: cageText,
              weightText: weightText,
            );
            _attachRowListeners(controllers);
            _rows.add(controllers);
          }
          _addNewRow();
        });

        if (!_hasRestoredDraft) {
          _hasRestoredDraft = true;
          AppNotification.showInfo(context, AppStrings.draftRestored);
        }
        return;
      }
    }

    if (_rows.isEmpty) {
      _addNewRow();
    }
    _seedSpokenWeight();
  }

  /// A spoken command can already carry the weight. Seed it after any draft has
  /// been restored, so the form opens ready for him to check and save.
  void _seedSpokenWeight() {
    final kg = widget.initialWeightKg;
    if (kg == null || kg <= 0 || !mounted) return;
    final text = AppFormatters.formatNumber(kg);
    setState(() {
      if (_rows.isEmpty) {
        final controllers = AccountRowControllers(weightText: text);
        _attachRowListeners(controllers);
        _rows.add(controllers);
      } else {
        _rows.first.weightController.text = text;
      }
    });
  }

  /// The mic on this screen fills the row he is looking at, after the same
  /// confirmation sheet as everywhere else: "الوزن ٢٥٠" goes into the weight
  /// cell and "الأقفاص ٤" into the crates cell of the first row.
  void _handleVoiceIntent(VoiceIntent intent) {
    switch (intent.type) {
      case VoiceIntentType.addWeight:
      case VoiceIntentType.setRow:
        _fillRow(
          weightKg: intent.weightKg,
          cageCount: intent.cageCount,
        );
        return;

      default:
        // Anything else keeps its normal behaviour (navigation, forms).
        VoiceActions.handle(context, intent);
    }
  }

  void _fillRow({double? weightKg, int? cageCount}) {
    if (!mounted || (weightKg == null && cageCount == null)) return;
    setState(() {
      if (_rows.isEmpty) {
        final controllers = AccountRowControllers();
        _attachRowListeners(controllers);
        _rows.add(controllers);
      }
      final row = _rows.first;
      if (weightKg != null) {
        row.weightController.text = AppFormatters.formatNumber(weightKg);
      }
      if (cageCount != null) {
        row.cageController.text = cageCount.toString();
      }
    });
  }

  void _scheduleDraftSave() {
    _draftSaveTimer?.cancel();
    _draftSaveTimer = Timer(const Duration(milliseconds: 1200), () {
      _saveDraftNow();
    });
  }

  void _saveDraftNow() {
    if (!mounted || widget.existingTransaction != null) return;

    final draftEntries = <Map<String, String>>[];
    for (final row in _rows) {
      final cage = row.cageController.text.trim();
      final weight = row.weightController.text.trim();
      if (cage.isNotEmpty || weight.isNotEmpty) {
        draftEntries.add({'cage': cage, 'weight': weight});
      }
    }

    final vehicle = _vehicleController.text.trim();
    if (draftEntries.isEmpty && vehicle.isEmpty) return;

    final draftData = {'vehicleNumber': vehicle, 'entries': draftEntries};

    // The draft now goes to Supabase, so only push it when it actually changed.
    final signature = jsonEncode(draftData);
    if (signature == _lastSavedDraft) return;
    _lastSavedDraft = signature;

    context.read<TradersCubit>().saveTraderDraft(
      widget.trader.farmId,
      widget.trader.id,
      draftData,
    );
  }

  void _attachRowListeners(AccountRowControllers controllers) {
    controllers.cageController.addListener(
      () => _onRowDataChanged(controllers),
    );
    controllers.weightController.addListener(
      () => _onRowDataChanged(controllers),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _draftSaveTimer?.cancel();
    _vehicleController.dispose();
    _nameController.dispose();
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  void _addNewRow() {
    final controllers = AccountRowControllers();
    _attachRowListeners(controllers);
    setState(() {
      _rows.add(controllers);
    });
  }

  void _onRowDataChanged(AccountRowControllers controllers) {
    _scheduleDraftSave();
    controllers.debounceTimer?.cancel();
    final cageText = controllers.cageController.text.trim();
    final cage = AppFormatters.parseInt(cageText);

    if (cage > 0 && cage <= 9 && controllers.cageFocusNode.hasFocus) {
      controllers.debounceTimer = Timer(const Duration(milliseconds: 400), () {
        if (mounted && controllers.cageFocusNode.hasFocus) {
          controllers.weightFocusNode.requestFocus();
        }
      });
    }

    if (_rows.isNotEmpty) {
      final lastRow = _rows.last;
      final lastCage = AppFormatters.parseInt(lastRow.cageController.text);
      final lastWeight = AppFormatters.parseDouble(
        lastRow.weightController.text,
      );

      if (lastCage > 0 && lastWeight > 0) {
        _addNewRow();
      } else {
        setState(() {});
      }
    }
  }

  void _removeRow(int index) {
    if (_rows.length > 1) {
      setState(() {
        final removed = _rows.removeAt(index);
        removed.dispose();
      });
      _scheduleDraftSave();
    }
  }

  List<TraderAccountEntryEntity> _getValidEntries() {
    final List<TraderAccountEntryEntity> valid = [];
    for (final row in _rows) {
      final cage = AppFormatters.parseInt(row.cageController.text);
      final weight = AppFormatters.parseDouble(row.weightController.text);
      if (cage > 0 && weight > 0) {
        valid.add(TraderAccountEntryEntity(cageCount: cage, weight: weight));
      }
    }
    return valid;
  }

  int get _totalCages {
    return _getValidEntries().fold(0, (sum, item) => sum + item.cageCount);
  }

  double get _totalWeight {
    return _getValidEntries().fold(0.0, (sum, item) => sum + item.weight);
  }

  void _proceedToCalculation() {
    final validEntries = _getValidEntries();
    if (validEntries.isEmpty) return;
    _saveDraftNow();

    final updatedName = _nameController.text.trim();
    final effectiveTrader = updatedName.isNotEmpty
        ? widget.trader.copyWith(name: updatedName)
        : widget.trader;

    Navigator.pushNamed(
      context,
      AppRoutes.calculationResult,
      arguments: {
        'trader': effectiveTrader,
        'vehicleNumber': _vehicleController.text.trim(),
        'entries': validEntries,
        'totalCages': _totalCages,
        'totalWeight': _totalWeight,
        'existingTransaction': widget.existingTransaction,
        'isNewTraderFirstTransaction': widget.isNewTraderFirstTransaction,
        'isExistingTraderNewTransaction': widget.isExistingTraderNewTransaction,
        'isEditingExistingTransaction': widget.isEditingExistingTransaction,
        'previousRecordId': widget.previousRecordId,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final validEntries = _getValidEntries();
    final isValid = validEntries.isNotEmpty;

    return Scaffold(
      appBar: AppCustomAppBar(
        title: '${AppStrings.traderAccountsTitle} - ${widget.trader.name}',
        showVoice: true,
        onVoiceIntent: _handleVoiceIntent,
        voiceContextTrader: VoiceTrader(
          id: widget.trader.id,
          name: widget.trader.name,
        ),
      ),
      body: Column(
        children: [
          _buildTraderHeader(),
          _buildTableHeader(),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.p16),
              itemCount: _rows.length,
              itemBuilder: (context, index) {
                final rowControllers = _rows[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSizes.p8),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        alignment: Alignment.center,
                        child: Text(
                          '${index + 1}',
                          style: AppTextStyles.bodyMedium.copyWith(
                            fontWeight: FontWeight.bold,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSizes.p8),
                      Expanded(
                        child: TextFormField(
                          controller: rowControllers.cageController,
                          focusNode: rowControllers.cageFocusNode,
                          keyboardType: TextInputType.number,
                          inputFormatters: const [DigitsOnlyFormatter()],
                          textInputAction: TextInputAction.next,
                          onFieldSubmitted: (_) {
                            rowControllers.weightFocusNode.requestFocus();
                          },
                          decoration: InputDecoration(
                            hintText: '0',
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: AppSizes.p12,
                              vertical: AppSizes.p8,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(AppSizes.r8),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSizes.p8),
                      Expanded(
                        child: TextFormField(
                          controller: rowControllers.weightController,
                          focusNode: rowControllers.weightFocusNode,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            hintText: '0.0',
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: AppSizes.p12,
                              vertical: AppSizes.p8,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(AppSizes.r8),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSizes.p8),
                      IconButton(
                        icon: Icon(
                          Icons.delete_outline,
                          color: c.expense,
                        ),
                        onPressed: _rows.length > 1
                            ? () async {
                                FocusScope.of(context).unfocus();
                                final confirm = await ConfirmationDialog.show(
                                  context: context,
                                  title: AppStrings.deleteConfirmationTitle,
                                  message: 'هل أنت متأكد من رغبتك في حذف هذا الصف؟',
                                  confirmText: AppStrings.delete,
                                  isDanger: true,
                                );
                                if (confirm == true && mounted) {
                                  _removeRow(index);
                                }
                              }
                            : null,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          _buildTotalsFooter(isValid),
        ],
      ),
    );
  }

  Widget _buildTraderHeader() {
    final c = context.appColors;
    final showVehicleInput = !widget.isNewTraderFirstTransaction;

    return AppCard(
      margin: const EdgeInsets.all(AppSizes.p16),
      backgroundColor: c.primaryContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.isEditingExistingTransaction) ...[
            TextFormField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: AppStrings.traderNameLabel,
                hintText: AppStrings.enterTraderNameHint,
                filled: true,
                fillColor: c.inputFill,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.p12,
                  vertical: AppSizes.p12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSizes.r8),
                ),
              ),
            ),
            const SizedBox(height: AppSizes.p12),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
            child: Text(
                  widget.trader.name,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: c.textPrimary,
                  ),
                ),
          ),
                if (!showVehicleInput && widget.trader.vehicleNumber.isNotEmpty)
                  Text(
                    'سيارة: ${widget.trader.vehicleNumber}',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
              ],
            ),
          ],
          if (showVehicleInput) ...[
            const SizedBox(height: AppSizes.p12),
            TextFormField(
              controller: _vehicleController,
              decoration: InputDecoration(
                labelText: AppStrings.vehicleNumberLabel,
                hintText: AppStrings.enterVehicleForTx,
                filled: true,
                fillColor: c.inputFill,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.p12,
                  vertical: AppSizes.p12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSizes.r8),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTableHeader() {
    final c = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.p16,
        vertical: AppSizes.p8,
      ),
      color: c.scaffoldBackground,
      child: Row(
        children: [
          const SizedBox(width: 40),
          Expanded(
            child: Text(
              AppStrings.cageCountLabel,
              textAlign: TextAlign.center,
              style: AppTextStyles.titleSmall.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: AppSizes.p8),
          Expanded(
            child: Text(
              AppStrings.weightLabel,
              textAlign: TextAlign.center,
              style: AppTextStyles.titleSmall.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _buildTotalsFooter(bool isValid) {
    final c = context.appColors;
    return Container(
      padding: const EdgeInsets.all(AppSizes.p16),
      decoration: BoxDecoration(
        color: c.surface,
        boxShadow: [
          BoxShadow(
            color: c.shadow,
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
            child: Text(
                '${AppStrings.totalCages}: ${AppFormatters.formatNumber(_totalCages)}',
                style: AppTextStyles.titleSmall.copyWith(
                  fontWeight: FontWeight.bold,
                  color: c.primary,
                ),
              ),
          ),
              Text(
                '${AppStrings.totalWeight}: ${AppFormatters.formatNumber(_totalWeight)} كجم',
                style: AppTextStyles.titleSmall.copyWith(
                  fontWeight: FontWeight.bold,
                  color: c.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.p12),
          AppButton(
            text: AppStrings.calculateResult,
            icon: Icons.calculate_outlined,
            onPressed: isValid ? _proceedToCalculation : null,
          ),
        ],
      ),
    );
  }
}
