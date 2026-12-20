import 'package:flutter/material.dart';
import '../core/mikrotik/mikrotik_service.dart';
import '../providers/app_provider.dart';

void showUserManagerUsersSheet(BuildContext context, AppProvider provider) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      Future<List<UserManagerUser>> future = provider.fetchUserManagerUsers();
      String searchQuery = '';

      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.82,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'إدارة مستخدمي User Manager',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: () => setSheetState(() {
                          future = provider.fetchUserManagerUsers();
                        }),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'ابحث باسم المستخدم أو التعليق أو الماك...',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setSheetState(() => searchQuery = v.trim().toLowerCase()),
                  ),
                ),
                const Divider(),
                Expanded(
                  child: FutureBuilder<List<UserManagerUser>>(
                    future: future,
                    builder: (ctx, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text('تعذر جلب المستخدمين: ${snapshot.error}', textAlign: TextAlign.center),
                          ),
                        );
                      }

                      final all = snapshot.data ?? [];
                      final users = searchQuery.isEmpty
                          ? all
                          : all.where((u) {
                              return u.username.toLowerCase().contains(searchQuery) ||
                                  u.comment.toLowerCase().contains(searchQuery) ||
                                  u.callerId.toLowerCase().contains(searchQuery);
                            }).toList();

                      if (users.isEmpty) {
                        return Center(
                          child: Text(all.isEmpty ? 'لا يوجد مستخدمون في User Manager' : 'لا توجد نتائج مطابقة'),
                        );
                      }

                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                        itemCount: users.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (ctx, index) {
                          final u = users[index];
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: u.disabled ? Colors.grey : Colors.indigo,
                                child: Icon(u.disabled ? Icons.block : Icons.person, color: Colors.white),
                              ),
                              title: Text(u.username, style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text(
                                'MAC: ${u.callerId.isEmpty ? 'غير مربوط' : u.callerId}${u.comment.isNotEmpty ? ' • ${u.comment}' : ''}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: PopupMenuButton<String>(
                                onSelected: (action) async {
                                  if (action == 'reset_mac') {
                                    await provider.resetUmUserMac(u.id);
                                    if (ctx.mounted) {
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(content: Text('تم إعادة ضبط الماك للمستخدم ${u.username}')),
                                      );
                                      setSheetState(() => future = provider.fetchUserManagerUsers());
                                    }
                                  } else if (action == 'toggle') {
                                    await provider.toggleUmUserDisabled(u.id, !u.disabled);
                                    if (ctx.mounted) {
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(content: Text(u.disabled ? 'تم تفعيل ${u.username}' : 'تم تعطيل ${u.username}')),
                                      );
                                      setSheetState(() => future = provider.fetchUserManagerUsers());
                                    }
                                  } else if (action == 'delete') {
                                    final ok = await showDialog<bool>(
                                      context: ctx,
                                      builder: (dCtx) => AlertDialog(
                                        title: const Text('حذف المستخدم'),
                                        content: Text('هل تريد حذف "${u.username}" من User Manager نهائياً؟'),
                                        actions: [
                                          TextButton(onPressed: () => Navigator.pop(dCtx, false), child: const Text('إلغاء')),
                                          FilledButton(
                                            style: FilledButton.styleFrom(backgroundColor: Colors.red),
                                            onPressed: () => Navigator.pop(dCtx, true),
                                            child: const Text('حذف'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (ok != true) return;
                                    await provider.removeUmUser(u.id);
                                    if (ctx.mounted) {
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(content: Text('تم حذف ${u.username}')),
                                      );
                                      setSheetState(() => future = provider.fetchUserManagerUsers());
                                    }
                                  }
                                },
                                itemBuilder: (_) => [
                                  const PopupMenuItem(value: 'reset_mac', child: Text('إعادة ضبط الماك (Caller-ID)')),
                                  PopupMenuItem(
                                    value: 'toggle',
                                    child: Text(u.disabled ? 'تفعيل المستخدم' : 'تعطيل المستخدم'),
                                  ),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Text('حذف نهائي', style: TextStyle(color: Colors.red)),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
