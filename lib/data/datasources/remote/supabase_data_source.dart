import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../domain/entities/activity_record_entity.dart';
import '../../../domain/entities/app_user.dart';
import '../../../domain/entities/collection_entity.dart';
import '../../../domain/entities/farm_cycle.dart';
import '../../../domain/entities/farm_entity.dart';
import '../../../domain/entities/outgoing_entity.dart';
import '../../../domain/entities/trader_entity.dart';
import '../../../domain/entities/trader_transaction_entity.dart';

/// All remote (Supabase/Postgres) access for the app.
/// Row Level Security on the server enforces the role rules;
/// this class only sends the current user's id/name with writes.
class SupabaseDataSource {
  final SupabaseClient _c;

  SupabaseDataSource(this._c);

  String? get currentUserId => _c.auth.currentUser?.id;
  String get currentUserEmail => _c.auth.currentUser?.email ?? '';

  /// Set by AuthCubit whenever the profile/memberships are (re)loaded.
  AppUser? currentAppUser;

  String get byUserId => currentAppUser?.id ?? currentUserId ?? '';
  String get byName => currentAppUser?.displayName ?? '';

  /// Supabase returns at most 1000 rows per request. Read every page so long
  /// lists (records, transactions, collections...) are never cut off silently.
  /// [build] must return a fresh query with a stable order each time.
  Future<List<Map<String, dynamic>>> _allRows(
    PostgrestTransformBuilder<PostgrestList> Function() build,
  ) async {
    const page = 1000;
    final all = <Map<String, dynamic>>[];
    var from = 0;
    while (true) {
      final rows = await build().range(from, from + page - 1);
      all.addAll(rows);
      if (rows.length < page) break;
      from += page;
    }
    return all;
  }

  // ============ Auth / profile ============

  Future<AppUser?> getCurrentAppUser() async {
    final uid = currentUserId;
    if (uid == null) return null;
    final profile = await _c
        .from('profiles')
        .select()
        .eq('id', uid)
        .maybeSingle();
    if (profile == null) return null;
    final members = await _c
        .from('farm_members')
        .select('farm_id, role')
        .eq('user_id', uid);
    final memberships = <String, String>{
      for (final m in members) m['farm_id'] as String: m['role'] as String,
    };
    return AppUser(
      id: uid,
      displayId: (profile['display_id'] as num).toInt(),
      displayName: (profile['display_name'] as String?) ?? '',
      email: currentUserEmail,
      avatarUrl: profile['avatar_url'] as String?,
      phone: (profile['phone'] as String?) ?? '',
      memberships: memberships,
    );
  }

  Future<void> updateDisplayName(String name) async {
    final uid = currentUserId;
    if (uid == null) return;
    await _c.from('profiles').update({'display_name': name}).eq('id', uid);
  }

  /// Read-only: everything one account created (app admin only).
  Future<Map<String, dynamic>> adminAccountWork(String userId) async {
    final res = await _c.rpc('admin_account_work', params: {'p_user': userId});
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> updateMyPhone(String phone) async {
    final uid = currentUserId;
    if (uid == null) return;
    await _c.from('profiles').update({'phone': phone}).eq('id', uid);
  }

  /// Sets (local file given) or removes (null) the signed-in user's own photo.
  Future<void> setMyAvatar(String? localPath) async {
    final uid = currentUserId;
    if (uid == null) return;
    final old = await _c.from('profiles').select('avatar_url').eq('id', uid).single();
    final oldUrl = old['avatar_url'] as String?;
    String? newUrl;
    if (localPath != null) {
      final bytes = await File(localPath).readAsBytes();
      final path = '$uid/avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await _c.storage.from('user-avatars').uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
          );
      newUrl = _c.storage.from('user-avatars').getPublicUrl(path);
    }
    await _c.from('profiles').update({'avatar_url': newUrl}).eq('id', uid);
    if (oldUrl != null) {
      const marker = '/user-avatars/';
      final i = oldUrl.indexOf(marker);
      if (i >= 0) {
        try {
          await _c.storage.from('user-avatars').remove([oldUrl.substring(i + marker.length)]);
        } catch (_) {}
      }
    }
  }

