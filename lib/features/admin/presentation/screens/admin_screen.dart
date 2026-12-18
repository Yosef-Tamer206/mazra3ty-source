import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/utils/error_messages.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/datasources/remote/supabase_data_source.dart';
import '../../../../shared/widgets/app_custom_app_bar.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_notification.dart';
import '../../../auth/cubit/auth_cubit.dart';
import '../../../notifications/notification_bell.dart';
import 'account_work_screen.dart';

/// Admin-only screen. An admin signs in and stays here: the farm app is not
/// part of their session. From here they approve entry, block, delete
/// accounts and take someone out of a farm.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  bool _loading = true;
  String _query = '';
  List<Map<String, dynamic>> _accounts = const [];
  List<Map<String, dynamic>> _farms = const [];
  Map<String, dynamic> _dashboard = const {};
  List<Map<String, dynamic>> _activity = const [];
  int _activityDays = 30;
  final ValueNotifier<int> _rev = ValueNotifier<int>(0);

  SupabaseDataSource get _remote => sl<SupabaseDataSource>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final rows = await _remote.adminListAccounts();
      final dashboard = await _remote.adminDashboard(days: _activityDays);
      final activity = await _remote.adminAccountantActivity(_activityDays);
      final farms = await _remote.adminListFarms();
      if (!mounted) return;
      setState(() {
        _accounts = rows;
        _dashboard = dashboard;
        _activity = activity;
        _farms = farms;
        _loading = false;
      });
      _rev.value++;
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      AppNotification.showError(context, friendlyErrorMessage(e));
    }
  }

  Future<void> _setActivityDays(int days) async {
    setState(() => _activityDays = days);
    try {
      final dashboard = await _remote.adminDashboard(days: days);
      final rows = await _remote.adminAccountantActivity(days);
      if (!mounted) return;
      setState(() {
        _dashboard = dashboard;
        _activity = rows;
      });
    } catch (e) {
      if (!mounted) return;
      AppNotification.showError(context, friendlyErrorMessage(e));
    }
  }

  Future<void> _toggleBlock(Map<String, dynamic> account) async {
    final id = account['id'] as String;
    final blocked = account['blocked'] == true;
    try {
      if (blocked) {
        await _remote.adminUnblockAccount(id);
      } else {
        await _remote.adminBlockAccount(id);
      }
      if (!mounted) return;
      AppNotification.showSuccess(
        context,
        blocked
            ? AppStrings.adminAccountUnblockedMsg
            : AppStrings.adminAccountBlockedMsg,
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      AppNotification.showError(context, friendlyErrorMessage(e));
    }
  }

  Future<void> _setStatus(String userId, String status) async {
    try {
      await _remote.adminSetAccountStatus(userId, status);
      if (!mounted) return;
      AppNotification.showSuccess(
        context,
        status == 'approved'
            ? AppStrings.adminStatusApprovedMsg
            : AppStrings.adminStatusPendingMsg,
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      AppNotification.showError(context, friendlyErrorMessage(e));
    }
  }

  Future<void> _removeFromFarm(String farmId, String userId) async {
    try {
      await _remote.adminRemoveFarmAccess(userId: userId, farmId: farmId);
      if (!mounted) return;
      AppNotification.showSuccess(context, AppStrings.adminFarmRemoved);
      await _load();
    } catch (e) {
      if (!mounted) return;
      AppNotification.showError(context, friendlyErrorMessage(e));
    }
  }

  /// Pick a farm and a level, then give this account access to it.
  Future<void> _addFarmAccess(Map<String, dynamic> account) async {
    final userId = account['id'] as String;
    List<Map<String, dynamic>> farms;
    try {
      farms = await _remote.adminListFarms();
    } catch (e) {
      if (!mounted) return;
      AppNotification.showError(context, friendlyErrorMessage(e));
      return;
    }
    if (!mounted) return;
    if (farms.isEmpty) {
      AppNotification.showInfo(context, AppStrings.adminNoFarms);
      return;
    }

    String? farmId;
    String role = 'accountant';
    final saved = await AppDialog.show<bool>(
      context: context,
      title: AppStrings.adminFarmAccess,
      icon: Icons.agriculture_outlined,
      content: StatefulBuilder(
        builder: (ctx, setLocal) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_label(account)),
            const SizedBox(height: AppSizes.p12),
            DropdownButtonFormField<String>(
              initialValue: farmId,
              isExpanded: true,
              decoration:
                  InputDecoration(labelText: AppStrings.adminPickFarm),
              items: farms
                  .map((f) => DropdownMenuItem<String>(
                        value: f['id'] as String,
                        child: Text(
                          (f['name'] as String?) ?? '',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ))
                  .toList(),
              onChanged: (v) => setLocal(() => farmId = v),
            ),
            const SizedBox(height: AppSizes.p12),
            DropdownButtonFormField<String>(
              initialValue: role,
              isExpanded: true,
              decoration:
                  InputDecoration(labelText: AppStrings.adminPickRole),
              items: [
                DropdownMenuItem(
                  value: 'accountant',
                  child: Text(AppStrings.roleAccountant),
                ),
                DropdownMenuItem(
                  value: 'owner',
                  child: Text(AppStrings.roleOwner),
                ),
              ],
              onChanged: (v) => setLocal(() => role = v ?? 'accountant'),
            ),
          ],
        ),
      ),
      actions: [
        Expanded(
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppStrings.adminCancel),
          ),
        ),
        const SizedBox(width: AppSizes.p8),
        Expanded(
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(AppStrings.adminSave),
          ),
        ),
      ],
    );
    if (saved != true || farmId == null) return;
    try {
      await _remote.adminSetFarmAccess(
        userId: userId,
        farmId: farmId!,
        role: role,
      );
      if (!mounted) return;
      AppNotification.showSuccess(context, AppStrings.adminFarmAccessSaved);
      await _load();
    } catch (e) {
      if (!mounted) return;
      AppNotification.showError(context, friendlyErrorMessage(e));
    }
  }

  Future<bool> _confirm(String title, String message, String action) async {
    final ok = await AppDialog.show<bool>(
      context: context,
      title: title,
      content: Text(message),
      actions: [
        Expanded(
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppStrings.adminCancel),
          ),
        ),
        const SizedBox(width: AppSizes.p8),
        Expanded(
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ),
      ],
    );
    return ok == true;
  }

  /// Makes [account] the admin (creator-level role) of one farm. The previous
  /// farm admin stays in the farm as an accountant; data is untouched.
  Future<void> _makeFarmAdmin(
    String farmId,
    String farmName,
    Map<String, dynamic> account,
  ) async {
    final msg = AppStrings.adminMakeFarmAdminMsg
        .replaceAll('{name}', _label(account))
        .replaceAll('{farm}', farmName);
    if (!await _confirm(
      AppStrings.adminMakeFarmAdminTitle,
      msg,
      AppStrings.adminMakeFarmAdmin,
    )) {
      return;
    }
    try {
      await _remote.adminTransferFarmOwner(
        farmId: farmId,
        userId: account['id'] as String,
      );
      if (!mounted) return;
      AppNotification.showSuccess(context, AppStrings.adminMakeFarmAdminDone);
      await _load();
    } catch (e) {
      if (!mounted) return;
      AppNotification.showError(context, friendlyErrorMessage(e));
    }
  }

  /// Deletes an account, but only after making sure its farms survive.
  ///
  /// For every farm this account owns that has other members, the farm is
  /// handed to the oldest other member first, so the farm and its records stay
  /// alive. A farm where this account is the only member dies with it, and the
  /// dialog says so before the admin can confirm.
  Future<void> _deleteAccount(Map<String, dynamic> account) async {
    final id = account['id'] as String;
    final label = _label(account);
    final farms = (account['farms'] as List?) ?? const [];

    // Farms this account owns, split by what happens to them.
    final handover = <String, String>{};
    final handoverFarmNames = <String, String>{};
    final transferLines = <String>[];
    final soloFarms = <String, String>{};
    final soloLines = <String>[];
    final unknownLines = <String>[];

    // Ownership is what the database trigger checks: farms.owner_id. The
    // account's membership list alone is not enough, because a farm can be
    // owned with no matching farm_members row, so both sources are unioned.
    List<Map<String, dynamic>> allFarms;
    try {
      allFarms = await _remote.adminListFarms();
    } catch (e) {
      // Without the full farm list the handover plan would be built from a
      // partial picture, so stop here instead of guessing.
      if (!mounted) return;
      AppNotification.showError(context, friendlyErrorMessage(e));
      return;
    }

    final farmNamesById = <String, String>{};
    final memberCountById = <String, int>{};
    final ownedIds = <String>{};
    for (final f in allFarms) {
      final fid = f['id'] as String?;
      if (fid == null) continue;
      farmNamesById[fid] = ((f['name'] as String?) ?? '').trim();
      memberCountById[fid] = (f['member_count'] as num?)?.toInt() ?? 0;
      if (f['owner_id'] == id) ownedIds.add(fid);
    }
    for (final f in farms) {
      final farm = f as Map;
      final fid = farm['farmId'] as String?;
      if (fid == null) continue;
      farmNamesById.putIfAbsent(
        fid,
        () => ((farm['farmName'] as String?) ?? '').trim(),
      );
      if (farm['role'] == 'owner') ownedIds.add(fid);
    }

    for (final fid in ownedIds) {
      final farmName = farmNamesById[fid] ?? '';
      List<Map<String, dynamic>> members;
      try {
        members = await _remote.adminFarmMembers(fid);
      } catch (e) {
        if (!mounted) return;
        AppNotification.showError(
          context,
          'مقدرتش أقرأ أعضاء $farmName (${friendlyErrorMessage(e)})، فالحساب مااتمسحش.',
        );
        return;
      }
      final others =
          members.where((m) => m['user_id'] != id).toList(growable: false);

      if (others.isNotEmpty) {
        final successor = others.first;
        handover[fid] = successor['user_id'] as String;
        handoverFarmNames[fid] = farmName;
        transferLines.add('هتتنقل $farmName مع سجلاتها لـ ${_memberLabel(successor)}.');
        continue;
      }

      // No other member came back. That is either a farm this account is
      // alone in, or a member list we were not allowed to read. Only the
      // first may be wiped, so the count decides.
      final count = memberCountById[fid] ?? 0;
      if (count > 1) {
        if (!mounted) return;
        AppNotification.showError(
          context,
          'مقدرتش أقرأ أعضاء $farmName، فالحساب مااتمسحش.',
        );
        return;
      }
      soloLines.add(farmName);
      soloFarms[farmName] = fid;
    }

    // A farm with no other member cannot be handed over, and the database
    // refuses to delete the account while it still owns one. So the farm and
    // everything in it go first, as its own deliberate step, with the copy
    // saying exactly what is lost.
    if (soloFarms.isNotEmpty) {
      if (!mounted) return;
      final names = soloFarms.keys.join('، ');
      final wipe = await AppDialog.show<bool>(
        context: context,
        title: 'مسح المزرعة الأول',
        icon: Icons.warning_amber_rounded,
        iconColor: Theme.of(context).colorScheme.error,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$names مفيش فيها عضو تاني، فالحساب مش هينفع يتمسح وهي موجودة.',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: AppSizes.p8),
            Text(
              'لو كملت، المزرعة وكل سجلاتها (التحصيل والخوارج والسجل) هتتمسح نهائيًا، وبعدها الحساب هيتحذف. مش هينفع ترجع.',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ),
        actions: [
          Expanded(
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(AppStrings.adminCancel),
            ),
          ),
          const SizedBox(width: AppSizes.p8),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('مسح المزرعة'),
            ),
          ),
        ],
      );
      if (wipe != true) return;
      for (final entry in soloFarms.entries) {
        try {
          await _remote.adminDeleteFarm(entry.value);
        } catch (e) {
          if (!mounted) return;
          AppNotification.showError(
            context,
            '${entry.key} مااتمسحتش (${friendlyErrorMessage(e)})، فالحساب مااتمسحش.',
          );
          return;
        }
      }
      soloLines.clear();
    }

    if (!mounted) return;
    final confirmed = await AppDialog.show<bool>(
      context: context,
      title: AppStrings.adminDeleteConfirmTitle,
      icon: Icons.delete_forever_outlined,
      iconColor: Theme.of(context).colorScheme.error,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label\n${account['email'] ?? ''}'),
          const SizedBox(height: AppSizes.p8),
          Text(AppStrings.adminDeleteConfirmMsg),
          if (transferLines.isNotEmpty) ...[
            const SizedBox(height: AppSizes.p12),
            for (final line in transferLines)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSizes.p4),
                child: Text(line),
              ),
          ],
          if (soloLines.isNotEmpty) ...[
            const SizedBox(height: AppSizes.p12),
            for (final name in soloLines)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSizes.p4),
                child: Text(
                  '$name الحساب هو العضو الوحيد فيها، فهتتمسح مع الحساب وكل سجلاتها ومش هينفع ترجع.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
          if (unknownLines.isNotEmpty) ...[
            const SizedBox(height: AppSizes.p12),
            for (final name in unknownLines)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSizes.p4),
                child: Text('مقدرتش أقرأ أعضاء $name، فهيتم التعامل معاها وقت الحذف.'),
              ),
          ],
        ],
      ),
      actions: [
        Expanded(
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppStrings.adminCancel),
          ),
        ),
        const SizedBox(width: AppSizes.p8),
        Expanded(
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(AppStrings.adminDelete),
          ),
        ),
      ],
    );
    if (confirmed != true) return;

    for (final entry in handover.entries) {
      final farmName = handoverFarmNames[entry.key] ?? '';
      try {
        await _remote.adminTransferFarmOwner(
          farmId: entry.key,
          userId: entry.value,
        );
        final after = await _remote.adminFarmMembers(entry.key);
        final handedOver = after.any(
          (m) => m['user_id'] == entry.value && m['role'] == 'owner',
        );
        if (!handedOver) {
          if (!mounted) return;
          AppNotification.showError(
            context,
            '$farmName مااتنقلتش، فالحساب مااتمسحش. جرّب تاني.',
          );
          return;
        }
      } catch (e) {
        if (!mounted) return;
        AppNotification.showError(
          context,
          '$farmName مااتنقلتش (${friendlyErrorMessage(e)})، فالحساب مااتمسحش.',
        );
        return;
      }
    }

    try {
      await _remote.adminDeleteAccount(id);
      if (!mounted) return;
      AppNotification.showSuccess(context, AppStrings.adminDeletedMsg);
      await _load();
    } catch (e) {
      if (!mounted) return;
      AppNotification.showError(context, friendlyErrorMessage(e));
    }
  }

  String _memberLabel(Map<String, dynamic> member) {
    final profile = member['profiles'] as Map?;
    final name = ((profile?['display_name'] as String?) ?? '').trim();
    if (name.isNotEmpty) return name;
    final displayId = (profile?['display_id'] as num?)?.toInt();
    return displayId == null ? '#' : '#$displayId';
  }

  Future<void> _signOut() async {
    // The app root rebuilds to the login screen when the session ends.
    await context.read<AuthCubit>().signOut();
  }

  String _label(Map<String, dynamic> a) {
    final name = (a['display_name'] as String?)?.trim() ?? '';
    final id = (a['display_id'] as num?)?.toInt() ?? 0;
    return name.isEmpty ? '#$id' : '$name  #$id';
  }

  String _date(Object? value) {
    if (value == null) return AppStrings.adminNever;
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return AppStrings.adminNever;
    final local = parsed.toLocal();
    final two = (int n) => n.toString().padLeft(2, '0');
    return '${local.year}/${two(local.month)}/${two(local.day)}  ${two(local.hour)}:${two(local.minute)}';
  }

  List<Map<String, dynamic>> get _visible {
    final q = _query.trim().toLowerCase();
    // App admin accounts are not listed here (they have their own tab).
    final base = _accounts.where((a) => a['is_admin'] != true).toList();
    if (q.isEmpty) return base;
    return base.where((a) {
      final email = (a['email'] as String? ?? '').toLowerCase();
      final name = (a['display_name'] as String? ?? '').toLowerCase();
      final id = (a['display_id'] ?? '').toString();
      return email.contains(q) || name.contains(q) || id == q;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppCustomAppBar(
          title: AppStrings.adminPanel,
          actions: [
            const NotificationBell(),
            IconButton(
              tooltip: AppStrings.adminSignOut,
              onPressed: _signOut,
              icon: const Icon(Icons.logout_rounded),
            ),
          ],
        ),
        body: Column(
          children: [
            const _AdminTabChips(),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      children: [
                        _dashboardTab(context),
                        _accountsTab(context),
                        _farmsTab(context),
                        _adminsTab(context),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dashboardTab(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(AppSizes.p16),
        children: [_buildDashboard(context)],
      ),
    );
  }

  Widget _accountsTab(BuildContext context) {
    final c = context.appColors;
    final accounts = _visible;
    return RefreshIndicator(
      onRefresh: _load,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.p16,
              AppSizes.p12,
              AppSizes.p16,
              0,
            ),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: AppStrings.adminSearchHint,
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: c.surfaceElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSizes.r16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: accounts.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(AppSizes.p24),
                    children: [Text(AppStrings.adminNoAccounts)],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppSizes.p16),
                    itemCount: accounts.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSizes.p12),
                    itemBuilder: (context, index) =>
                        _buildAccountRow(context, accounts[index]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _farmsTab(BuildContext context) {
    final c = context.appColors;
    return RefreshIndicator(
      onRefresh: _load,
      child: _farms.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(AppSizes.p24),
              children: [Text(AppStrings.adminNoFarms)],
            )
          : ListView.separated(
              padding: const EdgeInsets.all(AppSizes.p16),
              itemCount: _farms.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSizes.p12),
              itemBuilder: (context, index) {
                final farm = _farms[index];
                final name = (farm['name'] as String?) ?? '';
                final owner = (farm['owner_name'] as String?) ?? '';
                final members = (farm['member_count'] as num?)?.toInt() ?? 0;
                return Container(
                  padding: const EdgeInsets.all(AppSizes.p16),
                  decoration: BoxDecoration(
                    color: c.surfaceElevated,
                    borderRadius: BorderRadius.circular(AppSizes.r20),
                    border: Border.all(color: c.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(AppIcons.farmIcon, size: 20, color: c.primary),
                          const SizedBox(width: AppSizes.p8),
                          Expanded(
                            child: Text(
                              name,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: c.textPrimary,
                                  ),
                            ),
                          ),
                          _pill(
                            context,
                            '$members ${AppStrings.adminFarmMembers}',
                            c.primary,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSizes.p8),
                      _detail(
                        context,
                        Icons.person_outline_rounded,
                        AppStrings.ownerNameLabel,
                        owner.isEmpty ? AppStrings.adminNever : owner,
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _adminsTab(BuildContext context) {
    final c = context.appColors;
    final admins = _accounts
        .where((a) => a['is_admin'] == true)
        .toList(growable: false);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(AppSizes.p16),
        children: [
          Text(
            AppStrings.adminAdminsHint,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: c.textMuted),
          ),
          const SizedBox(height: AppSizes.p12),
          for (final admin in admins) ...[
            Container(
              padding: const EdgeInsets.all(AppSizes.p16),
              decoration: BoxDecoration(
                color: c.surfaceElevated,
                borderRadius: BorderRadius.circular(AppSizes.r20),
                border: Border.all(color: c.primary.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.shield_rounded, size: 18, color: c.primary),
                  const SizedBox(width: AppSizes.p8),
                  Expanded(
                    child: Text(
                      '${_label(admin)}  ${(admin['email'] as String?) ?? ''}',
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: c.textPrimary,
                          ),
                    ),
                  ),
                  if (admin['id'] == _remote.currentUserId)
                    _pill(context, AppStrings.adminYou, c.info),
                ],
              ),
            ),
            const SizedBox(height: AppSizes.p12),
          ],
        ],
      ),
    );
  }

  Widget _buildAccountRow(BuildContext context, Map<String, dynamic> account) {
    final theme = Theme.of(context);
    final c = context.appColors;
    final status = (account['status'] as String?) ?? 'approved';
    final blocked = account['blocked'] == true;
    final farmCount = (account['farm_count'] as num?)?.toInt() ??
        ((account['farms'] as List?)?.length ?? 0);
    final name = ((account['display_name'] as String?) ?? '').trim();
    final okColor = c.primary;
    final badColor = theme.colorScheme.error;
    final statusText = blocked
        ? AppStrings.adminBlocked
        : status == 'approved'
            ? AppStrings.adminApproved
            : status == 'pending'
                ? AppStrings.adminPending
                : AppStrings.adminBlocked;
    final statusOk = !blocked && status == 'approved';
    final joined = DateTime.tryParse('${account['joined_at'] ?? ''}')?.toLocal();
    final joinedText = joined == null
        ? ''
        : '${joined.year}/${joined.month.toString().padLeft(2, '0')}/${joined.day.toString().padLeft(2, '0')}';
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSizes.r12),
        onTap: () => _openAccountPage(account['id'] as String),
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.p12),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: okColor.withValues(alpha: 0.15),
                child: Text(
                  name.isEmpty ? '#' : name.characters.first,
                  style: TextStyle(color: okColor, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: AppSizes.p12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_label(account),
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium),
                    Text(
                      '${(account['email'] as String?) ?? ''}'
                      '${joinedText.isEmpty ? '' : '  -  $joinedText'}'
                      '  -  ${AppStrings.adminFarmsCount}: $farmCount',
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: c.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSizes.p8),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSizes.p8, vertical: 2),
                decoration: BoxDecoration(
                  color: (statusOk ? okColor : badColor).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppSizes.r20),
                ),
                child: Text(
                  statusText,
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: statusOk ? okColor : badColor),
                ),
              ),
              const Icon(Icons.chevron_left_rounded),
            ],
          ),
        ),
      ),
    );
  }

  void _openAccountPage(String accountId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (pageContext) => ValueListenableBuilder<int>(
          valueListenable: _rev,
          builder: (ctx, _, __) {
            Map<String, dynamic>? account;
            for (final a in _accounts) {
              if (a['id'] == accountId) account = a;
            }
            if (account == null) {
              // Deleted or gone: leave the page.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (pageContext.mounted && Navigator.of(pageContext).canPop()) {
                  Navigator.of(pageContext).pop();
                }
              });
              return const Scaffold(body: SizedBox.shrink());
            }
            return Scaffold(
              appBar: AppCustomAppBar(title: _label(account)),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSizes.p16),
                child: _buildAccountCard(ctx, account),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildAccountCard(BuildContext context, Map<String, dynamic> account) {
    final theme = Theme.of(context);
    final c = context.appColors;
    final farms = (account['farms'] as List?) ?? const [];
    final blocked = account['blocked'] == true;
    final status = (account['status'] as String?) ?? 'approved';
    final isAdmin = account['is_admin'] == true;
    final isMe = account['id'] == _remote.currentUserId;
    final farmCount = (account['farm_count'] as num?)?.toInt() ?? farms.length;

    final statusText = status == 'approved'
        ? AppStrings.adminApproved
        : status == 'pending'
            ? AppStrings.adminPending
            : AppStrings.adminBlocked;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.p12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(_label(account), style: theme.textTheme.titleMedium),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSizes.p8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: status == 'approved'
                        ? c.primary.withValues(alpha: 0.12)
                        : theme.colorScheme.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppSizes.r20),
                  ),
                  child: Text(
                    statusText,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: status == 'approved'
                          ? c.primary
                          : theme.colorScheme.error,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSizes.p4),
            Wrap(
              spacing: AppSizes.p8,
              runSpacing: AppSizes.p4,
              children: [
                if (isAdmin)
                  _pill(context, AppStrings.adminIsAdmin, c.primary),
                if (isMe) _pill(context, AppStrings.adminYou, c.textMuted),
                if (blocked)
                  _pill(context, AppStrings.adminBlocked, theme.colorScheme.error),
              ],
            ),
            const SizedBox(height: AppSizes.p8),
            _detail(context, Icons.mail_outline, AppStrings.adminEmail,
                (account['email'] as String?) ?? '—'),
            _detail(context, Icons.event_outlined, AppStrings.adminJoined,
                _date(account['joined_at'])),
            _detail(context, Icons.login_outlined, AppStrings.adminLastSignIn,
                _date(account['last_sign_in_at'])),
            _detail(context, Icons.agriculture_outlined, AppStrings.adminFarmsCount,
                '$farmCount'),
            const SizedBox(height: AppSizes.p8),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AccountWorkScreen(
                    userId: account['id'] as String,
                    name: _label(account),
                  ),
                ),
              ),
              icon: const Icon(Icons.visibility_outlined),
              label: Text('workViewBtn'.tr()),
            ),
            const Divider(height: AppSizes.p24),
            _sectionLabel(context, AppStrings.adminFarmsSection),
            if (farms.isEmpty)
              Text(AppStrings.adminNoFarm, style: theme.textTheme.bodySmall)
            else
              ...farms.map((f) {
                final farm = f as Map;
                return Container(
                  margin: const EdgeInsets.only(bottom: AppSizes.p8),
                  padding: const EdgeInsetsDirectional.only(
                    start: AppSizes.p12,
                  ),
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(AppSizes.r12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${farm['farmName'] ?? ''} • ${farm['role'] == 'owner' ? AppStrings.farmAdminBadge : AppStrings.accountantBadge}',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                          IconButton(
                            tooltip: AppStrings.adminRemoveFromFarm,
                            onPressed: () => _removeFromFarm(
                              farm['farmId'] as String,
                              account['id'] as String,
                            ),
                            icon: Icon(
                              Icons.person_remove_outlined,
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                      if (farm['role'] != 'owner')
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            end: AppSizes.p12,
                            bottom: AppSizes.p8,
                          ),
                          child: SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => _makeFarmAdmin(
                                farm['farmId'] as String,
                                (farm['farmName'] as String?) ?? '',
                                account,
                              ),
                              icon: const Icon(
                                Icons.admin_panel_settings_outlined,
                                size: 18,
                              ),
                              label: Text(AppStrings.adminMakeFarmAdmin),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _addFarmAccess(account),
                icon: const Icon(Icons.add_location_alt_outlined),
                label: Text(AppStrings.adminAddFarm),
              ),
            ),
            if (status != 'approved' ||
                (status == 'approved' && !isMe) ||
                !isMe ||
                (!isMe && !isAdmin)) ...[
              const Divider(height: AppSizes.p24),
              _sectionLabel(
                context,
                AppStrings.adminDangerSection,
                color: theme.colorScheme.error,
              ),
              _actionGrid([
                if (status != 'approved')
                  _actionButton(
                    Icons.check_circle_outline,
                    AppStrings.adminApprove,
                    () => _setStatus(account['id'] as String, 'approved'),
                  ),
                if (status == 'approved' && !isMe)
                  _actionButton(
                    Icons.hourglass_empty,
                    AppStrings.adminPending,
                    () => _setStatus(account['id'] as String, 'pending'),
                  ),
                if (!isMe)
                  _actionButton(
                    blocked ? Icons.play_circle_outline : Icons.block,
                    blocked ? AppStrings.adminUnblock : AppStrings.adminBlock,
                    () => _toggleBlock(account),
                    color: const Color(0xFFB26A00),
                  ),
                if (!isMe && !isAdmin)
                  _actionButton(
                    Icons.delete_outline,
                    AppStrings.adminDeleteAccount,
                    () => _deleteAccount(account),
                    color: theme.colorScheme.error,
                    filled: true,
                  ),
              ]),
            ],
          ],
        ),
      ),
    );
  }


  Widget _sectionLabel(BuildContext context, String text, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.p8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color ?? context.appColors.textMuted,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }

  Widget _actionButton(
    IconData icon,
    String label,
    VoidCallback onTap, {
    Color? color,
    bool filled = false,
  }) {
    final style = filled
        ? FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
          )
        : OutlinedButton.styleFrom(
            foregroundColor: color,
            side: color == null ? null : BorderSide(color: color),
          );
    final text = Text(label, textAlign: TextAlign.center, maxLines: 2);
    return filled
        ? FilledButton.icon(
            onPressed: onTap, icon: Icon(icon, size: 18), label: text, style: style)
        : OutlinedButton.icon(
            onPressed: onTap, icon: Icon(icon, size: 18), label: text, style: style);
  }

  /// Lays buttons out two per row, each filling half the width.
  Widget _actionGrid(List<Widget> buttons) {
    final rows = <Widget>[];
    for (var i = 0; i < buttons.length; i += 2) {
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: AppSizes.p8),
        child: Row(
          children: [
            Expanded(child: buttons[i]),
            const SizedBox(width: AppSizes.p8),
            Expanded(
              child: i + 1 < buttons.length ? buttons[i + 1] : const SizedBox(),
            ),
          ],
        ),
      ));
    }
    return Column(children: rows);
  }


  // ============ Dashboard ============

  Widget _buildDashboard(BuildContext context) {
    final c = context.appColors;
    final d = _dashboard;
    int n(String key) => (d[key] as num?)?.toInt() ?? 0;
    double m(String key) => (d[key] as num?)?.toDouble() ?? 0;
    final recent = ((d['recent_signups'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList(growable: false);

    return Container(
      padding: const EdgeInsets.all(AppSizes.p16),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(AppSizes.r20),
        border: Border.all(color: c.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.insights_rounded, size: 20, color: c.primary),
              const SizedBox(width: AppSizes.p8),
              Text(
                AppStrings.adminDashboard,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: c.textPrimary,
                    ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.p12),
          LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = (constraints.maxWidth - AppSizes.p8) / 2;
              final t1 = _statTile(
                context,
                tileWidth,
                AppStrings.adminStatAccounts,
                '${n('accounts_total')}',
                sub: '${AppStrings.adminPending} ${n('accounts_pending')} · '
                    '${AppStrings.adminBlocked} ${n('accounts_blocked')}',
              );
              final t2 = _statTile(context, tileWidth,
                  AppStrings.adminStatFarms, '${n('farms_total')}');
              final t3 = _statTile(context, tileWidth,
                  AppStrings.adminStatTraders, '${n('traders_total')}');
              final t4 = _statTile(context, tileWidth,
                  AppStrings.adminAccountants, '${n('accountants_total')}');
              return Column(
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [t1, const SizedBox(width: AppSizes.p8), t2],
                    ),
                  ),
                  const SizedBox(height: AppSizes.p8),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [t3, const SizedBox(width: AppSizes.p8), t4],
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSizes.p16),
          Text(
            AppStrings.adminRecentSignups,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.bold, color: c.textPrimary),
          ),
          const SizedBox(height: AppSizes.p8),
          if (recent.isEmpty)
            Text(
              AppStrings.adminNoRecentSignups,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: c.textMuted),
            )
          else
            ...recent.map((a) => _signupRow(context, a)),
          const SizedBox(height: AppSizes.p16),
          Text(
            AppStrings.adminActivityTitle,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.bold, color: c.textPrimary),
          ),
          const SizedBox(height: AppSizes.p4),
          Text(
            AppStrings.adminActivityHint,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: c.textMuted),
          ),
          const SizedBox(height: AppSizes.p8),
          Wrap(
            spacing: AppSizes.p8,
            runSpacing: AppSizes.p4,
            children: [
              _periodChip(context, 7, AppStrings.adminPeriod7),
              _periodChip(context, 30, AppStrings.adminPeriod30),
              _periodChip(context, 90, AppStrings.adminPeriod90),
              _periodChip(context, 0, AppStrings.adminPeriodAll),
            ],
          ),
          const SizedBox(height: AppSizes.p8),
          if (_activity.isEmpty)
            Text(
              AppStrings.adminNoActivity,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: c.textMuted),
            )
          else
            ..._activity.map((a) => _activityRow(context, a)),
        ],
      ),
    );
  }

  Widget _statTile(
    BuildContext context,
    double width,
    String label,
    String value, {
    String? sub,
  }) {
    final c = context.appColors;
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.p12,
          vertical: AppSizes.p10,
        ),
        decoration: BoxDecoration(
          color: c.primary.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(AppSizes.r12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: c.textMuted),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: c.textPrimary,
                  ),
            ),
            if (sub != null) ...[
              const SizedBox(height: 2),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: c.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _signupRow(BuildContext context, Map<String, dynamic> account) {
    final c = context.appColors;
    final status = (account['status'] as String?) ?? 'pending';
    final statusText = status == 'approved'
        ? AppStrings.adminApproved
        : status == 'pending'
            ? AppStrings.adminPending
            : AppStrings.adminBlocked;
    final statusColor = status == 'approved'
        ? c.success
        : status == 'pending'
            ? c.warning
            : c.expense;
    final name = (account['name'] as String?) ?? '';
    final id = account['display_id'];
    final email = (account['email'] as String?) ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  id == null ? name : '$name (#$id)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: c.textPrimary),
                ),
                if (email.isNotEmpty)
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
                        ?.copyWith(color: c.textMuted),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSizes.p8),
          _pill(context, statusText, statusColor),
        ],
      ),
    );
  }

  Widget _periodChip(BuildContext context, int days, String label) {
    final c = context.appColors;
    final selected = _activityDays == days;
    return GestureDetector(
      onTap: () => _setActivityDays(days),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.p12,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: selected ? c.primary : c.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppSizes.r20),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: selected ? c.textOnPrimary : c.textSecondary,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
        ),
      ),
    );
  }

  Widget _activityRow(BuildContext context, Map<String, dynamic> account) {
    final c = context.appColors;
    int n(String key) => (account[key] as num?)?.toInt() ?? 0;
    double m(String key) => (account[key] as num?)?.toDouble() ?? 0;
    final name = (account['name'] as String?) ?? '';
    final id = account['display_id'];
    final last = DateTime.tryParse((account['last_active'] as String?) ?? '');
    final lastText = last == null
        ? AppStrings.adminNever
        : '${last.year}/${last.month.toString().padLeft(2, '0')}/'
            '${last.day.toString().padLeft(2, '0')}';

    return Container(
      margin: const EdgeInsets.only(bottom: AppSizes.p8),
      padding: const EdgeInsets.all(AppSizes.p10),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppSizes.r12),
        border: Border.all(color: c.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  id == null ? name : '$name (#$id)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: c.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
              _pill(
                context,
                (account['role'] as String?) == 'owner'
                    ? AppStrings.ownerBadge
                    : AppStrings.accountantBadge,
                (account['role'] as String?) == 'owner' ? c.primary : c.info,
              ),
              const SizedBox(width: AppSizes.p8),
              Text(
                '${AppStrings.adminActivityLast}: $lastText',
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: c.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${n('entries')} ${AppStrings.adminActivityEntries} · '
            '${n('traders_worked')} ${AppStrings.adminTradersShort} · '
            '${AppFormatters.formatWeight(m('weight'))}',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _pill(BuildContext context, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.p8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSizes.r20),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
      ),
    );
  }

  Widget _detail(BuildContext context, IconData icon, String label, String value) {
    final c = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, size: 16, color: c.textMuted),
          const SizedBox(width: AppSizes.p8),
          Text('$label: ', style: Theme.of(context).textTheme.bodySmall),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// The admin sections as rounded chips in one row. It drives the same
