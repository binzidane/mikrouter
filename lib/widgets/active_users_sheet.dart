import 'package:flutter/material.dart';
import '../core/mikrotik/mikrotik_service.dart';
import '../providers/app_provider.dart';

void showActiveUsersSheet(BuildContext context, AppProvider provider) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      Future<List<ActiveUser>> future = provider.fetchActiveUsers();
      String searchQuery = '';
      bool sortByUsage = false;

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
                        'المشتركون المتصلون حالياً',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      Row(
                        children: [
                          FilterChip(
                            label: const Text('الأكثر استهلاكاً'),
                            selected: sortByUsage,
                            onSelected: (v) => setSheetState(() => sortByUsage = v),
                          ),
                          IconButton(
                            icon: const Icon(Icons.refresh),
                            tooltip: 'تحديث القائمة',
                            onPressed: () => setSheetState(() {
                              future = provider.fetchActiveUsers();
                            }),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'ابحث باسم الكرت أو IP أو MAC...',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setSheetState(() => searchQuery = v.trim().toLowerCase()),
                  ),
                ),
                Expanded(
                  child: FutureBuilder<List<ActiveUser>>(
                    future: future,
                    builder: (ctx, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text('تعذر جلب المتصلين: ${snapshot.error}', textAlign: TextAlign.center),
                          ),
                        );
                      }

                      final allUsers = snapshot.data ?? [];
                      final totalIn = allUsers.fold<int>(0, (sum, u) => sum + u.bytesInRaw);
                      final totalOut = allUsers.fold<int>(0, (sum, u) => sum + u.bytesOutRaw);

                      final users = allUsers.where((u) {
                        if (searchQuery.isEmpty) return true;
                        return u.username.toLowerCase().contains(searchQuery) ||
                            u.address.toLowerCase().contains(searchQuery) ||
                            u.macAddress.toLowerCase().contains(searchQuery);
                      }).toList();

                      if (sortByUsage) {
                        users.sort((a, b) => b.totalBytes.compareTo(a.totalBytes));
                      }

                      return Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('العدد: ${allUsers.length}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                Text(
                                  'إجمالي التحميل: ${MikrotikService.formatBytes(totalOut)} | الرفع: ${MikrotikService.formatBytes(totalIn)}',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                          const Divider(),
                          Expanded(
                            child: users.isEmpty
                                ? Center(
                                    child: Text(
                                      allUsers.isEmpty
                                          ? 'لا يوجد مشتركون متصلون الآن'
                                          : 'لا توجد نتائج مطابقة للبحث',
                                    ),
                                  )
                                : ListView.separated(
                                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                                    itemCount: users.length,
                                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                                    itemBuilder: (ctx, index) {
                                      final u = users[index];
                                      return Card(
                                        child: ListTile(
                                          leading: const CircleAvatar(
                                            backgroundColor: Color(0xFF16A34A),
                                            child: Icon(Icons.person, color: Colors.white),
                                          ),
                                          title: Text(u.username, style: const TextStyle(fontWeight: FontWeight.bold)),
                                          subtitle: Text(
                                            'IP: ${u.address} • MAC: ${u.macAddress}\nالوقت: ${u.uptime} | تحميل: ${u.bytesOut} | رفع: ${u.bytesIn}',
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                          isThreeLine: true,
                                          trailing: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                icon: const Icon(Icons.block, color: Colors.deepOrange),
                                                tooltip: 'فصل وحظر الماك',
                                                onPressed: () async {
                                                  final ok = await _confirm(
                                                    ctx,
                                                    'فصل وحظر الماك',
                                                    'سيتم فصل "${u.username}" وحظر عنوان الماك ${u.macAddress}. متابعة؟',
                                                    'حظر وفصل',
                                                  );
                                                  if (!ok) return;
                                                  await provider.blockMacAndKick(u.id, u.macAddress, u.username);
                                                  if (ctx.mounted) {
                                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                                      SnackBar(content: Text('تم حظر وفصل ${u.username}')),
                                                    );
                                                    setSheetState(() {
                                                      future = provider.fetchActiveUsers();
                                                    });
                                                  }
                                                },
                                              ),
                                              IconButton(
                                                icon: const Icon(Icons.person_remove, color: Colors.red),
                                                tooltip: 'فصل فقط',
                                                onPressed: () async {
                                                  final ok = await _confirm(
                                                    ctx,
                                                    'فصل المشترك',
                                                    'هل تريد فصل المشترك "${u.username}" الآن؟',
                                                    'فصل',
                                                  );
                                                  if (!ok) return;
                                                  await provider.kickActiveUser(u.id);
                                                  if (ctx.mounted) {
                                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                                      SnackBar(content: Text('تم فصل المشترك ${u.username}')),
                                                    );
                                                    setSheetState(() {
                                                      future = provider.fetchActiveUsers();
                                                    });
                                                  }
                                                },
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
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

Future<bool> _confirm(BuildContext ctx, String title, String content, String action) async {
  final res = await showDialog<bool>(
    context: ctx,
    builder: (dCtx) => AlertDialog(
      title: Text(title),
      content: Text(content),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dCtx, false), child: const Text('إلغاء')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.pop(dCtx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return res == true;
}
