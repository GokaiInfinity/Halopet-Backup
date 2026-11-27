import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../database/database_helper.dart';
import '../../services/email_service.dart';

class AdminDoctorDetailScreen extends StatefulWidget {
  final Map<String, dynamic> doctor;

  const AdminDoctorDetailScreen({super.key, required this.doctor});

  @override
  State<AdminDoctorDetailScreen> createState() => _AdminDoctorDetailScreenState();
}

class _AdminDoctorDetailScreenState extends State<AdminDoctorDetailScreen> {
  late bool _isVerified;
  late bool _isRejected;
  late String _clinicAddress;
  String _doctorEmail = '';
  bool _isLoading = false;
  bool _wasModified = false;

  @override
  void initState() {
    super.initState();
    final verifiedVal = widget.doctor['verified'] ?? widget.doctor['doctor_verified'];
    _isVerified = (verifiedVal == 1 || verifiedVal == true);
    _isRejected = (verifiedVal == -1 || verifiedVal == '-1');
    _clinicAddress = widget.doctor['clinic_address']?.toString() ??
        widget.doctor['clinicAddress']?.toString() ??
        widget.doctor['address']?.toString() ??
        '';
    _doctorEmail = widget.doctor['email']?.toString() ?? '';
    if (_doctorEmail.isEmpty || _doctorEmail == '-') {
      _loadDoctorEmail();
    }
  }

  Future<void> _loadDoctorEmail() async {
    try {
      final docRow = await (await DatabaseHelper.instance.database).rawQuery(
        'SELECT u.email FROM users u JOIN doctors d ON d.user_id = u.id WHERE d.id = ? OR u.id = ?',
        [_doctorId, _doctorId],
      );
      if (docRow.isNotEmpty && mounted) {
        final em = docRow.first['email']?.toString() ?? '';
        if (em.isNotEmpty) {
          setState(() {
            _doctorEmail = em;
          });
        }
      }
    } catch (_) {}
  }

  int get _doctorId {
    return widget.doctor['doctor_id'] as int? ??
        widget.doctor['id'] as int? ??
        widget.doctor['user_id'] as int? ??
        0;
  }

