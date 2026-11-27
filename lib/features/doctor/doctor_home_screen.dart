import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:flutter/services.dart';

import '../../app/routes.dart';
import '../../database/database_helper.dart';
import '../../providers/auth_provider.dart';
import '../../providers/consultation_provider.dart';

// ==== MOCKUP 08: BERANDA DOKTER ====
class DoctorDashboardScreen extends StatefulWidget {
  const DoctorDashboardScreen({super.key});

  @override
  State<DoctorDashboardScreen> createState() => _DoctorDashboardScreenState();
}

class _DoctorDashboardScreenState extends State<DoctorDashboardScreen> {
  Map<String, Object?>? doctor;
  List<Map<String, dynamic>> _todayEvents = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final user = context.read<AuthProvider>().user!;
    doctor = await DatabaseHelper.instance.getDoctorByUser(user.id);
    if (!mounted) return;
    if (doctor != null) {
      final docId = doctor!['id'] as int;
      await context
          .read<ConsultationProvider>()
          .loadDoctor(docId);
          
      final allEvents = await DatabaseHelper.instance.getDoctorCalendarEvents(docId);
      final now = DateTime.now();
      final todayString = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
      _todayEvents = allEvents.where((e) => e['date'] == todayString).toList();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthProvider>().user!;
    final items = context.watch<ConsultationProvider>().items;

    // Dummy counts for UI
    final newConsultations =
        items.where((e) => e['status'] == 'waiting').length;
    final finished = items.where((e) => e['status'] == 'finished').length;
    final cancelled = items.where((e) => e['status'] == 'cancelled').length;

    return PopScope(
      canPop: Navigator.canPop(context),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        bottomNavigationBar: NavigationBar(
          selectedIndex: 0,
          onDestinationSelected: (i) {
            final route = [
              AppRoutes.doctorHome,
              AppRoutes.doctorPatients,
              AppRoutes.doctorSchedule,
              AppRoutes.doctorConsultations,
              AppRoutes.doctorSettings
            ][i];
            if (ModalRoute.of(context)?.settings.name != route) {
              Navigator.pushNamedAndRemoveUntil(context, route, (r) => false);
            }
          },
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Beranda'),
          NavigationDestination(
              icon: Icon(Icons.pets_outlined),
              selectedIcon: Icon(Icons.pets),
              label: 'Pasien'),
          NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: 'Jadwal'),
          NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline),
              selectedIcon: Icon(Icons.chat_bubble),
              label: 'Konsultasi'),
          NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'Pengaturan'),
        ],
      ),
      body: doctor == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  // HEADER
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Selamat pagi, ${user.name} 👋',
                            style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF0F2646)),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: doctor!['verified'] == 1 ? Colors.green.shade50 : Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: doctor!['verified'] == 1 ? Colors.green.shade200 : Colors.amber.shade400)
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  doctor!['verified'] == 1 ? Icons.check_circle : Icons.hourglass_top_rounded,
                                  size: 14,
                                  color: doctor!['verified'] == 1 ? Colors.green : Colors.orange.shade800,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  doctor!['verified'] == 1 ? 'Akun Aktif' : 'Menunggu Verifikasi Admin (Belum Aktif)',
                                  style: TextStyle(
                                    color: doctor!['verified'] == 1 ? Colors.green.shade800 : Colors.orange.shade900,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Semangat membantu hari ini!',
                            style: TextStyle(
                                color: Color(0xFF7A93AA), fontSize: 14),
                          ),
                        ],
                      ),
                      FutureBuilder<int>(
                        future: DatabaseHelper.instance.getUnreadNotificationCount(user.id),
                        builder: (context, snapshot) {
                          final unreadCount = snapshot.data ?? 0;
                          return InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () async {
                              await Navigator.pushNamed(context, AppRoutes.doctorNotifications);
                              if (mounted) setState(() {});
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(4.0),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  const Icon(Icons.notifications_none, color: Color(0xFF0F2646), size: 28),
                                  if (unreadCount > 0)
                                    Positioned(
                                      right: 0,
                                      top: 0,
                                      child: Container(
                                        padding: const EdgeInsets.all(2),
                                        decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                                        constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                                        child: Text(
                                          '$unreadCount',
                                          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // BANNER MENUNGGU VERIFIKASI ADMIN
                  if (doctor?['verified'] != 1)
                    Container(
                      margin: const EdgeInsets.only(bottom: 20),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF9E6),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFFFD54F)),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline, color: Color(0xFFE65100), size: 24),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Status Akun: Belum Aktif',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Color(0xFFE65100),
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Akun dokter Anda sedang menunggu peninjauan & verifikasi dokumen (SIP) oleh Admin HaloPet. Layanan konsultasi akan otomatis aktif setelah diverifikasi.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF5D4037),
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                  // RINGKASAN HARI INI
                  Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 20, horizontal: 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4)),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Ringkasan Hari Ini',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: Color(0xFF0F2646)),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildSummaryItem(newConsultations.toString(),
                                'Konsultasi\nBaru'),
                            _buildSummaryItem(finished.toString(), 'Selesai'),
                            _buildSummaryItem(
                                cancelled.toString(), 'Dibatalkan'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // BANNER PERSIAPAN KONSULTASI UNTUK DOKTER
                  Consumer<ConsultationProvider>(builder: (context, p, _) {
                    final now = DateTime.now();
                    final todayStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
                    final scheduledToday = p.items.where((c) {
                      final st = (c['status'] as String? ?? '').toLowerCase();
                      if (st != 'scheduled' && st != 'in_progress') return false;
                      if (DatabaseHelper.isPaidConsultationExpired(c)) return false;
                      final sDate = c['schedule_date']?.toString().trim() ?? '';
                      return sDate.isEmpty || sDate == todayStr;
                    }).toList();

                    if (scheduledToday.isEmpty) return const SizedBox.shrink();

                    final nextConsult = scheduledToday.first;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 24),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFFDBA74)),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFF97316).withOpacity(0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEA580C),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.alarm_on, color: Colors.white, size: 18),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'Segera Bersiap-siap untuk Konsultasi! 🩺',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Color(0xFF9A3412),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Ada ${scheduledToday.length} jadwal konsultasi hari ini. Pasien terdekat: ${nextConsult['pet_name'] ?? 'Anabul'} (${nextConsult['owner_name'] ?? 'Pemilik'}) pukul ${nextConsult['schedule_time'] ?? '-'}. Mohon segera bersiap-siap di ruang konsultasi.',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF7C2D12), height: 1.35),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pushNamed(context, AppRoutes.consultationRoom, arguments: {
                                  'consultation_id': nextConsult['id'],
                                  'chat_title': nextConsult['pet_name'] ?? 'Pasien',
                                  'chat_subtitle': nextConsult['owner_name'] ?? 'Pemilik',
                                });
                              },
                              icon: const Icon(Icons.chat_bubble_outline, size: 16, color: Colors.white),
                              label: const Text('Buka Ruang Konsultasi', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFEA580C),
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                  // KONSULTASI AKTIF (LANGSUNG CHAT)
                  Consumer<ConsultationProvider>(builder: (context, p, _) {
                    final activeChats = p.items.where((c) {
                      final st = (c['status'] as String? ?? '').toLowerCase();
                      return st == 'in_progress' || st == 'accepted';
                    }).toList();

                    if (activeChats.isEmpty) return const SizedBox.shrink();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Sedang Berlangsung',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 18,
                                color: Color(0xFF0F2646))),
                        const SizedBox(height: 16),
                        ...activeChats.map((c) {
                          final petName = c['pet_name'] as String? ?? 'Hewan';
                          final ownerName = c['owner_name'] as String? ?? 'Pemilik';
                          return GestureDetector(
                            onTap: () {
                              Navigator.pushNamed(
                                  context, AppRoutes.consultationRoom,
                                  arguments: {
                                    'consultation_id': c['id'],
                                    'chat_title': petName,
                                    'chat_subtitle': ownerName,
                                  });
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.blue.shade200),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: Colors.blue,
                                    child: const Icon(Icons.chat_bubble_outline,
                                        color: Colors.white, size: 20),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text('Chat dengan $ownerName',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF0F2646))),
                                        Text('Pasien: $petName',
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF7A93AA))),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right, color: Colors.blue),
                                ],
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 32),
                      ],
                    );
                  }),

                  // JADWAL JAGA HARI INI
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Jadwal Jaga Hari Ini',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                              color: Color(0xFF0F2646),
                            ),
                          ),
                          if (_todayEvents.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F5E9),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFA5D6A7)),
                              ),
                              child: Text(
                                '${_todayEvents.length} Sesi Jaga',
                                style: const TextStyle(
                                  color: Color(0xFF2E7D32),
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Row(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () async {
                              final res = await Navigator.pushNamed(
                                  context, AppRoutes.doctorAddSchedule);
                              if (res == true) load();
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                              child: Row(
                                children: [
                                  Icon(Icons.add_circle_outline, color: Color(0xFF2196F3), size: 16),
                                  SizedBox(width: 4),
                                  Text(
                                    'Tambah',
                                    style: TextStyle(
                                      color: Color(0xFF2196F3),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          GestureDetector(
                            onTap: () async {
                              await Navigator.pushNamed(
                                  context, AppRoutes.doctorSchedule);
                              load();
                            },
                            child: const Text(
                              'Lihat semua >',
                              style: TextStyle(
                                color: Color(0xFF7A93AA),
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Schedule List
                  if (_todayEvents.isEmpty)
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.event_available_outlined, size: 40, color: Colors.blue.shade300),
                          const SizedBox(height: 10),
                          const Text(
                            'Belum Ada Jadwal Jaga Hari Ini',
                            style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646), fontSize: 14),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Atur jadwal jaga Anda agar pemilik hewan dapat membuat janji konsultasi.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(0xFF7A93AA), fontSize: 12),
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            onPressed: () async {
                              final res = await Navigator.pushNamed(context, AppRoutes.doctorAddSchedule);
                              if (res == true) load();
                            },
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Tambah Jadwal Jaga', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2196F3),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              elevation: 0,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ..._todayEvents.map((e) {
                      final status = (e['status'] as String).toLowerCase();
                      MaterialColor statusColor = Colors.blue;
                      if (status == 'berlangsung') statusColor = Colors.green;
                      if (status == 'menunggu' || status == 'pending') statusColor = Colors.orange;

                      return _buildScheduleItem(e, statusColor);
                    }),

                  const SizedBox(height: 32),

                  // CATATAN MEDIS
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Catatan Medis',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          color: Color(0xFF0F2646),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pushNamed(
                            context, AppRoutes.doctorMedicalNotes),
                        child: const Text(
                          'Lihat semua >',
                          style: TextStyle(
                            color: Color(0xFF2196F3),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () => Navigator.pushNamed(
                        context, AppRoutes.doctorMedicalNotes),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.02),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE3F2FD),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.medical_information_outlined,
                              color: Color(0xFF2196F3),
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Catatan & Rekam Medis Pasien',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: Color(0xFF0F2646),
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Kelola riwayat pemeriksaan, diagnosis, dan terapi seluruh pasien',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF7A93AA),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.arrow_forward_ios,
                              size: 14, color: Color(0xFF7A93AA)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    ));
  }

  Widget _buildSummaryItem(String count, String label) {
    return Column(
      children: [
        Text(count,
            style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: Color(0xFF0F2646))),
        const SizedBox(height: 4),
        Text(label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Color(0xFF7A93AA))),
      ],
    );
  }

  Widget _buildScheduleItem(Map<String, dynamic> event, MaterialColor color) {
    final time = event['time'] as String;
    final petName = event['pet'] as String? ?? 'Tersedia';
    final breed = event['breed'] as String? ?? '-';
    final type = event['type'] as String? ?? 'Konsultasi Online';
    final rawStatus = (event['status'] as String? ?? 'available').toLowerCase();
    final bool isAvailable = rawStatus == 'available' || petName == 'Tersedia';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAvailable ? const Color(0xFFC8E6C9) : const Color(0xFFE2E8F0),
          width: isAvailable ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isAvailable
                ? const Color(0xFF2E7D32).withOpacity(0.04)
                : Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          hoverColor: Colors.blue.withOpacity(0.05),
          onTap: () {
            if (!isAvailable) {
              final now = DateTime.now();
              final dateString =
                  "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
              Navigator.pushNamed(
                context,
                AppRoutes.doctorAppointmentDetail,
                arguments: {
                  'date': dateString,
                  'event': event,
                },
              );
            } else {
              // Dialog informasi & kelola sesi jadwal jaga
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  title: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.medical_services_outlined,
                            color: Color(0xFF2E7D32), size: 20),
                      ),
                      const SizedBox(width: 10),
                      const Text('Jadwal Jaga Aktif',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Waktu Praktik: $time WIB',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      const SizedBox(height: 6),
                      const Text(
                        'Status sesi ini aktif dan terbuka bagi pasien untuk memesan konsultasi.',
                        style: TextStyle(color: Color(0xFF7A93AA), fontSize: 13),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Tutup'),
                    ),
                    TextButton(
                      onPressed: () async {
                        final sId = event['schedule_id'] as int?;
                        if (sId != null) {
                          await DatabaseHelper.instance.deleteSchedule(sId);
                          if (ctx.mounted) Navigator.pop(ctx);
                          load();
                        }
                      },
                      child: const Text('Hapus Sesi Ini', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // WAKTU
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: isAvailable ? const Color(0xFFF1F8F5) : const Color(0xFFF0F4F8),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        time,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: time.contains('-') ? 12 : 14,
                          color: isAvailable ? const Color(0xFF1B5E20) : const Color(0xFF0F2646),
                        ),
                      ),
                      const Text(
                        'WIB',
                        style: TextStyle(
                            fontSize: 10, color: Color(0xFF7A93AA), fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),

                // ICON
                CircleAvatar(
                  backgroundColor: isAvailable ? const Color(0xFFE8F5E9) : const Color(0xFFF0F4F8),
                  radius: 20,
                  child: Icon(
                    isAvailable ? Icons.medical_services_outlined : Icons.pets,
                    color: isAvailable ? const Color(0xFF2E7D32) : color[400],
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),

                // DETAIL KETERANGAN
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAvailable ? 'Jaga Siaga Konsultasi' : petName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: Color(0xFF0F2646),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAvailable ? 'Praktik Mandiri • Siap Melayani' : '$breed • $type',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF7A93AA)),
                      ),
                    ],
                  ),
                ),

                // BADGE STATUS
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: isAvailable ? const Color(0xFFE8F5E9) : color.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isAvailable ? const Color(0xFFA5D6A7) : color.shade200,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isAvailable ? const Color(0xFF2E7D32) : color.shade700,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isAvailable ? 'Siaga' : (rawStatus == 'waiting' ? 'Menunggu' : rawStatus),
                        style: TextStyle(
                          color: isAvailable ? const Color(0xFF2E7D32) : color.shade800,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }


}

