import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../app/routes.dart';
import '../../core/widgets/role_scaffolds.dart';
import '../../providers/auth_provider.dart';
import '../../database/database_helper.dart';

// ==== PROFIL DOKTER ====
class DoctorProfileScreen extends StatefulWidget {
  const DoctorProfileScreen({super.key});

  @override
  State<DoctorProfileScreen> createState() => _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends State<DoctorProfileScreen> {
  void _viewImageFullScreen(BuildContext context, String path, String title) {
    if (path.isEmpty || !File(path).existsSync()) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Text(
                          title,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F2646)),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.grey),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const Divider(height: 1),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: InteractiveViewer(
                      maxScale: 4.0,
                      child: Image.file(
                        File(path),
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditProfileModal(Map<String, Object?> doctor, String currentName, String currentPhone) {
    final nameCtrl = TextEditingController(text: currentName);
    final phoneCtrl = TextEditingController(text: currentPhone);
    final birthDateCtrl = TextEditingController(text: doctor['birth_date'] as String? ?? '');
    final alumnusCtrl = TextEditingController(text: doctor['alumnus'] as String? ?? '');
    final sipCtrl = TextEditingController(text: doctor['license'] as String? ?? '');
    final clinicCtrl = TextEditingController(text: doctor['clinic_address'] as String? ?? '');
    final bioCtrl = TextEditingController(text: doctor['bio'] as String? ?? '');
    final expCtrl = TextEditingController(text: (doctor['experience'] ?? 0).toString());
    final feeCtrl = TextEditingController(text: (doctor['consultation_fee'] ?? 75000).toString());
    String currentSuratIjin = doctor['surat_ijin'] as String? ?? '';
    String currentGender = doctor['gender'] as String? ?? 'Laki-laki';
    String currentSpecialist = doctor['specialist'] as String? ?? 'Klinik Umum';

    final specialistOptions = [
      'Hewan Kecil',
      'Hewan Besar',
      'Hewan Eksotik',
      'Klinik Umum',
      'Bedah & Radiologi',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          return Container(
            height: MediaQuery.of(context).size.height * 0.9,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0E5EC),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Edit Profil Dokter',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF0F2646)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(modalCtx),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      _buildModalField('Nama Lengkap & Gelar', nameCtrl, Icons.person, hint: 'Drh. Nama Dokter'),
                      
                      // Tanggal Lahir
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Tanggal Lahir',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                            ),
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: () async {
                                final now = DateTime.now();
                                final picked = await showDatePicker(
                                  context: modalCtx,
                                  initialDate: DateTime(now.year - 28, 1, 1),
                                  firstDate: DateTime(1940),
                                  lastDate: DateTime(now.year - 18, 12, 31),
                                );
                                if (picked != null) {
                                  const months = [
                                    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
                                    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
                                  ];
                                  setModalState(() {
                                    birthDateCtrl.text = '${picked.day} ${months[picked.month - 1]} ${picked.year}';
                                  });
                                }
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: IgnorePointer(
                                child: TextFormField(
                                  controller: birthDateCtrl,
                                  decoration: InputDecoration(
                                    hintText: 'Pilih tanggal lahir',
                                    prefixIcon: const Icon(Icons.cake_outlined, color: Color(0xFF7A93AA), size: 20),
                                    suffixIcon: const Icon(Icons.calendar_month, color: Color(0xFF2196F3), size: 20),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Lulusan Mana
                      _buildModalField('Lulusan Perguruan Tinggi / Universitas', alumnusCtrl, Icons.school_outlined,
                          hint: 'Contoh: Universitas Gadjah Mada (UGM)'),

                      // Nomor SIP
                      _buildModalField('Nomor SIP Vet (Surat Izin Praktik)', sipCtrl, Icons.verified_user_outlined,
                          hint: 'Contoh: 503/SIP-VET/012/2023'),

                      // Berkas Surat Ijin Praktik (Upload/Ganti)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Berkas Foto Dokumen Surat Ijin (SIP Vet)',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                children: [
                                  if (currentSuratIjin.isNotEmpty && File(currentSuratIjin).existsSync()) ...[
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.file(
                                        File(currentSuratIjin),
                                        width: 50,
                                        height: 50,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Berkas Dokumen SIP',
                                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                          ),
                                          Text(
                                            currentSuratIjin.split(Platform.pathSeparator).last,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 11, color: Colors.grey),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ] else ...[
                                    const Icon(Icons.document_scanner_outlined, color: Colors.grey, size: 36),
                                    const SizedBox(width: 12),
                                    const Expanded(
                                      child: Text(
                                        'Belum ada berkas dokumen SIP',
                                        style: TextStyle(fontSize: 12, color: Colors.grey),
                                      ),
                                    ),
                                  ],
                                  ElevatedButton(
                                    onPressed: () async {
                                      final picker = ImagePicker();
                                      final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
                                      if (picked != null) {
                                        setModalState(() {
                                          currentSuratIjin = picked.path;
                                        });
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      backgroundColor: const Color(0xFF2196F3),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    child: Text(
                                      currentSuratIjin.isNotEmpty ? 'Ganti' : 'Unggah',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Domisili / Tempat Praktik
                      _buildModalField('Domisili / Lokasi Klinik', clinicCtrl, Icons.location_on_outlined,
                          hint: 'Kota / Lokasi Praktik'),

                      // Jenis Kelamin
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Jenis Kelamin',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: RadioListTile<String>(
                                    title: const Text('Laki-laki', style: TextStyle(fontSize: 13)),
                                    value: 'Laki-laki',
                                    groupValue: currentGender,
                                    contentPadding: EdgeInsets.zero,
                                    onChanged: (v) => setModalState(() => currentGender = v!),
                                  ),
                                ),
                                Expanded(
                                  child: RadioListTile<String>(
                                    title: const Text('Perempuan', style: TextStyle(fontSize: 13)),
                                    value: 'Perempuan',
                                    groupValue: currentGender,
                                    contentPadding: EdgeInsets.zero,
                                    onChanged: (v) => setModalState(() => currentGender = v!),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // No Telepon
                      _buildModalField('Nomor WhatsApp / Telepon', phoneCtrl, Icons.phone_outlined,
                          keyboardType: TextInputType.phone),

                      // Spesialisasi
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Spesialisasi',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFE0E5EC)),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  isExpanded: true,
                                  value: currentSpecialist,
                                  items: specialistOptions.map((opt) {
                                    return DropdownMenuItem<String>(
                                      value: opt,
                                      child: Text(opt, style: const TextStyle(fontSize: 13)),
                                    );
                                  }).toList(),
                                  onChanged: (v) {
                                    if (v != null) setModalState(() => currentSpecialist = v);
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Pengalaman & Biaya
                      Row(
                        children: [
                          Expanded(
                            child: _buildModalField('Pengalaman (Tahun)', expCtrl, Icons.work_history_outlined,
                                keyboardType: TextInputType.number),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildModalField('Tarif Konsultasi (Rp)', feeCtrl, Icons.payments_outlined,
                                keyboardType: TextInputType.number),
                          ),
                        ],
                      ),

                      // Bio
                      _buildModalField('Biografi Singkat', bioCtrl, Icons.notes, maxLines: 3, hint: 'Profil pengalaman Anda'),

                      const SizedBox(height: 20),

                      // Tombol Simpan
                      ElevatedButton(
                        onPressed: () async {
                          final doctorId = doctor['id'] as int;
                          final userId = doctor['user_id'] as int;
                          final exp = int.tryParse(expCtrl.text.trim()) ?? (doctor['experience'] as int? ?? 0);
                          final fee = double.tryParse(feeCtrl.text.trim()) ?? ((doctor['consultation_fee'] as num?)?.toDouble() ?? 75000.0);

                          final messenger = ScaffoldMessenger.of(context);
                          await DatabaseHelper.instance.updateDoctorProfile(
                            doctorId: doctorId,
                            userId: userId,
                            name: nameCtrl.text.trim(),
                            phone: phoneCtrl.text.trim(),
                            gender: currentGender,
                            specialist: currentSpecialist,
                            license: sipCtrl.text.trim(),
                            clinicAddress: clinicCtrl.text.trim(),
                            birthDate: birthDateCtrl.text.trim(),
                            alumnus: alumnusCtrl.text.trim(),
                            suratIjin: currentSuratIjin,
                            experience: exp,
                            consultationFee: fee,
                            bio: bioCtrl.text.trim(),
                          );

                          if (modalCtx.mounted) {
                            Navigator.pop(modalCtx);
                          }
                          if (mounted) {
                            messenger.showSnackBar(
                              const SnackBar(content: Text('Profil dokter berhasil diperbarui!')),
                            );
                            setState(() {});
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2196F3),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 50),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Simpan Perubahan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildModalField(
    String label,
    TextEditingController controller,
    IconData icon, {
    String? hint,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            maxLines: maxLines,
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: Icon(icon, color: const Color(0xFF7A93AA), size: 20),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Color(0xFF0F2646), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Profil Dokter',
            style: TextStyle(color: Color(0xFF0F2646), fontWeight: FontWeight.w800)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: user == null
            ? const Center(child: CircularProgressIndicator())
            : FutureBuilder<Map<String, Object?>?>(
                future: DatabaseHelper.instance.getDoctorByUser(user.id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final doctor = snapshot.data ?? {};
                  final doctorName = (doctor['name'] as String?)?.isNotEmpty == true
                      ? doctor['name'] as String
                      : user.name;
                  final doctorEmail = (doctor['email'] as String?)?.isNotEmpty == true
                      ? doctor['email'] as String
                      : user.email;
                  final doctorPhone = (doctor['phone'] as String?)?.isNotEmpty == true
                      ? doctor['phone'] as String
                      : user.phone;
                  final doctorSip = doctor['license'] as String? ?? '-';
                  final doctorAlumnus = doctor['alumnus'] as String? ?? '';
                  final doctorBirthDate = doctor['birth_date'] as String? ?? '';
                  final doctorSuratIjin = doctor['surat_ijin'] as String? ?? '';
                  final doctorClinic = doctor['clinic_address'] as String? ?? '';
                  final doctorGender = doctor['gender'] as String? ?? 'Laki-laki';
                  final doctorExperience = doctor['experience'] as int? ?? 0;
                  final doctorSpecialist = doctor['specialist'] as String? ?? 'Umum';
                  final doctorBio = doctor['bio'] as String? ?? '';
                  final isVerified = (doctor['verified'] as int? ?? 0) == 1;

                  return Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.all(20),
                          children: [
                            // HEADER CARD
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Column(
                                children: [
                                  CircleAvatar(
                                    radius: 44,
                                    backgroundColor: const Color(0xFFE6F0F9),
                                    backgroundImage: user.photo.isNotEmpty && File(user.photo).existsSync()
                                        ? FileImage(File(user.photo))
                                        : null,
                                    child: user.photo.isEmpty || !File(user.photo).existsSync()
                                        ? const Icon(Icons.person, color: Color(0xFF2196F3), size: 48)
                                        : null,
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    doctorName,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF0F2646),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Spesialis $doctorSpecialist',
                                    style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 13),
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: isVerified ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: isVerified ? const Color(0xFFA5D6A7) : const Color(0xFFFFB74D),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isVerified ? Icons.check_circle : Icons.hourglass_top_rounded,
                                          size: 14,
                                          color: isVerified ? const Color(0xFF2E7D32) : const Color(0xFFE65100),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          isVerified ? 'Akun Aktif & Terverifikasi' : 'Menunggu Verifikasi Admin',
                                          style: TextStyle(
                                            color: isVerified ? const Color(0xFF2E7D32) : const Color(0xFFE65100),
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // STATUS BANNER ATURAN EDIT DATA
                            if (isVerified)
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0FDF4),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: const Color(0xFFBBF7D0)),
                                ),
                                child: const Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.lock_outline, color: Color(0xFF16A34A), size: 22),
                                    SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Data Legalitas Terkunci (Terverifikasi) 🔒',
                                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF166534)),
                                          ),
                                          SizedBox(height: 4),
                                          Text(
                                            'Akun dokter Anda telah divalidasi resmi. Untuk mencegah manipulasi data SIP & identitas, perubahan data profil setelah diverifikasi hanya dapat dilakukan oleh Admin HaloPet.',
                                            style: TextStyle(fontSize: 11, color: Color(0xFF15803D), height: 1.4),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFFBEB),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: const Color(0xFFFDE68A)),
                                ),
                                child: const Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.edit_note, color: Color(0xFFD97706), size: 24),
                                    SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Mode Koreksi Data Dokter Aktif ✍️',
                                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF92400E)),
                                          ),
                                          SizedBox(height: 4),
                                          Text(
                                            'Akun Anda belum diverifikasi admin. Anda masih dapat mengoreksi nama, tanggal lahir, lulusan universitas, domisili, dan berkas SIP Anda sebelum ditinjau oleh Admin.',
                                            style: TextStyle(fontSize: 11, color: Color(0xFFB45309), height: 1.4),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 16),

                            // SEKSI 1: LEGALITAS & KOMPETENSI
                            _buildSectionContainer(
                              title: 'Legalitas & Pendidikan',
                              icon: Icons.badge_outlined,
                              children: [
                                _buildDetailItem(
                                  icon: Icons.verified_user_outlined,
                                  label: 'Nomor SIP Vet (Surat Izin Praktik)',
                                  value: doctorSip,
                                  isHighlight: true,
                                ),
                                const Divider(height: 24),
                                _buildDetailItem(
                                  icon: Icons.school_outlined,
                                  label: 'Lulusan Perguruan Tinggi',
                                  value: doctorAlumnus.isNotEmpty ? doctorAlumnus : 'Belum diisi',
                                ),
                                const Divider(height: 24),
                                // Berkas Surat Ijin
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(Icons.description_outlined, color: Color(0xFF2196F3), size: 18),
                                        SizedBox(width: 10),
                                        Text(
                                          'Dokumen Berkas Surat Ijin (SIP Vet)',
                                          style: TextStyle(fontSize: 12, color: Color(0xFF7A93AA)),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    if (doctorSuratIjin.isNotEmpty && File(doctorSuratIjin).existsSync())
                                      InkWell(
                                        onTap: () => _viewImageFullScreen(context, doctorSuratIjin, 'Dokumen SIP Vet'),
                                        borderRadius: BorderRadius.circular(12),
                                        child: Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF1F8FA),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: const Color(0xFF45A5C7)),
                                          ),
                                          child: Row(
                                            children: [
                                              ClipRRect(
                                                borderRadius: BorderRadius.circular(8),
                                                child: Image.file(
                                                  File(doctorSuratIjin),
                                                  width: 52,
                                                  height: 52,
                                                  fit: BoxFit.cover,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              const Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      'Foto / Dokumen SIP Terlampir',
                                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F2646)),
                                                    ),
                                                    Text(
                                                      'Ketuk untuk melihat dokumen penuh',
                                                      style: TextStyle(fontSize: 11, color: Color(0xFF45A5C7)),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const Icon(Icons.fullscreen, color: Color(0xFF45A5C7)),
                                            ],
                                          ),
                                        ),
                                      )
                                    else
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF8FAFC),
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: const Color(0xFFE2E8F0)),
                                        ),
                                        child: const Row(
                                          children: [
                                            Icon(Icons.info_outline, color: Color(0xFF7A93AA), size: 18),
                                            SizedBox(width: 8),
                                            Text(
                                              'Berkas fisik SIP belum dilampirkan',
                                              style: TextStyle(fontSize: 12, color: Color(0xFF7A93AA)),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                                const Divider(height: 24),
                                _buildDetailItem(
                                  icon: Icons.work_outline,
                                  label: 'Pengalaman Praktik',
                                  value: '$doctorExperience Tahun Pengalaman',
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),

                            // SEKSI 2: IDENTITAS & KONTAK
                            _buildSectionContainer(
                              title: 'Identitas & Informasi Kontak',
                              icon: Icons.person_outline,
                              children: [
                                _buildDetailItem(
                                  icon: Icons.cake_outlined,
                                  label: 'Tanggal Lahir',
                                  value: doctorBirthDate.isNotEmpty ? doctorBirthDate : 'Belum diisi',
                                ),
                                const Divider(height: 24),
                                _buildDetailItem(
                                  icon: doctorGender == 'Perempuan' ? Icons.female : Icons.male,
                                  label: 'Jenis Kelamin',
                                  value: doctorGender,
                                ),
                                const Divider(height: 24),
                                _buildDetailItem(
                                  icon: Icons.location_on_outlined,
                                  label: 'Domisili / Lokasi Tempat Praktik',
                                  value: doctorClinic.isNotEmpty ? doctorClinic : 'Belum diisi',
                                ),
                                const Divider(height: 24),
                                _buildDetailItem(
                                  icon: Icons.phone_outlined,
                                  label: 'Nomor WhatsApp / Telepon',
                                  value: doctorPhone,
                                ),
                                const Divider(height: 24),
                                _buildDetailItem(
                                  icon: Icons.email_outlined,
                                  label: 'Email Terdaftar',
                                  value: doctorEmail,
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),

                            // SEKSI 3: BIO DOKTER
                            _buildSectionContainer(
                              title: 'Biografi & Profil Singkat',
                              icon: Icons.notes_outlined,
                              children: [
                                Text(
                                  doctorBio.isNotEmpty ? doctorBio : 'Belum ada keterangan biografi singkat.',
                                  style: const TextStyle(color: Color(0xFF475569), fontSize: 13, height: 1.5),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),

                      // TOMBOL EDIT PROFIL
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: isVerified
                            ? ElevatedButton.icon(
                                onPressed: () {
                                  showDialog(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                      title: const Row(
                                        children: [
                                          Icon(Icons.lock_outline, color: Color(0xFF45A5C7)),
                                          SizedBox(width: 8),
                                          Text('Data Profil Terkunci',
                                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                      content: const Text(
                                        'Akun dokter Anda telah terverifikasi resmi oleh Administrator HaloPet. Untuk menghindari manipulasi data legalitas (SIP Vet) & identitas praktik, dokter tidak dapat mengubah data secara mandiri.\n\nJika terdapat pembaruan nomor SIP, domisili, atau informasi lainnya, silakan hubungi Administrator HaloPet melalui menu Bantuan & Dukungan.',
                                        style: TextStyle(fontSize: 13, color: Color(0xFF475569), height: 1.5),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(ctx),
                                          child: const Text('Tutup'),
                                        ),
                                        ElevatedButton.icon(
                                          onPressed: () {
                                            Navigator.pop(ctx);
                                            Navigator.pushNamed(context, AppRoutes.doctorSupport);
                                          },
                                          icon: const Icon(Icons.support_agent, size: 16),
                                          label: const Text('Hubungi Admin'),
                                          style: ElevatedButton.styleFrom(
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                            backgroundColor: const Color(0xFF2196F3),
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                            elevation: 0,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.lock_outline, size: 18, color: Color(0xFF64748B)),
                                label: const Text(
                                  'Data Terkunci (Hubungi Admin untuk Ubah)',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF64748B)),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFF1F5F9),
                                  elevation: 0,
                                  minimumSize: const Size(double.infinity, 52),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                                  ),
                                ),
                              )
                            : ElevatedButton.icon(
                                onPressed: () => _showEditProfileModal(doctor, doctorName, doctorPhone),
                                icon: const Icon(Icons.edit_outlined, size: 20, color: Colors.white),
                                label: const Text(
                                  'Edit Profil Dokter',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2196F3),
                                  minimumSize: const Size(double.infinity, 52),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  elevation: 0,
                                ),
                              ),
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }

  Widget _buildSectionContainer({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF2196F3), size: 20),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: Color(0xFF0F2646),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildDetailItem({
    required IconData icon,
    required String label,
    required String value,
    bool isHighlight = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F4F8),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: const Color(0xFF7A93AA), size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: Color(0xFF7A93AA)),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontWeight: isHighlight ? FontWeight.w800 : FontWeight.w600,
                  fontSize: isHighlight ? 15 : 14,
                  color: isHighlight ? const Color(0xFF2196F3) : const Color(0xFF0F2646),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ==== MOCKUP 19: PENGATURAN ====
class DoctorSettingsScreen extends StatelessWidget {
  const DoctorSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DoctorScaffold(
      title: 'Pengaturan',
      index: 4,
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text('Akun',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: Color(0xFF7A93AA))),
          const SizedBox(height: 8),
          _buildSettingsItem(
              Icons.person_outline, 'Profil Dokter', 'Ubah informasi profil',
              onTap: () =>
                  Navigator.pushNamed(context, AppRoutes.doctorProfileDetail)),
          const SizedBox(height: 8),
          _buildSettingsItem(
              Icons.history_edu_outlined,
              'Log Riwayat Perubahan Data',
              'Lihat semua riwayat perubahan data yang Anda lakukan',
              onTap: () =>
                  Navigator.pushNamed(context, AppRoutes.userActivityLog)),
          const SizedBox(height: 8),
          _buildSettingsItem(
              Icons.medical_information_outlined,
              'Catatan Medis Pasien',
              'Lihat & kelola rekam medis seluruh pasien',
              onTap: () =>
                  Navigator.pushNamed(context, AppRoutes.doctorMedicalNotes)),
          const SizedBox(height: 24),
          const Text('Keamanan',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: Color(0xFF7A93AA))),
          const SizedBox(height: 8),
          _buildSettingsItem(Icons.lock_outline, 'Ubah Kata Sandi',
              'Perbarui kata sandi akun Anda',
              onTap: () =>
                  Navigator.pushNamed(context, AppRoutes.changePassword)),
          const SizedBox(height: 24),
          const Text('Notifikasi',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: Color(0xFF7A93AA))),
          const SizedBox(height: 8),
          _buildSettingsItem(Icons.notifications_none, 'Pengaturan Notifikasi',
              'Kelola preferensi notifikasi Anda',
              onTap: () => Navigator.pushNamed(context, AppRoutes.doctorNotificationSettings)),
          const SizedBox(height: 24),
          const Text('Lainnya',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: Color(0xFF7A93AA))),
          const SizedBox(height: 8),
          _buildSettingsItemTextTrailing('Bahasa', 'Indonesia >'),
          const SizedBox(height: 16),
          _buildSettingsItemOnlyText('Bantuan & Dukungan',
              onTap: () =>
                  Navigator.pushNamed(context, AppRoutes.doctorSupport)),
          const SizedBox(height: 16),
          _buildSettingsItemOnlyText('Tentang HaloPet'),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
                onPressed: () async {
                  await context.read<AuthProvider>().logout();
                  if (context.mounted) {
                    Navigator.pushNamedAndRemoveUntil(
                        context, AppRoutes.login, (route) => false);
                  }
                },
              icon: const Icon(Icons.logout),
              label: const Text('Keluar'),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildSettingsItem(IconData icon, String title, String subtitle,
      {VoidCallback? onTap}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: const Color(0xFF0F2646)),
      title: Text(title,
          style: const TextStyle(
              fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
      subtitle: Text(subtitle,
          style: const TextStyle(fontSize: 12, color: Color(0xFF7A93AA))),
      trailing: const Icon(Icons.chevron_right, color: Color(0xFF7A93AA)),
      onTap: onTap,
    );
  }

  Widget _buildSettingsItemTextTrailing(String title, String trailingText) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
          Text(trailingText, style: const TextStyle(color: Color(0xFF7A93AA))),
        ],
      ),
    );
  }

  Widget _buildSettingsItemOnlyText(String title, {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                if (title.contains('Bantuan'))
                  const Icon(Icons.help_outline,
                      color: Color(0xFF0F2646), size: 20),
                if (title.contains('Tentang'))
                  const Icon(Icons.info_outline,
                      color: Color(0xFF0F2646), size: 20),
                const SizedBox(width: 12),
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
              ],
            ),
            const Icon(Icons.chevron_right, color: Color(0xFF7A93AA)),
          ],
        ),
      ),
    );
  }
}

