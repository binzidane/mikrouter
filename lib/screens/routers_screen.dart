import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/database/database_helper.dart';
import '../models/router_model.dart';
import '../providers/app_provider.dart';

class RoutersScreen extends StatefulWidget {
  final VoidCallback onLoggedInOpenWorkspace;

  const RoutersScreen({
    super.key,
    required this.onLoggedInOpenWorkspace,
  });

  @override
  State<RoutersScreen> createState() => _RoutersScreenState();
}

class _RoutersScreenState extends State<RoutersScreen> {
  int? _loggingInRouterId;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('الراوترات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
            Text('أضف راوتر وسجّل الدخول لعرض الأجهزة والطباعة', style: TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
        actions: [
          if (provider.isConnected)
            TextButton.icon(
              onPressed: () => provider.disconnectSession(),
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('فصل'),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showRouterDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('إضافة راوتر'),
      ),
      body: provider.routers.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.router_outlined, size: 64, color: Colors.teal.shade300),
                    const SizedBox(height: 12),
                    const Text(
                      'لا توجد راوترات مضافة بعد',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'ابدأ بإضافة راوتر المايكروتك الخاص بك ثم اضغط تسجيل دخول.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _showRouterDialog(context),
                      icon: const Icon(Icons.add),
                      label: const Text('إضافة أول راوتر'),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 84),
              itemCount: provider.routers.length,
              itemBuilder: (context, index) {
                final router = provider.routers[index];
                final isCurrentConnected =
                    provider.isConnected && provider.activeRouter?.id == router.id;
                final isLoadingThis =
                    provider.isConnecting && _loggingInRouterId == router.id;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: isCurrentConnected
                          ? const Color(0xFF0F766E)
                          : Colors.grey.shade200,
                      width: isCurrentConnected ? 2 : 1,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: isCurrentConnected
                                  ? const Color(0xFF0F766E)
                                  : Colors.teal.shade50,
                              child: Icon(
                                Icons.router,
                                color: isCurrentConnected ? Colors.white : const Color(0xFF0F766E),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        router.name,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                      ),
                                      const SizedBox(width: 8),
                                      if (router.majorVersion != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: router.majorVersion == 7
                                                ? Colors.indigo
                                                : Colors.blueGrey,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            'v${router.majorVersion}',
                                            style: const TextStyle(color: Colors.white, fontSize: 11),
                                          ),
                                        ),
                                    ],
                                  ),
                                  Text(
                                    '${router.host}:${router.port} • ${router.username}',
                                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, color: Colors.blue),
                              tooltip: 'تعديل',
                              onPressed: () => _showRouterDialog(context, router: router),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              tooltip: 'حذف',
                              onPressed: () async {
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (dCtx) => AlertDialog(
                                    title: const Text('حذف الراوتر'),
                                    content: Text('هل تريد حذف "${router.name}" من التطبيق؟'),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(dCtx, false),
                                        child: const Text('إلغاء'),
                                      ),
                                      FilledButton(
                                        style: FilledButton.styleFrom(backgroundColor: Colors.red),
                                        onPressed: () => Navigator.pop(dCtx, true),
                                        child: const Text('حذف'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmed == true && router.id != null) {
                                  await DatabaseHelper.instance.deleteRouter(router.id!);
                                  await provider.loadRouters();
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: isLoadingThis
                                ? null
                                : () async {
                                    setState(() => _loggingInRouterId = router.id);
                                    final ok = await provider.connectToRouter(router);
                                    if (!mounted) return;
                                    setState(() => _loggingInRouterId = null);

                                    if (ok) {
                                      widget.onLoggedInOpenWorkspace();
                                    } else {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('فشل تسجيل الدخول: ${provider.connectionError}'),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                    }
                                  },
                            icon: isLoadingThis
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : Icon(isCurrentConnected ? Icons.arrow_forward : Icons.login),
                            label: Text(
                              isLoadingThis
                                  ? 'جاري تسجيل الدخول...'
                                  : (isCurrentConnected ? 'متصل — فتح الأجهزة والطباعة' : 'تسجيل دخول'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  void _showRouterDialog(BuildContext context, {RouterModel? router}) {
    final nameCtrl = TextEditingController(text: router?.name ?? '');
    final hostCtrl = TextEditingController(text: router?.host ?? '192.168.88.1');
    final portCtrl = TextEditingController(text: (router?.port ?? 8728).toString());
    final userCtrl = TextEditingController(text: router?.username ?? 'admin');
    final passCtrl = TextEditingController(text: router?.password ?? '');
    final domainCtrl = TextEditingController(text: router?.hotspotDomain ?? 'http://10.0.0.1/login');
    bool useSsl = router?.useSsl ?? false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(router == null ? 'إضافة راوتر جديد' : 'تعديل بيانات الراوتر'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم الراوتر')),
                const SizedBox(height: 8),
                TextField(controller: hostCtrl, decoration: const InputDecoration(labelText: 'عنوان IP أو DDNS')),
                const SizedBox(height: 8),
                TextField(controller: portCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'منفذ API (8728)')),
                const SizedBox(height: 8),
                TextField(controller: userCtrl, decoration: const InputDecoration(labelText: 'اسم المستخدم')),
                const SizedBox(height: 8),
                TextField(controller: passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور')),
                const SizedBox(height: 8),
                TextField(controller: domainCtrl, decoration: const InputDecoration(labelText: 'رابط دخول الهوتسبوت للـ QR')),
                SwitchListTile(
                  title: const Text('استخدام SSL (8729)'),
                  value: useSsl,
                  onChanged: (v) => setDialogState(() {
                    useSsl = v;
                    portCtrl.text = v ? '8729' : '8728';
                  }),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty || hostCtrl.text.trim().isEmpty) return;
                final newRouter = RouterModel(
                  id: router?.id,
                  name: nameCtrl.text.trim(),
                  host: hostCtrl.text.trim(),
                  port: int.tryParse(portCtrl.text.trim()) ?? 8728,
                  useSsl: useSsl,
                  username: userCtrl.text.trim(),
                  password: passCtrl.text,
                  hotspotDomain: domainCtrl.text.trim(),
                  isDefault: true,
                );
                if (router == null) {
                  await DatabaseHelper.instance.insertRouter(newRouter);
                } else {
                  await DatabaseHelper.instance.updateRouter(newRouter);
                }
                if (context.mounted) {
                  Navigator.pop(ctx);
                  await context.read<AppProvider>().loadRouters();
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }
}