  Future<void> _editClinicAddressDialog() async {
    final controller = TextEditingController(text: _clinicAddress);
    final newAddress = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Domisili / Tempat Klinik', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Masukkan kota domisili atau nama & alamat klinik praktik dokter:',
              style: TextStyle(color: Color(0xFF7A93AA), fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: 'Contoh: Surabaya / Klinik Hewan Sahabat',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                prefixIcon: const Icon(Icons.location_on_outlined, color: Color(0xFF45A5C7)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Color(0xFF7A93AA))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            style: ElevatedButton.styleFrom(
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              backgroundColor: const Color(0xFF45A5C7),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Simpan', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (newAddress != null) {
      setState(() => _isLoading = true);
      try {
        await DatabaseHelper.instance.updateDoctorClinicAddress(_doctorId, newAddress);
        setState(() {
          _clinicAddress = newAddress;
          widget.doctor['clinic_address'] = newAddress;
          _wasModified = true;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Domisili / tempat klinik berhasil diperbarui.'),
              backgroundColor: Color(0xFF2E7D32),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menyimpan domisili: $e'), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _toggleStatus(bool newStatus) async {
    final title = newStatus ? 'Terima & Aktifkan Dokter?' : 'Nonaktifkan Dokter?';
    final content = newStatus
        ? 'Dokter akan diterima, diverifikasi, dan dapat langsung menerima konsultasi pasien di aplikasi.'
        : 'Dokter akan dinonaktifkan sementara dan tidak dapat menerima konsultasi baru.';
    final commentCtrl = TextEditingController();

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(content, style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 13.5)),
            const SizedBox(height: 14),
            Text(
              newStatus
                  ? 'Komentar / Catatan Penerimaan (Opsional):'
                  : 'Komentar / Alasan Penonaktifan (Opsional):',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: Color(0xFF0F2646)),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: commentCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: newStatus
                    ? 'Contoh: Selamat bergabung di HaloPet! Dokumen STRV & SIP Anda telah terverifikasi lengkap.'
                    : 'Contoh: Akun dinonaktifkan sementara untuk pembaruan masa berlaku SIP...',
                hintStyle: const TextStyle(fontSize: 12, color: Colors.grey),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: Color(0xFF7A93AA))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              backgroundColor: newStatus ? const Color(0xFF2E7D32) : Colors.red,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(
              newStatus ? 'Ya, Terima & Aktifkan' : 'Ya, Nonaktifkan',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    if (mounted) {
      await EmailService.ensureSmtpConfigured(context);
    }

    setState(() => _isLoading = true);
    try {
      final newVerifiedVal = newStatus ? 1 : -1;
      await DatabaseHelper.instance.updateDoctorVerification(_doctorId, newVerifiedVal);

      setState(() {
        _isVerified = newStatus;
        _isRejected = !newStatus;
        widget.doctor['verified'] = newVerifiedVal;
        widget.doctor['doctor_verified'] = newVerifiedVal;
        _wasModified = true;
      });

      // Kirim email notifikasi hasil verifikasi / aktivasi ke dokter
      String? doctorEmail = widget.doctor['email']?.toString();
      String doctorName = widget.doctor['name']?.toString() ?? 'Dokter';
      if (doctorEmail == null || doctorEmail.isEmpty) {
        final docRow = await (await DatabaseHelper.instance.database).rawQuery(
          'SELECT u.email, u.name FROM users u JOIN doctors d ON d.user_id = u.id WHERE d.id = ? OR u.id = ?',
          [_doctorId, _doctorId],
        );
        if (docRow.isNotEmpty) {
          doctorEmail = docRow.first['email']?.toString();
          if (doctorName == 'Dokter') {
            doctorName = docRow.first['name']?.toString() ?? 'Dokter';
          }
        }
      }

      bool emailSent = false;
      if (doctorEmail != null && doctorEmail.isNotEmpty) {
        emailSent = await EmailService.sendVerificationResultEmail(
          toEmail: doctorEmail,
          name: doctorName,
          role: 'doctor',
          isApproved: newStatus,
          isRejection: false,
          reason: commentCtrl.text.trim(),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(newStatus
                ? (emailSent
                    ? 'Registrasi dokter diterima & email penerimaan dikirim ke $doctorEmail!'
                    : 'Registrasi dokter diterima & akun telah diaktifkan!')
                : (emailSent
                    ? 'Akun dokter dinonaktifkan & email pemberitahuan dikirim ke $doctorEmail.'
                    : 'Akun dokter telah dinonaktifkan.')),
            backgroundColor: newStatus ? const Color(0xFF2E7D32) : Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengubah status: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _rejectRegistration() async {
    final reasonCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Tolak Registrasi Dokter?', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dokter ini akan ditandai sebagai Ditolak dan akan menerima email pemberitahuan penolakan.',
              style: TextStyle(color: Color(0xFF7A93AA), fontSize: 13.5),
            ),
            const SizedBox(height: 14),
            const Text(
              'Alasan Penolakan (Opsional):',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: Color(0xFF0F2646)),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Contoh: Dokumen STRV/SIP kurang jelas atau masa berlaku habis...',
                hintStyle: const TextStyle(fontSize: 12, color: Colors.grey),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: Color(0xFF7A93AA))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              backgroundColor: Colors.red.shade700,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text(
              'Ya, Tolak Registrasi',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    if (mounted) {
      await EmailService.ensureSmtpConfigured(context);
    }

    setState(() => _isLoading = true);
    try {
      await DatabaseHelper.instance.updateDoctorVerification(_doctorId, -1);

      setState(() {
        _isVerified = false;
        _isRejected = true;
        widget.doctor['verified'] = -1;
        widget.doctor['doctor_verified'] = -1;
        _wasModified = true;
      });

      String? doctorEmail = widget.doctor['email']?.toString();
      String doctorName = widget.doctor['name']?.toString() ?? 'Dokter';
      if (doctorEmail == null || doctorEmail.isEmpty) {
        final docRow = await (await DatabaseHelper.instance.database).rawQuery(
          'SELECT u.email, u.name FROM users u JOIN doctors d ON d.user_id = u.id WHERE d.id = ? OR u.id = ?',
          [_doctorId, _doctorId],
        );
        if (docRow.isNotEmpty) {
          doctorEmail = docRow.first['email']?.toString();
          if (doctorName == 'Dokter') {
            doctorName = docRow.first['name']?.toString() ?? 'Dokter';
          }
        }
      }

      bool emailSent = false;
      if (doctorEmail != null && doctorEmail.isNotEmpty) {
        emailSent = await EmailService.sendVerificationResultEmail(
          toEmail: doctorEmail,
          name: doctorName,
          role: 'doctor',
          isApproved: false,
          isRejection: true,
          reason: reasonCtrl.text.trim(),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(emailSent
                ? 'Registrasi dokter ditolak & email penolakan dikirim ke $doctorEmail.'
                : 'Registrasi dokter telah ditolak.'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menolak registrasi: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteFromDatabase() async {
    final name = widget.doctor['name']?.toString() ?? 'Dokter';
    final email = widget.doctor['email']?.toString() ?? '-';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.delete_forever_outlined, color: Colors.red),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Hapus Akun Dokter?',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFF0F2646)),
              ),
            ),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus akun dokter "$name" ($email) secara permanen dari sistem & database?\n\nTindakan ini tidak dapat dibatalkan.',
          style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: Color(0xFF7A93AA))),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.delete_outline, color: Colors.white, size: 18),
            label: const Text(
              'Ya, Hapus Akun',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              backgroundColor: Colors.red.shade700,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);
    try {
      await DatabaseHelper.instance.deleteDoctorRegistration(_doctorId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Akun dokter "$name" berhasil dihapus secara permanen.'),
            backgroundColor: Colors.red.shade800,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus akun dari database: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showEditDoctorModal() {
    final nameCtrl = TextEditingController(text: widget.doctor['name']?.toString() ?? '');
    final nikCtrl = TextEditingController(text: widget.doctor['nik']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: widget.doctor['phone']?.toString() ?? '');
    final birthDateCtrl = TextEditingController(text: widget.doctor['birth_date']?.toString() ?? '');
    final alumnusCtrl = TextEditingController(text: widget.doctor['alumnus']?.toString() ?? '');
    final strvCtrl = TextEditingController(text: widget.doctor['strv_number']?.toString() ?? '');
    final ktaPdhiCtrl = TextEditingController(text: widget.doctor['kta_pdhi']?.toString() ?? '');
    final sipCtrl = TextEditingController(text: widget.doctor['license']?.toString() ?? '');
    final sipExpiryCtrl = TextEditingController(text: widget.doctor['sip_expiry']?.toString() ?? '');
    final clinicNameCtrl = TextEditingController(text: widget.doctor['clinic_name']?.toString() ?? '');
    final clinicCityCtrl = TextEditingController(text: widget.doctor['clinic_city']?.toString() ?? '');
    final clinicCtrl = TextEditingController(text: _clinicAddress);
    final bioCtrl = TextEditingController(text: widget.doctor['bio']?.toString() ?? '');
    final expCtrl = TextEditingController(text: (widget.doctor['experience'] ?? 0).toString());
    final feeCtrl = TextEditingController(text: (widget.doctor['consultation_fee'] ?? 50000).toString());
    String currentSuratIjin = widget.doctor['surat_ijin']?.toString() ?? '';
    String currentKtpPhoto = widget.doctor['ktp_photo']?.toString() ?? '';
    String currentStrvPhoto = widget.doctor['strv_photo']?.toString() ?? '';
    String currentGender = widget.doctor['gender']?.toString() ?? 'Laki-laki';
    String currentSpecialist = widget.doctor['specialist']?.toString() ?? 'Klinik Umum';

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
          Widget buildDocTile({
            required String title,
            required String currentPath,
            required Future<void> Function() onPick,
          }) {
            final hasFile = currentPath.isNotEmpty && File(currentPath).existsSync();
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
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
                        if (hasFile) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(currentPath),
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
                                Text(
                                  title,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                                Text(
                                  currentPath.split(Platform.pathSeparator).last,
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
                          Expanded(
                            child: Text(
                              'Belum ada $title',
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ),
                        ],
                        ElevatedButton(
                          onPressed: onPick,
                          style: ElevatedButton.styleFrom(
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            backgroundColor: const Color(0xFF45A5C7),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: Text(
                            hasFile ? 'Ganti' : 'Unggah',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }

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
                      const Row(
                        children: [
                          Icon(Icons.admin_panel_settings_outlined, color: Color(0xFF45A5C7)),
                          SizedBox(width: 8),
                          Text(
                            'Edit Data Dokter (Admin)',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF0F2646)),
                          ),
                        ],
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
                      _buildModalField('Nama Lengkap & Gelar Dokter', nameCtrl, Icons.person),

                      // NIK KTP
                      _buildModalField(
                        'Nomor Induk Kependudukan (NIK KTP)',
                        nikCtrl,
                        Icons.credit_card_outlined,
                        hint: '16 digit NIK',
                        keyboardType: TextInputType.number,
                      ),
                      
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
                                    suffixIcon: const Icon(Icons.calendar_month, color: Color(0xFF45A5C7), size: 20),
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
                      _buildModalField('Lulusan Perguruan Tinggi (S.Ked + drh)', alumnusCtrl, Icons.school_outlined,
                          hint: 'Contoh: Universitas Gadjah Mada (UGM)'),

                      // Nomor STRV
                      _buildModalField('Nomor STRV (Surat Tanda Registrasi)', strvCtrl, Icons.assignment_turned_in_outlined,
                          hint: 'Contoh: 12.34.5.6.78901'),

                      // Nomor KTA PDHI
                      _buildModalField('Nomor Anggota & Cabang KTA PDHI', ktaPdhiCtrl, Icons.card_membership_outlined,
                          hint: 'Contoh: PDHI Cabang Jatim I - 04512'),

                      // Nomor SIP
                      _buildModalField('Nomor SIP Vet (Surat Izin Praktik)', sipCtrl, Icons.verified_user_outlined,
                          hint: 'Contoh: 503/SIP-VET/012/2023'),

                      // Masa Berlaku SIP
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Masa Berlaku SIP Vet',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                            ),
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: () async {
                                final now = DateTime.now();
                                final picked = await showDatePicker(
                                  context: modalCtx,
                                  initialDate: DateTime(now.year + 2, now.month, now.day),
                                  firstDate: DateTime(now.year - 2),
                                  lastDate: DateTime(now.year + 20),
                                );
                                if (picked != null) {
                                  const months = [
                                    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
                                    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
                                  ];
                                  setModalState(() {
                                    sipExpiryCtrl.text = '${picked.day} ${months[picked.month - 1]} ${picked.year}';
                                  });
                                }
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: IgnorePointer(
                                child: TextFormField(
                                  controller: sipExpiryCtrl,
                                  decoration: InputDecoration(
                                    hintText: 'Pilih masa berlaku SIP',
                                    prefixIcon: const Icon(Icons.event_available_outlined, color: Color(0xFF7A93AA), size: 20),
                                    suffixIcon: const Icon(Icons.calendar_month, color: Color(0xFF45A5C7), size: 20),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Nama Klinik
                      _buildModalField('Nama Klinik / Rumah Sakit Praktik Utama', clinicNameCtrl, Icons.apartment_outlined,
                          hint: 'Contoh: Klinik Hewan PetCare Surabaya'),

                      // Kota Penerbit SIP
                      _buildModalField('Kota / Kabupaten Domisili Penerbit SIP', clinicCityCtrl, Icons.location_city_outlined,
                          hint: 'Contoh: Kota Surabaya'),

                      // Alamat Tempat Praktik
                      _buildModalField('Alamat Lengkap Tempat Praktik', clinicCtrl, Icons.location_on_outlined,
                          hint: 'Jl. Raya Darmo No. 45, Surabaya'),

                      // Berkas Foto KTP
                      buildDocTile(
                        title: 'Berkas Foto KTP Dokter',
                        currentPath: currentKtpPhoto,
                        onPick: () async {
                          final picker = ImagePicker();
                          final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
                          if (picked != null) {
                            setModalState(() => currentKtpPhoto = picked.path);
                          }
                        },
                      ),

                      // Berkas Foto STRV / KTA
                      buildDocTile(
                        title: 'Berkas Foto STRV / KTA PDHI Aktif',
                        currentPath: currentStrvPhoto,
                        onPick: () async {
                          final picker = ImagePicker();
                          final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
                          if (picked != null) {
                            setModalState(() => currentStrvPhoto = picked.path);
                          }
                        },
                      ),

                      // Berkas Dokumen Surat Ijin (SIP Vet)
                      buildDocTile(
                        title: 'Berkas Foto Dokumen Surat Ijin (SIP Vet)',
                        currentPath: currentSuratIjin,
                        onPick: () async {
                          final picker = ImagePicker();
                          final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
                          if (picked != null) {
                            setModalState(() => currentSuratIjin = picked.path);
                          }
                        },
                      ),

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

                      // Nomor Telepon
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
                      _buildModalField('Biografi Singkat', bioCtrl, Icons.notes, maxLines: 3, hint: 'Profil singkat dokter'),

                      const SizedBox(height: 20),

                      // Tombol Simpan
                      ElevatedButton(
                        onPressed: () async {
                          final exp = int.tryParse(expCtrl.text.trim()) ?? (widget.doctor['experience'] as int? ?? 0);
                          final fee = double.tryParse(feeCtrl.text.trim()) ?? ((widget.doctor['consultation_fee'] as num?)?.toDouble() ?? 50000.0);
                          final userId = widget.doctor['user_id'] as int? ?? (widget.doctor['id'] as int? ?? _doctorId);

                          final messenger = ScaffoldMessenger.of(context);
                          await DatabaseHelper.instance.updateDoctorProfile(
                            doctorId: _doctorId,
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
                            nik: nikCtrl.text.trim(),
                            strvNumber: strvCtrl.text.trim(),
                            ktaPdhi: ktaPdhiCtrl.text.trim(),
                            sipExpiry: sipExpiryCtrl.text.trim(),
                            clinicName: clinicNameCtrl.text.trim(),
                            clinicCity: clinicCityCtrl.text.trim(),
                            ktpPhoto: currentKtpPhoto,
                            strvPhoto: currentStrvPhoto,
                            experience: exp,
                            consultationFee: fee,
                            bio: bioCtrl.text.trim(),
                          );

                          if (modalCtx.mounted) {
                            Navigator.pop(modalCtx);
                          }
                          if (mounted) {
                            setState(() {
                              widget.doctor['name'] = nameCtrl.text.trim();
                              widget.doctor['phone'] = phoneCtrl.text.trim();
                              widget.doctor['gender'] = currentGender;
                              widget.doctor['specialist'] = currentSpecialist;
                              widget.doctor['license'] = sipCtrl.text.trim();
                              widget.doctor['clinic_address'] = clinicCtrl.text.trim();
                              _clinicAddress = clinicCtrl.text.trim();
                              widget.doctor['birth_date'] = birthDateCtrl.text.trim();
                              widget.doctor['alumnus'] = alumnusCtrl.text.trim();
                              widget.doctor['surat_ijin'] = currentSuratIjin;
                              widget.doctor['nik'] = nikCtrl.text.trim();
                              widget.doctor['strv_number'] = strvCtrl.text.trim();
                              widget.doctor['kta_pdhi'] = ktaPdhiCtrl.text.trim();
                              widget.doctor['sip_expiry'] = sipExpiryCtrl.text.trim();
                              widget.doctor['clinic_name'] = clinicNameCtrl.text.trim();
                              widget.doctor['clinic_city'] = clinicCityCtrl.text.trim();
                              widget.doctor['ktp_photo'] = currentKtpPhoto;
                              widget.doctor['strv_photo'] = currentStrvPhoto;
                              widget.doctor['experience'] = exp;
                              widget.doctor['consultation_fee'] = fee;
                              widget.doctor['bio'] = bioCtrl.text.trim();
                              _wasModified = true;
                            });
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('Data dokter berhasil diperbarui oleh Admin!'),
                                backgroundColor: Color(0xFF2E7D32),
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF45A5C7),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 50),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Simpan Perubahan Data', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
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

  void _viewImageFullScreen(BuildContext context, String path, String title) {
    if (path.isEmpty || !File(path).existsSync()) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Container(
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
      ),
    );
  }

  Widget _buildDocInspectionTile(
    BuildContext context, {
    required String title,
    required String path,
    required String doctorName,
    required IconData icon,
  }) {
    final bool hasFile = path.isNotEmpty && File(path).existsSync();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: const Color(0xFF45A5C7), size: 18),
            const SizedBox(width: 10),
            Text(
              title,
              style: const TextStyle(fontSize: 12, color: Color(0xFF7A93AA)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (hasFile)
          InkWell(
            onTap: () => _viewImageFullScreen(context, path, '$title ($doctorName)'),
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
                      File(path),
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$title Fisik Terlampir',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F2646)),
                        ),
                        const Text(
                          'Ketuk untuk memeriksa berkas asli (zoom)',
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
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: Color(0xFF7A93AA), size: 18),
                const SizedBox(width: 8),
                Text(
                  'Berkas fisik $title belum dilampirkan',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF7A93AA)),
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final rawName = widget.doctor['name']?.toString() ?? 'Dokter Hewan';
    final name = rawName.startsWith('drh.') ? 'Drh.${rawName.substring(4)}' : rawName;
    final nik = widget.doctor['nik']?.toString() ?? '';
    final strvNumber = widget.doctor['strv_number']?.toString() ?? '';
    final ktaPdhi = widget.doctor['kta_pdhi']?.toString() ?? '';
    final sipExpiry = widget.doctor['sip_expiry']?.toString() ?? '';
    final clinicName = widget.doctor['clinic_name']?.toString() ?? '';
    final clinicCity = widget.doctor['clinic_city']?.toString() ?? '';
    final ktpPhoto = widget.doctor['ktp_photo']?.toString() ?? '';
    final strvPhoto = widget.doctor['strv_photo']?.toString() ?? '';
    final email = _doctorEmail.isNotEmpty && _doctorEmail != '-'
        ? _doctorEmail
        : (widget.doctor['email']?.toString() ?? '-');
    final phone = widget.doctor['phone']?.toString() ?? '-';
    final specialist = widget.doctor['specialist']?.toString() ?? 'Klinik Umum';
    final license = widget.doctor['license']?.toString() ?? '-';
    final alumnus = widget.doctor['alumnus']?.toString() ?? '';
    final birthDate = widget.doctor['birth_date']?.toString() ?? '';
    final suratIjin = widget.doctor['surat_ijin']?.toString() ?? '';
    final gender = widget.doctor['gender']?.toString() ?? 'Laki-laki';
    final experience = widget.doctor['experience']?.toString() ?? '0';
    final bio = widget.doctor['bio']?.toString() ?? '-';
    final photo = widget.doctor['photo']?.toString() ?? '';
    final feeNum = (widget.doctor['consultation_fee'] as num?)?.toDouble() ?? 50000.0;
    final formattedFee = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(feeNum);
    final rating = (widget.doctor['rating'] as num?)?.toDouble() ?? 5.0;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        // Return modified state when user pops
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF0F2646), size: 20),
            onPressed: () => Navigator.pop(context, _wasModified),
          ),
          title: const Text(
            'Detail Dokter',
            style: TextStyle(color: Color(0xFF0F2646), fontWeight: FontWeight.w800, fontSize: 18),
          ),
          centerTitle: true,
          actions: [
            TextButton.icon(
              onPressed: _showEditDoctorModal,
              icon: const Icon(Icons.edit_outlined, color: Color(0xFF45A5C7), size: 18),
              label: const Text(
                'Edit Data',
                style: TextStyle(
                  color: Color(0xFF45A5C7),
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
            IconButton(
              onPressed: _isLoading ? null : _deleteFromDatabase,
              tooltip: 'Hapus Akun Dokter',
              icon: Icon(Icons.delete_outline_rounded, color: Colors.red.shade700, size: 22),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // HEADER CARD (FOTO, NAMA, STATUS)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE0E5EC)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 46,
                            backgroundColor: const Color(0xFFE6F4F8),
                            backgroundImage: photo.isNotEmpty && File(photo).existsSync()
                                ? FileImage(File(photo))
                                : null,
                            child: photo.isEmpty || !File(photo).existsSync()
                                ? const Icon(Icons.person, size: 48, color: Color(0xFF45A5C7))
                                : null,
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: _isVerified
                                    ? const Color(0xFF2E7D32)
                                    : (_isRejected ? Colors.red.shade700 : Colors.orange),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                              child: Icon(
                                _isVerified
                                    ? Icons.check
                                    : (_isRejected ? Icons.close : Icons.hourglass_top_rounded),
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F2646),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        email,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF7A93AA),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Status Badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: _isVerified
                              ? Colors.green.shade50
                              : (_isRejected ? Colors.red.shade50 : Colors.amber.shade50),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _isVerified
                                ? Colors.green.shade200
                                : (_isRejected ? Colors.red.shade200 : Colors.amber.shade300),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _isVerified
                                  ? Icons.check_circle
                                  : (_isRejected ? Icons.cancel : Icons.hourglass_top_rounded),
                              size: 16,
                              color: _isVerified
                                  ? Colors.green.shade700
                                  : (_isRejected ? Colors.red.shade700 : Colors.orange.shade800),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _isVerified
                                  ? 'Status: Aktif'
                                  : (_isRejected
                                      ? 'Status: Non-Aktif'
                                      : 'Status: Non-Aktif (Belum Terverifikasi)'),
                              style: TextStyle(
                                color: _isVerified
                                    ? Colors.green.shade800
                                    : (_isRejected ? Colors.red.shade800 : Colors.orange.shade900),
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // SECTION 1: LEGALITAS & KREDENSIAL VETERINER
                _buildSectionCard(
                  title: 'Legalitas & Kredensial Veteriner',
                  icon: Icons.badge_outlined,
                  children: [
                    _buildInfoRow(
                      icon: Icons.credit_card_outlined,
                      label: 'Nomor Induk Kependudukan (NIK KTP)',
                      value: nik.isNotEmpty ? nik : 'Belum diisi',
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.school_outlined,
                      label: 'Lulusan Perguruan Tinggi (S.Ked + drh)',
                      value: alumnus.isNotEmpty ? alumnus : 'Belum diisi',
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.assignment_turned_in_outlined,
                      label: 'Nomor STRV (Registrasi Veteriner Aktif)',
                      value: strvNumber.isNotEmpty ? strvNumber : 'Belum diisi',
                      isHighlight: true,
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.card_membership_outlined,
                      label: 'Nomor Anggota & Cabang KTA PDHI',
                      value: ktaPdhi.isNotEmpty ? ktaPdhi : 'Belum diisi',
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.verified_user_outlined,
                      label: 'Nomor SIP Vet (Surat Izin Praktik)',
                      value: license,
                      isHighlight: true,
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.event_available_outlined,
                      label: 'Masa Berlaku SIP Vet',
                      value: sipExpiry.isNotEmpty ? sipExpiry : 'Belum ditentukan',
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.medical_services_outlined,
                      label: 'Bidang Spesialisasi',
                      value: specialist,
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.work_history_outlined,
                      label: 'Pengalaman Praktik',
                      value: '$experience Tahun',
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.payments_outlined,
                      label: 'Biaya Konsultasi',
                      value: formattedFee,
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.star_outline,
                      label: 'Rating Performa',
                      value: '$rating / 5.0 ⭐',
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // SECTION 2: KLINIK & TEMPAT PRAKTIK
                _buildSectionCard(
                  title: 'Fasilitas & Tempat Praktik',
                  icon: Icons.local_hospital_outlined,
                  children: [
                    _buildInfoRow(
                      icon: Icons.apartment_outlined,
                      label: 'Klinik / Rumah Sakit Praktik Utama',
                      value: clinicName.isNotEmpty ? clinicName : 'Belum diisi',
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.location_city_outlined,
                      label: 'Kota / Domisili Penerbit SIP',
                      value: clinicCity.isNotEmpty ? clinicCity : 'Belum diisi',
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.place_outlined,
                      label: 'Alamat Lengkap Praktik',
                      value: _clinicAddress.isNotEmpty ? _clinicAddress : 'Belum diisi',
                      action: IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF45A5C7)),
                        onPressed: _editClinicAddressDialog,
                        tooltip: 'Ubah Tempat Klinik',
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // SECTION 3: DOKUMEN BUKTI FISIK & VERIFIKASI RESMI
                _buildSectionCard(
                  title: 'Dokumen Persyaratan & Verifikasi',
                  icon: Icons.folder_shared_outlined,
                  children: [
                    _buildDocInspectionTile(
                      context,
                      title: 'Foto e-KTP Dokter',
                      path: ktpPhoto,
                      doctorName: name,
                      icon: Icons.badge_outlined,
                    ),
                    const Divider(height: 24),
                    _buildDocInspectionTile(
                      context,
                      title: 'Dokumen STRV / KTA PDHI Aktif',
                      path: strvPhoto,
                      doctorName: name,
                      icon: Icons.card_membership_outlined,
                    ),
                    const Divider(height: 24),
                    _buildDocInspectionTile(
                      context,
                      title: 'Dokumen SIP Vet Asli',
                      path: suratIjin,
                      doctorName: name,
                      icon: Icons.verified_outlined,
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // SECTION 2: IDENTITAS & KONTAK
                _buildSectionCard(
                  title: 'Informasi Kontak & Identitas',
                  icon: Icons.person_outline,
                  children: [
                    _buildInfoRow(
                      icon: Icons.cake_outlined,
                      label: 'Tanggal Lahir',
                      value: birthDate.isNotEmpty ? birthDate : 'Belum diisi',
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.email_outlined,
                      label: 'Email Terdaftar',
                      value: email,
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.phone_outlined,
                      label: 'Nomor WhatsApp / Telepon',
                      value: phone,
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: gender == 'Perempuan' ? Icons.female : Icons.male,
                      label: 'Jenis Kelamin',
                      value: gender,
                      iconColor: gender == 'Perempuan' ? const Color(0xFFE91E63) : const Color(0xFF1E88E5),
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.location_on_outlined,
                      label: 'Domisili / Lokasi Praktik',
                      value: _clinicAddress.isNotEmpty ? _clinicAddress : 'Belum diisi',
                      iconColor: const Color(0xFFE53935),
                      action: IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF45A5C7)),
                        onPressed: _editClinicAddressDialog,
                        tooltip: 'Ubah Domisili',
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // SECTION 3: BIO DOKTER
                _buildSectionCard(
                  title: 'Bio & Profil Singkat',
                  icon: Icons.info_outline,
                  children: [
                    Text(
                      bio.isNotEmpty ? bio : 'Tidak ada keterangan bio tambahan.',
                      style: const TextStyle(color: Color(0xFF475569), fontSize: 13, height: 1.5),
                    ),
                  ],
                ),

                const SizedBox(height: 32),

                // TOMBOL UTAMA AKSI (TERIMA / TOLAK / NONAKTIFKAN / HAPUS AKUN)
                if (!_isVerified && !_isRejected)
                  Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _isLoading ? null : _rejectRegistration,
                              icon: const Icon(Icons.cancel_outlined, color: Colors.white, size: 20),
                              label: const Text(
                                'Tolak Registrasi',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                              ),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(double.infinity, 52),
                                backgroundColor: Colors.red.shade600,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                elevation: 0,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _isLoading ? null : () => _toggleStatus(true),
                              icon: const Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
                              label: const Text(
                                'Terima & Verifikasi',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                              ),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(double.infinity, 52),
                                backgroundColor: const Color(0xFF2E7D32),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                elevation: 0,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _isLoading ? null : _deleteFromDatabase,
                        icon: Icon(Icons.delete_forever_outlined, color: Colors.red.shade700, size: 20),
                        label: Text(
                          'Hapus Akun Dokter',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.red.shade700),
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48),
                          side: BorderSide(color: Colors.red.shade300),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ],
                  )
                else if (!_isVerified && _isRejected)
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _isLoading ? null : _deleteFromDatabase,
                          icon: const Icon(Icons.delete_forever_outlined, color: Colors.white, size: 20),
                          label: const Text(
                            'Hapus Akun Dokter',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                          ),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 52),
                            backgroundColor: Colors.red.shade700,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 0,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _isLoading ? null : () => _toggleStatus(true),
                          icon: const Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
                          label: const Text(
                            'Aktifkan Dokter',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                          ),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 52),
                            backgroundColor: const Color(0xFF2E7D32),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _isLoading ? null : () => _toggleStatus(false),
                          icon: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(
                                  Icons.block,
                                  color: Colors.white,
                                  size: 20,
                                ),
                          label: const Text(
                            'Nonaktifkan Dokter',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                          ),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 52),
                            backgroundColor: Colors.orange.shade800,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 0,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _isLoading ? null : _deleteFromDatabase,
                          icon: const Icon(Icons.delete_forever_outlined, color: Colors.white, size: 20),
                          label: const Text(
                            'Hapus Akun Dokter',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                          ),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 52),
                            backgroundColor: Colors.red.shade700,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ],
                  ),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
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
        border: Border.all(color: const Color(0xFFE0E5EC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF45A5C7), size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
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

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    Color? iconColor,
    bool isHighlight = false,
    Widget? action,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 20, color: iconColor ?? const Color(0xFF7A93AA)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 12),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  color: isHighlight ? const Color(0xFF45A5C7) : const Color(0xFF0F2646),
                  fontWeight: isHighlight ? FontWeight.bold : FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
        if (action != null) action,
      ],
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
}
