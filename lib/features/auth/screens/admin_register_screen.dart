import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../app/routes.dart';
import '../../../providers/auth_provider.dart';

class AdminRegisterScreen extends StatefulWidget {
  const AdminRegisterScreen({super.key});

  @override
  State<AdminRegisterScreen> createState() => _AdminRegisterScreenState();
}

class _AdminRegisterScreenState extends State<AdminRegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _nipController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  String _suratTugasPath = '';
  String _selectedDepartment = 'Operasional & Layanan';
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _agreeToTerms = false;

  final List<String> _departmentOptions = [
    'Operasional & Layanan',
    'Verifikasi Medis & Dokter',
    'Manajemen Pengguna & Tiket',
    'Keuangan & Billing',
    'Teknologi Informasi (IT)',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AuthProvider>().clearError();
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _nipController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _pickSuratTugas(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, imageQuality: 85);
      if (picked != null) {
        setState(() {
          _suratTugasPath = picked.path;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal mengakses kamera/galeri.')),
        );
      }
    }
  }

  void _showImageSourcePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Unggah Surat Tugas / Kartu Pegawai',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F2646)),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: Color(0xFF45A5C7)),
                title: const Text('Ambil Foto Kamera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickSuratTugas(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: Color(0xFF45A5C7)),
                title: const Text('Pilih dari Galeri'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickSuratTugas(ImageSource.gallery);
                },
              ),
              if (_suratTugasPath.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text('Hapus Berkas', style: TextStyle(color: Colors.red)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _suratTugasPath = '');
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMissingFieldsAlert(List<String> missingFields) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.warning_amber_rounded, color: Colors.red.shade700, size: 22),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Form Belum Lengkap',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F2646),
                ),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 360),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Mohon lengkapi atau perbaiki data pada form berikut sebelum melanjutkan pendaftaran:',
                  style: TextStyle(fontSize: 13, color: Color(0xFF475569), height: 1.4),
                ),
                const SizedBox(height: 12),
                ...missingFields.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.error_outline_rounded, size: 16, color: Colors.red.shade600),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0F2646),
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F2646),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
            child: const Text(
              'Mengerti, Lengkapi Form',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    _formKey.currentState?.validate();

    final List<String> missingFields = [];
    if (_nameController.text.trim().isEmpty) {
      missingFields.add('Nama Lengkap & Gelar');
    }
    if (_nipController.text.trim().isEmpty) {
      missingFields.add('Nomor Induk Pegawai (NIP) / ID Staf');
    }
    final cleanEmailInput = _emailController.text.trim();
    if (cleanEmailInput.isEmpty) {
      missingFields.add('Email Resmi / Akun');
    } else if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(cleanEmailInput)) {
      missingFields.add('Format Email Resmi tidak valid');
    }
    if (_phoneController.text.trim().isEmpty) {
      missingFields.add('Nomor WhatsApp / HP');
    } else if (_phoneController.text.trim().length < 9) {
      missingFields.add('Nomor WhatsApp / HP (minimal 9 digit)');
    }
    if (_passwordController.text.isEmpty) {
      missingFields.add('Kata Sandi');
    } else if (_passwordController.text.length < 8) {
      missingFields.add('Kata Sandi (minimal 8 karakter)');
    }
    if (_confirmPasswordController.text.isEmpty) {
      missingFields.add('Konfirmasi Kata Sandi');
    } else if (_confirmPasswordController.text != _passwordController.text) {
      missingFields.add('Konfirmasi Kata Sandi (tidak cocok)');
    }
    if (!_agreeToTerms) {
      missingFields.add('Persetujuan Pakta Integritas & Kerahasiaan Admin');
    }

    if (missingFields.isNotEmpty) {
      _showMissingFieldsAlert(missingFields);
      return;
    }

    final auth = context.read<AuthProvider>();
    final cleanEmail = _emailController.text.trim().toLowerCase();

    final success = await auth.sendAdminOtp(
      email: cleanEmail,
      password: _passwordController.text,
      phone: _phoneController.text.trim(),
    );

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kode OTP verifikasi telah dikirim ke Email Anda.')),
      );
      Navigator.pushNamed(
        context,
        AppRoutes.otp,
        arguments: {
          'email': cleanEmail,
          'name': _nameController.text.trim(),
          'password': _passwordController.text,
          'phone': _phoneController.text.trim(),
          'role': 'admin',
          'adminData': {
            'nip': _nipController.text.trim(),
            'department': _selectedDepartment,
            'suratTugas': _suratTugasPath,
          },
        },
      );
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.error ?? 'Pendaftaran admin gagal. Silakan coba lagi.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF0F2646), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Daftar Administrator',
          style: GoogleFonts.chewy(
            color: const Color(0xFF0F2646),
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Info Banner Verifikasi Admin Lain
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F4FD),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFB6E0FE)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.admin_panel_settings, color: Color(0xFF0F2646), size: 28),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Proses Verifikasi Bertingkat 🛡️',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F2646)),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Akun admin yang baru didaftarkan berstatus Menunggu Verifikasi dan harus disetujui oleh Admin lain sebelum dapat digunakan.',
                              style: TextStyle(fontSize: 11.5, color: Color(0xFF4A6572), height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Nama Lengkap
                _buildFieldLabel('Nama Lengkap & Gelar *'),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: _buildInputDecoration(
                    hint: 'Contoh: Ahmad Pratama, S.Kom',
                    icon: Icons.badge_outlined,
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) return 'Nama lengkap tidak boleh kosong';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // NIP / ID Staf
                _buildFieldLabel('Nomor Induk Pegawai (NIP) / ID Staf *'),
                TextFormField(
                  controller: _nipController,
                  decoration: _buildInputDecoration(
                    hint: 'Contoh: ADM-2026-081',
                    icon: Icons.credit_card_outlined,
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) return 'NIP / ID staf tidak boleh kosong';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Divisi / Departemen
                _buildFieldLabel('Divisi / Departemen Admin *'),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE0E5EC)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: _selectedDepartment,
                      icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF7A93AA)),
                      items: _departmentOptions.map((opt) {
                        return DropdownMenuItem<String>(
                          value: opt,
                          child: Text(opt, style: const TextStyle(fontSize: 14, color: Color(0xFF0F2646))),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedDepartment = val);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Email
                _buildFieldLabel('Email Resmi / Akun *'),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: _buildInputDecoration(
                    hint: 'nama@halopet.com',
                    icon: Icons.email_outlined,
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) return 'Email tidak boleh kosong';
                    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(val.trim())) {
                      return 'Format email tidak valid';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Nomor Telepon / WhatsApp
                _buildFieldLabel('Nomor WhatsApp / HP *'),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: _buildInputDecoration(
                    hint: '081234567890',
                    icon: Icons.phone_outlined,
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) return 'Nomor HP tidak boleh kosong';
                    if (val.trim().length < 9) return 'Nomor HP terlalu pendek';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Unggah Dokumen Surat Tugas / ID Card
                _buildFieldLabel('Surat Tugas / Tanda Pengenal Staf (Opsional)'),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      if (_suratTugasPath.isNotEmpty && File(_suratTugasPath).existsSync()) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            File(_suratTugasPath),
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
                              const Text('Dokumen Terlampir', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              Text(
                                _suratTugasPath.split(Platform.pathSeparator).last,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        const Icon(Icons.description_outlined, color: Colors.grey, size: 36),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Belum ada berkas terlampir',
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ),
                      ],
                      ElevatedButton(
                        onPressed: _showImageSourcePicker,
                        style: ElevatedButton.styleFrom(
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          backgroundColor: const Color(0xFF45A5C7),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: Text(
                          _suratTugasPath.isNotEmpty ? 'Ganti' : 'Unggah',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Password
                _buildFieldLabel('Kata Sandi *'),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: _buildInputDecoration(
                    hint: 'Minimal 8 karakter',
                    icon: Icons.lock_outline,
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: const Color(0xFF7A93AA)),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  validator: (val) {
                    if (val == null || val.length < 8) return 'Kata sandi minimal 8 karakter';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Konfirmasi Password
                _buildFieldLabel('Konfirmasi Kata Sandi *'),
                TextFormField(
                  controller: _confirmPasswordController,
                  obscureText: _obscureConfirmPassword,
                  decoration: _buildInputDecoration(
                    hint: 'Ulangi kata sandi',
                    icon: Icons.lock_outline,
                    suffixIcon: IconButton(
                      icon: Icon(_obscureConfirmPassword ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: const Color(0xFF7A93AA)),
                      onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                    ),
                  ),
                  validator: (val) {
                    if (val != _passwordController.text) return 'Konfirmasi kata sandi tidak cocok';
                    return null;
                  },
                ),
                const SizedBox(height: 20),

                // Checkbox Pakta Integritas
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Checkbox(
                        value: _agreeToTerms,
                        activeColor: const Color(0xFF45A5C7),
                        onChanged: (val) => setState(() => _agreeToTerms = val ?? false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Saya menyetujui Pakta Integritas & Kerahasiaan Data Administrator HaloPet serta bersedia diverifikasi oleh Admin yang berwenang.',
                        style: TextStyle(fontSize: 12, color: Color(0xFF7A93AA), height: 1.4),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                // Tombol Submit
                ElevatedButton(
                  onPressed: auth.loading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 52),
                    backgroundColor: const Color(0xFF0F2646),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: auth.loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text(
                          'Daftar Sebagai Admin',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
      ),
    );
  }

  InputDecoration _buildInputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFFB0C4D9), fontSize: 14),
      prefixIcon: Icon(icon, color: const Color(0xFF7A93AA), size: 20),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF45A5C7))),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }
}
