import 'package:intl/intl.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/routes.dart';
import '../../providers/auth_provider.dart';
import '../../database/database_helper.dart';

// ==== MOCKUP 12: DAFTAR PASIEN ====
class DoctorPatientListScreen extends StatefulWidget {
  const DoctorPatientListScreen({super.key});

  @override
  State<DoctorPatientListScreen> createState() => _DoctorPatientListScreenState();
}

class _DoctorPatientListScreenState extends State<DoctorPatientListScreen> {
  List<Map<String, dynamic>> _patients = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPatients();
  }

  Future<void> _loadPatients() async {
    final user = context.read<AuthProvider>().user;
    if (user != null) {
      final doctor = await DatabaseHelper.instance.getDoctorByUser(user.id);
      if (doctor != null) {
        final patients = await DatabaseHelper.instance.getDoctorPatients(doctor['id'] as int);
        if (mounted) {
          setState(() {
            _patients = patients;
            _isLoading = false;
          });
        }
        return;
      }
    }
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      bottomNavigationBar: NavigationBar(
        selectedIndex: 1,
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
      body: SafeArea(
        child: Column(
          children: [
            // HEADER
            const Padding(
              padding: EdgeInsets.only(top: 24, bottom: 16),
              child: Text('Daftar Pasien',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF0F2646))),
            ),

            // SEARCH & FILTER
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const Color(0xFFE0E5EC)),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: const Row(
                        children: [
                          Icon(Icons.search, color: Color(0xFF7A93AA)),
                          SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                                hintText: 'Cari nama anabul atau pemilik...',
                                hintStyle: TextStyle(
                                    color: Color(0xFF7A93AA), fontSize: 14),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    height: 48,
                    width: 48,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFE0E5EC)),
                    ),
                    child: const Icon(Icons.tune, color: Color(0xFF0F2646)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // TABS
            DefaultTabController(
              length: 3,
              child: Expanded(
                child: Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F4F8),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: TabBar(
                        dividerColor: Colors.transparent,
                        indicator: BoxDecoration(
                            color: Colors.blue,
                            borderRadius: BorderRadius.circular(20)),
                        indicatorSize: TabBarIndicatorSize.tab,
                        labelColor: Colors.white,
                        unselectedLabelColor: const Color(0xFF7A93AA),
                        labelStyle:
                            const TextStyle(fontWeight: FontWeight.bold),
                        tabs: const [
                          Tab(text: 'Semua', height: 36),
                          Tab(text: 'Hari Ini', height: 36),
                          Tab(text: 'Minggu Ini', height: 36),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Expanded(
                      child: _isLoading
                          ? const Center(child: CircularProgressIndicator())
                          : _patients.isEmpty
                              ? const Center(
                                  child: Text('Belum ada pasien', style: TextStyle(color: Color(0xFF7A93AA))),
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.symmetric(horizontal: 24),
                                  itemCount: _patients.length,
                                  itemBuilder: (context, index) {
                                    final p = _patients[index];
                                    final colors = [Colors.blue, Colors.green, Colors.orange];
                                    return _buildPatientItem(
                                      context,
                                      p,
                                      colors[index % colors.length],
                                    );
                                  },
                                ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPatientItem(BuildContext context, Map<String, dynamic> patient, MaterialColor color) {
    final ownerName = patient['owner_name'] as String? ?? 'Pemilik';
    final petName = patient['pet_name'] as String? ?? 'Hewan';
    final breed = patient['pet_breed'] as String? ?? 'Ras';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, AppRoutes.doctorPatientDetail, arguments: patient),
        borderRadius: BorderRadius.circular(12),
        hoverColor: Colors.blue.withOpacity(0.05),
        splashColor: Colors.blue.withOpacity(0.1),
        highlightColor: Colors.blue.withOpacity(0.05),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                backgroundColor: const Color(0xFFF0F4F8),
                radius: 24,
                child: Icon(Icons.pets, color: color[300], size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(petName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: Color(0xFF0F2646))),
                    Text(breed,
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF7A93AA))),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.person_outline, size: 14, color: Color(0xFF7A93AA)),
                        const SizedBox(width: 4),
                        Text(ownerName,
                            style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF7A93AA))),
                      ],
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.chat_bubble_outline, color: Colors.blue, size: 22),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 16),
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.phone_outlined, color: Colors.green, size: 22),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==== MOCKUP 13: DETAIL PASIEN ====
class DoctorPatientDetailScreen extends StatefulWidget {
  final Map<String, dynamic> patient;
  const DoctorPatientDetailScreen({super.key, required this.patient});

