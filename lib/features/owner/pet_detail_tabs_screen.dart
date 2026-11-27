import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../app/routes.dart';
import '../../../database/database_helper.dart';
import 'screens/owner_prescription_detail_screen.dart';

import 'package:provider/provider.dart';
import '../../../providers/pet_provider.dart';

class PetDetailTabsScreen extends StatefulWidget {
  const PetDetailTabsScreen(
      {super.key, required this.pet, this.initialTabIndex = 0});
  final Map<String, Object?> pet;
  final int initialTabIndex;

  @override
  State<PetDetailTabsScreen> createState() => _PetDetailTabsScreenState();
}

class _PetDetailTabsScreenState extends State<PetDetailTabsScreen> {
  late Map<String, Object?> pet;
  List<Map<String, dynamic>> _consultationHistory = [];
  bool _loadingConsultations = true;
  String _selectedStatusFilter = 'Semua';

  @override
  void initState() {
    super.initState();
    pet = widget.pet;
    // Load vaccinations, diseases and consultations when screen opens
    Future.microtask(() {
      if (!mounted) return;
      final petId = pet['id'] as int;
      context.read<PetProvider>().loadDetails(petId);
      _loadConsultationHistory(petId);
    });
  }

  Future<void> _loadConsultationHistory(int petId) async {
    setState(() => _loadingConsultations = true);
    try {
      final history = await DatabaseHelper.instance.getPetConsultations(petId);
      if (mounted) {
        setState(() {
          _consultationHistory = history;
          _loadingConsultations = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loadingConsultations = false);
      }
    }
  }

  String _formatAge(Map<String, Object?> p) {
    final tgl = p['tanggal_lahir']?.toString() ?? '';
    if (tgl.isNotEmpty) {
      try {
        final parts = tgl.split('-');
        if (parts.length == 3) {
          final birthDateTime = DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
          final now = DateTime.now();
          if (birthDateTime.isAfter(now)) return '0 tahun 0 bulan 0 hari';

          int years = now.year - birthDateTime.year;
          int months = now.month - birthDateTime.month;
          int days = now.day - birthDateTime.day;

          if (days < 0) {
            final prevMonthLastDay = DateTime(now.year, now.month, 0).day;
            days += prevMonthLastDay;
            months--;
          }
          if (months < 0) {
            months += 12;
            years--;
          }

          return '$years tahun $months bulan $days hari';
        }
      } catch (e) {
        // fallback
      }
    }
    final rawAge = p['age']?.toString() ?? '0';
    return '$rawAge tahun 0 bulan 0 hari';
  }

  Future<void> _editPet() async {
    await Navigator.pushNamed(context, AppRoutes.petEdit, arguments: pet);
    if (!mounted) return;
    
    final petId = pet['id'] as int;
    final petProvider = context.read<PetProvider>();
    await petProvider.load(pet['owner_id'] as int); // reload pets list
    await petProvider.loadDetails(petId); // reload vaccinations/diseases
    await _loadConsultationHistory(petId);
    
    try {
      final updatedPet = petProvider.pets.firstWhere((p) => p['id'] == pet['id']);
      setState(() {
        pet = updatedPet;
      });
    } catch (e) {
      // Pet might have been deleted, ignore or handle
    }
  }

  String _resolveStatus(Map<String, dynamic> c) {
    final rawStatus = c['status']?.toString().toLowerCase() ?? 'waiting';
    final isExpiredUnpaid = DatabaseHelper.isUnpaidConsultationExpired(c);
    final isExpiredPaid = DatabaseHelper.isPaidConsultationExpired(c);
    if (isExpiredUnpaid) return 'cancelled';
    if (isExpiredPaid) return 'finished';
    return rawStatus;
  }

  String _formatConsultationDate(dynamic rawDate, dynamic timeStr) {
    if (rawDate == null || rawDate.toString().trim().isEmpty) return '-';
    final trimmed = rawDate.toString().trim();
    String datePart = trimmed;
    final dt = DateTime.tryParse(trimmed);
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
    ];
    if (dt != null) {
      datePart = '${dt.day} ${months[dt.month - 1]} ${dt.year}';
    } else {
      final parts = trimmed.split('-');
      if (parts.length == 3) {
        if (parts[0].length == 4) {
          final mIdx = int.tryParse(parts[1]) ?? 1;
          final mStr = (mIdx >= 1 && mIdx <= 12) ? months[mIdx - 1] : parts[1];
          datePart = '${parts[2]} $mStr ${parts[0]}';
        } else if (parts[2].length == 4) {
          final mIdx = int.tryParse(parts[1]) ?? 1;
          final mStr = (mIdx >= 1 && mIdx <= 12) ? months[mIdx - 1] : parts[1];
          datePart = '${parts[0]} $mStr ${parts[2]}';
        }
      }
    }

    final time = (timeStr != null && timeStr.toString().trim().isNotEmpty && timeStr.toString().trim() != '-')
        ? timeStr.toString().trim()
        : '';
    if (time.isNotEmpty) {
      final formattedTime = time.toUpperCase().contains('WIB') ? time : '$time WIB';
      return '$datePart • $formattedTime';
    }
    return datePart;
  }

