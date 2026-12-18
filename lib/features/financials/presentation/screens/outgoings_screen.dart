import '../../../../core/utils/permissions.dart';
import 'package:easy_localization/easy_localization.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../shared/widgets/app_custom_app_bar.dart';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/validators.dart';
import '../../../../domain/entities/outgoing_entity.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_loading_indicator.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/confirmation_dialog.dart';
import '../../../home/cubit/farm_cubit.dart';
import '../../../home/cubit/farm_state.dart';
import '../../cubit/outgoings_cubit.dart';
import '../../cubit/outgoings_state.dart';

class OutgoingsScreen extends StatefulWidget {
  const OutgoingsScreen({super.key});

  @override
  State<OutgoingsScreen> createState() => _OutgoingsScreenState();
}

class _OutgoingsScreenState extends State<OutgoingsScreen> {
  final _notesController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounceTimer;
  String _loadedNote = '';

  @override
  void initState() {
    super.initState();
    _loadOutgoings();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _notesController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _loadOutgoings() {
    final farmState = context.read<FarmCubit>().state;
    if (farmState is FarmLoaded) {
      context.read<OutgoingsCubit>().loadOutgoings(farmState.farm.id);
    } else {
      context.read<OutgoingsCubit>().loadOutgoings();
    }
  }

  void _showEditOutgoingDialog(BuildContext context, OutgoingEntity item) {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController(text: item.title);
    final amountController = TextEditingController(
      text: item.amount.truncate().toString(),
    );
    final parentContext = context;

    AppDialog.show(
      context: parentContext,
      title: AppStrings.editOutgoing,
      icon: Icons.edit_rounded,
      iconColor: context.appColors.expense,
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              label: AppStrings.itemLabel,
              controller: titleController,
              validator: AppValidators.validateRequired,
            ),
            const SizedBox(height: AppSizes.p12),
            AppTextField(
              label: AppStrings.totalAmountLabel,
              controller: amountController,
              keyboardType: TextInputType.number,
              validator: AppValidators.validateNumber,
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
            backgroundColor: context.appColors.expense,
            onPressed: () async {
              if (formKey.currentState?.validate() ?? false) {
                final farmState = parentContext.read<FarmCubit>().state;
                final farmId = farmState is FarmLoaded
                    ? farmState.farm.id
                    : item.farmId;
                final outgoingsCubit = parentContext.read<OutgoingsCubit>();

                Navigator.pop(parentContext);

                await outgoingsCubit.saveOutgoing(
                  id: item.id,
                  farmId: farmId,
                  title: titleController.text.trim(),
                  amount: AppFormatters.parseDouble(amountController.text),
                  isAutomatic: item.isAutomatic,
                  sourceCollectionId: item.sourceCollectionId,
                );

                if (parentContext.mounted) {
                  AppNotification.showSuccess(
                    parentContext,
                    AppStrings.outgoingUpdated,
                  );
                }
              }
            },
          ),
        ),
      ],
    );
  }

  void _confirmDelete(BuildContext context, OutgoingEntity item) async {
    final parentContext = context;
    final confirm = await ConfirmationDialog.show(
      context: parentContext,
      title: AppStrings.deleteOutgoingTitle,
      message: AppStrings.deleteOutgoingConfirm.tr(namedArgs: {'title': item.title}),
      confirmText: AppStrings.delete,
      isDanger: true,
    );

    if (confirm == true && parentContext.mounted) {
      final farmState = parentContext.read<FarmCubit>().state;
      final farmId = farmState is FarmLoaded ? farmState.farm.id : item.farmId;
      await parentContext.read<OutgoingsCubit>().deleteOutgoing(
        item.id,
        farmId,
      );
      if (parentContext.mounted) {
        AppNotification.showSuccess(parentContext, AppStrings.outgoingDeleted);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppCustomAppBar(title: AppStrings.outgoingsTitle, isRootTab: true),
      body: _buildBody(context),
    );
  }

  Widget _addOutgoingButton(BuildContext context) {
    if (!AppPermissions.canEditFarm(context)) return const SizedBox.shrink();
    final c = context.appColors;
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () async {
          await Navigator.pushNamed(context, AppRoutes.addOutgoing);
          if (mounted) _loadOutgoings();
        },
        icon: const Icon(Icons.add_rounded),
        label: Text(AppStrings.addOutgoing),
        style: ElevatedButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.textOnPrimary,
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    return BlocBuilder<OutgoingsCubit, OutgoingsState>(
      builder: (context, state) {
        if (state is OutgoingsLoading) {
          return const Center(child: AppLoadingIndicator());
        }
        if (state is OutgoingsError) {
          return AppErrorState(
            message: state.message,
            onRetry: _loadOutgoings,
          );
        }
        final loaded = state is OutgoingsLoaded ? state : null;
        return RefreshIndicator(
          onRefresh: () async => _loadOutgoings(),
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSizes.p16,
              AppSizes.p16,
              AppSizes.p16,
              96.0,
            ),
            child: _buildContent(context, loaded),
          ),
        );
      },
    );
  }

  /// One screen, two states. The add action, the total, the day note and the
  /// account summary are always on screen; only the rows area swaps between
  /// the table and the empty state, so an empty day can still take its note.
  Widget _buildTableHeader() {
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
            AppStrings.itemLabel,
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.bold,
              color: c.textPrimary,
            ),
          ),
          ),
          Text(
            AppStrings.totalAmountLabel,
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.bold,
              color: c.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionNotesField(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSizes.p16),
        AppTextField(
          label: AppStrings.notesLabel,
          controller: _notesController,
          hint: AppStrings.enterOutgoingsNotesHint,
          maxLines: 3,
          onChanged: (text) {
            _debounceTimer?.cancel();
            _debounceTimer = Timer(const Duration(milliseconds: 500), () {
              final farmState = context.read<FarmCubit>().state;
              final farmId = farmState is FarmLoaded ? farmState.farm.id : '';
              if (farmId.isNotEmpty) {
                context.read<OutgoingsCubit>().saveSessionNote(
                  farmId,
                  text.trim(),
                );
              }
            });
          },
        ),
      ],
    );
  }

  Widget _buildContent(BuildContext context, OutgoingsLoaded? state) {
    final items = state?.outgoings ?? const <OutgoingEntity>[];
    final total = state?.totalOutgoings ?? 0.0;
    final isEmpty = items.isEmpty;
    final canEdit = AppPermissions.canEditFarm(context);

    if (state != null && _loadedNote != state.sessionNote) {
      _loadedNote = state.sessionNote;
      if (_notesController.text != state.sessionNote) {
        _notesController.text = state.sessionNote;
      }
    }

    // An empty day shows only the add action: no total, no note, no summary.
    if (isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSizes.p24),
        child: AppEmptyState(
          message: AppStrings.noOutgoings,
          icon: Icons.remove_circle_outline,
          buttonText: canEdit ? AppStrings.addOutgoing : null,
          onAction: canEdit ? () => _openAddOutgoing(context) : null,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _addOutgoingButton(context),
        const SizedBox(height: AppSizes.p12),
        _buildTableHeader(),
        const SizedBox(height: AppSizes.p12),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          separatorBuilder: (context, index) =>
              const SizedBox(height: AppSizes.p12),
          itemBuilder: (context, index) => _buildOutgoingRow(context, items[index]),
        ),
        const SizedBox(height: AppSizes.p20),
        _buildTotalCard(total),
        _buildSessionNotesField(context),
        const SizedBox(height: AppSizes.p16),
        _buildSummaryButton(context),
      ],
    );
  }

  Future<void> _openAddOutgoing(BuildContext context) async {
    await Navigator.pushNamed(context, AppRoutes.addOutgoing);
    if (mounted) _loadOutgoings();
  }

  Widget _buildOutgoingRow(BuildContext context, OutgoingEntity item) {
    final c = context.appColors;
    return AppCard(
      padding: const EdgeInsets.all(AppSizes.p12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              item.title,
              style: AppTextStyles.titleMedium.copyWith(
                fontWeight: FontWeight.bold,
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
                  color: c.expense,
                ),
              ),
              if (AppPermissions.canModifyRecord(context, item.createdBy)) ...[
                const SizedBox(width: AppSizes.p12),
                IconButton(
                  style: IconButton.styleFrom(
                    backgroundColor: c.primaryContainer,
                    foregroundColor: c.primary,
                    padding: const EdgeInsets.all(AppSizes.p8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  onPressed: () => _showEditOutgoingDialog(context, item),
                ),
                const SizedBox(width: AppSizes.p8),
                IconButton(
                  style: IconButton.styleFrom(
                    backgroundColor: c.expenseContainer,
                    foregroundColor: c.expense,
                    padding: const EdgeInsets.all(AppSizes.p8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  onPressed: () => _confirmDelete(context, item),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTotalCard(double total) {
    final c = context.appColors;
    return Container(
      padding: const EdgeInsets.all(AppSizes.p16),
      decoration: BoxDecoration(
        color: c.expenseContainer,
        borderRadius: BorderRadius.circular(AppSizes.r12),
        border: Border.all(color: c.expense.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
            children: [
              Icon(Icons.remove_circle, color: c.expense),
              const SizedBox(width: AppSizes.p8),
              Flexible(child: Text(
                AppStrings.totalOutgoings,
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.bold,
                  color: c.expense,
                ),
              )),
            ],
          ),
          ),
          Text(
            AppFormatters.formatCurrency(total),
            style: AppTextStyles.headlineMedium.copyWith(
              fontWeight: FontWeight.bold,
              color: c.expense,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryButton(BuildContext context) {
    final c = context.appColors;
    return OutlinedButton.icon(
      onPressed: () {
        Navigator.pushNamed(context, AppRoutes.accountSummary);
      },
      icon: const Icon(Icons.assessment_outlined),
      label: Text(AppStrings.accountSummary),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(
          double.infinity,
          AppSizes.buttonHeight,
        ),
        side: BorderSide(color: c.primary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.r12),
        ),
      ),
    );
  }
}
