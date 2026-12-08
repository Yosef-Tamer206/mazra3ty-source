import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import '../../core/di/injection_container.dart';
import '../../data/datasources/remote/supabase_data_source.dart';
import '../../shared/widgets/app_custom_app_bar.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _client = Supabase.instance.client;
  final Set<String> _busy = {};

  bool get _ar => context.locale.languageCode == 'ar';

  Future<void> _markRead(String id) async {
    try {
      await _client.from('notifications').update({'is_read': true}).eq('id', id);
    } catch (_) {}
  }

  Future<void> _readAll() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await _client
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', uid)
          .eq('is_read', false);
    } catch (_) {}
  }

  Future<void> _decide(Map<String, dynamic> n, String status) async {
    final id = n['id'] as String;
    final data = Map<String, dynamic>.from((n['data'] as Map?) ?? const {});
    final target = data['target_user'] as String?;
    if (target == null) return;
    setState(() => _busy.add(id));
    try {
      await sl<SupabaseDataSource>().adminSetAccountStatus(target, status);
      data['done'] = status;
      await _client
          .from('notifications')
          .update({'is_read': true, 'data': data}).eq('id', id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_ar
              ? 'تعذر تنفيذ الطلب. تأكد من الاتصال بالإنترنت وحاول مرة أخرى.'
              : 'Could not complete the request. Check your connection and try again.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  String _ago(String? iso) {
    final t = DateTime.tryParse(iso ?? '')?.toLocal();
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return _ar ? 'الآن' : 'now';
    if (d.inMinutes < 60) {
      return _ar ? 'منذ ${d.inMinutes} دقيقة' : '${d.inMinutes} min ago';
    }
    if (d.inHours < 24) {
      return _ar ? 'منذ ${d.inHours} ساعة' : '${d.inHours} h ago';
    }
    return _ar ? 'منذ ${d.inDays} يوم' : '${d.inDays} d ago';
  }

  IconData _icon(String kind) {
    switch (kind) {
      case 'pending_account':
        return Icons.person_add_alt_1_rounded;
      case 'member_added':
      case 'added_to_farm':
        return Icons.group_add_rounded;
      case 'member_removed':
        return Icons.person_remove_rounded;
      case 'cycle_changed':
        return Icons.autorenew_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = _client.auth.currentUser?.id;
    final green = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppCustomAppBar(
        title: _ar ? 'الإشعارات' : 'Notifications',
        actions: [
          TextButton(
            onPressed: _readAll,
            child: Text(
              _ar ? 'قراءة الكل' : 'Read all',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
      body: uid == null
          ? const SizedBox.shrink()
          : StreamBuilder<List<Map<String, dynamic>>>(
              stream: _client
                  .from('notifications')
                  .stream(primaryKey: ['id'])
                  .eq('user_id', uid)
                  .order('created_at', ascending: false)
                  .limit(100),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(_ar
                          ? 'تعذر تحميل الإشعارات. تأكد من الاتصال بالإنترنت.'
                          : 'Could not load notifications. Check your connection.'),
                    ),
                  );
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final rows = snap.data!;
                if (rows.isEmpty) {
                  return Center(
                    child: Text(_ar ? 'لا توجد إشعارات' : 'No notifications'),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final n = rows[i];
                    final unread = n['is_read'] != true;
                    final kind = (n['kind'] as String?) ?? '';
                    final data = (n['data'] as Map?) ?? const {};
                    final done = data['done'] as String?;
                    final pending = kind == 'pending_account' && done == null;
                    final id = n['id'] as String;
                    final busy = _busy.contains(id);
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: unread ? () => _markRead(id) : null,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(14),
                          border: BorderDirectional(
                            start: BorderSide(
                              color: unread ? const Color(0xFFE53935) : green,
                              width: 5,
                            ),
                          ),
                          boxShadow: const [
                            BoxShadow(color: Color(0x14000000), blurRadius: 6),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(_icon(kind), color: green, size: 22),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    (n['title'] as String?) ?? '',
                                    style: TextStyle(
                                      fontWeight: unread
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text((n['body'] as String?) ?? ''),
                            const SizedBox(height: 4),
                            Text(
                              _ago(n['created_at'] as String?),
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.grey),
                            ),
                            if (kind == 'pending_account') ...[
                              const SizedBox(height: 8),
                              if (pending)
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: busy
                                            ? null
                                            : () => _decide(n, 'approved'),
                                        child: Text(_ar ? 'موافقة' : 'Approve'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: busy
                                            ? null
                                            : () => _decide(n, 'blocked'),
                                        child: Text(_ar ? 'رفض' : 'Reject'),
                                      ),
                                    ),
                                  ],
                                )
                              else
                                Text(
                                  done == 'approved'
                                      ? (_ar ? 'تمت الموافقة' : 'Approved')
                                      : (_ar ? 'تم الرفض' : 'Rejected'),
                                  style: TextStyle(
                                    color: green,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