  Future<Map<String, dynamic>?> findProfileByDisplayId(int displayId) async {
    // Profiles are now readable only inside your own farms, so the
    // add-accountant lookup goes through a narrow security-definer function
    // that returns nothing but the id, the number and the name.
    final rows = await _c.rpc(
      'lookup_profile',
      params: {'p_display_id': displayId},
    );
    final list = (rows as List?) ?? const [];
    if (list.isEmpty) return null;
    return Map<String, dynamic>.from(list.first as Map);
  }

  /// Everything we have about one member of a farm: their account, when they
  /// joined, who added them, and how much they did in this farm.
  Future<Map<String, dynamic>?> getMemberProfile({
    required String farmId,
    required String userId,
  }) async {
    final profile = await _c
        .from('profiles')
        .select('id, display_id, display_name, created_at')
        .eq('id', userId)
        .maybeSingle();
    if (profile == null) return null;

    final member = await _c
        .from('farm_members')
        .select('role, created_at, added_by')
        .eq('farm_id', farmId)
        .eq('user_id', userId)
        .maybeSingle();

    Future<int> countOf(String table) async {
      final res = await _c
          .from(table)
          .select('id')
          .eq('farm_id', farmId)
          .eq('created_by', userId)
          .count(CountOption.exact);
      return res.count;
    }

    final traders = await countOf('traders');
    final collections = await countOf('collections');

    String? addedByName;
    int? addedByNumber;
    final addedBy = member?['added_by'] as String?;
    if (addedBy != null) {
      final adderRows = await _c.rpc(
        'lookup_profile',
        params: {'p_id': addedBy},
      );
      final adderList = (adderRows as List?) ?? const [];
      final adder = adderList.isEmpty
          ? null
          : Map<String, dynamic>.from(adderList.first as Map);
      addedByName = adder?['display_name'] as String?;
      addedByNumber = (adder?['display_id'] as num?)?.toInt();
    }

    return {
      'user_id': userId,
      'display_id': (profile['display_id'] as num?)?.toInt() ?? 0,
      'display_name': (profile['display_name'] as String?) ?? '',
      'account_created_at': profile['created_at'],
      'role': member?['role'] as String? ?? 'accountant',
      'joined_at': member?['created_at'],
      'added_by_name': addedByName,
      'added_by_number': addedByNumber,
      'traders': traders,
      'collections': collections,
    };
  }

  /// The collection records one member created in this farm, newest first.
  Future<List<Map<String, dynamic>>> getMemberCollections({
    required String farmId,
    required String userId,
  }) async {
    final rows = await _c
        .from('collections')
        .select('id, title, amount, method, created_at')
        .eq('farm_id', farmId)
        .eq('created_by', userId)
        .order('created_at', ascending: false);
    return rows.cast<Map<String, dynamic>>();
  }

  // ============ Farms ============

  Future<List<FarmEntity>> getAllFarms(String userId, Map<String, String> memberships) async {
    final rows = await _c.from('farms').select().order('created_at');

    // Roles come straight from farm_members. Relying on the cached profile left
    // this map empty on a cold start, so every farm looked view-only and the app
    // could end up "active" on a farm the user has no membership in.
    var roles = memberships;
    final uid = currentUserId;
    if (uid != null) {
      final memberRows = await _c
          .from('farm_members')
          .select('farm_id, role')
          .eq('user_id', uid);
      roles = {
        for (final m in memberRows)
          m['farm_id'] as String: m['role'] as String,
      };
    }
    final farms = rows
        .map((r) => _farmFromRow(r, roles[r['id'] as String]))
        .toList();

    // Farms created before owner_name was captured (or created with it blank)
    // have an empty owner_name. Fill those from the owner's profile so the app
    // shows a real name instead of a placeholder.
    final ownerIds = farms
        .where((f) => f.ownerName.trim().isEmpty && f.ownerId.isNotEmpty)
        .map((f) => f.ownerId)
        .toSet()
        .toList();
    if (ownerIds.isEmpty) return farms;

    final profiles = await _c
        .from('profiles')
        .select('id, display_id, display_name')
        .inFilter('id', ownerIds);
    final names = <String, String>{
      for (final p in profiles) p['id'] as String: _profileLabel(p),
    };

    return farms
        .map((f) => f.ownerName.trim().isEmpty
            ? f.copyWith(ownerName: names[f.ownerId] ?? '')
            : f)
        .toList();
  }

