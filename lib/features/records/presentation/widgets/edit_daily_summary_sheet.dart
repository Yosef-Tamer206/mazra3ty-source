import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_money_text.dart';
import '../../../../shared/widgets/app_text_field.dart';

class EditDailySummarySheet extends StatefulWidget {
  final List<Map<String, dynamic>> initialCollections;
  final List<Map<String, dynamic>> initialOutgoings;

  const EditDailySummarySheet({
    super.key,
    required this.initialCollections,
    required this.initialOutgoings,
  });

  @override
  State<EditDailySummarySheet> createState() => _EditDailySummarySheetState();
}

class _CollectionItemControllers {
  final String id;
  final TextEditingController nameController;
  final TextEditingController amountController;
  final TextEditingController remainingController;
  String paymentMethod;

  _CollectionItemControllers({
    required this.id,
    required this.nameController,
    required this.amountController,
    required this.remainingController,
    required this.paymentMethod,
  });

  void dispose() {
    nameController.dispose;
    amountController.dispose;
    remainingController.dispose;
  }
}

class _OutgoingItemControllers {
  final String id;
  final TextEditingController titleController;
  final TextEditingController amountController;
  final TextEditingController notesController;

  _OutgoingItemControllers({
    required this.id,
    required this.titleController,
    required this.amountController,
    required this.notesController,
  });

  void dispose() {
    titleController.dispose;
    amountController.dispose;
    notesController.dispose;
  }
}

class _EditDailySummarySheetState extends State<EditDailySummarySheet> {
  final _formKey = GlobalKey<FormState>();
  final List<_CollectionItemControllers> _collections = [];
  final List<_OutgoingItemControllers> _outgoings = [];

  final List<String> _paymentMethods = [
    AppStrings.cashAmount,
    AppStrings.walletAmount,
    AppStrings.instapayAmount,
  ];

  @override
  void initState() {
    super.initState();
    for (final c in widget.initialCollections) {
      _collections.add(
        _CollectionItemControllers(
          id: c['id'] as String? ?? UniqueKey().toString(),
          nameController: TextEditingController(text: c['traderName'] as String? ?? ''),
          amountController: TextEditingController(
            text: ((c['amount'] as num?)?.toDouble() ?? 0.0).truncate().toString(),
          ),
          remainingController: TextEditingController(
            text: ((c['remaining'] as num?)?.toDouble() ?? 0.0).truncate().toString(),
          ),
          paymentMethod: c['paymentMethod'] as String? ?? AppStrings.cashAmount,
        ),
      );
    }

    for (final o in widget.initialOutgoings) {
      _outgoings.add(
        _OutgoingItemControllers(
          id: o['id'] as String? ?? UniqueKey().toString(),
          titleController: TextEditingController(text: o['title'] as String? ?? ''),
          amountController: TextEditingController(
            text: ((o['amount'] as num?)?.toDouble() ?? 0.0).truncate().toString(),
          ),
          notesController: TextEditingController(text: o['notes'] as String? ?? ''),
        ),
      );
    }
  }

  @override
  void dispose() {
    for (final c in _collections) {
      c.dispose();
    }
    for (final o in _outgoings) {
      o.dispose();
    }
    super.dispose();
  }

  double get _totalCollections {
    double sum = 0.0;
    for (final c in _collections) {
      sum += (AppFormatters.parseDouble(c.amountController.text)).truncateToDouble();
    }
    return sum;
  }

  double get _totalOutgoings {
    double sum = 0.0;
    for (final o in _outgoings) {
      sum += (AppFormatters.parseDouble(o.amountController.text)).truncateToDouble();
    }
    return sum;
  }

  double get _netBalance => _totalCollections - _totalOutgoings;

  void _onSave() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final updatedCollections = _collections.map((c) {
      final amount = AppFormatters.parseDouble(c.amountController.text).truncateToDouble();
      final remaining = AppFormatters.parseDouble(c.remainingController.text).truncateToDouble();
      final total = amount + remaining;
      return {
        'id': c.id,
        'traderName': c.nameController.text.trim(),
        'amount': amount,
        'remaining': remaining,
        'paymentMethod': c.paymentMethod,
        'traderTotal': total,
        'date': DateTime.now().toIso8601String(),
      };
    }).toList();

    final updatedOutgoings = _outgoings.map((o) {
      final amount = AppFormatters.parseDouble(o.amountController.text).truncateToDouble();
      return {
        'id': o.id,
        'title': o.titleController.text.trim(),
        'amount': amount,
        'notes': o.notesController.text.trim(),
        'date': DateTime.now().toIso8601String(),
      };
    }).toList();