  void _showNotYetTimeDialog(BuildContext context, Map<String, dynamic> c) {
    final time = c['schedule_time']?.toString() ?? '-';
    final date = _formatConsultationDate(c['schedule_date'] ?? c['created_at'], null);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.access_time_rounded, color: Color(0xFFE65100), size: 24),
            SizedBox(width: 8),
            Text('Belum Waktunya',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Color(0xFF0F2646))),
          ],
        ),
        content: Text(
          'Ruang konsultasi dapat diakses 5 menit sebelum jadwal ($date pukul $time). Mohon bersiap sebelum waktu sesi dimulai.',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mengerti',
                style: TextStyle(
                    color: Color(0xFF45A5C7), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String petPhoto = pet['photo']?.toString() ?? '';
    final rawName = pet['name']?.toString().trim() ?? '';
    final petDisplayName = rawName.isNotEmpty
        ? rawName
        : (pet['breed']?.toString().trim().isNotEmpty == true
            ? pet['breed'].toString().trim()
            : (pet['species']?.toString().trim().isNotEmpty == true
                ? pet['species'].toString().trim()
                : 'Anabul'));

    return DefaultTabController(
      length: 4,
      initialIndex: widget.initialTabIndex,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: Text(
            '🐶 PROFIL ${petDisplayName.toUpperCase()} 🐱',
            style: GoogleFonts.chewy(
              fontWeight: FontWeight.bold,
              fontSize: 22,
              letterSpacing: 0.8,
              color: const Color(0xFF0F2646),
            ),
          ),
          centerTitle: true,
          backgroundColor: Colors.white,
          elevation: 0,
          iconTheme: const IconThemeData(color: Color(0xFF0F2646)),
          actions: [
            TextButton(
              onPressed: _editPet,
              child: Text(
                'Edit',
                style: GoogleFonts.chewy(
                    fontSize: 18, color: const Color(0xFF45A5C7)),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            // Fixed Header Section
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFE6F4F8), width: 2),
                    ),
                    child: petPhoto.isNotEmpty && (petPhoto.startsWith('http') || File(petPhoto).existsSync())
                        ? CircleAvatar(
                            radius: 48,
                            backgroundImage: petPhoto.startsWith('http')
                                ? NetworkImage(petPhoto) as ImageProvider
                                : FileImage(File(petPhoto)),
                            onBackgroundImageError: (e, s) {},
                          )
                        : CircleAvatar(
                            radius: 48,
                            backgroundColor: const Color(0xFFE8E2D6),
                            child: Icon(
                                pet['species'] == 'Anjing'
                                    ? Icons.pets
                                    : Icons.catching_pokemon,
                                color: Colors.white,
                                size: 48),
                          ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          petDisplayName,
                          style: GoogleFonts.chewy(
                              fontSize: 26,
                              letterSpacing: 0.5,
                              color: const Color(0xFF0F2646)),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          pet['breed'].toString().isEmpty
                              ? '${pet['species']}'
                              : '${pet['breed']}',
                          style: GoogleFonts.chewy(
                              fontSize: 16, color: const Color(0xFF7A93AA)),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${('${pet['gender']}' == 'Betina' || '${pet['gender']}' == 'Cantik') ? 'Cantik' : 'Ganteng'} • ${_formatAge(pet)}',
                          style: GoogleFonts.chewy(
                              fontSize: 14, color: const Color(0xFFB0C4D9)),
                        ),
                      ],
                    ),
                  )
                ],
              ),
            ),
            
            const SizedBox(height: 16),

            // TabBar
            TabBar(
              labelColor: const Color(0xFF0F2646),
              unselectedLabelColor: const Color(0xFFB0C4D9),
              indicatorColor: const Color(0xFF45A5C7),
              indicatorWeight: 3,
              labelStyle: GoogleFonts.chewy(fontSize: 16, letterSpacing: 0.5),
              unselectedLabelStyle: GoogleFonts.chewy(fontSize: 16, letterSpacing: 0.5),
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              tabs: const [
                Tab(text: 'Pawcare ID'),
                Tab(text: 'Fisik'),
                Tab(text: 'Petfolio'),
                Tab(text: 'Rekam Medis'),
              ],
            ),
            
            // Tab Content
            Expanded(
              child: TabBarView(
                children: [
                  _buildRingkasanTab(context),
                  _buildFisikTab(context),
                  _buildRiwayatTab(context),
                  _buildRekamMedisTab(context),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildRingkasanTab(BuildContext context) {
    final rawName = pet['name']?.toString().trim() ?? '';
    final petDisplayName = rawName.isNotEmpty
        ? rawName
        : (pet['breed']?.toString().trim().isNotEmpty == true
            ? pet['breed'].toString().trim()
            : (pet['species']?.toString().trim().isNotEmpty == true
                ? pet['species'].toString().trim()
                : 'Anabul'));

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _buildSummaryRow('Panggilan Sayang 🐾', petDisplayName),
        const Divider(height: 32, color: Color(0xFFF2F4F7)),
        _buildSummaryRow('Geng Anabul 🐶🐱', '${pet['species']}'),
        const Divider(height: 32, color: Color(0xFFF2F4F7)),
        _buildSummaryRow('Ras & Silsilah 👑', '${pet['breed']}'),
        const Divider(height: 32, color: Color(0xFFF2F4F7)),
        _buildSummaryRow(
          'Gender ♂️♀️',
          '${pet['gender']}',
          valueWidget: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                ('${pet['gender']}' == 'Betina' || '${pet['gender']}' == 'Cantik') ? 'Cantik' : 'Ganteng',
                style: GoogleFonts.chewy(
                  color: const Color(0xFF0F2646),
                  fontSize: 16,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                ('${pet['gender']}' == 'Betina' || '${pet['gender']}' == 'Cantik') ? Icons.female : Icons.male,
                size: 20,
                color: ('${pet['gender']}' == 'Betina' || '${pet['gender']}' == 'Cantik')
                    ? const Color(0xFFE91E63)
                    : const Color(0xFF1E88E5),
              ),
            ],
          ),
        ),
        const Divider(height: 32, color: Color(0xFFF2F4F7)),
        _buildSummaryRow('Hari Ultah 🎂', '${pet['tanggal_lahir'] ?? '-'}'),
        const Divider(height: 32, color: Color(0xFFF2F4F7)),
        _buildSummaryRow('Usia Anabul ⏳', _formatAge(pet)),
        const Divider(height: 32, color: Color(0xFFF2F4F7)),
        _buildSummaryRow('Timbangan Gembul ⚖️', '${pet['weight']} kg'),
        const Divider(height: 32, color: Color(0xFFF2F4F7)),
        _buildSummaryRow('Ciri-ciri 🎨', pet['warna_ciri'] != null && pet['warna_ciri'].toString().trim().isNotEmpty ? '${pet['warna_ciri']}' : '-'),
      ],
    );
  }

  Widget _buildFisikTab(BuildContext context) {
    List<String> additionalPhotos = [];
    if (pet['additional_photos'] != null && pet['additional_photos'].toString().isNotEmpty) {
      try {
        final photosRaw = jsonDecode(pet['additional_photos'].toString());
        additionalPhotos = (photosRaw as List)
            .map((e) => e.toString())
            .where((path) => path.isNotEmpty && (path.startsWith('http') || File(path).existsSync()))
            .toList();
      } catch (e) {
        // Ignore error
      }
    }

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _buildSummaryRow('Outfit Bulu & Ciri 🎨', pet['warna_ciri'] != null && pet['warna_ciri'].toString().isNotEmpty ? '${pet['warna_ciri']}' : '-'),
        const Divider(height: 32, color: Color(0xFFF2F4F7)),
        _buildSummaryRow('Status Steril ✂️🩺', pet['status_steril'] != null && pet['status_steril'].toString().isNotEmpty ? '${pet['status_steril']}' : '-'),
        const Divider(height: 32, color: Color(0xFFF2F4F7)),
        _buildSummaryRow('Tipe Darah 🩸🧬', pet['blood_type'] != null && pet['blood_type'].toString().trim().isNotEmpty ? '${pet['blood_type']}' : '-'),
        const Divider(height: 32, color: Color(0xFFF2F4F7)),
        _buildSummaryRow('Chip Identitas 🛰️🏷️', pet['microchip_id'] != null && pet['microchip_id'].toString().trim().isNotEmpty ? '${pet['microchip_id']}' : '-'),
        
        if (additionalPhotos.isNotEmpty) ...[
          const SizedBox(height: 32),
          Text('Galeri Pose Gemoy Anabul 📸✨',
              style: GoogleFonts.chewy(
                  fontSize: 18,
                  letterSpacing: 0.5,
                  color: const Color(0xFF0F2646))),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: additionalPhotos.map((path) => GestureDetector(
              onTap: () {
                showDialog(
                  context: context,
                  builder: (_) => Dialog(
                    backgroundColor: Colors.transparent,
                    insetPadding: const EdgeInsets.all(8),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        InteractiveViewer(
                          panEnabled: true,
                          minScale: 0.5,
                          maxScale: 4,
                          child: path.startsWith('http')
                              ? Image.network(path, fit: BoxFit.contain)
                              : Image.file(File(path), fit: BoxFit.contain),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: IconButton(
                            icon: const Icon(Icons.close, color: Colors.white, size: 30),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: path.startsWith('http')
                    ? Image.network(path, width: 80, height: 80, fit: BoxFit.cover)
                    : Image.file(File(path), width: 80, height: 80, fit: BoxFit.cover),
              ),
            )).toList(),
          ),
        ]
      ],
    );
  }

  Widget _buildRiwayatTab(BuildContext context) {
    final petProvider = context.watch<PetProvider>();
    final vaksins = petProvider.vaccinations;
    final penyakits = petProvider.diseases;

    String vaksinStr = vaksins.isEmpty 
        ? '-' 
        : vaksins.map((e) => '${e['name']} (${e['date']})').join('\n');
    String penyakitStr = penyakits.isEmpty 
        ? 'Tidak ada' 
        : penyakits.map((e) => '${e['name']} (${e['date']})').join('\n');

    bool isAlergiEmpty = pet['alergi'] == null || pet['alergi'].toString().isEmpty;
    bool isRiwayatEmpty = vaksins.isEmpty && penyakits.isEmpty && isAlergiEmpty;

    if (petProvider.loadingDetails) {
      return const Center(child: CircularProgressIndicator());
    }

    if (isRiwayatEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.history, size: 64, color: Color(0xFFB0C4D9)),
            const SizedBox(height: 16),
            Text(
              'Data riwayat masih kosong',
              style: GoogleFonts.chewy(
                color: const Color(0xFF7A93AA),
                fontSize: 16,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _buildSummaryRow('Paspor Vaksin 💉🛡️', vaksinStr),
        const Divider(height: 32, color: Color(0xFFF2F4F7)),
        _buildSummaryRow('Pantangan & Alergi 🚫', !isAlergiEmpty ? '${pet['alergi']}' : '-'),
        const Divider(height: 32, color: Color(0xFFF2F4F7)),
        _buildSummaryRow('Catatan Kesehatan 🩹', penyakitStr),
      ],
    );
  }

  Widget _buildRekamMedisTab(BuildContext context) {
    final rawName = pet['name']?.toString().trim() ?? '';
    final petDisplayName = rawName.isNotEmpty
        ? rawName
        : (pet['breed']?.toString().trim().isNotEmpty == true
            ? pet['breed'].toString().trim()
            : (pet['species']?.toString().trim().isNotEmpty == true
                ? pet['species'].toString().trim()
                : 'Anabul'));

    if (_loadingConsultations) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_consultationHistory.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: Color(0xFFF0F4F8),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.medical_information_outlined,
                    size: 56, color: Color(0xFF7A93AA)),
              ),
              const SizedBox(height: 16),
              Text(
                'Belum Ada Riwayat Konsultasi',
                style: GoogleFonts.chewy(
                  color: const Color(0xFF0F2646),
                  fontSize: 18,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Riwayat konsultasi dan rekam medis untuk $petDisplayName akan tercatat otomatis di sini setelah berkonsultasi dengan dokter.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF7A93AA),
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Hitung count untuk filter
    final totalCount = _consultationHistory.length;
    final selesaiCount = _consultationHistory.where((c) {
      final s = _resolveStatus(c);
      return s == 'finished' || s == 'completed' || s == 'selesai';
    }).length;
    final aktifCount = _consultationHistory.where((c) {
      final s = _resolveStatus(c);
      return s == 'scheduled' || s == 'waiting_payment' || s == 'in_progress' || s == 'accepted';
    }).length;
    final batalCount = _consultationHistory.where((c) {
      final s = _resolveStatus(c);
      return s == 'cancelled' || s == 'batal';
    }).length;

    final filteredItems = _consultationHistory.where((c) {
      final status = _resolveStatus(c);
      if (_selectedStatusFilter == 'Selesai') {
        return status == 'finished' || status == 'completed' || status == 'selesai';
      } else if (_selectedStatusFilter == 'Aktif') {
        return status == 'scheduled' || status == 'waiting_payment' || status == 'in_progress' || status == 'accepted';
      } else if (_selectedStatusFilter == 'Dibatalkan') {
        return status == 'cancelled' || status == 'batal';
      }
      return true;
    }).toList();

    return RefreshIndicator(
      onRefresh: () => _loadConsultationHistory(pet['id'] as int),
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        children: [
          // Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('Semua', totalCount),
                const SizedBox(width: 8),
                _buildFilterChip('Selesai', selesaiCount),
                const SizedBox(width: 8),
                _buildFilterChip('Aktif', aktifCount),
                const SizedBox(width: 8),
                _buildFilterChip('Dibatalkan', batalCount),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (filteredItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  'Tidak ada riwayat konsultasi dengan status ini.',
                  style: GoogleFonts.chewy(
                    color: const Color(0xFF7A93AA),
                    fontSize: 15,
                  ),
                ),
              ),
            )
          else
            ...filteredItems.map((c) => _buildConsultationRecordCard(c, petDisplayName)),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, int count) {
    final isSelected = _selectedStatusFilter == label;
    return ChoiceChip(
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          setState(() => _selectedStatusFilter = label);
        }
      },
      label: Text('$label ($count)'),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        color: isSelected ? Colors.white : const Color(0xFF0F2646),
      ),
      selectedColor: const Color(0xFF45A5C7),
      backgroundColor: const Color(0xFFF0F4F8),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isSelected ? const Color(0xFF45A5C7) : const Color(0xFFE2E8F0),
        ),
      ),
    );
  }

  Widget _buildConsultationRecordCard(Map<String, dynamic> c, String petDisplayName) {
    final status = _resolveStatus(c);
    final canEnter = DatabaseHelper.canEnterConsultation(c);
    final isControl = (c['is_control'] as int? ?? 0) == 1;
    final isClinic = c['is_clinic_record'] == true;
    final methodStr = isClinic
        ? 'Pemeriksaan Klinik'
        : (isControl
            ? 'Kontrol'
            : (c['method']?.toString().toLowerCase() == 'video'
                ? 'Konsultasi Video'
                : 'Konsultasi Chat'));

    final dateStr = _formatConsultationDate(
      c['schedule_date'] ?? c['created_at'],
      c['schedule_time'],
    );

    final doctorName = c['doctor_name']?.toString() ?? 'Dokter HaloPet';
    final doctorSpec = c['doctor_specialist']?.toString() ?? 'Dokter Hewan';
    final complaint = c['clean_complaint']?.toString() ??
        DatabaseHelper.formatComplaintText(
          complaint: c['complaint'],
          mainComplaints: c['main_complaints'],
          isControl: isControl,
          parentComplaint: c['parent_complaint'],
          parentDiagnosis: c['parent_diagnosis'],
        );
    final diagnosis = c['diagnosis']?.toString().trim();
    final advice = c['advice']?.toString().trim();
    final items = (c['items'] as List?) ?? [];
    final temp = c['temperature'];
    final weight = c['weight_at_visit'];

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E9F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row: Metode, Tanggal & Status Badge
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isClinic
                                ? Icons.local_hospital
                                : (c['method']?.toString().toLowerCase() == 'video'
                                    ? Icons.videocam
                                    : Icons.chat_bubble_outline),
                            size: 14,
                            color: const Color(0xFF45A5C7),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            methodStr,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF45A5C7),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.access_time, size: 12, color: Color(0xFF7A93AA)),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              dateStr,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF7A93AA),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _buildStatusBadge(status, isClinic: isClinic),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, color: Color(0xFFF1F4F9)),
            ),

            // Dokter Info
            Row(
              children: [
                const CircleAvatar(
                  radius: 18,
                  backgroundColor: Color(0xFFE6F4F8),
                  child: Icon(Icons.medical_services_outlined,
                      size: 18, color: Color(0xFF45A5C7)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doctorName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F2646),
                        ),
                      ),
                      Text(
                        doctorSpec,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF7A93AA),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Keluhan
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(
                  width: 70,
                  child: Text(
                    'Keluhan',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF7A93AA),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const Text(': ', style: TextStyle(fontSize: 12, color: Color(0xFF7A93AA))),
                Expanded(
                  child: Text(
                    complaint,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF2C3E50),
                    ),
                  ),
                ),
              ],
            ),

            // Tanda Vital (jika ada pada pemeriksaan klinik)
            if (isClinic && ((temp is num && temp > 0) || (weight is num && weight > 0))) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  if (temp is num && temp > 0)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFFFEDD5)),
                      ),
                      child: Text(
                        'Suhu: $temp°C',
                        style: const TextStyle(fontSize: 11, color: Color(0xFFC2410C), fontWeight: FontWeight.bold),
                      ),
                    ),
                  if (weight is num && weight > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFDCFCE7)),
                      ),
                      child: Text(
                        'BB: $weight kg',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF15803D), fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
              ),
            ],

            // Diagnosis Box (jika sudah ada diagnosis)
            if (diagnosis != null && diagnosis.isNotEmpty && diagnosis != '-') ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F7FB),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFD4E9F7)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.health_and_safety_outlined,
                        size: 18, color: Color(0xFF45A5C7)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Diagnosis Dokter:',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF45A5C7),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            diagnosis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F2646),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Resep Obat Preview (jika ada)
            if (items.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F9F4),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFD3EAD9)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.medication_outlined,
                        size: 18, color: Color(0xFF2E7D32)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Resep Obat (${items.length} macam):',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2E7D32),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            items.map((m) {
                              final name = m['medicine_name'] ?? 'Obat';
                              final dose = (m['dose'] != null && m['dose'].toString().isNotEmpty && m['dose'] != '-')
                                  ? ' (${m['dose']})'
                                  : '';
                              return '$name$dose';
                            }).join(', '),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF1B5E20),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Saran Dokter (jika ada)
            if (advice != null && advice.isNotEmpty && advice != '-') ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(
                    width: 70,
                    child: Text(
                      'Saran',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF7A93AA),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const Text(': ', style: TextStyle(fontSize: 12, color: Color(0xFF7A93AA))),
                  Expanded(
                    child: Text(
                      advice,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF556982),
                      ),
                    ),
                  ),
                ],
              ),
            ],

            // Tombol Aksi
            if (status == 'finished') ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.pushNamed(
                        context,
                        AppRoutes.consultationResult,
                        arguments: c,
                      ),
                      icon: const Icon(Icons.description_outlined, size: 16),
                      label: const Text('Hasil Konsultasi'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF45A5C7),
                        side: const BorderSide(color: Color(0xFF45A5C7)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  ),
                  if (items.isNotEmpty || c['prescription_id'] != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          final pData = {
                            'pet_name': c['pet_name'] ?? petDisplayName,
                            'doctor_name': doctorName,
                            'prescription_date': c['prescription_date'] ??
                                c['schedule_date'] ??
                                c['created_at'],
                            'notes': c['prescription_notes'] ?? '',
                            'items': items,
                          };
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  OwnerPrescriptionDetailScreen(prescription: pData),
                            ),
                          );
                        },
                        icon: const Icon(Icons.receipt_long, size: 16, color: Colors.white),
                        label: const Text('Resep Obat', style: TextStyle(color: Colors.white)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F2646),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ] else if (status == 'waiting_payment') ...[
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pushNamed(
                    context,
                    AppRoutes.payment,
                    arguments: {
                      'consultationId': c['id'],
                      'doctor': {'name': doctorName},
                      'method': c['method'] ?? 'Chat',
                    },
                  );
                },
                icon: const Icon(Icons.payment, size: 16, color: Colors.white),
                label: const Text('Bayar Sekarang',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE65100),
                  minimumSize: const Size(double.infinity, 38),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ] else if (status == 'scheduled' ||
                status == 'in_progress' ||
                status == 'accepted') ...[
              const SizedBox(height: 12),
              if (canEnter)
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pushNamed(
                      context,
                      status == 'scheduled'
                          ? AppRoutes.consultationPrep
                          : AppRoutes.consultationRoom,
                      arguments: c,
                    );
                  },
                  icon: const Icon(Icons.chat, size: 16, color: Colors.white),
                  label: const Text('Masuk Konsultasi',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4CAF50),
                    minimumSize: const Size(double.infinity, 38),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: () => _showNotYetTimeDialog(context, c),
                  icon: const Icon(Icons.access_time, size: 16, color: Color(0xFFE65100)),
                  label: const Text('Belum Waktunya',
                      style: TextStyle(color: Color(0xFFE65100), fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFF3E0),
                    elevation: 0,
                    side: const BorderSide(color: Color(0xFFFFB74D)),
                    minimumSize: const Size(double.infinity, 38),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status, {bool isClinic = false}) {
    Color bg;
    Color fg;
    String label;
    IconData icon;

    if (isClinic) {
      bg = const Color(0xFFE8EAF6);
      fg = const Color(0xFF3949AB);
      label = 'Klinik';
      icon = Icons.local_hospital;
    } else {
      switch (status.toLowerCase()) {
        case 'finished':
        case 'completed':
        case 'selesai':
          bg = const Color(0xFFE8F5E9);
          fg = const Color(0xFF2E7D32);
          label = 'Selesai';
          icon = Icons.check_circle_outline;
          break;
        case 'waiting_payment':
        case 'menunggu_pembayaran':
          bg = const Color(0xFFFFF3E0);
          fg = const Color(0xFFE65100);
          label = 'Menunggu Bayar';
          icon = Icons.payment;
          break;
        case 'scheduled':
        case 'terjadwal':
          bg = const Color(0xFFE3F2FD);
          fg = const Color(0xFF1976D2);
          label = 'Terjadwal';
          icon = Icons.calendar_today_outlined;
          break;
        case 'in_progress':
        case 'accepted':
        case 'berlangsung':
          bg = const Color(0xFFE0F7FA);
          fg = const Color(0xFF00838F);
          label = 'Berlangsung';
          icon = Icons.chat_bubble_outline;
          break;
        case 'cancelled':
        case 'batal':
          bg = const Color(0xFFFFEBEE);
          fg = const Color(0xFFC62828);
          label = 'Dibatalkan';
          icon = Icons.cancel_outlined;
          break;
        default:
          bg = const Color(0xFFF5F5F5);
          fg = const Color(0xFF616161);
          label = status;
          icon = Icons.info_outline;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {Widget? valueWidget}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: GoogleFonts.chewy(
                color: const Color(0xFF0F2646),
                fontSize: 16,
                letterSpacing: 0.5)),
        const SizedBox(width: 16),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: valueWidget ??
                Text(value,
                    textAlign: TextAlign.right,
                    style: GoogleFonts.chewy(
                      color: const Color(0xFF0F2646),
                      fontSize: 16,
                      letterSpacing: 0.5,
                    )),
          ),
        ),
      ],
    );
  }

}
