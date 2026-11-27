import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../app/routes.dart';
import '../../../core/widgets/role_scaffolds.dart';
import '../../../database/database_helper.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/consultation_provider.dart';
import '../../../providers/pet_provider.dart';
import 'owner_prescription_list_screen.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});
  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final id = context.read<AuthProvider>().user!.id;
      context.read<PetProvider>().load(id);
      context.read<ConsultationProvider>().loadOwner(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user!;
    final pets = context.watch<PetProvider>().pets;
    final consults = context.watch<ConsultationProvider>().items;

    return OwnerScaffold(
      title: '',
      index: 0,
      body: RefreshIndicator(
        onRefresh: () async {
          await context.read<PetProvider>().load(user.id);
          await context.read<ConsultationProvider>().loadOwner(user.id);
        },
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
            children: [
              // HEADER
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () =>
                          Navigator.pushNamed(context, AppRoutes.ownerProfileDetail),
                      child: Row(
                        children: [
                          user.photo.isNotEmpty &&
                                  (user.photo.startsWith('http') ||
                                      File(user.photo).existsSync())
                              ? CircleAvatar(
                                  radius: 24,
                                  backgroundImage: user.photo.startsWith('http')
                                      ? NetworkImage(user.photo)
                                          as ImageProvider
                                      : FileImage(File(user.photo)),
                                  onBackgroundImageError: (e, s) {},
                                )
                              : const CircleAvatar(
                                  radius: 24,
                                  backgroundColor: Color(0xFFE0E5EC),
                                  child: Icon(Icons.person,
                                      color: Color(0xFFB0C4D9), size: 32),
                                ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Halo, ${user.name.split(' ').first}!',
                                    style: GoogleFonts.chewy(
                                        fontSize: 24,
                                        letterSpacing: 0.5,
                                        color: const Color(0xFF0F2646))),
                                const SizedBox(height: 4),
                                const Text('Semoga hari ini menyenangkan',
                                    style: TextStyle(
                                        color: Color(0xFF7A93AA), fontSize: 12)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  FutureBuilder<int>(
                    future: DatabaseHelper.instance.getUnreadNotificationCount(user.id),
                    builder: (context, snapshot) {
                      final unreadCount = snapshot.data ?? 0;
                      return InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () async {
                          await Navigator.pushNamed(context, AppRoutes.ownerNotifications);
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
              const SizedBox(height: 32),

              // HEWAN KESAYANGAN
              _buildSectionHeader('Anabul Kesayangan',
                  () => Navigator.pushNamed(context, AppRoutes.ownerPets)),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  children: [
                    ...pets.map((pet) => _buildPetCard(pet)).toList(),
                    _buildAddPetCard(context),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // MENU KONSULTASI
              _buildSectionHeader('Menu Konsultasi', () {}),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildMenuIcon(Icons.chat, const Color(0xFFE8F5E9),
                      const Color(0xFF4CAF50), 'Konsultasi\nMedis',
                      onTap: () => Navigator.pushNamed(
                          context, AppRoutes.consultationWizard)),
                  _buildMenuIcon(Icons.medical_services, const Color(0xFFE0F7FA),
                      const Color(0xFF00ACC1), 'Resep\nObat',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const OwnerPrescriptionListScreen(),
                          ),
                        );
                      }),
                ],
              ),

              const SizedBox(height: 32),

              // JADWAL KONSULTASI TERDEKAT
              _buildSectionHeader(
                  'Jadwal Konsultasi Terdekat',
                  () => Navigator.pushNamed(
                      context, AppRoutes.ownerConsultations)),
              const SizedBox(height: 16),
              _buildNearestConsultation(consults, context),

              const SizedBox(height: 32),

              // TIPS HARI INI
              _buildTipsCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, VoidCallback onTap) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title,
            style: GoogleFonts.chewy(
                fontSize: 18,
                letterSpacing: 0.5,
                color: const Color(0xFF0F2646))),
        GestureDetector(
          onTap: onTap,
          child: Text('Lihat semua >',
              style: GoogleFonts.chewy(
                  color: const Color(0xFF45A5C7),
                  fontSize: 13,
                  letterSpacing: 0.5)),
        ),
      ],
    );
  }

  Widget _buildPetCard(Map<String, dynamic> pet) {
    IconData icon = Icons.pets;
    if (pet['species'].toString().toLowerCase().contains('kucing'))
      icon = Icons.catching_pokemon;
    return Container(
      margin: const EdgeInsets.only(right: 12),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          width: 100,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE0E5EC)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              Navigator.pushNamed(context, AppRoutes.petInfo, arguments: {
                'pet': pet,
                'tabIndex': 0,
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              child: Column(
                children: [
                  (pet['photo']?.toString() ?? '').isNotEmpty && ((pet['photo'].toString().startsWith('http')) || File(pet['photo'].toString()).existsSync())
                      ? CircleAvatar(
                          radius: 28,
                          backgroundImage: pet['photo'].toString().startsWith('http')
                              ? NetworkImage(pet['photo'].toString()) as ImageProvider
                              : FileImage(File(pet['photo'].toString())),
                          onBackgroundImageError: (e, s) {},
                        )
                      : CircleAvatar(
                          radius: 28,
                          backgroundColor: const Color(0xFFFFF0D4),
                          child: Icon(icon, color: const Color(0xFFFFA000), size: 32),
                        ),
                  const SizedBox(height: 12),
                  Text(pet['name'],
                      style: GoogleFonts.chewy(
                          fontSize: 16,
                          letterSpacing: 0.5,
                          color: const Color(0xFF0F2646)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(pet['breed'].toString().isEmpty ? pet['species'] : pet['breed'],
                      style: const TextStyle(fontSize: 10, color: Color(0xFF7A93AA)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text('${pet['age']} Tahun',
                      style: const TextStyle(fontSize: 10, color: Color(0xFFB0C4D9))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAddPetCard(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 12),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          width: 100,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF45A5C7)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final ownerId = context.read<AuthProvider>().user!.id;
              await Navigator.pushNamed(context, AppRoutes.petAdd);
              if (mounted) context.read<PetProvider>().load(ownerId);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              child: Column(
                children: [
                  const CircleAvatar(
                    radius: 28,
                    backgroundColor: Color(0xFFE6F4F8),
                    child: Icon(Icons.pets, color: Color(0xFF45A5C7), size: 24),
                  ),
                  const SizedBox(height: 12),
                  Text('Tambah\nAnabul',
                      style: GoogleFonts.chewy(
                          color: const Color(0xFF0F2646),
                          fontSize: 13,
                          letterSpacing: 0.5),
                      textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMenuIcon(
      IconData icon, Color bgColor, Color iconColor, String label,
      {VoidCallback? onTap}) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: bgColor,
                  child: Icon(icon, color: iconColor, size: 24),
                ),
                const SizedBox(height: 8),
                Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F2646))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNearestConsultation(
      List<dynamic> consults, BuildContext context) {
    // Ambil konsultasi aktif yang belum selesai atau dibatalkan
    final activeConsults = consults.where((c) {
      final status = c['status']?.toString().toLowerCase() ?? '';
      return status != 'cancelled' &&
          status != 'finished' &&
          status != 'refunded' &&
          !DatabaseHelper.isUnpaidConsultationExpired(c) &&
          !DatabaseHelper.isPaidConsultationExpired(c);
    }).toList();

    if (activeConsults.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE0E5EC)),
        ),
        child: const Text('Belum ada jadwal konsultasi terdekat.',
            style: TextStyle(color: Color(0xFF7A93AA))),
      );
    }

    final consult = activeConsults.first;
    final canEnter = DatabaseHelper.canEnterConsultation(consult);
    final now = DateTime.now();
    final todayStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final scheduleDate = (consult['schedule_date'] as String?)?.trim() ?? '';
    final isToday = scheduleDate.isEmpty || scheduleDate == todayStr;

    void handleConsultationClick() {
      if (DatabaseHelper.canEnterConsultation(consult)) {
        // Jika sudah masuk jadwal konsultasi -> arahkan ke chat konsultasi
        Navigator.pushNamed(context, AppRoutes.chat, arguments: consult);
      } else {
        // Apabila belum pada jadwalnya -> arahkan ke halaman konsultasi
        Navigator.pushNamed(context, AppRoutes.ownerConsultations, arguments: {
          'notice':
              'Belum waktunya konsultasi. Sesi dibuka 5 menit sebelum jadwal (${consult['schedule_time'] ?? '-'}).',
        });
      }
    }

    Widget cardWidget = Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE0E5EC)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: handleConsultationClick,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 24,
                  backgroundColor: Color(0xFFE6F4F8),
                  child: Icon(Icons.person, color: Color(0xFF45A5C7), size: 32),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              consult['doctor_name'] ?? 'Dokter',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: Color(0xFF0F2646)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5E9),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              consult['method']?.toString() ?? 'Chat',
                              style: const TextStyle(
                                  color: Color(0xFF4CAF50),
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(consult['specialist'] ?? 'Dokter Hewan Umum',
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF7A93AA))),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.circle, size: 6, color: Colors.red),
                          const SizedBox(width: 6),
                          Text(_formatDate(consult['schedule_date'] as String?),
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F2646))),
                          const SizedBox(width: 12),
                          const Icon(Icons.circle, size: 6, color: Color(0xFF45A5C7)),
                          const SizedBox(width: 6),
                          Text(consult['schedule_time'] ?? '-',
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F2646))),
                          const Spacer(),
                          OutlinedButton(
                            onPressed: handleConsultationClick,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              minimumSize: const Size(0, 32),
                              side: BorderSide(
                                  color: canEnter
                                      ? const Color(0xFF45A5C7)
                                      : const Color(0xFF7A93AA)),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            child: Text(
                              canEnter ? 'Chat' : 'Belum Waktunya',
                              style: TextStyle(
                                  color: canEnter
                                      ? const Color(0xFF45A5C7)
                                      : const Color(0xFF7A93AA),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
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

    if (isToday) {
      return Column(
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFDBA74)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF97316),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.alarm_on, color: Colors.white, size: 16),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Segera Bersiap-siap untuk Konsultasi! 🐾',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF9A3412),
                        ),
                      ),
                      Text(
                        canEnter
                            ? 'Ruang konsultasi telah dibuka. Silakan masuk sekarang.'
                            : 'Jadwal hari ini pukul ${consult['schedule_time'] ?? '-'}. Mohon siapkan anabul Anda.',
                        style: const TextStyle(fontSize: 11, color: Color(0xFFC2410C)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          cardWidget,
        ],
      );
    }

    return cardWidget;
  }

  Widget _buildTipsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F9FA),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tips Hari Ini',
                    style: TextStyle(
                        color: Color(0xFF45A5C7),
                        fontWeight: FontWeight.bold,
                        fontSize: 12)),
                SizedBox(height: 8),
                Text(
                    'Pastikan anabulmu minum cukup air setelah aktivitas dan cuaca panas.',
                    style: TextStyle(
                        color: Color(0xFF0F2646),
                        fontSize: 14,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Color(0xFFFDE4B5),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.pets, color: Color(0xFF45A5C7), size: 32),
          ),
        ],
      ),
    );
  }
}

String _formatDate(String? raw) {
  if (raw == null || raw.isEmpty) return '-';
  try {
    final parts = raw.split(' ')[0].split('-');
    if (parts.length == 3) {
      if (parts[0].length == 4) { // yyyy-mm-dd
        return '${parts[2]}-${parts[1]}-${parts[0]}';
      }
    }
  } catch (_) {}
  return raw;
}