  String _profileLabel(Map<String, dynamic> p) {
    final name = (p['display_name'] as String?)?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final id = (p['display_id'] as num?)?.toInt();
    return id == null ? '' : '#$id';
  }

  FarmEntity _farmFromRow(Map<String, dynamic> r, String? myRole) {
    return FarmEntity(
      id: r['id'] as String,
      farmName: (r['name'] as String?) ?? '',
      ownerName: (r['owner_name'] as String?) ?? '',
      ownerId: (r['owner_id'] as String?) ?? '',
      createdAt: DateTime.tryParse(r['created_at']?.toString() ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(r['updated_at']?.toString() ?? '') ?? DateTime.now(),
      myRole: myRole ?? 'viewer',
      avatarPath: (r['avatar_url'] as String?),
      coverPath: (r['cover_url'] as String?),
    );
  }

  Future<FarmEntity> createFarm({
    required String name,
    required String ownerName,
    required String ownerId,
  }) async {
    final row = await _c
        .from('farms')
        .insert({'name': name, 'owner_name': ownerName, 'owner_id': ownerId})
        .select()
        .single();
    return _farmFromRow(row, 'owner');
  }

  Future<void> updateFarm(FarmEntity farm) async {
    final update = <String, dynamic>{
      'name': farm.farmName,
      'owner_name': farm.ownerName,
      'updated_at': DateTime.now().toIso8601String(),
    };
    final avatar = farm.avatarPath;
    // A local file path means a newly picked photo: upload it and store its
    // public URL so it survives reloads and shows for every member.
    if (avatar != null && avatar.isNotEmpty && !avatar.startsWith('http')) {
      update['avatar_url'] = await _uploadFarmAvatar(farm.id, avatar);
    }
    await _c.from('farms').update(update).eq('id', farm.id);
  }

  /// Archives the farm's current cycle (read-only) and empties it, atomically.
  Future<void> startNewFarmCycle(String farmId) async {
    await _c.rpc('start_new_farm_cycle', params: {'p_farm': farmId});
  }

  /// Swaps an archived cycle back in as the live data. The cycle that was
  /// current is saved to the history first, never deleted.
  Future<void> restoreFarmCycle(String farmId, String cycleId) async {
    await _c.rpc('restore_farm_cycle',
        params: {'p_farm': farmId, 'p_cycle': cycleId});
  }

  /// Permanent number of the cycle that is open now (never changes on swap or edit).
  Future<int?> getCurrentCycleNo(String farmId) async {
    final r = await _c
        .from('farms')
        .select('current_cycle_no')
        .eq('id', farmId)
        .maybeSingle();
    return (r?['current_cycle_no'] as num?)?.toInt();
  }

  Future<List<FarmCycle>> getFarmCycles(String farmId) async {
    final rows = await _c
        .from('farm_cycles')
        .select()
        .eq('farm_id', farmId)
        .order('cycle_no', ascending: false);
    return (rows as List)
        .map((r) => FarmCycle.fromRow(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  /// Sets (local file given) or clears (null) the farm's main photo or cover.
  Future<void> setFarmImage(
    String farmId, {
    required bool cover,
    String? localPath,
  }) async {
    final col = cover ? 'cover_url' : 'avatar_url';
    final old = await _c.from('farms').select(col).eq('id', farmId).single();
    final oldUrl = old[col] as String?;
    String? newUrl;
    if (localPath != null) {
      newUrl = await _uploadFarmAvatar(farmId, localPath, prefix: cover ? 'cover' : 'avatar');
    }
    await _c.from('farms').update({
      col: newUrl,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', farmId);
    // Free the storage used by the replaced / removed image (best effort).
    if (oldUrl != null) {
      final marker = '/farm-avatars/';
      final i = oldUrl.indexOf(marker);
      if (i >= 0) {
        try {
          await _c.storage
              .from('farm-avatars')
              .remove([oldUrl.substring(i + marker.length)]);
        } catch (_) {}
      }
    }
  }

  Future<String> _uploadFarmAvatar(String farmId, String localPath, {String prefix = 'avatar'}) async {
    final bytes = await File(localPath).readAsBytes();
    final path = '$farmId/${prefix}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await _c.storage.from('farm-avatars').uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );
    return _c.storage.from('farm-avatars').getPublicUrl(path);
  }

  Future<void> deleteFarm(String farmId) async {
    await _c.from('farms').delete().eq('id', farmId);
  }

  // ============ Members ============

  Future<List<FarmMemberInfo>> getFarmMembers(String farmId) async {
    final rows = await _c
        .from('farm_members')
        // farm_members has two FKs to profiles (user_id, added_by), so the
        // embed needs an explicit relationship hint or PostgREST returns PGRST201.
        .select('user_id, role, profiles!farm_members_user_id_fkey(display_id, display_name)')
        .eq('farm_id', farmId);
    return rows.map((r) {
      final p = r['profiles'] as Map<String, dynamic>?;
      return FarmMemberInfo(
        userId: r['user_id'] as String,
        displayId: (p?['display_id'] as num?)?.toInt() ?? 0,
        displayName: (p?['display_name'] as String?) ?? '',
        role: r['role'] as String,
      );
    }).toList();
  }

  /// Members of one farm, oldest membership first, with join time and name.
  /// The admin console uses that order to pick who takes a farm over when an
  /// owner account is deleted.
  Future<List<Map<String, dynamic>>> adminFarmMembers(String farmId) async {
    final rows = await _c
        .from('farm_members')
        .select(
          'user_id, role, created_at, profiles(display_name, display_id)',
        )
        .eq('farm_id', farmId)
        .order('created_at', ascending: true);
    return (rows as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList(growable: false);
  }

  Future<void> addMemberByUserId({
    required String farmId,
    required String userId,
    required String addedBy,
  }) async {
    await _c.from('farm_members').upsert({
      'farm_id': farmId,
      'user_id': userId,
      'role': 'accountant',
      'added_by': addedBy,
    });
  }

  Future<void> removeMember({required String farmId, required String userId}) async {
    await _c
        .from('farm_members')
        .delete()
        .eq('farm_id', farmId)
        .eq('user_id', userId);
  }

  // ============ Admin ============

  Future<bool> isCurrentUserAdmin() async {
    final uid = currentUserId;
    if (uid == null) return false;
    final row = await _c
        .from('admin_users')
        .select('user_id')
        .eq('user_id', uid)
        .maybeSingle();
    return row != null;
  }

  Future<bool> isCurrentUserBlocked() async {
    final uid = currentUserId;
    if (uid == null) return false;
    final row = await _c
        .from('blocked_users')
        .select('user_id')
        .eq('user_id', uid)
        .maybeSingle();
    return row != null;
  }

  /// Every account with its farm memberships, contact data and activity.
  /// Served by a security-definer RPC because email and last sign-in live in
  /// auth.users, which the app cannot read directly.
  Future<List<Map<String, dynamic>>> adminListAccounts() async {
    final rows = await _c.rpc('admin_list_accounts');
    final list = (rows is List) ? rows : const [];
    final accounts = list
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    // Newest registrations first.
    DateTime joined(Map<String, dynamic> m) =>
        DateTime.tryParse('${m['joined_at'] ?? ''}') ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    accounts.sort((a, b) => joined(b).compareTo(joined(a)));
    return accounts;
  }

  /// Deletes an account and everything hanging off it. The database refuses
  /// this for non-admins, for your own account, for other admins, and for
  /// accounts that still own farms.
  Future<void> adminDeleteAccount(String userId) async {
    await _c.rpc('admin_delete_account', params: {'target': userId});
  }

  /// Every farm with its owner, for the access picker.
  Future<List<Map<String, dynamic>>> adminListFarms() async {
    final rows = await _c.rpc('admin_list_farms');
    final list = (rows is List) ? rows : const [];
    return list
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList(growable: false);
  }

  /// Gives an account a level in a farm ('owner' or 'accountant').
  Future<void> adminSetFarmAccess({
    required String userId,
    required String farmId,
    required String role,
  }) async {
    await _c.rpc('admin_set_farm_access', params: {
      'target': userId,
      'farm': farmId,
      'role': role,
    });
  }

  Future<void> adminRemoveFarmAccess({
    required String userId,
    required String farmId,
  }) async {
    await _c.rpc('admin_remove_farm_access', params: {
      'target': userId,
      'farm': farmId,
    });
  }

  /// Hands a farm to another account; the previous owner stays as accountant.
  Future<void> adminTransferFarmOwner({
    required String farmId,
    required String userId,
  }) async {
    await _c.rpc('admin_transfer_farm_owner', params: {
      'farm': farmId,
      'target': userId,
    });
  }

  Future<void> adminGrantAdmin(String userId) async {
    await _c.rpc('admin_grant_admin', params: {'target': userId});
  }

  Future<void> adminRevokeAdmin(String userId) async {
    await _c.rpc('admin_revoke_admin', params: {'target': userId});
  }

  Future<void> adminTransferAdmin(String userId) async {
    await _c.rpc('admin_transfer_admin', params: {'target': userId});
  }

  /// Numbers for the top of the admin console (counts, totals, latest
  /// signups and farms).
  Future<Map<String, dynamic>> adminDashboard({int days = 0}) async {
    final res = await _c.rpc('admin_dashboard', params: {'p_days': days});
    if (res is Map) return Map<String, dynamic>.from(res);
    return const {};
  }

  /// How much each accountant actually did in the last [days] days
  /// (0 = all time): entries recorded, amounts handled, last active.
  Future<List<Map<String, dynamic>>> adminAccountantActivity(int days) async {
    final rows = await _c.rpc('admin_accountant_activity', params: {'p_days': days});
    final list = (rows is List) ? rows : const [];
    return list
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList(growable: false);
  }

  /// 'approved' | 'pending' | 'blocked'
  Future<void> adminSetAccountStatus(String userId, String status) async {
    await _c.from('account_access').upsert({
      'user_id': userId,
      'status': status,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id');
  }

  Future<String> currentAccountStatus() async {
    final uid = currentUserId;
    if (uid == null) return 'approved';
    final row = await _c
        .from('account_access')
        .select('status')
        .eq('user_id', uid)
        .maybeSingle();
    return (row?['status'] as String?) ?? 'approved';
  }

  Future<void> adminBlockAccount(String userId, {String reason = ''}) async {
    await _c.from('blocked_users').upsert({
      'user_id': userId,
      'reason': reason,
    }, onConflict: 'user_id');
  }

  Future<void> adminUnblockAccount(String userId) async {
    await _c.from('blocked_users').delete().eq('user_id', userId);
  }

  Future<void> adminRemoveMember({
    required String farmId,
    required String userId,
  }) async {
    await _c
        .from('farm_members')
        .delete()
        .eq('farm_id', farmId)
        .eq('user_id', userId);
  }

  Future<void> adminDeleteFarm(String farmId) async {
    await _c.from('farms').delete().eq('id', farmId);
  }

  // ============ Cart drafts (half-finished trader cart) ============

  Future<Map<String, dynamic>?> getCartDraft({
    required String farmId,
    required String traderId,
  }) async {
    final uid = currentUserId;
    if (uid == null) return null;
    return await _c
        .from('cart_drafts')
        .select()
        .eq('farm_id', farmId)
        .eq('trader_id', traderId)
        .eq('user_id', uid)
        .maybeSingle();
  }

  Future<void> saveCartDraft({
    required String farmId,
    required String traderId,
    required String vehicleNumber,
    required List<Map<String, String>> entries,
  }) async {
    final uid = currentUserId;
    if (uid == null) return;
    await _c.from('cart_drafts').upsert({
      'farm_id': farmId,
      'trader_id': traderId,
      'user_id': uid,
      'vehicle_number': vehicleNumber,
      'entries': entries,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'farm_id,trader_id,user_id');
  }

  Future<void> deleteCartDraft({
    required String farmId,
    required String traderId,
  }) async {
    final uid = currentUserId;
    if (uid == null) return;
    await _c
        .from('cart_drafts')
        .delete()
        .eq('farm_id', farmId)
        .eq('trader_id', traderId)
        .eq('user_id', uid);
  }

  // ============ Traders ============

  Future<List<TraderEntity>> getTraders(String farmId) async {
    final rows = await _allRows(() => _c
        .from('traders')
        .select()
        .eq('farm_id', farmId)
        .order('created_at')
        .order('id'));
    return rows.map(_traderFromRow).toList();
  }

  TraderEntity _traderFromRow(Map<String, dynamic> r) {
    return TraderEntity(
      id: r['id'] as String,
      farmId: (r['farm_id'] as String?) ?? '',
      name: (r['name'] as String?) ?? '',
      vehicleNumber: (r['vehicle_number'] as String?) ?? '',
      createdBy: (r['created_by'] as String?) ?? '',
      createdByName: (r['created_by_name'] as String?) ?? '',
      createdAt: DateTime.tryParse(r['created_at']?.toString() ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(r['updated_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  Future<TraderEntity?> getTraderById(String id) async {
    final r = await _c.from('traders').select().eq('id', id).maybeSingle();
    return r == null ? null : _traderFromRow(r);
  }

  Future<void> saveTrader(TraderEntity t, {required String byUserId, required String byName}) async {
    await _c.from('traders').upsert({
      'id': t.id,
      'farm_id': t.farmId,
      'name': t.name,
      'vehicle_number': t.vehicleNumber,
      'created_by': t.createdBy.isNotEmpty ? t.createdBy : byUserId,
      'created_by_name': t.createdByName.isNotEmpty ? t.createdByName : byName,
      'created_at': t.createdAt.toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteTrader(String id) async {
    // Server cascades to this trader's transactions.
    await _c.from('traders').delete().eq('id', id);
    // Records referencing the trader stay as history but lose the link.
    await _c.from('activity_records').delete().eq('related_trader_id', id);
  }

  // ============ Transactions ============

  Future<List<TraderTransactionEntity>> getTransactions(String farmId) async {
    final rows = await _allRows(() => _c
        .from('trader_transactions')
        .select()
        .eq('farm_id', farmId)
        .order('created_at', ascending: false)
        .order('id'));
    return rows.map(_txFromRow).toList();
  }

  TraderTransactionEntity _txFromRow(Map<String, dynamic> r) {
    final entries = ((r['entries'] as List?) ?? [])
        .map((e) => TraderAccountEntryEntity.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final total = (r['total_amount'] as num?)?.toDouble() ?? 0;
    final received = (r['received_amount'] as num?)?.toDouble() ?? 0;
    final remaining = total - received;
    return TraderTransactionEntity(
      id: r['id'] as String,
      traderId: (r['trader_id'] as String?) ?? '',
      farmId: (r['farm_id'] as String?) ?? '',
      vehicleNumber: (r['vehicle_number'] as String?) ?? '',
      entries: entries,
      totalCages: (r['total_cages'] as num?)?.toInt() ?? 0,
      totalWeight: (r['total_weight'] as num?)?.toDouble() ?? 0,
      cageWeight: (r['cage_weight'] as num?)?.toDouble() ?? 0,
      netCageWeight: (r['net_cage_weight'] as num?)?.toDouble() ?? 0,
      netWeight: (r['net_weight'] as num?)?.toDouble() ?? 0,
      pricePerKg: (r['price_per_kg'] as num?)?.toDouble() ?? 0,
      totalAmount: total,
      receivedAmount: received,
      remainingAmount: remaining.abs(),
      isDueToTrader: remaining < 0,
      cashAmount: (r['cash_amount'] as num?)?.toDouble() ?? 0,
      walletAmount: (r['wallet_amount'] as num?)?.toDouble() ?? 0,
      instapayAmount: (r['instapay_amount'] as num?)?.toDouble() ?? 0,
      createdBy: (r['created_by'] as String?) ?? '',
      createdByName: (r['created_by_name'] as String?) ?? '',
      createdAt: DateTime.tryParse(r['created_at']?.toString() ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(r['updated_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  Future<void> saveTransaction(TraderTransactionEntity t, {required String byUserId, required String byName}) async {
    await _c.from('trader_transactions').upsert({
      'id': t.id,
      'farm_id': t.farmId,
      'trader_id': t.traderId.isEmpty ? null : t.traderId,
      'vehicle_number': t.vehicleNumber,
      'entries': t.entries.map((e) => e.toJson()).toList(),
      'total_cages': t.totalCages,
      'total_weight': t.totalWeight,
      'cage_weight': t.cageWeight,
      'net_cage_weight': t.netCageWeight,
      'net_weight': t.netWeight,
      'price_per_kg': t.pricePerKg,
      'total_amount': t.totalAmount,
      'received_amount': t.receivedAmount,
      'cash_amount': t.cashAmount,
      'wallet_amount': t.walletAmount,
      'instapay_amount': t.instapayAmount,
      'is_edited': t.updatedAt.isAfter(t.createdAt),
      'created_by': t.createdBy.isNotEmpty ? t.createdBy : byUserId,
      'created_by_name': t.createdByName.isNotEmpty ? t.createdByName : byName,
      'created_at': t.createdAt.toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteTransaction(String id) async {
    await _c.from('trader_transactions').delete().eq('id', id);
  }

  // ============ Activity records ============

  Future<List<ActivityRecordEntity>> getRecords(String farmId) async {
    final rows = await _allRows(() => _c
        .from('activity_records')
        .select()
        .eq('farm_id', farmId)
        .order('created_at', ascending: false)
        .order('id'));
    return rows.map(_recordFromRow).toList();
  }

  ActivityRecordEntity _recordFromRow(Map<String, dynamic> r) {
    final snap = r['transaction_snapshot'] as Map<String, dynamic>?;
    return ActivityRecordEntity(
      id: r['id'] as String,
      farmId: (r['farm_id'] as String?) ?? '',
      farmName: (snap?['farmName'] as String?) ?? '',
      relatedTraderId: (r['related_trader_id'] as String?) ?? '',
      operationType: _opTypeFromString(r['operation_type'] as String?),
      title: (snap?['traderName'] as String?) ?? '',
      financialImpact: (snap?['totalAmount'] as num?)?.toDouble() ?? 0,
      createdAt: DateTime.tryParse(r['created_at']?.toString() ?? '') ?? DateTime.now(),
      isEdited: (snap?['isEdited'] as bool?) ?? false,
      transactionSnapshot: snap,
      createdBy: (r['created_by'] as String?) ?? '',
      createdByName: (r['created_by_name'] as String?) ?? '',
    );
  }

  OperationType _opTypeFromString(String? s) {
    switch (s) {
      case 'addTrader':
        return OperationType.addTrader;
      case 'updateTrader':
        return OperationType.updateTrader;
      case 'deleteTrader':
        return OperationType.deleteTrader;
      case 'dailySettlement':
        return OperationType.dailySettlement;
      case 'collection':
        return OperationType.collection;
      case 'outgoing':
        return OperationType.outgoing;
      case 'enterAccounts':
      default:
        return OperationType.enterAccounts;
    }
  }

  Future<void> addRecord(ActivityRecordEntity rec, {required String byUserId, required String byName}) async {
    await _c.from('activity_records').upsert({
      'id': rec.id,
      'farm_id': rec.farmId,
      'operation_type': rec.operationType.name,
      'related_trader_id': rec.relatedTraderId.isEmpty ? null : rec.relatedTraderId,
      'trader_name': rec.title,
      'transaction_snapshot': rec.transactionSnapshot,
      'edited_fields': rec.transactionSnapshot?['editedFields'],
      'created_by': rec.createdBy.isNotEmpty ? rec.createdBy : byUserId,
      'created_by_name': rec.createdByName.isNotEmpty ? rec.createdByName : byName,
      'created_at': rec.createdAt.toIso8601String(),
    });
  }

  Future<void> deleteRecord(String id) async {
    await _c.from('activity_records').delete().eq('id', id);
  }

  // ============ Collections ============

  Future<List<CollectionEntity>> getCollections(String farmId) async {
    final rows = await _allRows(() => _c
        .from('collections')
        .select()
        .eq('farm_id', farmId)
        .order('created_at', ascending: false)
        .order('id'));
    return rows.map((r) {
      return CollectionEntity(
        id: r['id'] as String,
        farmId: (r['farm_id'] as String?) ?? '',
        traderName: (r['title'] as String?) ?? '',
        amount: (r['amount'] as num?)?.toDouble() ?? 0,
        remaining: (r['remaining'] as num?)?.toDouble() ?? 0,
        remainingPaymentMethod: ((r['method'] as String?) ?? '').isEmpty ? 'نقدي' : (r['method'] as String),
        createdBy: (r['created_by'] as String?) ?? '',
        createdByName: (r['created_by_name'] as String?) ?? '',
        traderId: (r['trader_id'] as String?) ?? '',
        createdAt: DateTime.tryParse(r['created_at']?.toString() ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse(r['created_at']?.toString() ?? '') ?? DateTime.now(),
      );
    }).toList();
  }

  Future<void> saveCollection(CollectionEntity c, {required String byUserId, required String byName}) async {
    await _c.from('collections').upsert({
      'id': c.id,
      'farm_id': c.farmId,
      'title': c.traderName,
      'trader_id': c.traderId.isEmpty ? null : c.traderId,
      'amount': c.amount,
      'remaining': c.remaining,
      'remaining_method': c.remainingPaymentMethod,
      'method': c.remainingPaymentMethod,
      'notes': '',
      'created_by': c.createdBy.isNotEmpty ? c.createdBy : byUserId,
      'created_by_name': c.createdByName.isNotEmpty ? c.createdByName : byName,
      'created_at': c.createdAt.toIso8601String(),
    });
  }

  Future<void> deleteCollection(String id) async {
    await _c.from('collections').delete().eq('id', id);
  }

  // ============ Outgoings ============

  Future<List<OutgoingEntity>> getOutgoings(String farmId) async {
    final rows = await _allRows(() => _c
        .from('outgoings')
        .select()
        .eq('farm_id', farmId)
        .order('created_at', ascending: false)
        .order('id'));
    return rows.map((r) {
      return OutgoingEntity(
        id: r['id'] as String,
        farmId: (r['farm_id'] as String?) ?? '',
        title: (r['title'] as String?) ?? '',
        amount: (r['amount'] as num?)?.toDouble() ?? 0,
        notes: (r['notes'] as String?) ?? '',
        isAutomatic: (r['is_automatic'] as bool?) ?? false,
        sourceCollectionId: r['source_collection_id'] as String?,
        createdBy: (r['created_by'] as String?) ?? '',
        createdByName: (r['created_by_name'] as String?) ?? '',
        createdAt: DateTime.tryParse(r['created_at']?.toString() ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse(r['created_at']?.toString() ?? '') ?? DateTime.now(),
      );
    }).toList();
  }

  Future<void> saveOutgoing(OutgoingEntity o, {required String byUserId, required String byName}) async {
    await _c.from('outgoings').upsert({
      'id': o.id,
      'farm_id': o.farmId,
      'title': o.title,
      'amount': o.amount,
      'method': '',
      'notes': o.notes,
      'is_automatic': o.isAutomatic,
      'source_collection_id': o.sourceCollectionId,
      'created_by': o.createdBy.isNotEmpty ? o.createdBy : byUserId,
      'created_by_name': o.createdByName.isNotEmpty ? o.createdByName : byName,
      'created_at': o.createdAt.toIso8601String(),
    });
  }

  /// The automatic outgoing line linked to a collection, if any.
  Future<Map<String, dynamic>?> getAutoOutgoingFor(String collectionId) async {
    final row = await _c
        .from('outgoings')
        .select()
        .eq('source_collection_id', collectionId)
        .eq('is_automatic', true)
        .order('created_at')
        .limit(1)
        .maybeSingle();
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  Future<void> deleteAutoOutgoingFor(String collectionId) async {
    await _c
        .from('outgoings')
        .delete()
        .eq('source_collection_id', collectionId)
        .eq('is_automatic', true);
  }

  Future<void> deleteOutgoing(String id) async {
    await _c.from('outgoings').delete().eq('id', id);
  }

  // ============ Farm notes ============

  Future<String> getOutgoingsNote(String farmId) async {
    final r = await _c
        .from('farm_notes')
        .select('outgoings_note')
        .eq('farm_id', farmId)
        .maybeSingle();
    return (r?['outgoings_note'] as String?) ?? '';
  }

  Future<void> saveOutgoingsNote(String farmId, String note) async {
    await _c.from('farm_notes').upsert({
      'farm_id': farmId,
      'outgoings_note': note,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }
}