    Navigator.pop(context, {
      'collections': updatedCollections,
      'outgoings': updatedOutgoings,
      'totalCollections': _totalCollections,
      'totalOutgoings': _totalOutgoings,
      'netBalance': _netBalance,
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final keyboardPadding = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboardPadding),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: c.scaffoldBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSizes.r24)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizes.p16,
                vertical: AppSizes.p14,
              ),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSizes.r24)),
                border: Border(bottom: BorderSide(color: c.border)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppStrings.editDailySummary,
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.bold,
                      color: c.textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(AppSizes.p16),
                  children: [
                    // Live totals summary
                    Container(
                      padding: const EdgeInsets.all(AppSizes.p12),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(AppSizes.r12),
                        border: Border.all(color: c.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  AppStrings.collectionsTitle,
                                  style: AppTextStyles.bodySmall.copyWith(color: c.success),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                AppMoneyText(
                                  amount: _totalCollections,
                                  color: c.success,
                                  showWords: false,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  AppStrings.outgoingsTitle,
                                  style: AppTextStyles.bodySmall.copyWith(color: c.expense),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                AppMoneyText(
                                  amount: _totalOutgoings,
                                  color: c.expense,
                                  showWords: false,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  AppStrings.net,
                                  style: AppTextStyles.bodySmall.copyWith(color: c.info),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                AppMoneyText(
                                  amount: _netBalance,
                                  color: c.info,
                                  showWords: false,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSizes.p16),

                  // Collections section
                  if (_collections.isNotEmpty) ...[
                    Text(
                      AppStrings.traderCollections,
                      style: AppTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.bold,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSizes.p8),
                    ..._collections.asMap().entries.map((entry) {
                      final index = entry.key;
                      final col = entry.value;
                      final amount = AppFormatters.parseDouble(col.amountController.text).truncateToDouble();
                      final rem = AppFormatters.parseDouble(col.remainingController.text).truncateToDouble();
                      final total = amount + rem;

                      return AppCard(
                        margin: const EdgeInsets.only(bottom: AppSizes.p12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppStrings.traderNum.tr(namedArgs: {'num': '${index + 1}'}),
                              style: AppTextStyles.bodyMedium.copyWith(
                                fontWeight: FontWeight.bold,
                                color: c.primary,
                              ),
                            ),
                            const SizedBox(height: AppSizes.p8),
                            AppTextField(
                              label: AppStrings.traderNameLabel,
                              controller: col.nameController,
                              validator: (val) => val == null || val.trim().isEmpty ? AppStrings.requiredField : null,
                            ),
                            const SizedBox(height: AppSizes.p8),
                            Row(
                              children: [
                                Expanded(
                                  child: AppTextField(
                                    label: 'الواصل قبل التحصيل',
                                    controller: col.amountController,
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setState(() {}),
                                    validator: (val) => val == null || val.trim().isEmpty ? AppStrings.requiredField : null,
                                  ),
                                ),
                                const SizedBox(width: AppSizes.p8),
                                Expanded(
                                  child: AppTextField(
                                    label: AppStrings.remaining,
                                    controller: col.remainingController,
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSizes.p8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'طريقة الدفع للمتبقي:',
                                    style: AppTextStyles.bodySmall.copyWith(color: c.textSecondary),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                DropdownButton<String>(
                                  value: col.paymentMethod,
                                  underline: const SizedBox.shrink(),
                                  items: _paymentMethods.map((m) {
                                    return DropdownMenuItem(value: m, child: Text(m, style: AppTextStyles.bodyMedium));
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() => col.paymentMethod = val);
                                    }
                                  },
                                ),
                              ],
                            ),
                            const Divider(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'إجمالي التاجر: ',
                                    style: AppTextStyles.bodySmall.copyWith(color: c.textSecondary),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                AppMoneyText(
                                  amount: total,
                                  color: c.primary,
                                  showWords: false,
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                  ],

                  // Outgoings section
                  if (_outgoings.isNotEmpty) ...[
                    const SizedBox(height: AppSizes.p12),
                    Text(
                      AppStrings.outgoingsTitle,
                      style: AppTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.bold,
                        color: c.expense,
                      ),
                    ),
                    const SizedBox(height: AppSizes.p8),
                    ..._outgoings.asMap().entries.map((entry) {
                      final index = entry.key;
                      final out = entry.value;

                      return AppCard(
                        margin: const EdgeInsets.only(bottom: AppSizes.p12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppStrings.outgoingItemNum.tr(namedArgs: {'num': '${index + 1}'}),
                              style: AppTextStyles.bodyMedium.copyWith(
                                fontWeight: FontWeight.bold,
                                color: c.expense,
                              ),
                            ),
                            const SizedBox(height: AppSizes.p8),
                            AppTextField(
                              label: AppStrings.itemNameLabel,
                              controller: out.titleController,
                              validator: (val) => val == null || val.trim().isEmpty ? AppStrings.requiredField : null,
                            ),
                            const SizedBox(height: AppSizes.p8),
                            AppTextField(
                              label: AppStrings.totalAmountLabel,
                              controller: out.amountController,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              validator: (val) => val == null || val.trim().isEmpty ? AppStrings.requiredField : null,
                            ),
                            const SizedBox(height: AppSizes.p8),
                            AppTextField(
                              label: AppStrings.notesLabel,
                              controller: out.notesController,
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(AppSizes.p16),
            decoration: BoxDecoration(
              color: c.surface,
              border: Border(top: BorderSide(color: c.border)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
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
                      text: AppStrings.saveChanges,
                      onPressed: _onSave,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
}

