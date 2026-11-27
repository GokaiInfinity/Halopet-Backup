import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../database/database_helper.dart';
import '../../providers/auth_provider.dart';
import '../../services/email_service.dart';

class AdminUserDetailScreen extends StatefulWidget {
  final Map<String, dynamic> adminUser;

  const AdminUserDetailScreen({super.key, required this.adminUser});

  @override
  State<AdminUserDetailScreen> createState() => _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState extends State<AdminUserDetailScreen> {
  late bool _isVerified;
  late bool _isRejected;
  bool _isLoading = false;
  bool _wasModified = false;

  @override
  void initState() {
    super.initState();
    final verifiedVal = widget.adminUser['user_verified'] ?? widget.adminUser['verified'];
    _isVerified = (verifiedVal == 1 || verifiedVal == true);
    _isRejected = (verifiedVal == -1 || verifiedVal == '-1');
  }

  int get _adminId {
    return widget.adminUser['user_id'] as int? ??
        widget.adminUser['id'] as int? ??
        0;
  }

  Future<void> _toggleStatus(bool newStatus) async {
    final name = widget.adminUser['name']?.toString() ?? 'Administrator';
    final email = widget.adminUser['email']?.toString() ?? '';
    final title = newStatus ? 'Terima & Aktifkan Admin?' : 'Nonaktifkan Admin?';
    final content = newStatus
        ? 'Akun admin $name akan diterima, diverifikasi, dan dapat langsung mengakses dashboard sistem HaloPet.'
        : 'Akun admin $name akan dinonaktifkan sementara dan tidak dapat mengakses dashboard sistem.';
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
                    ? 'Contoh: Selamat bertugas! Surat Tugas & NIP Anda telah terverifikasi lengkap.'
                    : 'Contoh: Akun dinonaktifkan sementara untuk evaluasi berkala...',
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

    if (email.isNotEmpty && mounted) {
      await EmailService.ensureSmtpConfigured(context);
    }

    setState(() => _isLoading = true);
    try {
      final newVerifiedVal = newStatus ? 1 : -1;
      await DatabaseHelper.instance.updateUserVerification(_adminId, newVerifiedVal);

      setState(() {
        _isVerified = newStatus;
        _isRejected = !newStatus;
        widget.adminUser['verified'] = newVerifiedVal;
        widget.adminUser['user_verified'] = newVerifiedVal;
        _wasModified = true;
      });

      bool emailSent = false;
      if (email.isNotEmpty) {
        emailSent = await EmailService.sendVerificationResultEmail(
          toEmail: email,
          name: name,
          role: 'admin',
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
                    ? 'Registrasi admin diterima & email penerimaan berhasil dikirim ke $email!'
                    : 'Registrasi admin diterima & akun telah diaktifkan!')
                : (emailSent
                    ? 'Akun admin dinonaktifkan & email pemberitahuan dikirim ke $email.'
                    : 'Akun admin telah dinonaktifkan.')),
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
    final name = widget.adminUser['name']?.toString() ?? 'Administrator';
    final email = widget.adminUser['email']?.toString() ?? '';
    final reasonCtrl = TextEditingController();

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Tolak Registrasi Admin?', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pendaftaran akun admin $name akan ditolak dan sistem akan mengirimkan email pemberitahuan penolakan.',
              style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 13.5),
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
                hintText: 'Contoh: NIP atau Surat Tugas Staf tidak sesuai / kurang jelas...',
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

    if (email.isNotEmpty && mounted) {
      await EmailService.ensureSmtpConfigured(context);
    }

    setState(() => _isLoading = true);
    try {
      await DatabaseHelper.instance.updateUserVerification(_adminId, -1);

      setState(() {
        _isVerified = false;
        _isRejected = true;
        widget.adminUser['verified'] = -1;
        widget.adminUser['user_verified'] = -1;
        _wasModified = true;
      });

      bool emailSent = false;
      if (email.isNotEmpty) {
        emailSent = await EmailService.sendVerificationResultEmail(
          toEmail: email,
          name: name,
          role: 'admin',
          isApproved: false,
          isRejection: true,
          reason: reasonCtrl.text.trim(),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(emailSent
                ? 'Registrasi admin ditolak & email penolakan dikirim ke $email.'
                : 'Registrasi admin telah ditolak.'),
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
    final name = widget.adminUser['name']?.toString() ?? 'Administrator';
    final email = widget.adminUser['email']?.toString() ?? '-';

    if (email.trim().toLowerCase() == 'admin@halopet.com') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Akun Owner / Super Admin utama (admin@halopet.com) tidak dapat dihapus.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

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
                'Hapus Akun Admin?',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFF0F2646)),
              ),
            ),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus akun admin "$name" ($email) secara permanen dari sistem & database?\n\nTindakan ini tidak dapat dibatalkan.',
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
      await DatabaseHelper.instance.deleteUserRegistration(_adminId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Akun admin "$name" berhasil dihapus secara permanen.'),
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

  void _showEditAdminModal() {
    final nameCtrl = TextEditingController(text: widget.adminUser['name']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: widget.adminUser['phone']?.toString() ?? '');
    final nipCtrl = TextEditingController(text: widget.adminUser['nip']?.toString() ?? '');

    final List<String> deptOptions = [
      'Operasional & Layanan',
      'Verifikasi Medis & Mitra',
      'Keuangan & Transaksi',
      'Customer Support & Tiket',
      'IT & Sistem Administrator',
    ];
    String selectedDept = widget.adminUser['department']?.toString() ?? 'Operasional & Layanan';
    if (!deptOptions.contains(selectedDept) && selectedDept.isNotEmpty) {
      deptOptions.insert(0, selectedDept);
    } else if (selectedDept.isEmpty) {
      selectedDept = deptOptions.first;
    }

    String currentPhoto = widget.adminUser['photo']?.toString() ?? '';
    String currentSuratTugas = widget.adminUser['surat_tugas']?.toString() ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Future<void> pickDoc(String type) async {
              final picker = ImagePicker();
              final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
              if (picked != null) {
                setModalState(() {
                  if (type == 'photo') currentPhoto = picked.path;
                  if (type == 'surat_tugas') currentSuratTugas = picked.path;
                });
              }
            }

            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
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
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Edit Data & Kredensial Admin',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F2646)),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Color(0xFF7A93AA)),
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
                        _buildModalField('Nama Lengkap Admin', nameCtrl, Icons.person_outline),
                        _buildModalField('Nomor Induk Pegawai (NIP / ID Staf)', nipCtrl, Icons.badge_outlined),
                        _buildModalField('Nomor WhatsApp / Telepon', phoneCtrl, Icons.phone_outlined, isNumber: true),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Divisi / Departemen',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                              ),
                              const SizedBox(height: 6),
                              DropdownButtonFormField<String>(
                                value: selectedDept,
                                items: deptOptions
                                    .map((d) => DropdownMenuItem(value: d, child: Text(d, style: const TextStyle(fontSize: 14))))
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) setModalState(() => selectedDept = val);
                                },
                                decoration: InputDecoration(
                                  prefixIcon: const Icon(Icons.business_outlined, size: 18, color: Color(0xFF45A5C7)),
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Dokumen & Foto Staf',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF45A5C7)),
                        ),
                        const SizedBox(height: 10),
                        _buildDocPickerTile('Foto Profil Admin', currentPhoto, () => pickDoc('photo')),
                        _buildDocPickerTile('Surat Tugas / SK Penunjukan Staf', currentSuratTugas, () => pickDoc('surat_tugas')),
                      ],
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.only(
                      left: 20,
                      right: 20,
                      top: 12,
                      bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(top: BorderSide(color: Color(0xFFE0E5EC))),
                    ),
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        Navigator.pop(modalCtx);
                        setState(() => _isLoading = true);
                        try {
                          await DatabaseHelper.instance.updateAdminProfile(
                            userId: _adminId,
                            name: nameCtrl.text.trim(),
                            phone: phoneCtrl.text.trim(),
                            nip: nipCtrl.text.trim(),
                            department: selectedDept,
                            photo: currentPhoto,
                            suratTugas: currentSuratTugas,
                          );
                          setState(() {
                            widget.adminUser['name'] = nameCtrl.text.trim();
                            widget.adminUser['phone'] = phoneCtrl.text.trim();
                            widget.adminUser['nip'] = nipCtrl.text.trim();
                            widget.adminUser['department'] = selectedDept;
                            widget.adminUser['photo'] = currentPhoto;
                            widget.adminUser['surat_tugas'] = currentSuratTugas;
                            _wasModified = true;
                          });
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Data akun admin berhasil diperbarui!'),
                                backgroundColor: Color(0xFF2E7D32),
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Gagal memperbarui data admin: $e'), backgroundColor: Colors.red),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _isLoading = false);
                        }
                      },
                      icon: const Icon(Icons.save_outlined, color: Colors.white),
                      label: const Text(
                        'Simpan Perubahan Data Admin',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                      ),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 50),
                        backgroundColor: const Color(0xFF45A5C7),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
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

  Widget _buildModalField(String label, TextEditingController controller, IconData icon, {bool isNumber = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            keyboardType: isNumber ? TextInputType.number : TextInputType.text,
            decoration: InputDecoration(
              prefixIcon: Icon(icon, size: 18, color: const Color(0xFF45A5C7)),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocPickerTile(String title, String path, VoidCallback onPick) {
    final exists = path.isNotEmpty && File(path).existsSync();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: exists ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: exists ? Colors.green.shade300 : const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Icon(
            exists ? Icons.check_circle : Icons.upload_file_outlined,
            color: exists ? Colors.green : const Color(0xFF7A93AA),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF0F2646))),
                Text(
                  exists ? 'File tersedia (Ketuk Ubah untuk mengganti)' : 'Belum ada file diunggah',
                  style: TextStyle(fontSize: 11, color: exists ? Colors.green.shade700 : const Color(0xFF94A3B8)),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: onPick,
            icon: const Icon(Icons.folder_open, size: 16),
            label: Text(exists ? 'Ubah' : 'Pilih'),
          ),
        ],
      ),
    );
  }

  void _showDocumentPreview(BuildContext context, String title, String imagePath) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Color(0xFF0F2646),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Color(0xFF7A93AA)),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: InteractiveViewer(
                      child: Image.file(
                        File(imagePath),
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Padding(
                          padding: EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.broken_image_outlined, size: 48, color: Colors.grey),
                              SizedBox(height: 12),
                              Text('Gagal memuat gambar dokumen.'),
                            ],
                          ),
                        ),
                      ),
                    ),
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
    required String adminName,
    required IconData icon,
  }) {
    final hasFile = path.isNotEmpty && File(path).existsSync();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: hasFile ? const Color(0xFFE8F5E9) : const Color(0xFFFFF8E1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: hasFile ? const Color(0xFF2E7D32) : const Color(0xFFF57C00),
            size: 22,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F2646),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                hasFile ? 'Dokumen terlampir & siap diperiksa' : 'Dokumen belum dilampirkan',
                style: TextStyle(
                  fontSize: 12,
                  color: hasFile ? const Color(0xFF2E7D32) : const Color(0xFFE65100),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        if (hasFile)
          ElevatedButton.icon(
            onPressed: () => _showDocumentPreview(context, '$title - $adminName', path),
            icon: const Icon(Icons.visibility_outlined, size: 15, color: Colors.white),
            label: const Text('Lihat', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF45A5C7),
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              elevation: 0,
            ),
          )
        else
          TextButton.icon(
            onPressed: _showEditAdminModal,
            icon: const Icon(Icons.upload_file, size: 15),
            label: const Text('Unggah', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF45A5C7),
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = context.watch<AuthProvider>().user?.id;
    final isSelf = currentUserId != null && currentUserId == _adminId;

    final name = widget.adminUser['name']?.toString() ?? 'Administrator';
    final email = widget.adminUser['email']?.toString() ?? '-';
    final isTargetOwner = email.trim().toLowerCase() == 'admin@halopet.com';
    final phone = widget.adminUser['phone']?.toString() ?? '-';
    final photo = widget.adminUser['photo']?.toString() ?? '';
    final nip = widget.adminUser['nip']?.toString() ?? '';
    final department = widget.adminUser['department']?.toString() ?? 'Operasional & Layanan';
    final suratTugas = widget.adminUser['surat_tugas']?.toString() ?? '';
    final rawCreatedAt = widget.adminUser['created_at']?.toString() ?? '';

    String formattedDate = 'Belum tercatat';
    if (rawCreatedAt.isNotEmpty) {
      try {
        final dt = DateTime.parse(rawCreatedAt);
        formattedDate = DateFormat('dd MMMM yyyy, HH:mm', 'id_ID').format(dt);
      } catch (_) {
        formattedDate = rawCreatedAt.split('T').first;
      }
    }

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {},
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F9FC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF0F2646), size: 18),
            onPressed: () => Navigator.pop(context, _wasModified),
          ),
          title: Text(
            isTargetOwner ? 'Detail Owner (Super Admin)' : 'Detail Admin',
            style: const TextStyle(color: Color(0xFF0F2646), fontWeight: FontWeight.w800, fontSize: 18),
          ),
          centerTitle: true,
          actions: [
            TextButton.icon(
              onPressed: _isLoading ? null : _showEditAdminModal,
              icon: const Icon(Icons.edit_note_rounded, color: Color(0xFF45A5C7), size: 20),
              label: const Text(
                'Edit Data',
                style: TextStyle(color: Color(0xFF45A5C7), fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
            if (!isSelf && !isTargetOwner)
              IconButton(
                onPressed: _isLoading ? null : _deleteFromDatabase,
                tooltip: 'Hapus Akun Admin',
                icon: Icon(Icons.delete_outline_rounded, color: Colors.red.shade700, size: 22),
              ),
            const SizedBox(width: 8),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // HEADER CARD (FOTO, NAMA, DIVISI, STATUS)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE0E5EC)),
                    ),
                    child: Column(
                      children: [
                        Stack(
                          children: [
                            CircleAvatar(
                              radius: 46,
                              backgroundColor: const Color(0xFFE8F4FD),
                              backgroundImage: (photo.isNotEmpty && File(photo).existsSync())
                                  ? FileImage(File(photo))
                                  : null,
                              child: (photo.isEmpty || !File(photo).existsSync())
                                  ? const Icon(Icons.admin_panel_settings_outlined, size: 46, color: Color(0xFF0F2646))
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
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6F4F8),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            department,
                            style: const TextStyle(
                              color: Color(0xFF45A5C7),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Status Badge (3 States)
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

                  // SECTION 1: KREDENSIAL & PENUGASAN STAF ADMIN
                  _buildSectionCard(
                    title: 'Kredensial & Penugasan Staf Admin',
                    icon: Icons.badge_outlined,
                    children: [
                      _buildInfoRow(
                        icon: Icons.credit_card_outlined,
                        label: 'Nomor Induk Pegawai (NIP / ID Staf)',
                        value: nip.isNotEmpty ? nip : 'Belum diisi',
                        isHighlight: true,
                      ),
                      const Divider(height: 24),
                      _buildInfoRow(
                        icon: Icons.business_outlined,
                        label: 'Divisi / Departemen Penugasan',
                        value: department,
                      ),
                      const Divider(height: 24),
                      _buildInfoRow(
                        icon: Icons.security_outlined,
                        label: 'Hak Akses & Peran Sistem',
                        value: isTargetOwner
                            ? 'Owner / Super Admin Utama (Verifikator Akun)'
                            : 'Administrator Sistem HaloPet',
                        isHighlight: isTargetOwner,
                      ),
                      const Divider(height: 24),
                      _buildInfoRow(
                        icon: Icons.calendar_today_outlined,
                        label: 'Tanggal Registrasi Akun',
                        value: formattedDate,
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // SECTION 2: DOKUMEN PERSYARATAN & VERIFIKASI
                  _buildSectionCard(
                    title: 'Dokumen Persyaratan & Verifikasi',
                    icon: Icons.folder_shared_outlined,
                    children: [
                      _buildDocInspectionTile(
                        context,
                        title: 'Surat Tugas / SK Penunjukan Staf',
                        path: suratTugas,
                        adminName: name,
                        icon: Icons.assignment_turned_in_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // SECTION 3: INFORMASI KONTAK & IDENTITAS
                  _buildSectionCard(
                    title: 'Informasi Kontak & Identitas',
                    icon: Icons.person_outline,
                    children: [
                      _buildInfoRow(
                        icon: Icons.badge_outlined,
                        label: 'Nama Lengkap Terdaftar',
                        value: name,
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
                    ],
                  ),

                  const SizedBox(height: 32),

                  // TOMBOL UTAMA AKSI (3 STATUS SEPERTI DOKTER + HAPUS AKUN)
                  if (isSelf)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F4F8),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFD0DCE8)),
                      ),
                      child: const Text(
                        'Akun Anda Sendiri (Sedang Aktif Digunakan)',
                        style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF7A93AA), fontSize: 14),
                      ),
                    )
                  else if (isTargetOwner)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F4FD),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFB6E0FE)),
                      ),
                      child: const Text(
                        'Akun Owner / Super Admin Utama (Dilindungi)',
                        style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646), fontSize: 14),
                      ),
                    )
                  else if (!_isVerified && !_isRejected)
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
                            'Hapus Akun Admin',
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
                              'Hapus Akun Admin',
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
                              'Aktifkan Admin',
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
                              'Nonaktifkan Admin',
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
                              'Hapus Akun Admin',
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
                  fontWeight: FontWeight.w800,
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
    bool isHighlight = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18, color: const Color(0xFF7A93AA)),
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
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: isHighlight ? const Color(0xFF45A5C7) : const Color(0xFF0F2646),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