/// TabController as the content below, so tapping a chip switches the tab.
class _AdminTabChips extends StatefulWidget {
  const _AdminTabChips();

  @override
  State<_AdminTabChips> createState() => _AdminTabChipsState();
}

class _AdminTabChipsState extends State<_AdminTabChips> {
  TabController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = DefaultTabController.of(context);
    if (next != _controller) {
      _controller?.removeListener(_onTabChanged);
      _controller = next..addListener(_onTabChanged);
    }
  }

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller?.removeListener(_onTabChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final labels = [
      AppStrings.adminTabDashboard,
      AppStrings.adminTabAccounts,
      AppStrings.adminTabFarms,
      AppStrings.adminTabAdmins,
    ];
    final index = _controller?.index ?? 0;
    return Container(
      color: c.surfaceElevated,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.p12,
        vertical: AppSizes.p10,
      ),
      child: Row(
        children: List.generate(labels.length, (i) {
          final selected = i == index;
          return Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: i == 0 ? 0 : AppSizes.p8,
              ),
              child: GestureDetector(
                onTap: () => _controller?.animateTo(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSizes.p8,
                    horizontal: AppSizes.p4,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? c.primary : c.surface,
                    borderRadius: BorderRadius.circular(AppSizes.r20),
                    border: Border.all(
                      color: selected ? c.primary : c.border,
                    ),
                  ),
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: selected ? c.textOnPrimary : c.textSecondary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
