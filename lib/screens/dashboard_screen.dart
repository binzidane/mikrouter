import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';

class DashboardScreen extends StatelessWidget {
  final VoidCallback onNavigateToGenerator;
  const DashboardScreen({super.key, required this.onNavigateToGenerator});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final router = provider.activeRouter;
    final info = provider.systemInfo;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة التحكم', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          if (router != null)
            IconButton(
              icon: const Icon(Icons.sync),
              tooltip: 'تحديث البيانات',
              onPressed: provider.isConnecting ? null : () => provider.connectToRouter(router),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // بطاقة الراوتر بتدرج احترافي
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: provider.isConnected
                    ? [const Color(0xFF0F766E), const Color(0xFF115E59)]
                    : [Colors.blueGrey.shade700, Colors.blueGrey.shade900],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.router, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            router?.name ?? 'لا يوجد راوتر نشط',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            provider.isConnected
                                ? '${info?.boardName ?? 'MikroTik'} • ${info?.uptime ?? ''}'
                                : (provider.connectionError ?? 'يرجى إضافة أو تفعيل راوتر'),
                            style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (info != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: info.isV7 ? Colors.indigoAccent : Colors.amber.shade700,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'v${info.version}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                if (provider.isConnecting)
                  const Padding(
                    padding: EdgeInsets.only(top: 14),
                    child: LinearProgressIndicator(color: Colors.white),
                  ),
                if (info != null) ...[
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _circularGauge('المعالج CPU', info.cpuPercent, Colors.amberAccent),
                      _circularGauge('الذاكرة RAM', info.memoryPercent, Colors.lightBlueAccent),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // مؤشرات الكروت
          Row(
            children: [
              Expanded(
                child: _statTile(
                  context,
                  'Hotspot',
                  '${provider.stats['totalHotspot'] ?? 0}',
                  Icons.wifi_tethering,
                  Colors.teal,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statTile(
                  context,
                  'User Manager',
                  '${provider.stats['totalUserMan'] ?? 0}',
                  Icons.manage_accounts,
                  Colors.indigo,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statTile(
                  context,
                  'المتصلون',
                  '${provider.stats['activeHotspot'] ?? 0}',
                  Icons.people,
                  Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          Text('إجراءات سريعة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: colorScheme.onSurface)),
          const SizedBox(height: 10),

          FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: provider.isConnected ? onNavigateToGenerator : null,
            icon: const Icon(Icons.bolt),
            label: const Text('توليد دفعة كروت (Hotspot / User Manager)', style: TextStyle(fontSize: 15)),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              foregroundColor: Colors.red.shade700,
              side: BorderSide(color: Colors.red.shade200),
            ),
            onPressed: provider.isConnected
                ? () async {
                    final count = await provider.cleanupExpiredHotspotUsers();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تم تنظيف وحذف $count كرت منتهي الصلاحية من الهوتسبوت')),
                      );
                    }
                  }
                : null,
            icon: const Icon(Icons.cleaning_services_outlined),
            label: const Text('تنظيف وحذف كروت الهوتسبوت المنتهية'),
          ),
        ],
      ),
    );
  }

  Widget _circularGauge(String label, double percent, Color color) {
    return Row(
      children: [
        SizedBox(
          width: 46,
          height: 46,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: percent / 100,
                strokeWidth: 5,
                backgroundColor: Colors.white24,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
              Center(
                child: Text(
                  '${percent.toInt()}%',
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 13)),
      ],
    );
  }

  Widget _statTile(BuildContext context, String label, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 6),
            Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