// ==== MOCKUP 20: BANTUAN & DUKUNGAN ====
class DoctorSupportScreen extends StatelessWidget {
  const DoctorSupportScreen({super.key});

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
        title: const Text('Bantuan & Dukungan',
            style: TextStyle(
                color: Color(0xFF0F2646), fontWeight: FontWeight.w800)),
        centerTitle: true,
        actions: [
          IconButton(
              icon: const Icon(Icons.headset_mic_outlined,
                  color: Color(0xFF0F2646)),
              onPressed: () {}),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: Column(
              children: [
                // Mock illustration
                Container(
                  width: 120,
                  height: 120,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE6F0F9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.support_agent,
                      size: 60, color: Color(0xFF2196F3)),
                ),
                const SizedBox(height: 24),
                const Text('Ada yang bisa kami bantu?',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0F2646))),
                const SizedBox(height: 8),
                const Text(
                  'Temukan jawaban, panduan, dan dukungan\nuntuk pengalaman terbaik di HaloPet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF7A93AA), height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          const Text('Topik Bantuan',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: Color(0xFF0F2646))),
          const SizedBox(height: 16),
          _buildHelpTopic(Icons.chat_bubble_outline, 'Cara Konsultasi',
              'Panduan konsultasi online', Colors.blue),
          _buildHelpTopic(Icons.payment, 'Pembayaran',
              'Metode pembayaran dan refund', Colors.green),
          _buildHelpTopic(Icons.receipt_long, 'Resep & Obat',
              'Informasi resep dan obat', Colors.orange),
          _buildHelpTopic(Icons.calendar_month, 'Jadwal',
              'Kelola jadwal konsultasi', Colors.purple),
          _buildHelpTopic(Icons.person_outline, 'Akun & Profil',
              'Pengaturan akun dan profil', Colors.blue),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FBFF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE6F0F9)),
            ),
            child: Column(
              children: [
                const Text('Masih butuh bantuan?',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
                const SizedBox(height: 4),
                const Text('Hubungi tim kami melalui WhatsApp.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF7A93AA))),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {},
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2196F3),
                    minimumSize: const Size(double.infinity, 45),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.chat, color: Colors.white, size: 20),
                      SizedBox(width: 8),
                      Text('Hubungi Kami',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Colors.white)),
                    ],
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildHelpTopic(
      IconData icon, String title, String subtitle, MaterialColor color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFF0F4F8)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: color.shade50, borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(title,
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: Color(0xFF0F2646))),
        subtitle: Text(subtitle,
            style: const TextStyle(fontSize: 12, color: Color(0xFF7A93AA))),
        trailing: const Icon(Icons.chevron_right, color: Color(0xFF7A93AA)),
        onTap: () {},
      ),
    );
  }
}