  @override
  State<DoctorPatientDetailScreen> createState() => _DoctorPatientDetailScreenState();
}

class _DoctorPatientDetailScreenState extends State<DoctorPatientDetailScreen> {
  Map<String, dynamic>? pet;
  Map<String, dynamic>? owner;
  List<Map<String, dynamic>> vaccinations = [];
  List<Map<String, dynamic>> diseases = [];
  List<Map<String, dynamic>> petLogs = [];
  List<Map<String, Object?>> history = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _loadPatientData();
  }

  Future<void> _loadPatientData() async {
    final petId = (widget.patient['id'] ?? widget.patient['pet_id']) as int;
    final petData = await DatabaseHelper.instance.getPet(petId);
    Map<String, dynamic>? ownerData;
    if (petData != null && petData['owner_id'] != null) {
      final db = await DatabaseHelper.instance.database;
      final ownerRows = await db.query('users', where: 'id = ?', whereArgs: [petData['owner_id']], limit: 1);
      if (ownerRows.isNotEmpty) {
        ownerData = ownerRows.first;
      }
    }
    final vacs = await DatabaseHelper.instance.getVaccinations(petId);
    final diss = await DatabaseHelper.instance.getDiseases(petId);
    final results = await DatabaseHelper.instance.getConsultationsByPetId(petId);
    final logs = await DatabaseHelper.instance.getPetActivityLogs(
      petId: petId,
      petName: petData?['name']?.toString() ?? widget.patient['pet_name']?.toString() ?? widget.patient['name']?.toString(),
      ownerId: petData?['owner_id'] as int?,
    );

    if (mounted) {
      setState(() {
        pet = petData;
        owner = ownerData;
        vaccinations = List<Map<String, dynamic>>.from(vacs);
        diseases = List<Map<String, dynamic>>.from(diss);
        petLogs = logs;
        history = results;
        loading = false;
      });
    }
  }

  String _formatTimestamp(String rawDate) {
    if (rawDate.trim().isEmpty) return 'Tercatat di sistem';
    try {
      final dt = DateTime.parse(rawDate);
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 1) {
        return 'Baru saja';
      } else if (diff.inMinutes < 60) {
        return '${diff.inMinutes} menit lalu';
      } else if (diff.inHours < 24 && dt.day == now.day && dt.month == now.month && dt.year == now.year) {
        return 'Hari ini, ${DateFormat('HH:mm').format(dt)}';
      } else if (diff.inHours < 48 && dt.day == now.subtract(const Duration(days: 1)).day) {
        return 'Kemarin, ${DateFormat('HH:mm').format(dt)}';
      }
      return DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(dt);
    } catch (_) {
      return rawDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios,
                color: Color(0xFF0F2646), size: 20),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text('Detail Pasien',
              style: TextStyle(
                  color: Color(0xFF0F2646), fontWeight: FontWeight.w800)),
          centerTitle: true,
        ),
        body: Column(
          children: [
            const SizedBox(height: 16),
            // HEADER HEWAN
            Builder(
              builder: (context) {
                final petName = pet?['name']?.toString() ?? widget.patient['pet_name']?.toString() ?? widget.patient['name']?.toString() ?? 'Milo';
                final petBreed = pet?['breed']?.toString() ?? widget.patient['pet_breed']?.toString() ?? widget.patient['breed']?.toString() ?? 'Unknown';
                final petSpecies = pet?['species']?.toString() ?? widget.patient['species']?.toString() ?? '';
                final petAge = (pet != null && pet!['age'] != null)
                    ? '${pet!['age']} Tahun'
                    : (widget.patient['age_years'] != null ? '${widget.patient['age_years']} Tahun' : '${widget.patient['age'] ?? 0} Tahun');
                final petPhoto = pet?['photo']?.toString() ?? widget.patient['pet_photo']?.toString() ?? widget.patient['photo']?.toString() ?? '';

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: const Color(0xFFF0F4F8),
                        backgroundImage: (petPhoto.isNotEmpty && (petPhoto.startsWith('http') || File(petPhoto).existsSync()))
                            ? (petPhoto.startsWith('http') ? NetworkImage(petPhoto) : FileImage(File(petPhoto))) as ImageProvider
                            : null,
                        child: (petPhoto.isEmpty || (!petPhoto.startsWith('http') && !File(petPhoto).existsSync()))
                            ? const Icon(Icons.pets, color: Colors.brown, size: 32)
                            : null,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(petName,
                                style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF0F2646))),
                            Text(petSpecies.isNotEmpty ? '$petSpecies • $petBreed' : petBreed,
                                style: const TextStyle(
                                    color: Color(0xFF7A93AA), fontSize: 13)),
                            Text(petAge,
                                style: const TextStyle(
                                    color: Color(0xFF7A93AA), fontSize: 13)),
                          ],
                        ),
                      ),

                ],
              ),
            );
          },
        ),
            const SizedBox(height: 24),

            // TABS
            const TabBar(
              labelColor: Color(0xFF2196F3),
              unselectedLabelColor: Color(0xFF7A93AA),
              indicatorColor: Color(0xFF2196F3),
              indicatorSize: TabBarIndicatorSize.label,
              labelStyle: TextStyle(fontWeight: FontWeight.bold),
              tabs: [
                Tab(text: 'Ringkasan'),
                Tab(text: 'Riwayat Konsultasi'),
                Tab(text: 'Log Perubahan Data'),
              ],
            ),

            // TAB VIEW
            Expanded(
              child: TabBarView(
                children: [
                  _buildRingkasanTab(context),
                  _buildRiwayatTab(context),
                  _buildLogPerubahanTab(context),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildRingkasanTab(BuildContext context) {
    final ownerName = owner?['name']?.toString() ?? widget.patient['owner_name']?.toString() ?? 'Adel Pratama';
    final ownerPhone = owner?['phone']?.toString() ?? widget.patient['owner_phone']?.toString() ?? '08xxxxxxxxx';
    final ownerEmail = owner?['email']?.toString() ?? widget.patient['owner_email']?.toString() ?? 'adel.pratama@email.com';

    final petGender = (pet?['gender'] == 'Cantik' || pet?['gender'] == 'Betina' || widget.patient['gender'] == 'Cantik' || widget.patient['gender'] == 'Betina') ? 'Cantik' : 'Ganteng';
    final petWeight = (pet?['weight'] != null && (pet!['weight'] as num) > 0)
        ? '${pet!['weight']} kg'
        : (widget.patient['weight'] != null ? '${widget.patient['weight']} kg' : '26 kg');
    final petCiri = (pet?['warna_ciri'] != null && pet!['warna_ciri'].toString().trim().isNotEmpty)
        ? pet!['warna_ciri'].toString().trim()
        : (widget.patient['warna_ciri'] != null && widget.patient['warna_ciri'].toString().trim().isNotEmpty
            ? widget.patient['warna_ciri'].toString().trim()
            : '-');
    final petSteril = (pet?['status_steril'] != null && pet!['status_steril'].toString().trim().isNotEmpty)
        ? (pet!['status_steril'] == 'Sudah Steril' || pet!['status_steril'] == 'Ya' ? 'Ya' : 'Belum')
        : (widget.patient['status_steril'] != null ? (widget.patient['status_steril'] == 'Sudah Steril' || widget.patient['status_steril'] == 'Ya' ? 'Ya' : 'Belum') : 'Ya');
    final petAlergi = (pet?['alergi'] != null && pet!['alergi'].toString().trim().isNotEmpty)
        ? pet!['alergi'].toString().trim()
        : (widget.patient['alergi'] != null && widget.patient['alergi'].toString().trim().isNotEmpty
            ? widget.patient['alergi'].toString().trim()
            : 'Tidak ada');

    String lastComplaint = 'Sering garuk-garuk dan bulu rontok\ndi beberapa bagian.';
    String lastComplaintDate = '20 Mei 2025 • 09:00 WIB';

    if (history.isNotEmpty) {
      final latest = history.first;
      final rawComplaint = latest['complaint']?.toString();
      if (rawComplaint != null && rawComplaint.trim().isNotEmpty) {
        lastComplaint = DatabaseHelper.formatComplaintText(complaint: rawComplaint);
      }
      if (latest['schedule_date'] != null) {
        lastComplaintDate = "${_formatDate(latest['schedule_date'] as String?)} • ${latest['schedule_time'] ?? ''}";
      } else if (latest['created_at'] != null) {
        lastComplaintDate = _formatDate(latest['created_at']?.toString());
      }
    }

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('Informasi Pemilik',
            style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: Color(0xFF0F2646))),
        const SizedBox(height: 16),
        _buildInfoRow(Icons.person_outline, ownerName),
        const SizedBox(height: 12),
        _buildInfoRow(Icons.phone_outlined, ownerPhone),
        const SizedBox(height: 12),
        _buildInfoRow(Icons.email_outlined, ownerEmail),
        const SizedBox(height: 32),
        const Text('Informasi Hewan',
            style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: Color(0xFF0F2646))),
        const SizedBox(height: 16),
        _buildInfoGridRow('Jenis Kelamin', petGender),
        const Divider(height: 24, color: Color(0xFFE0E5EC)),
        _buildInfoGridRow('Berat', petWeight),
        const Divider(height: 24, color: Color(0xFFE0E5EC)),
        _buildInfoGridRow('Ciri-ciri', petCiri),
        const Divider(height: 24, color: Color(0xFFE0E5EC)),
        _buildInfoGridRow('Steril', petSteril),
        const Divider(height: 24, color: Color(0xFFE0E5EC)),
        _buildInfoGridRow(
          'Alergi',
          petAlergi,
          customValue: (petAlergi.isNotEmpty && petAlergi != '-' && petAlergi.toLowerCase() != 'tidak ada')
              ? Text(
                  petAlergi,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: Color(0xFFD32F2F),
                    fontWeight: FontWeight.bold,
                  ),
                )
              : null,
        ),
        const Divider(height: 24, color: Color(0xFFE0E5EC)),
        _buildInfoGridRow(
          'Riwayat Vaksin',
          vaccinations.isEmpty ? 'Belum ada' : '',
          customValue: vaccinations.isNotEmpty
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: vaccinations.map((v) {
                    final name = v['name']?.toString() ?? '-';
                    final date = v['date']?.toString() ?? '';
                    final brand = v['brand']?.toString() ?? '';
                    final subtitle = [
                      if (date.isNotEmpty) date,
                      if (brand.isNotEmpty) brand,
                    ].join(' • ');
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        subtitle.isNotEmpty ? '$name ($subtitle)' : name,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          color: Color(0xFF0F2646),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    );
                  }).toList(),
                )
              : null,
        ),
        const Divider(height: 24, color: Color(0xFFE0E5EC)),
        _buildInfoGridRow(
          'Riwayat Penyakit',
          diseases.isEmpty ? 'Tidak ada' : '',
          customValue: diseases.isNotEmpty
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: diseases.map((d) {
                    final name = d['name']?.toString() ?? '-';
                    final date = d['date']?.toString() ?? '';
                    final status = d['status']?.toString() ?? '';
                    final subtitle = [
                      if (date.isNotEmpty) date,
                      if (status.isNotEmpty) status,
                    ].join(' • ');
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        subtitle.isNotEmpty ? '$name ($subtitle)' : name,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          color: Color(0xFF0F2646),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    );
                  }).toList(),
                )
              : null,
        ),
        const SizedBox(height: 32),
        const Text('Keluhan Terakhir',
            style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: Color(0xFF0F2646))),
        const SizedBox(height: 12),
        Text(lastComplaint,
            style: const TextStyle(color: Color(0xFF556982), height: 1.5)),
        const SizedBox(height: 16),
        Text(lastComplaintDate,
            style: const TextStyle(fontSize: 12, color: Color(0xFF7A93AA))),
        const SizedBox(height: 28),

        // KARTU LOG PERUBAHAN DATA ANABUL
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F7FC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFC0E0F6)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  color: Color(0xFFD3EBF8),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.history_edu_outlined,
                    color: Color(0xFF45A5C7), size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Log Riwayat Perubahan Data',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Color(0xFF0F2646)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      petLogs.isEmpty
                          ? 'Belum ada riwayat perubahan data.'
                          : '${petLogs.length} riwayat perubahan data tercatat oleh pemilik.',
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF7A93AA)),
                    ),
                  ],
                ),
              ),
              Builder(
                builder: (ctx) => TextButton(
                  onPressed: () {
                    DefaultTabController.maybeOf(ctx)?.animateTo(2);
                  },
                  child: const Text('Lihat Log >',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF45A5C7))),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF7A93AA), size: 20),
        const SizedBox(width: 12),
        Text(text,
            style: const TextStyle(
                color: Color(0xFF0F2646), fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _buildInfoGridRow(String label, String value, {Widget? customValue}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFF7A93AA))),
        const SizedBox(width: 16),
        Flexible(
          child: customValue ??
              Text(value,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      color: Color(0xFF0F2646), fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _buildRiwayatTab(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (history.isEmpty) {
      return const Center(child: Text('Belum ada riwayat medis.', style: TextStyle(color: Color(0xFF7A93AA))));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: history.length,
      itemBuilder: (context, index) {
        final item = history[index];
        final date = item['schedule_date'] != null ? "${_formatDate(item['schedule_date'] as String?)} • ${item['schedule_time'] ?? ''}" : _formatDate(item['created_at']?.toString());
        final isControl = item['is_control'] == 1;
        final type = isControl ? 'Kontrol' : (item['method'] == 'Chat' ? 'Konsultasi Chat' : 'Konsultasi ${item['method']}');
        
        return _buildTimelineItem(
          context,
          id: item['id'] as int? ?? 0,
          date: date,
          type: type,
          keluhan: DatabaseHelper.formatComplaintText(
            complaint: item['complaint'],
            mainComplaints: item['main_complaints'],
            isControl: isControl,
          ),
          diagnosis: item['diagnosis']?.toString(),
          terapi: item['prescription']?.toString(),
          saran: item['advice']?.toString(),
          isLast: index == history.length - 1,
        );
      },
    );
  }

  Widget _buildTimelineItem(BuildContext context, {
    required int id,
    required String date,
    required String type,
    String? keluhan,
    String? diagnosis,
    String? terapi,
    String? saran,
    String? vaksin,
    String? dokter,
    required bool isLast,
  }) {
    return InkWell(
      onTap: () {
        Navigator.pushNamed(context, AppRoutes.consultationResult, arguments: {
          'id': id,
          'doctor_name': dokter ?? 'Dokter Anda',
          'doctor_specialist': 'Klinik Hewan',
        });
      },
      child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF2196F3), width: 4),
                  color: Colors.white,
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: const Color(0xFFE0E5EC),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(date, style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(type, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646), fontSize: 14)),
                  const SizedBox(height: 8),
                  if (keluhan != null) _buildDetailRow('Keluhan', keluhan),
                  if (diagnosis != null) _buildDetailRow('Diagnosis', diagnosis),
                  if (terapi != null) _buildDetailRow('Terapi', terapi),
                  if (saran != null) _buildDetailRow('Saran', saran),
                  if (vaksin != null) _buildDetailRow('Vaksin', vaksin),
                  if (dokter != null) _buildDetailRow('Dokter', dokter),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 70,
            child: Text(label, style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 12)),
          ),
          const Text(': ', style: TextStyle(color: Color(0xFF7A93AA), fontSize: 12)),
          Expanded(
            child: Text(value, style: const TextStyle(color: Color(0xFF0F2646), fontSize: 12)),
          ),
        ],
      ),
    );
  }



  Widget _buildLogPerubahanTab(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (petLogs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: Color(0xFFF0F7FC),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.history_edu_outlined,
                    size: 44, color: Color(0xFF45A5C7)),
              ),
              const SizedBox(height: 20),
              const Text(
                'Belum Ada Riwayat Perubahan',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Color(0xFF0F2646)),
              ),
              const SizedBox(height: 8),
              const Text(
                'Belum ada riwayat perubahan data profil, berat, alergi, atau vaksin yang tercatat untuk anabul ini.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13, color: Color(0xFF7A93AA), height: 1.4),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: petLogs.length,
      itemBuilder: (context, index) {
        final log = petLogs[index];
        final actionType = log['action_type']?.toString() ?? 'update';
        final title = log['title']?.toString() ?? 'Perubahan Data';
        final description = log['description']?.toString() ?? '';
        final createdAt = _formatTimestamp(log['created_at']?.toString() ?? '');
        final changes = (log['changes'] as List?)?.cast<Map<String, String>>() ?? [];

        Color actionColor = const Color(0xFF2196F3);
        String actionLabel = 'Diperbarui';
        if (actionType == 'create') {
          actionColor = const Color(0xFF10B981);
          actionLabel = 'Ditambahkan';
        } else if (actionType == 'delete') {
          actionColor = const Color(0xFFEF4444);
          actionLabel = 'Dihapus';
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE5E9F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: actionColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      actionLabel,
                      style: TextStyle(
                        color: actionColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                  Text(
                    createdAt,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF7A93AA),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F2646),
                ),
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF556982),
                    height: 1.35,
                  ),
                ),
              ],
              if (changes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: changes.map((ch) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              '${ch['field']}: ',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F2646),
                              ),
                            ),
                            if (ch['old'] != null && ch['old'] != '-' && ch['old']!.isNotEmpty) ...[
                              Text(
                                ch['old']!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF7A93AA),
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(Icons.arrow_forward, size: 12, color: Color(0xFF7A93AA)),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: Text(
                                ch['new'] ?? '-',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: actionColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ==== MOCKUP 14: RIWAYAT MEDIS ====
class DoctorMedicalHistoryScreen extends StatefulWidget {
  final Map<String, dynamic>? args;
  const DoctorMedicalHistoryScreen({super.key, this.args});

  @override
  State<DoctorMedicalHistoryScreen> createState() =>
      _DoctorMedicalHistoryScreenState();
}

class _DoctorMedicalHistoryScreenState
    extends State<DoctorMedicalHistoryScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _historyItems = [];
  String _petName = 'Hewan';
  String _petSubtitle = '';

  @override
  void initState() {
    super.initState();
    _loadMedicalHistory();
  }

  Future<void> _loadMedicalHistory() async {
    setState(() => _isLoading = true);
    try {
      final args = widget.args ?? {};
      int? petId = int.tryParse(args['pet_id']?.toString() ?? '');
      String? petName = args['pet_name']?.toString();

      // Jika pet_id belum ada di args, ambil dari consultation_id
      if (petId == null) {
        final cidRaw = args['consultation_id'] ?? args['id'];
        final cid = int.tryParse(cidRaw?.toString() ?? '');
        if (cid != null) {
          final cons = await DatabaseHelper.instance.getConsultationById(cid);
          if (cons != null) {
            petId = int.tryParse(cons['pet_id']?.toString() ?? '');
            petName ??= cons['pet_name']?.toString();
          }
        }
      }

      // Ambil detail hewan jika ada
      if (petId != null) {
        final petData = await DatabaseHelper.instance.getPet(petId);
        if (petData != null) {
          petName = petData['name']?.toString() ?? petName;
          final species = petData['species']?.toString() ?? '';
          final breed = petData['breed']?.toString() ?? '';
          if (species.isNotEmpty && breed.isNotEmpty) {
            _petSubtitle = '$species • $breed';
          } else {
            _petSubtitle = species.isNotEmpty ? species : breed;
          }
        }

        final items =
            await DatabaseHelper.instance.getPetFullMedicalHistory(petId);
        if (mounted) {
          setState(() {
            _petName = petName ?? 'Hewan';
            _historyItems = items;
            _isLoading = false;
          });
        }
        return;
      }

      if (mounted) {
        setState(() {
          _historyItems = [];
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatTimelineDate(String? raw, [String? timeStr]) {
    if (raw == null || raw.trim().isEmpty) return '-';
    final trimmed = raw.trim();
    if (trimmed.contains('WIB') || RegExp(r'[a-zA-Z]{3}').hasMatch(trimmed)) {
      if (timeStr != null &&
          timeStr.isNotEmpty &&
          !trimmed.contains('•') &&
          !trimmed.contains(timeStr)) {
        return '$trimmed • $timeStr WIB';
      }
      return trimmed;
    }
    final dt = DateTime.tryParse(trimmed);
    if (dt != null) {
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
        'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
      ];
      final day = dt.day.toString().padLeft(2, '0');
      final month = months[dt.month - 1];
      final year = dt.year;
      if (timeStr != null && timeStr.isNotEmpty) {
        return '$day $month $year • $timeStr WIB';
      } else if (dt.hour != 0 || dt.minute != 0) {
        final h = dt.hour.toString().padLeft(2, '0');
        final m = dt.minute.toString().padLeft(2, '0');
        return '$day $month $year • $h:$m WIB';
      }
      return '$day $month $year';
    }
    final parts = trimmed.split('-');
    if (parts.length == 3) {
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
        'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
      ];
      if (parts[0].length == 4) {
        final y = parts[0];
        final mIdx = int.tryParse(parts[1]) ?? 1;
        final d = parts[2];
        final mStr = (mIdx >= 1 && mIdx <= 12) ? months[mIdx - 1] : parts[1];
        if (timeStr != null && timeStr.isNotEmpty) {
          return '$d $mStr $y • $timeStr WIB';
        }
        return '$d $mStr $y';
      } else if (parts[2].length == 4) {
        final d = parts[0];
        final mIdx = int.tryParse(parts[1]) ?? 1;
        final y = parts[2];
        final mStr = (mIdx >= 1 && mIdx <= 12) ? months[mIdx - 1] : parts[1];
        if (timeStr != null && timeStr.isNotEmpty) {
          return '$d $mStr $y • $timeStr WIB';
        }
        return '$d $mStr $y';
      }
    }
    return trimmed;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios,
              color: Color(0xFF0F2646), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          children: [
            const Text('Riwayat Medis',
                style: TextStyle(
                    color: Color(0xFF0F2646),
                    fontWeight: FontWeight.w800,
                    fontSize: 16)),
            if (_petName.isNotEmpty && _petName != 'Hewan')
              Text(
                _petSubtitle.isNotEmpty
                    ? '$_petName • $_petSubtitle'
                    : _petName,
                style: const TextStyle(
                    color: Color(0xFF7A93AA),
                    fontSize: 11,
                    fontWeight: FontWeight.normal),
              ),
          ],
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _historyItems.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: const BoxDecoration(
                            color: Color(0xFFF0F4F8),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.history_outlined,
                              size: 48, color: Color(0xFF7A93AA)),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Belum Ada Riwayat Medis',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F2646),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Belum ada riwayat konsultasi selesai, rekam medis, atau vaksinasi untuk $_petName.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF7A93AA),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(24),
                  itemCount: _historyItems.length,
                  itemBuilder: (context, index) {
                    final item = _historyItems[index];
                    final dateStr = _formatTimelineDate(
                        item['date']?.toString(), item['time']?.toString());
                    return _buildTimelineItem(
                      context,
                      id: item['id'] as int? ?? 0,
                      date: dateStr,
                      type: item['type']?.toString() ?? 'Konsultasi Online',
                      keluhan: item['keluhan']?.toString(),
                      diagnosis: item['diagnosis']?.toString(),
                      terapi: item['terapi']?.toString(),
                      saran: item['saran']?.toString(),
                      vaksin: item['vaksin']?.toString(),
                      dokter: item['dokter']?.toString(),
                      isLast: index == _historyItems.length - 1,
                    );
                  },
                ),
    );
  }

  Widget _buildTimelineItem(BuildContext context, {
    int id = 0,
    required String date,
    required String type,
    String? keluhan,
    String? diagnosis,
    String? terapi,
    String? saran,
    String? vaksin,
    String? dokter,
    required bool isLast,
  }) {
    final canOpenResult =
        id > 0 && (type.contains('Konsultasi') || type == 'Kontrol');
    return InkWell(
      onTap: canOpenResult
          ? () {
              Navigator.pushNamed(context, AppRoutes.consultationResult,
                  arguments: {
                    'id': id,
                    'doctor_name': dokter ?? 'Dokter Anda',
                    'doctor_specialist': 'Klinik Hewan',
                  });
            }
          : null,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Timeline indicator
            Column(
              children: [
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: const Color(0xFF2196F3), width: 4),
                    color: Colors.white,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: const Color(0xFFE0E5EC),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 16),
            // Content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(date,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: Color(0xFF0F2646))),
                    const SizedBox(height: 4),
                    Text(type,
                        style: const TextStyle(
                            fontSize: 13, color: Color(0xFF7A93AA))),
                    const SizedBox(height: 12),
                    if (keluhan != null && keluhan.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('Keluhan: $keluhan',
                            style: const TextStyle(
                                color: Color(0xFF556982), fontSize: 13)),
                      ),
                    if (saran != null && saran.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                            type == 'Kontrol'
                                ? 'Kondisi: ${keluhan ?? 'Membaik'}\nSaran: $saran'
                                : 'Saran: $saran',
                            style: const TextStyle(
                                color: Color(0xFF556982), fontSize: 13)),
                      ),
                    if (diagnosis != null && diagnosis.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('Diagnosis: $diagnosis',
                            style: const TextStyle(
                                color: Color(0xFF556982), fontSize: 13)),
                      ),
                    if (terapi != null && terapi.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('Terapi: $terapi',
                            style: const TextStyle(
                                color: Color(0xFF556982), fontSize: 13)),
                      ),
                    if (vaksin != null && vaksin.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('Vaksin: $vaksin',
                            style: const TextStyle(
                                color: Color(0xFF556982), fontSize: 13)),
                      ),
                    if (dokter != null && dokter.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('Dokter: $dokter',
                            style: const TextStyle(
                                color: Color(0xFF556982), fontSize: 13)),
                      ),
                  ],
                ),
              ),
            ),
            if (canOpenResult)
              const Icon(Icons.chevron_right, color: Color(0xFFE0E5EC)),
          ],
        ),
      ),
    );
  }
}

String _formatDate(String? raw) {
  if (raw == null || raw.isEmpty) return '-';
  try {
    final parts = raw.split(' ')[0].split('-');
    if (parts.length == 3) {
      if (parts[0].length == 4) {
        return '${parts[2]}-${parts[1]}-${parts[0]}';
      }
    }
  } catch (_) {}
  return raw;
}
