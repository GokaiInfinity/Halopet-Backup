import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/routes.dart';
import '../../../database/database_helper.dart';
import '../../../providers/auth_provider.dart';

class OwnerNotificationScreen extends StatefulWidget {
  const OwnerNotificationScreen({super.key});

  @override
  State<OwnerNotificationScreen> createState() => _OwnerNotificationScreenState();
}

class _OwnerNotificationScreenState extends State<OwnerNotificationScreen> {
  Key _refreshKey = UniqueKey();

  void _refresh() {
    setState(() {
      _refreshKey = UniqueKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF0F2646), size: 20),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            'Notifikasi',
            style: TextStyle(
              color: Color(0xFF0F2646),
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          centerTitle: true,
          actions: [
            TextButton(
              onPressed: () async {
                await DatabaseHelper.instance.markAllNotificationsAsRead(user.id);
                _refresh();
              },
              child: const Text(
                'Tandai semua dibaca',
                style: TextStyle(
                  color: Color(0xFF2196F3),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
          bottom: const TabBar(
            labelColor: Color(0xFF2196F3),
            unselectedLabelColor: Color(0xFF7A93AA),
            indicatorColor: Color(0xFF2196F3),
            indicatorSize: TabBarIndicatorSize.label,
            labelStyle: TextStyle(fontWeight: FontWeight.bold),
            tabs: [
              Tab(text: 'Semua'),
              Tab(text: 'Konsultasi'),
              Tab(text: 'Sistem'),
            ],
          ),
        ),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          key: _refreshKey,
          future: DatabaseHelper.instance.getUserNotifications(user.id),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final allNotifs = snapshot.data ?? [];

            final consultNotifs = allNotifs.where((n) {
              final t = (n['title']?.toString() ?? '').toLowerCase();
              final m = (n['message']?.toString() ?? '').toLowerCase();
              return t.contains('konsultasi') ||
                  t.contains('bersiap') ||
                  m.contains('konsultasi') ||
                  m.contains('jadwal');
            }).toList();

            final systemNotifs = allNotifs.where((n) {
              final t = (n['title']?.toString() ?? '').toLowerCase();
              final m = (n['message']?.toString() ?? '').toLowerCase();
              return !t.contains('konsultasi') &&
                  !t.contains('bersiap') &&
                  !m.contains('konsultasi');
            }).toList();

            return TabBarView(
              children: [
                _buildNotifList(allNotifs),
                _buildNotifList(consultNotifs),
                _buildNotifList(systemNotifs),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildNotifList(List<Map<String, dynamic>> notifs) {
    if (notifs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.notifications_off_outlined,
                  size: 48, color: Color(0xFF94A3B8)),
            ),
            const SizedBox(height: 16),
            const Text(
              'Belum ada notifikasi',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Pemberitahuan jadwal dan persiapan konsultasi akan muncul di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 12),
      itemCount: notifs.length,
      separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
      itemBuilder: (context, index) {
        final notif = notifs[index];
        final id = (notif['id'] as num?)?.toInt() ?? 0;
        final title = notif['title']?.toString() ?? 'Notifikasi';
        final message = notif['message']?.toString() ?? '';
        final isRead = (notif['is_read'] as num?)?.toInt() == 1;
        final createdAt = notif['created_at']?.toString() ?? '';

        final isPrep = title.toLowerCase().contains('bersiap') ||
            title.toLowerCase().contains('persiapan');

        IconData icon = Icons.notifications_none;
        Color iconColor = const Color(0xFF2196F3);
        Color iconBg = const Color(0xFFE3F2FD);

        if (isPrep) {
          icon = Icons.alarm_on;
          iconColor = const Color(0xFFE65100);
          iconBg = const Color(0xFFFFF3E0);
        } else if (title.toLowerCase().contains('berhasil') ||
            title.toLowerCase().contains('pembayaran')) {
          icon = Icons.check_circle_outline;
          iconColor = const Color(0xFF16A34A);
          iconBg = const Color(0xFFDCFCE7);
        }

        return InkWell(
          onTap: () async {
            if (!isRead && id > 0) {
              await DatabaseHelper.instance.markNotificationAsRead(id);
              _refresh();
            }
            if (context.mounted && isPrep) {
              Navigator.pushNamed(context, AppRoutes.ownerConsultations);
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            color: isRead ? Colors.white : const Color(0xFFF8FAFC),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: iconBg,
                  radius: 20,
                  child: Icon(icon, color: iconColor, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: TextStyle(
                                fontWeight: isRead ? FontWeight.w600 : FontWeight.bold,
                                fontSize: 13.5,
                                color: isPrep ? const Color(0xFFD97706) : const Color(0xFF0F2646),
                              ),
                            ),
                          ),
                          if (!isRead)
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFF2563EB),
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        message,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF475569),
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _formatTime(createdAt),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatTime(String raw) {
    if (raw.isEmpty) return '';
    try {
      final dt = DateTime.tryParse(raw);
      if (dt == null) return raw;
      final now = DateTime.now();
      final diff = now.difference(dt);

      if (diff.inMinutes < 1) return 'Baru saja';
      if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
      if (diff.inHours < 24 && dt.day == now.day) {
        return 'Hari ini ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} WIB';
      }
      return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return raw;
    }
  }
}