// ==== MOCKUP 09: NOTIFIKASI DOKTER ====
class DoctorNotificationScreen extends StatefulWidget {
  const DoctorNotificationScreen({super.key});

  @override
  State<DoctorNotificationScreen> createState() => _DoctorNotificationScreenState();
}

class _DoctorNotificationScreenState extends State<DoctorNotificationScreen> {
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
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios, color: Color(0xFF0F2646), size: 20),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text('Notifikasi', style: TextStyle(color: Color(0xFF0F2646), fontWeight: FontWeight.w800)),
          actions: [
            TextButton(
              onPressed: () async {
                await DatabaseHelper.instance.markAllNotificationsAsRead(user.id);
                _refresh();
              },
              child: const Text('Tandai semua dibaca', style: TextStyle(color: Color(0xFF2196F3))),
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
              Tab(text: 'Pasien'),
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

            final patientNotifs = allNotifs.where((n) {
              final t = (n['title']?.toString() ?? '').toLowerCase();
              final m = (n['message']?.toString() ?? '').toLowerCase();
              return t.contains('konsultasi') || t.contains('bersiap') || t.contains('pasien') || m.contains('konsultasi') || m.contains('pasien');
            }).toList();

            final systemNotifs = allNotifs.where((n) {
              final t = (n['title']?.toString() ?? '').toLowerCase();
              final m = (n['message']?.toString() ?? '').toLowerCase();
              return !t.contains('konsultasi') &&
                  !t.contains('bersiap') &&
                  !t.contains('pasien') &&
                  !m.contains('konsultasi') &&
                  !m.contains('pasien');
            }).toList();

            return TabBarView(
              children: [
                _buildNotifList(allNotifs),
                _buildNotifList(patientNotifs),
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
              child: const Icon(Icons.notifications_off_outlined, size: 48, color: Color(0xFF94A3B8)),
            ),
            const SizedBox(height: 16),
            const Text(
              'Belum ada notifikasi',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF334155)),
            ),
            const SizedBox(height: 6),
            const Text(
              'Notifikasi jadwal dan persiapan konsultasi pasien akan muncul di sini.',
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

        final isPrep = title.toLowerCase().contains('bersiap') || title.toLowerCase().contains('persiapan');

        IconData icon = Icons.notifications_none;
        Color iconColor = const Color(0xFF2196F3);
        Color iconBg = const Color(0xFFE3F2FD);

        if (isPrep) {
          icon = Icons.alarm_on;
          iconColor = const Color(0xFFE65100);
          iconBg = const Color(0xFFFFF3E0);
        } else if (title.toLowerCase().contains('pembayaran') || title.toLowerCase().contains('berhasil')) {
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
              Navigator.pushNamed(context, AppRoutes.doctorConsultations);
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
