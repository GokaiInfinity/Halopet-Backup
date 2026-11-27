import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../app/routes.dart';
import '../../../database/database_helper.dart';
import '../../../providers/auth_provider.dart';

class DoctorRegisterScreen extends StatefulWidget {
  final bool isAdminAdd;
  const DoctorRegisterScreen({super.key, this.isAdminAdd = false});

  @override
  State<DoctorRegisterScreen> createState() => _DoctorRegisterScreenState();
}

class _DoctorRegisterScreenState extends State<DoctorRegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _nikController = TextEditingController();
  final _birthDateController = TextEditingController();
  final _sipController = TextEditingController();
  final _strvController = TextEditingController();
  final _ktaPdhiController = TextEditingController();
  final _sipExpiryController = TextEditingController();
  final _clinicNameController = TextEditingController();
  final _clinicCityController = TextEditingController();
  final _alumnusController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _experienceController = TextEditingController(text: '3');
  final _feeController = TextEditingController(text: '25000');
  final _bioController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  DateTime? _selectedBirthDate;
  DateTime? _selectedSipExpiry;
  String _photoPath = '';
  String _suratIjinPath = '';
  String _ktpPhotoPath = '';
  String _strvPhotoPath = '';
  String _selectedGender = 'Laki-laki';
  String _selectedSpecialist = 'Hewan Kecil';
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _agreeToServiceRules = false;
  bool _agreeToTerms = false;
  bool _isLoading = false;

  final List<_DoctorWorkDayConfig> _workDays = [
    _DoctorWorkDayConfig(weekday: 1, dayName: 'Senin', isActive: true),
    _DoctorWorkDayConfig(weekday: 2, dayName: 'Selasa', isActive: true),
    _DoctorWorkDayConfig(weekday: 3, dayName: 'Rabu', isActive: true),
    _DoctorWorkDayConfig(weekday: 4, dayName: 'Kamis', isActive: true),
    _DoctorWorkDayConfig(weekday: 5, dayName: 'Jumat', isActive: true),
    _DoctorWorkDayConfig(weekday: 6, dayName: 'Sabtu', isActive: false),
    _DoctorWorkDayConfig(weekday: 7, dayName: 'Minggu', isActive: false),
  ];

  final List<String> _specialistOptions = [
    'Hewan Kecil',
    'Hewan Besar',
    'Hewan Eksotik',
    'Klinik Umum',
    'Bedah & Radiologi',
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
    _nikController.dispose();
    _birthDateController.dispose();
    _sipController.dispose();
    _strvController.dispose();
    _ktaPdhiController.dispose();
    _sipExpiryController.dispose();
    _clinicNameController.dispose();
    _clinicCityController.dispose();
    _alumnusController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _experienceController.dispose();
    _feeController.dispose();
    _bioController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, imageQuality: 85);
      if (picked != null) {
        setState(() {
          _photoPath = picked.path;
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

  void _showPhotoOptions() {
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
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E5EC),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Text(
                'Foto Profil Dokter',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F2646),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined, color: Color(0xFF45A5C7)),
                title: const Text('Ambil Foto dari Kamera 📸'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickPhoto(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: Color(0xFF45A5C7)),
                title: const Text('Pilih dari Galeri 🖼️'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickPhoto(ImageSource.gallery);
                },
              ),
              if (_photoPath.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text('Hapus Foto', style: TextStyle(color: Colors.red)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _photoPath = '');
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final initial = _selectedBirthDate ?? DateTime(now.year - 28, 1, 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1940),
      lastDate: DateTime(now.year - 18, 12, 31),
      helpText: 'PILIH TANGGAL LAHIR',
      cancelText: 'BATAL',
      confirmText: 'PILIH',
    );
    if (picked != null) {
      setState(() {
        _selectedBirthDate = picked;
        const months = [
          'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
          'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
        ];
        _birthDateController.text = '${picked.day} ${months[picked.month - 1]} ${picked.year}';
      });
    }
  }

  Future<void> _pickSuratIjin(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, imageQuality: 85);
      if (picked != null) {
        setState(() {
          _suratIjinPath = picked.path;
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

  void _showSuratIjinOptions() {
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
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E5EC),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Text(
                'Dokumen Surat Ijin Praktik (SIP Vet)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F2646),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined, color: Color(0xFF45A5C7)),
                title: const Text('Foto Dokumen dari Kamera 📸'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickSuratIjin(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: Color(0xFF45A5C7)),
                title: const Text('Pilih Berkas / Foto dari Galeri 🖼️'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickSuratIjin(ImageSource.gallery);
                },
              ),
              if (_suratIjinPath.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text('Hapus Dokumen', style: TextStyle(color: Colors.red)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _suratIjinPath = '');
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickSipExpiry() async {
    final now = DateTime.now();
    final initial = _selectedSipExpiry ?? DateTime(now.year + 3, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 20),
      helpText: 'PILIH MASA BERLAKU SIP VET',
      cancelText: 'BATAL',
      confirmText: 'PILIH',
    );
    if (picked != null) {
      setState(() {
        _selectedSipExpiry = picked;
        const months = [
          'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
          'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
        ];
        _sipExpiryController.text = '${picked.day} ${months[picked.month - 1]} ${picked.year}';
      });
    }
  }

  Future<void> _pickKtpPhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, imageQuality: 85);
      if (picked != null) {
        setState(() {
          _ktpPhotoPath = picked.path;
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

  void _showKtpOptions() {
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
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E5EC),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Text(
                'Dokumen Foto KTP Dokter',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F2646),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined, color: Color(0xFF45A5C7)),
                title: const Text('Foto KTP dari Kamera 📸'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickKtpPhoto(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: Color(0xFF45A5C7)),
                title: const Text('Pilih Foto KTP dari Galeri 🖼️'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickKtpPhoto(ImageSource.gallery);
                },
              ),
              if (_ktpPhotoPath.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text('Hapus Foto KTP', style: TextStyle(color: Colors.red)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _ktpPhotoPath = '');
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickStrvPhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, imageQuality: 85);
      if (picked != null) {
        setState(() {
          _strvPhotoPath = picked.path;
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

  void _showStrvOptions() {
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
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E5EC),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Text(
                'Dokumen STRV / KTA PDHI Aktif',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F2646),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined, color: Color(0xFF45A5C7)),
                title: const Text('Foto Dokumen dari Kamera 📸'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickStrvPhoto(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: Color(0xFF45A5C7)),
                title: const Text('Pilih Berkas STRV/KTA dari Galeri 🖼️'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickStrvPhoto(ImageSource.gallery);
                },
              ),
              if (_strvPhotoPath.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text('Hapus Dokumen', style: TextStyle(color: Colors.red)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _strvPhotoPath = '');
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _buildWorkScheduleJson() {
    final list = <Map<String, dynamic>>[];
    for (final day in _workDays) {
      final activeSlots = day.activeSlots;
      if (day.isActive && activeSlots.isNotEmpty) {
        list.add({
          'weekday': day.weekday,
          'dayName': day.dayName,
          'active': true,
          'startTime': day.startFormatted,
          'endTime': day.endFormatted,
          'slots': activeSlots,
        });
      }
    }
    return jsonEncode(list);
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
              backgroundColor: const Color(0xFF45A5C7),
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
    final cleanNik = _nikController.text.trim();
    if (cleanNik.isEmpty) {
      missingFields.add('Nomor Induk Kependudukan (NIK KTP)');
    } else if (cleanNik.length != 16 || !RegExp(r'^[0-9]+$').hasMatch(cleanNik)) {
      missingFields.add('NIK KTP (harus 16 digit angka)');
    }
    if (_birthDateController.text.trim().isEmpty) {
      missingFields.add('Tanggal Lahir Dokter');
    }
    final cleanEmailInput = _emailController.text.trim();
    if (cleanEmailInput.isEmpty) {
      missingFields.add('Email Aktif (Kredensial Login)');
    } else if (!cleanEmailInput.contains('@') || !cleanEmailInput.contains('.')) {
      missingFields.add('Format Email Aktif tidak valid');
    }
    if (_phoneController.text.trim().isEmpty) {
      missingFields.add('Nomor WhatsApp / Telepon');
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
    if (_alumnusController.text.trim().isEmpty) {
      missingFields.add('Lulusan Perguruan Tinggi (S.Ked + Profesi drh)');
    }
    if (_strvController.text.trim().isEmpty) {
      missingFields.add('Nomor STRV (Surat Tanda Registrasi Veteriner)');
    }
    if (_ktaPdhiController.text.trim().isEmpty) {
      missingFields.add('Nomor Anggota & Cabang PDHI');
    }
    if (_sipController.text.trim().isEmpty) {
      missingFields.add('Nomor SIP Vet (Surat Izin Praktik)');
    }
    if (_sipExpiryController.text.trim().isEmpty) {
      missingFields.add('Masa Berlaku SIP Vet');
    }
    if (_experienceController.text.trim().isEmpty) {
      missingFields.add('Pengalaman Praktik (Tahun)');
    }
    if (_clinicNameController.text.trim().isEmpty) {
      missingFields.add('Nama Klinik / Rumah Sakit Hewan Praktik Utama');
    }
    if (_clinicCityController.text.trim().isEmpty) {
      missingFields.add('Kota / Kabupaten Penerbit SIP Praktik');
    }
    if (_addressController.text.trim().isEmpty) {
      missingFields.add('Alamat Lengkap Tempat Praktik / Domisili');
    }

    final hasActiveSchedule =
        _workDays.any((d) => d.isActive && d.activeSlots.isNotEmpty);
    if (!hasActiveSchedule) {
      missingFields.add('Jadwal Kerja Praktik (minimal 1 hari & 1 sesi aktif)');
    }
    if (_ktpPhotoPath.isEmpty) {
      missingFields.add('Berkas Unggahan: Foto KTP Dokter');
    }
    if (_strvPhotoPath.isEmpty) {
      missingFields.add('Berkas Unggahan: Dokumen STRV / KTA PDHI Aktif');
    }
    if (_suratIjinPath.isEmpty) {
      missingFields.add('Berkas Unggahan: Dokumen Surat Ijin Praktik (SIP Vet)');
    }
    if (!_agreeToServiceRules) {
      missingFields.add('Persetujuan Ketentuan Layanan (maks. 20 menit, Rp 25.000, jam 06.00 - 23.00)');
    }
    if (!_agreeToTerms) {
      missingFields.add('Persetujuan Pakta Integritas & Kode Etik Dokter Hewan');
    }

    if (missingFields.isNotEmpty) {
      _showMissingFieldsAlert(missingFields);
      return;
    }

    if (widget.isAdminAdd) {
      setState(() => _isLoading = true);
      try {
        await DatabaseHelper.instance.registerDoctor(
          name: _nameController.text.trim(),
          email: cleanEmailInput.toLowerCase(),
          password: _passwordController.text,
          phone: _phoneController.text.trim(),
          photo: _photoPath,
          gender: _selectedGender,
          specialist: _selectedSpecialist,
          license: _sipController.text.trim(),
          experience: int.tryParse(_experienceController.text.trim()) ?? 0,
          bio: _bioController.text.trim(),
          clinicAddress: _addressController.text.trim(),
          birthDate: _birthDateController.text.trim(),
          alumnus: _alumnusController.text.trim(),
          suratIjin: _suratIjinPath,
          nik: cleanNik,
          strvNumber: _strvController.text.trim(),
          ktaPdhi: _ktaPdhiController.text.trim(),
          sipExpiry: _sipExpiryController.text.trim(),
          clinicName: _clinicNameController.text.trim(),
          clinicCity: _clinicCityController.text.trim(),
          ktpPhoto: _ktpPhotoPath,
          strvPhoto: _strvPhotoPath,
          workSchedule: _buildWorkScheduleJson(),
          consultationFee: 25000.0,
          verified: 1,
        );

        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Dokter berhasil ditambahkan ke dalam sistem.'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        }
        return;
      } catch (e) {
        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal menambahkan dokter: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
    }

    final auth = context.read<AuthProvider>();
    final cleanEmail = _emailController.text.trim().toLowerCase();
    final success = await auth.sendDoctorOtp(
      email: cleanEmail,
      password: _passwordController.text,
      phone: _phoneController.text.trim(),
      license: _sipController.text.trim(),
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
          'role': 'doctor',
          'doctorData': {
            'photo': _photoPath,
            'gender': _selectedGender,
            'birthDate': _birthDateController.text.trim(),
            'specialist': _selectedSpecialist,
            'license': _sipController.text.trim(),
            'alumnus': _alumnusController.text.trim(),
            'suratIjin': _suratIjinPath,
            'experience': int.tryParse(_experienceController.text.trim()) ?? 0,
            'consultationFee': 25000.0,
            'bio': _bioController.text.trim(),
            'clinicAddress': _addressController.text.trim(),
            'nik': _nikController.text.trim(),
            'strvNumber': _strvController.text.trim(),
            'ktaPdhi': _ktaPdhiController.text.trim(),
            'sipExpiry': _sipExpiryController.text.trim(),
            'clinicName': _clinicNameController.text.trim(),
            'clinicCity': _clinicCityController.text.trim(),
            'ktpPhoto': _ktpPhotoPath,
            'strvPhoto': _strvPhotoPath,
            'workSchedule': _buildWorkScheduleJson(),
          },
        },
      );
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.error ?? 'Pendaftaran dokter gagal. Silakan coba lagi.'),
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
          widget.isAdminAdd ? 'Tambah Dokter' : 'Daftar Dokter Hewan',
          style: GoogleFonts.chewy(
            color: const Color(0xFF0F2646),
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Info Banner
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6F4F8),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF45A5C7).withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: const BoxDecoration(
                          color: Color(0xFF45A5C7),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.medical_services_outlined, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.isAdminAdd
                                  ? 'Penambahan Dokter Baru (Admin) 🩺'
                                  : 'Mitra Praktik Telemedicine 🩺',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: Color(0xFF0F2646),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.isAdminAdd
                                  ? 'Lengkapi data kredensial, legalitas, dan jadwal praktik dokter hewan baru untuk langsung didaftarkan ke sistem.'
                                  : 'Bergabunglah bersama HaloPet untuk memberikan layanan tele-konsultasi terbaik bagi anabul di seluruh Indonesia.',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF5A758D),
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // SECTION: FOTO DOKTER
                _buildPhotoUploadSection(),
                const SizedBox(height: 28),

                // SECTION 1: PROFIL & AKUN
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildSectionTitle('1. DATA IDENTITAS & AKUN', Icons.person_outline),
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('*', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 14)),
                        SizedBox(width: 4),
                        Text('Wajib diisi', style: TextStyle(color: Color(0xFF7A93AA), fontSize: 11, fontStyle: FontStyle.italic)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                _buildTextFormField(
                  controller: _nameController,
                  label: 'Nama Lengkap & Gelar',
                  hint: 'drh. Contoh Nama',
                  icon: Icons.person,
                  isRequired: true,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Nama dokter wajib diisi';
                    return null;
                  },
                ),

                _buildTextFormField(
                  controller: _nikController,
                  label: 'Nomor Induk Kependudukan (NIK KTP)',
                  hint: '16 digit NIK sesuai KTP',
                  icon: Icons.credit_card_outlined,
                  keyboardType: TextInputType.number,
                  isRequired: true,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'NIK wajib diisi';
                    final clean = v.trim();
                    if (clean.length != 16 || !RegExp(r'^[0-9]+$').hasMatch(clean)) {
                      return 'NIK harus terdiri dari 16 digit angka';
                    }
                    return null;
                  },
                ),

                _buildDatePickerField(
                  controller: _birthDateController,
                  label: 'Tanggal Lahir Dokter',
                  hint: 'Pilih tanggal lahir',
                  icon: Icons.cake_outlined,
                  onTap: _pickBirthDate,
                  isRequired: true,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Tanggal lahir wajib diisi';
                    return null;
                  },
                ),

                // Jenis Kelamin
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Text(
                            'Jenis Kelamin',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F2646),
                            ),
                          ),
                          Text(
                            ' *',
                            style: TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _buildGenderChip(
                              'Laki-laki',
                              Icons.male,
                              const Color(0xFF1E88E5),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildGenderChip(
                              'Perempuan',
                              Icons.female,
                              const Color(0xFFE91E63),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                _buildTextFormField(
                  controller: _emailController,
                  label: 'Email Aktif (Kredensial Login)',
                  hint: 'dokter@email.com',
                  icon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  isRequired: true,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Email wajib diisi';
                    if (!v.contains('@') || !v.contains('.')) return 'Format email tidak valid';
                    return null;
                  },
                ),

                _buildTextFormField(
                  controller: _phoneController,
                  label: 'Nomor WhatsApp / Telepon',
                  hint: '081234567890',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  isRequired: true,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Nomor telepon wajib diisi';
                    return null;
                  },
                ),

                _buildPasswordField(
                  controller: _passwordController,
                  label: 'Kata Sandi',
                  hint: 'Minimal 8 karakter',
                  obscure: _obscurePassword,
                  isRequired: true,
                  onToggle: () => setState(() => _obscurePassword = !_obscurePassword),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Kata sandi wajib diisi';
                    if (v.length < 8) return 'Minimal 8 karakter';
                    return null;
                  },
                ),

                _buildPasswordField(
                  controller: _confirmPasswordController,
                  label: 'Konfirmasi Kata Sandi',
                  hint: 'Ulangi kata sandi',
                  obscure: _obscureConfirmPassword,
                  isRequired: true,
                  onToggle: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                  validator: (v) {
                    if (v != _passwordController.text) return 'Konfirmasi kata sandi tidak cocok';
                    return null;
                  },
                ),

                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),

                // SECTION 2: LEGALITAS & KREDENSIAL VETERINER
                _buildSectionTitle('2. LEGALITAS & KREDENSIAL VETERINER', Icons.badge_outlined),
                const SizedBox(height: 16),

                _buildTextFormField(
                  controller: _alumnusController,
                  label: 'Lulusan Perguruan Tinggi (S.Ked + Profesi drh)',
                  hint: 'Contoh: Universitas Airlangga (UNAIR)',
                  icon: Icons.school_outlined,
                  isRequired: true,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Asal perguruan tinggi wajib diisi';
                    return null;
                  },
                ),

                _buildTextFormField(
                  controller: _strvController,
                  label: 'Nomor STRV (Surat Tanda Registrasi Veteriner)',
                  hint: 'Contoh: 12.34.5.6.78901',
                  icon: Icons.assignment_turned_in_outlined,
                  isRequired: true,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Nomor STRV wajib diisi';
                    return null;
                  },
                ),

                _buildTextFormField(
                  controller: _ktaPdhiController,
                  label: 'Nomor Anggota & Cabang PDHI',
                  hint: 'Contoh: PDHI Cabang Jatim I - 04512',
                  icon: Icons.card_membership_outlined,
                  isRequired: true,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Nomor anggota KTA PDHI wajib diisi';
                    return null;
                  },
                ),

                _buildTextFormField(
                  controller: _sipController,
                  label: 'Nomor SIP Vet (Surat Izin Praktik)',
                  hint: 'Contoh: 503/SIP-VET/012/2023',
                  icon: Icons.verified_user_outlined,
                  isRequired: true,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Nomor SIP Vet wajib diisi';
                    return null;
                  },
                ),

                _buildDatePickerField(
                  controller: _sipExpiryController,
                  label: 'Masa Berlaku SIP Vet',
                  hint: 'Pilih tanggal kedaluwarsa SIP',
                  icon: Icons.event_available_outlined,
                  onTap: _pickSipExpiry,
                  isRequired: true,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Masa berlaku SIP wajib diisi';
                    return null;
                  },
                ),

                // Spesialisasi Dropdown
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Text(
                            'Bidang Spesialisasi',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                          ),
                          Text(
                            ' *',
                            style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE0E5EC)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            isExpanded: true,
                            value: _selectedSpecialist,
                            icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF45A5C7)),
                            items: _specialistOptions.map((opt) {
                              return DropdownMenuItem<String>(
                                value: opt,
                                child: Text(opt, style: const TextStyle(color: Color(0xFF0F2646), fontSize: 14)),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _selectedSpecialist = val);
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Row(
                  children: [
                    Expanded(
                      child: _buildTextFormField(
                        controller: _experienceController,
                        label: 'Pengalaman (Tahun)',
                        hint: 'Contoh: 3',
                        icon: Icons.work_history_outlined,
                        keyboardType: TextInputType.number,
                        isRequired: true,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Wajib diisi';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Text(
                                  'Biaya Konsultasi',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0F2646),
                                  ),
                                ),
                                Text(
                                  ' *',
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F8FA),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFF45A5C7).withOpacity(0.5),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.monetization_on_outlined,
                                    color: Color(0xFF45A5C7),
                                    size: 20,
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Rp 25.000 / sesi',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0F2646),
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.lock_outline_rounded,
                                    color: Color(0xFF7A93AA),
                                    size: 16,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                _buildTextFormField(
                  controller: _bioController,
                  label: 'Biografi Singkat / Profil Pengalaman (Opsional)',
                  hint: 'Ceritakan pengalaman praktik dan keahlian Anda...',
                  icon: Icons.notes,
                  maxLines: 3,
                  isRequired: false,
                ),

                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),

                // SECTION 3: TEMPAT & DOMISILI PRAKTIK
                _buildSectionTitle('3. TEMPAT & DOMISILI PRAKTIK', Icons.local_hospital_outlined),
                const SizedBox(height: 16),

                _buildTextFormField(
                  controller: _clinicNameController,
                  label: 'Nama Klinik / Rumah Sakit Hewan Praktik Utama',
                  hint: 'Contoh: Klinik Hewan Sehat Surabaya',
                  icon: Icons.apartment_outlined,
                  isRequired: true,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Nama klinik praktik wajib diisi';
                    return null;
                  },
                ),

                _buildTextFormField(
                  controller: _clinicCityController,
                  label: 'Kota / Kabupaten Penerbit SIP Praktik',
                  hint: 'Contoh: Kota Surabaya',
                  icon: Icons.location_city_outlined,
                  isRequired: true,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Kota penerbit SIP wajib diisi';
                    return null;
                  },
                ),

                _buildTextFormField(
                  controller: _addressController,
                  label: 'Alamat Lengkap Tempat Praktik / Domisili',
                  hint: 'Jl. Raya Darmo No. 45, Surabaya',
                  icon: Icons.place_outlined,
                  isRequired: true,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Alamat praktik wajib diisi';
                    return null;
                  },
                ),

                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),

                // SECTION 4: KETERSEDIAAN & JADWAL KERJA PRAKTIK
                _buildSectionTitle(
                  '4. KETERSEDIAAN & JADWAL KERJA PRAKTIK',
                  Icons.calendar_month_outlined,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Tentukan hari dan jam kerja praktik Anda (jam operasional 06.00 – 23.00 WIB, durasi maks. 20 menit/sesi). Setelah akun diverifikasi, jadwal jaga Anda akan langsung mengikuti jadwal registrasi ini.',
                  style: TextStyle(color: Color(0xFF7A93AA), fontSize: 12, height: 1.4),
                ),
                const SizedBox(height: 16),
                _buildWorkScheduleSection(),

                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),

                // SECTION 5: UNGGAH DOKUMEN VERIFIKASI RESMI
                _buildSectionTitle('5. UNGGAH DOKUMEN PERSYARATAN & VERIFIKASI', Icons.upload_file_outlined),
                const SizedBox(height: 8),
                const Text(
                  'Unggah foto / berkas dokumen asli yang jelas untuk diverifikasi oleh Tim Admin Medis HaloPet.',
                  style: TextStyle(color: Color(0xFF7A93AA), fontSize: 12),
                ),
                const SizedBox(height: 16),

                _buildDocumentUploadCard(
                  title: 'Foto KTP Dokter',
                  description: 'Foto e-KTP asli yang jelas dan terbaca',
                  filePath: _ktpPhotoPath,
                  onTap: _showKtpOptions,
                  onRemove: () => setState(() => _ktpPhotoPath = ''),
                  isRequired: true,
                ),

                _buildDocumentUploadCard(
                  title: 'Dokumen STRV / KTA PDHI Aktif',
                  description: 'Foto STRV atau KTA PDHI yang masih berlaku',
                  filePath: _strvPhotoPath,
                  onTap: _showStrvOptions,
                  onRemove: () => setState(() => _strvPhotoPath = ''),
                  isRequired: true,
                ),

                _buildDocumentUploadCard(
                  title: 'Dokumen Surat Ijin Praktik (SIP Vet)',
                  description: 'Foto lembar SIP yang diterbitkan DPKH/Dinas terkait',
                  filePath: _suratIjinPath,
                  onTap: _showSuratIjinOptions,
                  onRemove: () => setState(() => _suratIjinPath = ''),
                  isRequired: true,
                ),

                const SizedBox(height: 8),
                const Divider(),
                const SizedBox(height: 16),

                // SECTION 6: KETENTUAN LAYANAN & PAKTA INTEGRITAS TELEMEDISIN
                _buildSectionTitle(
                  '6. KETENTUAN LAYANAN & PAKTA INTEGRITAS',
                  Icons.gavel_rounded,
                ),
                const SizedBox(height: 12),
                _buildTermsAndRulesSection(),

                const SizedBox(height: 32),

                // Tombol Submit
                ElevatedButton(
                  onPressed: (auth.loading || _isLoading) ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 52),
                    backgroundColor: const Color(0xFF45A5C7),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: (auth.loading || _isLoading)
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(
                          widget.isAdminAdd
                              ? 'Simpan & Tambah Dokter 🩺'
                              : 'Daftar Sebagai Dokter 🩺',
                          style: GoogleFonts.chewy(
                            color: Colors.white,
                            fontSize: 18,
                            letterSpacing: 0.5,
                          ),
                        ),
                ),

                if (!widget.isAdminAdd) ...[
                  const SizedBox(height: 24),

                  // Link ke Login & Pendaftaran User
                  Center(
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('Sudah punya akun dokter? ', style: TextStyle(color: Color(0xFF7A93AA), fontSize: 13)),
                            GestureDetector(
                              onTap: () => Navigator.pushReplacementNamed(context, AppRoutes.login),
                              child: const Text(
                                'Masuk di sini',
                                style: TextStyle(color: Color(0xFF45A5C7), fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: () => Navigator.pushReplacementNamed(context, AppRoutes.register),
                          child: const Text(
                            'Bukan dokter hewan? Daftar sebagai Pemilik Anabul 🐾',
                            style: TextStyle(color: Color(0xFF0F2646), fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF45A5C7)),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.8,
            color: Color(0xFF0F2646),
          ),
        ),
      ],
    );
  }

  Widget _buildTextFormField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool isRequired = false,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
              ),
              if (isRequired)
                const Text(
                  ' *',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 13),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            maxLines: maxLines,
            validator: validator,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Color(0xFFB0C4D9), fontSize: 13),
              prefixIcon: Icon(icon, color: const Color(0xFF7A93AA), size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE0E5EC)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE0E5EC)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF45A5C7)),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required bool obscure,
    required VoidCallback onToggle,
    bool isRequired = false,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
              ),
              if (isRequired)
                const Text(
                  ' *',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 13),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            obscureText: obscure,
            validator: validator,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Color(0xFFB0C4D9), fontSize: 13),
              prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF7A93AA), size: 20),
              suffixIcon: IconButton(
                onPressed: onToggle,
                icon: Icon(
                  obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  color: const Color(0xFF7A93AA),
                  size: 20,
                ),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE0E5EC)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE0E5EC)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF45A5C7)),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGenderChip(String label, IconData icon, Color activeColor) {
    final isSelected = _selectedGender == label;
    return InkWell(
      onTap: () {
        setState(() {
          _selectedGender = label;
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withOpacity(0.08) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? activeColor : const Color(0xFFE0E5EC),
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected ? activeColor : const Color(0xFF7A93AA),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? const Color(0xFF0F2646) : const Color(0xFF7A93AA),
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDatePickerField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required VoidCallback onTap,
    bool isRequired = false,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
              ),
              if (isRequired)
                const Text(
                  ' *',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 13),
                ),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: IgnorePointer(
              child: TextFormField(
                controller: controller,
                validator: validator,
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: const TextStyle(color: Color(0xFFB0C4D9), fontSize: 13),
                  prefixIcon: Icon(icon, color: const Color(0xFF7A93AA), size: 20),
                  suffixIcon: const Icon(Icons.calendar_month, color: Color(0xFF45A5C7), size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE0E5EC)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE0E5EC)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF45A5C7)),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentUploadCard({
    required String title,
    required String description,
    required String filePath,
    required VoidCallback onTap,
    required VoidCallback onRemove,
    bool isRequired = false,
  }) {
    final bool hasFile = filePath.isNotEmpty && File(filePath).existsSync();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
              ),
              if (isRequired)
                const Text(
                  ' *',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 13),
                ),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: hasFile ? const Color(0xFFF1F8FA) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: hasFile ? const Color(0xFF45A5C7) : const Color(0xFFE0E5EC),
                  width: hasFile ? 1.5 : 1.0,
                ),
              ),
              child: hasFile
                  ? Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.file(
                            File(filePath),
                            width: 60,
                            height: 60,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.check_circle, color: Color(0xFF2E7D32), size: 16),
                                  SizedBox(width: 4),
                                  Text(
                                    'Berkas Terunggah',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: Color(0xFF2E7D32),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                filePath.split(Platform.pathSeparator).last,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, color: Color(0xFF0F2646)),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Ketuk untuk mengganti berkas',
                                style: TextStyle(fontSize: 11, color: Color(0xFF45A5C7), fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: onRemove,
                          tooltip: 'Hapus Berkas',
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: const BoxDecoration(
                            color: Color(0xFFE6F4F8),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.upload_file_outlined,
                            color: Color(0xFF45A5C7),
                            size: 26,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Pilih / Unggah $title',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: Color(0xFF0F2646),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          description,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 11),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoUploadSection() {
    return Center(
      child: Column(
        children: [
          GestureDetector(
            onTap: _showPhotoOptions,
            child: Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF45A5C7), width: 2.5),
                  ),
                  child: CircleAvatar(
                    radius: 52,
                    backgroundColor: const Color(0xFFE6F4F8),
                    backgroundImage: _photoPath.isNotEmpty && File(_photoPath).existsSync()
                        ? FileImage(File(_photoPath))
                        : null,
                    child: _photoPath.isEmpty || !File(_photoPath).existsSync()
                        ? const Icon(Icons.person, size: 54, color: Color(0xFF45A5C7))
                        : null,
                  ),
                ),
                Positioned(
                  bottom: 4,
                  right: 4,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: Color(0xFF45A5C7),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.camera_alt, color: Colors.white, size: 18),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _photoPath.isNotEmpty ? 'Ubah Foto Profil' : 'Unggah Foto Profil Dokter',
            style: const TextStyle(
              color: Color(0xFF0F2646),
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Gunakan foto resmi / formal (jas dokter / pakaian rapi)',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF7A93AA), fontSize: 12),
          ),
        ],
      ),
    );
  }

  List<TimeOfDay> _buildTimeOptions({required int minMinutes, required int maxMinutes}) {
    final List<TimeOfDay> list = [];
    for (int m = minMinutes; m <= maxMinutes; m += 20) {
      list.add(TimeOfDay(hour: m ~/ 60, minute: m % 60));
    }
    return list;
  }

  String _formatTod(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickWorkDayTime(
    _DoctorWorkDayConfig day, {
    required bool isStart,
  }) async {
    final int currentStartMins = day.startTime.hour * 60 + day.startTime.minute;
    final int minMins = isStart ? (6 * 60) : (currentStartMins + 20);
    final int maxMins = isStart ? (22 * 60 + 40) : (23 * 60);
    final options = _buildTimeOptions(minMinutes: minMins, maxMinutes: maxMins);
    final currentVal = isStart ? day.startTime : day.endTime;

    final picked = await showDialog<TimeOfDay>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              Icon(
                isStart ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined,
                color: const Color(0xFF0284C7),
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isStart
                      ? 'Pilih Jam Mulai (${day.dayName})'
                      : 'Pilih Jam Selesai (${day.dayName})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F2646),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20, color: Color(0xFF7A93AA)),
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isStart
                      ? 'Pilih jam mulai praktik (06:00 – 22:40 WIB). Sesi konsultasi 20 menit akan otomatis menyesuaikan dari jam Mulai hingga Selesai:'
                      : 'Pilih jam selesai praktik (setelah ${day.startFormatted} hingga 23:00 WIB). Jumlah sesi akan otomatis bertambah sesuai rentang Mulai (${day.startFormatted}) hingga Selesai:',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.4),
                ),
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: options.map((t) {
                        final tMins = t.hour * 60 + t.minute;
                        final isSelected = t.hour == currentVal.hour && t.minute == currentVal.minute;
                        final int sessionCount = isStart
                            ? (((day.endTime.hour * 60 + day.endTime.minute) - tMins) ~/ 20)
                            : ((tMins - currentStartMins) ~/ 20);
                        return InkWell(
                          onTap: () => Navigator.pop(ctx, t),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFF0284C7)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? const Color(0xFF0284C7)
                                    : const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _formatTod(t),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: isSelected ? Colors.white : const Color(0xFF0F2646),
                                  ),
                                ),
                                if (!isStart && sessionCount > 0)
                                  Text(
                                    '$sessionCount Sesi',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: isSelected
                                          ? Colors.white.withOpacity(0.9)
                                          : const Color(0xFF0284C7),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (picked == null) return;
    final snappedMins = picked.hour * 60 + picked.minute;

    setState(() {
      if (isStart) {
        day.startTime = picked;
        final currentEndMins = day.endTime.hour * 60 + day.endTime.minute;
        if (currentEndMins < snappedMins + 20) {
          final targetEnd = (snappedMins + 60) <= 23 * 60
              ? (snappedMins + 60)
              : (snappedMins + 20);
          day.endTime = TimeOfDay(
            hour: targetEnd ~/ 60,
            minute: targetEnd % 60,
          );
        }
      } else {
        day.endTime = picked;
      }
      day.excludedSlots.clear();
    });
  }

  Future<void> _showAddSessionRangeDialog(_DoctorWorkDayConfig day) async {
    final int currentEndMins = day.endTime.hour * 60 + day.endTime.minute;
    TimeOfDay rangeStart = currentEndMins <= (22 * 60 + 40)
        ? day.endTime
        : const TimeOfDay(hour: 9, minute: 0);
    final int defaultEndMins = ((rangeStart.hour * 60 + rangeStart.minute) + 60).clamp(6 * 60 + 20, 23 * 60);
    TimeOfDay rangeEnd = TimeOfDay(hour: defaultEndMins ~/ 60, minute: defaultEndMins % 60);

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final startMins = rangeStart.hour * 60 + rangeStart.minute;
            final endMins = rangeEnd.hour * 60 + rangeEnd.minute;
            final startOptions = _buildTimeOptions(minMinutes: 6 * 60, maxMinutes: 22 * 60 + 40);
            final endOptions = _buildTimeOptions(minMinutes: startMins + 20, maxMinutes: 23 * 60);

            final List<String> previewSlots = [];
            int curr = startMins;
            while (curr + 20 <= endMins) {
              final sH = (curr ~/ 60).toString().padLeft(2, '0');
              final sM = (curr % 60).toString().padLeft(2, '0');
              final eH = ((curr + 20) ~/ 60).toString().padLeft(2, '0');
              final eM = ((curr + 20) % 60).toString().padLeft(2, '0');
              previewSlots.add('$sH:$sM - $eH:$eM');
              curr += 20;
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              title: Row(
                children: [
                  const Icon(Icons.add_alarm_rounded, color: Color(0xFF0284C7), size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Tambah Sesi (${day.dayName})',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F2646),
                      ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pilih jam Mulai dan Selesai (06:00 – 23:00 WIB) untuk menambahkan sesi konsultasi (20 menit/sesi):',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.4),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Jam Mulai',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFCBD5E1)),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<int>(
                                    isExpanded: true,
                                    value: startMins,
                                    items: startOptions.map((t) {
                                      final m = t.hour * 60 + t.minute;
                                      return DropdownMenuItem<int>(
                                        value: m,
                                        child: Text(
                                          _formatTod(t),
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val == null) return;
                                      setDialogState(() {
                                        rangeStart = TimeOfDay(hour: val ~/ 60, minute: val % 60);
                                        if ((rangeEnd.hour * 60 + rangeEnd.minute) < val + 20) {
                                          final nextEnd = (val + 60 <= 23 * 60) ? (val + 60) : (val + 20);
                                          rangeEnd = TimeOfDay(hour: nextEnd ~/ 60, minute: nextEnd % 60);
                                        }
                                      });
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.only(top: 20, left: 10, right: 10),
                          child: Text('s/d', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF7A93AA))),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Jam Selesai',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFCBD5E1)),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<int>(
                                    isExpanded: true,
                                    value: endMins,
                                    items: endOptions.map((t) {
                                      final m = t.hour * 60 + t.minute;
                                      final cnt = (m - startMins) ~/ 20;
                                      return DropdownMenuItem<int>(
                                        value: m,
                                        child: Text(
                                          '${_formatTod(t)} ($cnt Sesi)',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val == null) return;
                                      setDialogState(() {
                                        rangeEnd = TimeOfDay(hour: val ~/ 60, minute: val % 60);
                                      });
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Sesi yang akan ditambahkan (${previewSlots.length} Sesi):',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 150),
                      child: SingleChildScrollView(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: previewSlots
                              .map(
                                (s) => Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE0F2FE),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: const Color(0xFF38BDF8)),
                                  ),
                                  child: Text(
                                    s,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0369A1),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal', style: TextStyle(color: Color(0xFF7A93AA))),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      day.addSlotsFromRange(rangeStart, rangeEnd);
                    });
                    Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.add_circle_outline, color: Colors.white, size: 18),
                  label: Text(
                    'Tambah ${previewSlots.length} Sesi',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _copyDayScheduleToAllActive(_DoctorWorkDayConfig sourceDay) {
    setState(() {
      for (final d in _workDays) {
        if (d.isActive && d.weekday != sourceDay.weekday) {
          d.startTime = sourceDay.startTime;
          d.endTime = sourceDay.endTime;
          d.extraSlots
            ..clear()
            ..addAll(sourceDay.extraSlots);
          d.excludedSlots
            ..clear()
            ..addAll(sourceDay.excludedSlots);
        }
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Jadwal ${sourceDay.dayName} (${sourceDay.startFormatted} - ${sourceDay.endFormatted}) berhasil diterapkan ke semua hari aktif.',
        ),
        backgroundColor: const Color(0xFF2E7D32),
      ),
    );
  }

  Widget _buildWorkScheduleSection() {
    final activeDaysCount = _workDays.where((d) => d.isActive).length;
    final totalActiveSlots = _workDays
        .where((d) => d.isActive)
        .fold<int>(0, (sum, d) => sum + d.activeSlots.length);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE0E5EC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header ringkasan
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFE6F4F8),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF45A5C7).withOpacity(0.3),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  color: Color(0xFF0284C7),
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '$activeDaysCount Hari Kerja Aktif • Total $totalActiveSlots Sesi/Minggu (Maks. 20 mnt/sesi)',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F2646),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Daftar Hari Senin - Minggu
          ..._workDays.map((day) {
            final allSlots = day.allGeneratedSlots;
            final activeSlots = day.activeSlots;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: day.isActive
                      ? const Color(0xFF45A5C7).withOpacity(0.6)
                      : const Color(0xFFE2E8F0),
                  width: day.isActive ? 1.3 : 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: day.isActive,
                          activeColor: const Color(0xFF45A5C7),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          ),
                          onChanged: (v) {
                            setState(() {
                              day.isActive = v ?? false;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => day.isActive = !day.isActive),
                          child: Text(
                            day.dayName,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: day.isActive
                                  ? const Color(0xFF0F2646)
                                  : const Color(0xFF94A3B8),
                            ),
                          ),
                        ),
                      ),
                      if (day.isActive) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${activeSlots.length} Sesi',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF2E7D32),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () => _showAddSessionRangeDialog(day),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE0F2FE),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFF38BDF8)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_circle_outline_rounded,
                                  size: 13,
                                  color: Color(0xFF0284C7),
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Tambah Sesi',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0284C7),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Tooltip(
                          message: 'Salin jam ini ke semua hari aktif',
                          child: InkWell(
                            onTap: () => _copyDayScheduleToAllActive(day),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.copy_all_rounded,
                                    size: 13,
                                    color: Color(0xFF45A5C7),
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Salin ke Hari Lain',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF45A5C7),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ] else
                        const Text(
                          'Libur / Tidak Praktik',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF94A3B8),
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                    ],
                  ),
                  if (day.isActive) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => _pickWorkDayTime(day, isStart: true),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFCBD5E1),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.wb_sunny_outlined,
                                    size: 16,
                                    color: Color(0xFF45A5C7),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Mulai: ${day.startFormatted}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F2646),
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.edit_calendar_outlined,
                                    size: 15,
                                    color: Color(0xFF7A93AA),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            's/d',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF7A93AA),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: () => _pickWorkDayTime(day, isStart: false),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFCBD5E1),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.nights_stay_outlined,
                                    size: 16,
                                    color: Color(0xFF45A5C7),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Selesai: ${day.endFormatted}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F2646),
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.edit_calendar_outlined,
                                    size: 15,
                                    color: Color(0xFF7A93AA),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Sesi Konsultasi (20 menit/sesi — ketuk slot untuk mengaktifkan/menonaktifkan):',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ...allSlots.map((slot) {
                          final isSlotActive = !day.excludedSlots.contains(slot);
                          return InkWell(
                            onTap: () {
                              setState(() {
                                if (isSlotActive) {
                                  day.excludedSlots.add(slot);
                                } else {
                                  day.excludedSlots.remove(slot);
                                }
                              });
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isSlotActive
                                    ? const Color(0xFFE0F2FE)
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSlotActive
                                      ? const Color(0xFF38BDF8)
                                      : const Color(0xFFCBD5E1),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isSlotActive
                                        ? Icons.check_circle_rounded
                                        : Icons.remove_circle_outline_rounded,
                                    size: 13,
                                    color: isSlotActive
                                        ? const Color(0xFF0284C7)
                                        : const Color(0xFF94A3B8),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    slot,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: isSlotActive
                                          ? FontWeight.w700
                                          : FontWeight.normal,
                                      color: isSlotActive
                                          ? const Color(0xFF0369A1)
                                          : const Color(0xFF94A3B8),
                                      decoration: isSlotActive
                                          ? null
                                          : TextDecoration.lineThrough,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                        if (day.canExtendBy20Minutes)
                          InkWell(
                            onTap: () {
                              setState(() {
                                day.extendBy20Minutes();
                              });
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFF34D399)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.add_rounded,
                                    size: 14,
                                    color: Color(0xFF059669),
                                  ),
                                  SizedBox(width: 3),
                                  Text(
                                    '+1 Sesi (20 mnt)',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF059669),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildTermsAndRulesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Kotak Ketentuan yang Berlaku
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFDE68A), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.verified_outlined,
                    color: Color(0xFFD97706),
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Ketentuan Praktik & Konsultasi Dokter HaloPet',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildRuleItem(
                icon: Icons.timer_outlined,
                title: 'Durasi Konsultasi Maksimal 20 Menit',
                subtitle:
                    'Setiap sesi tele-konsultasi berlangsung maksimal 20 menit per pasien.',
              ),
              const SizedBox(height: 8),
              _buildRuleItem(
                icon: Icons.payments_outlined,
                title: 'Biaya Konsultasi Rp 25.000',
                subtitle:
                    'Untuk sementara, biaya konsultasi ditetapkan satu tarif seragam yaitu Rp 25.000 per sesi.',
              ),
              const SizedBox(height: 8),
              _buildRuleItem(
                icon: Icons.access_time_rounded,
                title: 'Jam Konsultasi 06.00 hingga 23.00 Setiap Hari',
                subtitle:
                    'Layanan jadwal konsultasi hanya dibuka mulai pukul 06.00 hingga 23.00 WIB setiap hari.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Checkbox 1: Persetujuan Ketentuan Layanan
        InkWell(
          onTap: () =>
              setState(() => _agreeToServiceRules = !_agreeToServiceRules),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: _agreeToServiceRules,
                    onChanged: (v) =>
                        setState(() => _agreeToServiceRules = v ?? false),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    side: const BorderSide(color: Color(0xFFE0E5EC)),
                    activeColor: const Color(0xFF45A5C7),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: RichText(
                    text: const TextSpan(
                      text:
                          'Saya menyetujui ketentuan yang berlaku di HaloPet: waktu konsultasi maksimal 20 menit per sesi, biaya konsultasi sementara Rp 25.000, serta jam operasional konsultasi pukul 06.00 hingga 23.00 WIB setiap hari. ',
                      style: TextStyle(
                        color: Color(0xFF0F2646),
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        height: 1.4,
                      ),
                      children: [
                        TextSpan(
                          text: '*',
                          style: TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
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
        const SizedBox(height: 12),

        // Checkbox 2: Pakta Integritas & Kode Etik
        InkWell(
          onTap: () => setState(() => _agreeToTerms = !_agreeToTerms),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: _agreeToTerms,
                    onChanged: (v) =>
                        setState(() => _agreeToTerms = v ?? false),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    side: const BorderSide(color: Color(0xFFE0E5EC)),
                    activeColor: const Color(0xFF45A5C7),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: RichText(
                    text: const TextSpan(
                      text:
                          'Saya menyatakan bahwa seluruh data, nomor STRV, KTA PDHI, dan SIP yang diunggah adalah asli, sah, dan masih aktif. Saya bersedia mematuhi Kode Etik Dokter Hewan Indonesia (KEDHI) serta Standar Operasional Prosedur (SOP) Telemedisin HaloPet (melakukan anamnesa yang cermat dan menjaga kerahasiaan data rekam medis pasien). ',
                      style: TextStyle(
                        color: Color(0xFF7A93AA),
                        fontSize: 12,
                        height: 1.4,
                      ),
                      children: [
                        TextSpan(
                          text: '*',
                          style: TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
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
      ],
    );
  }

  Widget _buildRuleItem({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: const Color(0xFFB45309)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF78350F),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF92400E),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DoctorWorkDayConfig {
  final int weekday;
  final String dayName;
  bool isActive;
  TimeOfDay startTime;
  TimeOfDay endTime;
  final Set<String> excludedSlots = {};
  final Set<String> extraSlots = {};

  _DoctorWorkDayConfig({
    required this.weekday,
    required this.dayName,
    required this.isActive,
    this.startTime = const TimeOfDay(hour: 9, minute: 0),
    this.endTime = const TimeOfDay(hour: 11, minute: 0),
  });

  String get startFormatted =>
      '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}';

  String get endFormatted =>
      '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}';

  bool get canExtendBy20Minutes =>
      (endTime.hour * 60 + endTime.minute) + 20 <= 23 * 60;

  void extendBy20Minutes() {
    final endMins = endTime.hour * 60 + endTime.minute;
    if (endMins + 20 <= 23 * 60) {
      final sH = (endMins ~/ 60).toString().padLeft(2, '0');
      final sM = (endMins % 60).toString().padLeft(2, '0');
      final nextMins = endMins + 20;
      final eH = (nextMins ~/ 60).toString().padLeft(2, '0');
      final eM = (nextMins % 60).toString().padLeft(2, '0');
      excludedSlots.remove('$sH:$sM - $eH:$eM');
      endTime = TimeOfDay(hour: nextMins ~/ 60, minute: nextMins % 60);
    }
  }

  void addSlotsFromRange(TimeOfDay rangeStart, TimeOfDay rangeEnd) {
    int curr = rangeStart.hour * 60 + rangeStart.minute;
    final int rEndMins = rangeEnd.hour * 60 + rangeEnd.minute;
    if (curr < 6 * 60) curr = 6 * 60;
    final int cappedEnd = rEndMins > 23 * 60 ? 23 * 60 : rEndMins;

    final int curStartMins = startTime.hour * 60 + startTime.minute;
    final int curEndMins = endTime.hour * 60 + endTime.minute;

    // If range connects to or expands primary start/end, update startTime/endTime as well
    if (curr < curStartMins && cappedEnd >= curStartMins) {
      startTime = TimeOfDay(hour: curr ~/ 60, minute: curr % 60);
    }
    if (cappedEnd > curEndMins && curr <= curEndMins) {
      endTime = TimeOfDay(hour: cappedEnd ~/ 60, minute: cappedEnd % 60);
    }

    while (curr + 20 <= cappedEnd) {
      final sH = (curr ~/ 60).toString().padLeft(2, '0');
      final sM = (curr % 60).toString().padLeft(2, '0');
      final eH = ((curr + 20) ~/ 60).toString().padLeft(2, '0');
      final eM = ((curr + 20) % 60).toString().padLeft(2, '0');
      final slotStr = '$sH:$sM - $eH:$eM';
      extraSlots.add(slotStr);
      excludedSlots.remove(slotStr);
      curr += 20;
    }
  }

  List<String> get allGeneratedSlots {
    final Set<String> slotSet = {};
    int curr = startTime.hour * 60 + startTime.minute;
    final int endMins = endTime.hour * 60 + endTime.minute;

    if (curr < 6 * 60) curr = 6 * 60;
    final int cappedEnd = endMins > 23 * 60 ? 23 * 60 : endMins;

    while (curr + 20 <= cappedEnd) {
      final sH = (curr ~/ 60).toString().padLeft(2, '0');
      final sM = (curr % 60).toString().padLeft(2, '0');
      final eH = ((curr + 20) ~/ 60).toString().padLeft(2, '0');
      final eM = ((curr + 20) % 60).toString().padLeft(2, '0');
      slotSet.add('$sH:$sM - $eH:$eM');
      curr += 20;
    }
    if (slotSet.isEmpty && curr < cappedEnd) {
      final sH = (curr ~/ 60).toString().padLeft(2, '0');
      final sM = (curr % 60).toString().padLeft(2, '0');
      final eH = (cappedEnd ~/ 60).toString().padLeft(2, '0');
      final eM = (cappedEnd % 60).toString().padLeft(2, '0');
      slotSet.add('$sH:$sM - $eH:$eM');
    }
    slotSet.addAll(extraSlots);
    final sorted = slotSet.toList()..sort();
    return sorted;
  }

  List<String> get activeSlots =>
      allGeneratedSlots.where((s) => !excludedSlots.contains(s)).toList();
}
