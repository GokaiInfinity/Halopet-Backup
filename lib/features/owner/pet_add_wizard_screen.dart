import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:halopet_mobile/services/supabase_storage_service.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/pet_provider.dart';

class PetAddWizardScreen extends StatefulWidget {
  const PetAddWizardScreen({super.key});

  @override
  State<PetAddWizardScreen> createState() => _PetAddWizardScreenState();
}

class _PetAddWizardScreenState extends State<PetAddWizardScreen> {
  int pageIndex = 0;

  int get currentStep {
    if (pageIndex <= 2) return 0;
    if (pageIndex == 3) return 1;
    if (pageIndex == 4) return 2;
    return 3;
  }

  final PageController _pageController = PageController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _birthDateController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _otherBreedController = TextEditingController();

  static const List<String> _popularDogBreeds = [
    'Buldog Prancis',
    'Chihuahua',
    'Golden Retriever',
    'Labrador retriever',
    'Miniature Schnauzer',
    'Pomeranian',
    'Poodle',
    'Shih Tzu',
    'Siberian Husky',
  ];

  static const List<String> _popularCatBreeds = [
    'Anggora',
    'Bengal',
    'British Shorthair',
    'Campuran Persia',
    'Kucing Ras Campuran',
    'Maine Coon',
    'Persia',
    'Scottish Fold',
    'Siamese',
  ];

  static const List<String> _dogBloodTypes = [
    'DEA 1.1',
    'DEA 1.2',
    'DEA 3',
    'DEA 4',
    'DEA 5',
    'DEA 7',
    'Masih Rahasia Nih 🤫✨',
  ];

  static const List<String> _catBloodTypes = [
    'A',
    'B',
    'AB',
    'Masih Rahasia Nih 🤫✨',
  ];

  String? _selectedBreedOption;
  String _ageDisplay = '';

  @override
  void initState() {
    super.initState();
    _selectedBreedOption = _popularDogBreeds.first;
    breed = _popularDogBreeds.first;
    _recoverLostCameraPhoto();
  }

  /// Android bisa mematikan Activity saat aplikasi kamera terbuka (RAM kecil).
  /// Ambil kembali foto yang hilang agar tidak terlihat seperti crash.
  Future<void> _recoverLostCameraPhoto() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final response = await ImagePicker().retrieveLostData();
      if (response.isEmpty) return;
      final files = response.files ??
          (response.file != null ? [response.file!] : <XFile>[]);
      if (files.isNotEmpty && mounted) {
        setState(() {
          petPhoto = files.first.path;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _birthDateController.dispose();
    _ageController.dispose();
    _weightController.dispose();
    _otherBreedController.dispose();
    super.dispose();
  }

  void _calculateDetailedAge(DateTime birthDateTime) {
    final now = DateTime.now();
    if (birthDateTime.isAfter(now)) {
      _ageController.text = '0';
      _ageDisplay = '0 hari';
      age = '0';
      return;
    }

    int years = now.year - birthDateTime.year;
    int months = now.month - birthDateTime.month;
    int days = now.day - birthDateTime.day;

    if (days < 0) {
      // Pinjam hari dari bulan sebelumnya
      final prevMonthLastDay = DateTime(now.year, now.month, 0).day;
      days += prevMonthLastDay;
      months--;
    }

    if (months < 0) {
      months += 12;
      years--;
    }

    final parts = <String>[];
    if (years > 0) parts.add('$years tahun');
    if (months > 0) parts.add('$months bulan');
    if (days > 0 || parts.isEmpty) parts.add('$days hari');

    _ageDisplay = parts.join(' ');
    _ageController.text = _ageDisplay;
    age = years.toString(); // tetap simpan integer tahun untuk backward compatibility di db
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        _birthDateController.text =
            "${picked.day.toString().padLeft(2, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.year}";
        birthDate = _birthDateController.text;
        _calculateDetailedAge(picked);
      });
    }
  }

  // Step 1: Identitas
  final _identitasForm = GlobalKey<FormState>();
  String name = '';
  String species = 'Anjing';
  String breed = '';
  String gender = 'Ganteng';
  String petPhoto = '';
  List<String> additionalPhotos = [];
  String microchipId = '';
  String bloodType = 'Masih Rahasia Nih 🤫✨';

  Future<bool> _ensureCameraPermission() async {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Izin kamera diperlukan untuk mengambil foto.'),
            ),
          );
        }
        return false;
      }
    }
    return true;
  }

  Future<void> _pickImage(ImageSource source) async {
    if (source == ImageSource.camera) {
      final ok = await _ensureCameraPermission();
      if (!ok) return;
    }
    final picker = ImagePicker();
    try {
      final pickedFile = await picker.pickImage(source: source, imageQuality: 85);
      if (pickedFile != null) {
        setState(() {
          petPhoto = pickedFile.path;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil foto: $e')),
        );
      }
    }
  }

  Future<void> _pickAdditionalImages() async {
    final picker = ImagePicker();
    final pickedFiles = await picker.pickMultiImage();
    if (pickedFiles.isNotEmpty) {
      setState(() {
        for (var file in pickedFiles) {
          if (additionalPhotos.length < 10) {
            additionalPhotos.add(file.path);
          }
        }
      });
    }
  }

  Future<void> _pickAdditionalImageCamera() async {
    final ok = await _ensureCameraPermission();
    if (!ok) return;
    final picker = ImagePicker();
    try {
      final pickedFile =
          await picker.pickImage(source: ImageSource.camera, imageQuality: 85);
      if (pickedFile != null) {
        setState(() {
          if (additionalPhotos.length < 10) {
            additionalPhotos.add(pickedFile.path);
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil foto: $e')),
        );
      }
    }
  }

  // Step 2: Fisik
  final _fisikForm = GlobalKey<FormState>();
  String birthDate = '';
  String age = '';
  String weight = '';
  String colorMarks = '';
  String sterilized = 'Belum Steril';

  // Step 3: Riwayat
  final _riwayatForm = GlobalKey<FormState>();
  List<Map<String, String>> riwayatVaksin = [];
  List<String> alergi = [];
  List<Map<String, String>> riwayatPenyakit = [];

  bool saving = false;

  void _next() async {
    if (pageIndex == 0 || pageIndex == 1) {
      // Just advance
    } else if (pageIndex == 2) {
      if (!_identitasForm.currentState!.validate()) return;
      _identitasForm.currentState!.save();
      name = _nameController.text.trim();
      if (_selectedBreedOption == 'Others') {
        breed = _otherBreedController.text.trim();
      } else if (_selectedBreedOption != null) {
        breed = _selectedBreedOption!;
      }
      if (breed.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Silakan pilih ras hewan terlebih dahulu.')),
        );
        return;
      }
    } else if (pageIndex == 3) {
      if (!_fisikForm.currentState!.validate()) return;
      _fisikForm.currentState!.save();
    } else if (pageIndex == 4) {
      if (!_riwayatForm.currentState!.validate()) return;
      _riwayatForm.currentState!.save();
    } else if (pageIndex == 5) {
      // Save to database
      name = _nameController.text.trim();
      setState(() => saving = true);
      final ownerId = context.read<AuthProvider>().user!.id;

      String finalPhoto = petPhoto;
      if (finalPhoto.isNotEmpty && !finalPhoto.startsWith('http')) {
        final uploaded = await SupabaseStorageService.uploadImage(File(finalPhoto));
        if (uploaded != null) finalPhoto = uploaded;
      }

      List<String> finalAdditionalPhotos = [];
      for (final path in additionalPhotos) {
        if (path.isNotEmpty && !path.startsWith('http')) {
          final uploaded = await SupabaseStorageService.uploadImage(File(path));
          if (uploaded != null) {
            finalAdditionalPhotos.add(uploaded);
          } else {
            finalAdditionalPhotos.add(path);
          }
        } else {
          finalAdditionalPhotos.add(path);
        }
      }

      final savedId = await context.read<PetProvider>().save({
        'owner_id': ownerId,
        'name': name,
        'species': species,
        'breed': breed,
        'gender': gender,
        'age': int.tryParse(age) ?? 0,
        'weight': double.tryParse(weight) ?? 0,
        'photo': finalPhoto,
        'tanggal_lahir': birthDate,
        'warna_ciri': colorMarks,
        'status_steril': sterilized,
        'alergi': alergi.join(', '),
        'additional_photos': json.encode(finalAdditionalPhotos),
        'microchip_id': microchipId,
        'blood_type': bloodType,
      });

      if (savedId != null) {
        for (final v in riwayatVaksin) {
          await context.read<PetProvider>().saveVaccination({
            'pet_id': savedId,
            'name': v['name'],
            'date': v['date'],
            'status': 'Aktif'
          });
        }
        for (final p in riwayatPenyakit) {
          await context.read<PetProvider>().saveDisease({
            'pet_id': savedId,
            'name': p['name'],
            'date': p['date'],
            'status': 'Sembuh'
          });
        }
      }
      setState(() => saving = false);
      if (savedId == null) return; // Handle error if needed

      if (context.mounted) Navigator.pop(context);
      return;
    }

    setState(() {
      pageIndex++;
    });
    _pageController.nextPage(
        duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);

  }

  void _prev() {
    if (pageIndex > 0) {
      setState(() {
        pageIndex--;
      });
      _pageController.previousPage(
          duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    } else {
      Navigator.pop(context);
    }
  }

    @override
    Widget build(BuildContext context) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          leading:
              IconButton(icon: const Icon(Icons.arrow_back), onPressed: _prev),
          title: Text(
            [
              '🐶 Tambah Si Gemoy 🐱',
              'Spill Foto Anabul 📸✨',
              'PAWCARE ID',
              'Fisik Anabul',
              'PETFOLIO',
              '🐶 PROFIL ANABUL 🐱'
            ][pageIndex],
            style: GoogleFonts.chewy(
                fontWeight: FontWeight.bold,
                fontSize: 26,
                letterSpacing: 0.8,
                color: const Color(0xFF0F2646)),
          ),
          centerTitle: true,
          backgroundColor: Colors.white,
          elevation: 0,
          iconTheme: const IconThemeData(color: Color(0xFF0F2646)),
        ),
        body: Column(
          children: [
            if (pageIndex >= 2) _buildStepper(),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildSplashStep(),
                  _buildUploadPhotoStep(),
                  _buildIdentitasStep(),
                  _buildFisikStep(),
                  _buildRiwayatStep(),
                  _buildRingkasanStep(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: ElevatedButton(
                onPressed: saving ? null : _next,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  backgroundColor: const Color(0xFF45A5C7),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: saving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(pageIndex == 5 ? 'Simpan' : 'Lanjut',
                        style: GoogleFonts.chewy(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            letterSpacing: 0.5)),
              ),
            ),
          ],
        ),
      );
    }

  Widget _buildStepper() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildStepIndicator(0, 'PAWCARE ID'),
          _buildLine(0),
          _buildStepIndicator(1, 'Fisik'),
          _buildLine(1),
          _buildStepIndicator(2, 'PETFOLIO'),
          _buildLine(2),
          _buildStepIndicator(3, 'Yeay Siap! 🥳🐾'),
        ],
      ),
    );
  }

  Widget _buildLine(int stepIndex) {
    return Expanded(
      child: Container(
        height: 2,
        color: currentStep > stepIndex
            ? const Color(0xFF4CAF50)
            : const Color(0xFFE0E5EC),
      ),
    );
  }

  Widget _buildStepIndicator(int stepIndex, String label) {
    final isCompleted = currentStep > stepIndex;
    final isActive = currentStep == stepIndex;

    return Column(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: isCompleted
                ? const Color(0xFF4CAF50)
                : isActive
                    ? const Color(0xFF45A5C7)
                    : const Color(0xFFE0E5EC),
            shape: BoxShape.circle,
          ),
          child: isCompleted
              ? const Icon(Icons.check, color: Colors.white, size: 16)
              : Center(
                  child: Text('${stepIndex + 1}',
                      style: GoogleFonts.chewy(
                          color:
                              isActive ? Colors.white : const Color(0xFF7A93AA),
                          fontSize: 14,
                          fontWeight: FontWeight.bold))),
        ),
        const SizedBox(height: 6),
        Text(label,
            style: GoogleFonts.chewy(
                color: isActive
                    ? const Color(0xFF45A5C7)
                    : (isCompleted
                        ? const Color(0xFF4CAF50)
                        : const Color(0xFF7A93AA)),
                fontSize: 12,
                letterSpacing: 0.5)),
      ],
    );
  }

  Widget _buildSplashStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 48,
                backgroundColor: const Color(0xFF45A5C7),
                child: Transform.rotate(
                  angle: -0.1,
                  child: const Icon(
                    Icons.pets,
                    color: Colors.white,
                    size: 52,
                  ),
                ),
              ),
              const SizedBox(width: 20),
              CircleAvatar(
                radius: 48,
                backgroundColor: const Color(0xFF45A5C7),
                child: Transform.rotate(
                  angle: 0.1,
                  child: const Icon(
                    Icons.pets,
                    color: Color(0xFFFFD54F),
                    size: 52,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          Text(
            'Siapa yang gabung yaaaaa 🐾',
            textAlign: TextAlign.center,
            style: GoogleFonts.chewy(
                fontWeight: FontWeight.w800,
                fontSize: 24,
                letterSpacing: 0.5,
                color: const Color(0xFF0F2646)),
          ),
          const SizedBox(height: 16),
          Text(
            'Lengkapi identitas dasar anabul\nuntuk memulai profil kesehatan gemoynya ✨',
            textAlign: TextAlign.center,
            style: GoogleFonts.chewy(
                color: const Color(0xFF7A93AA),
                fontSize: 15,
                letterSpacing: 0.5),
          ),
          const SizedBox(height: 48),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE0E5EC)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Color(0xFFE6F4F8),
                    shape: BoxShape.circle,
                  ),
                  child:
                      const Icon(Icons.add, color: Color(0xFF45A5C7), size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Profil lengkap membantu dokter 🩺',
                          style: GoogleFonts.chewy(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              letterSpacing: 0.5,
                              color: const Color(0xFF0F2646))),
                      const SizedBox(height: 4),
                      Text('memberi rekomendasi lebih tepat & akurat ✨',
                          style: GoogleFonts.chewy(
                              fontSize: 12,
                              letterSpacing: 0.4,
                              color: const Color(0xFF7A93AA))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUploadPhotoStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFE6F4F8), width: 2),
            ),
            child: petPhoto.isNotEmpty
                ? CircleAvatar(
                    radius: 64,
                    backgroundImage: FileImage(File(petPhoto)),
                  )
                : const CircleAvatar(
                    radius: 64,
                    backgroundColor: Color(0xFFE6F4F8),
                    child: Icon(Icons.camera_alt, color: Color(0xFF45A5C7), size: 48),
                  ),
          ),
          const SizedBox(height: 32),
          Text(
            'Tambahkan Vibes Terbaik\nAnabul Kesayanganmu ❤️🐶🐱❤️',
            textAlign: TextAlign.center,
            style: GoogleFonts.chewy(
                fontSize: 24,
                letterSpacing: 0.5,
                color: const Color(0xFF0F2646)),
          ),
          const SizedBox(height: 16),
          Text(
            'Foto ini akan digunakan di profil anabul kesayanganmu 🐾',
            textAlign: TextAlign.center,
            style: GoogleFonts.chewy(
                color: const Color(0xFF7A93AA),
                fontSize: 15,
                letterSpacing: 0.5),
          ),
          const SizedBox(height: 32),
          OutlinedButton(
            onPressed: () => _pickImage(ImageSource.gallery),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
              side: const BorderSide(color: Color(0xFF45A5C7)),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: Text('Pilih Foto 🖼️',
                style: GoogleFonts.chewy(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    letterSpacing: 0.5,
                    color: const Color(0xFF45A5C7))),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: () => _pickImage(ImageSource.camera),
            icon: const Icon(Icons.add, color: Color(0xFF0F2646)),
            label: Text('Atau ambil foto 📸',
                style: GoogleFonts.chewy(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    letterSpacing: 0.5,
                    color: const Color(0xFF0F2646))),
          ),
          const SizedBox(height: 32),
          const Divider(),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text('Spill Pose Gemoy Anabul 📸✨',
                      style: GoogleFonts.chewy(
                          fontSize: 16,
                          letterSpacing: 0.5,
                          color: const Color(0xFF0F2646))),
                  const SizedBox(width: 4),
                  Text('(Max 10)',
                      style: GoogleFonts.chewy(
                          fontSize: 13,
                          letterSpacing: 0.5,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF7A93AA))),
                ],
              ),
              Text('${additionalPhotos.length}/10',
                  style: GoogleFonts.chewy(
                      fontSize: 14,
                      letterSpacing: 0.5,
                      color: const Color(0xFF7A93AA))),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.start,
            children: [
              ...additionalPhotos.asMap().entries.map((entry) {
                int idx = entry.key;
                String path = entry.value;
                return Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(File(path),
                          width: 80, height: 80, fit: BoxFit.cover),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            additionalPhotos.removeAt(idx);
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                              color: Colors.white, shape: BoxShape.circle),
                          child: const Icon(Icons.close, size: 16, color: Colors.red),
                        ),
                      ),
                    ),
                  ],
                );
              }).toList(),
              if (additionalPhotos.length < 10)
                GestureDetector(
                  onTap: () {
                    showModalBottomSheet(
                      context: context,
                      builder: (BuildContext bc) {
                        return SafeArea(
                          child: Wrap(
                            children: <Widget>[
                              ListTile(
                                leading: const Icon(Icons.photo_library),
                                title: Text('Galeri 🖼️',
                                    style: GoogleFonts.chewy(
                                        fontSize: 16,
                                        color: const Color(0xFF0F2646))),
                                onTap: () {
                                  Navigator.of(context).pop();
                                  _pickAdditionalImages();
                                },
                              ),
                              ListTile(
                                leading: const Icon(Icons.photo_camera),
                                title: Text('Kamera 📸',
                                    style: GoogleFonts.chewy(
                                        fontSize: 16,
                                        color: const Color(0xFF0F2646))),
                                onTap: () {
                                  Navigator.of(context).pop();
                                  _pickAdditionalImageCamera();
                                },
                              ),
                            ],
                          ),
                        );
                      }
                    );
                  },
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F4F8),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF45A5C7)),
                    ),
                    child: const Icon(Icons.add_a_photo, color: Color(0xFF45A5C7)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 48),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1), // Light yellow
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.error, color: Color(0xFFFFA000)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Gunakan foto terang dengan wajah anabul 🐾',
                          style: GoogleFonts.chewy(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              letterSpacing: 0.5,
                              color: const Color(0xFF0F2646))),
                      const SizedBox(height: 4),
                      Text('terlihat jelas dan tidak terpotong ✨',
                          style: GoogleFonts.chewy(
                              fontSize: 12,
                              letterSpacing: 0.4,
                              color: const Color(0xFF7A93AA))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormTitle(String title, {bool isRequired = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Flexible(
            child: Text(
              title,
              style: GoogleFonts.chewy(
                fontWeight: FontWeight.normal,
                fontSize: 18,
                letterSpacing: 0.5,
                color: const Color(0xFF0F2646),
              ),
            ),
          ),
          if (isRequired) ...[
            const SizedBox(width: 4),
            Text(
              '*',
              style: GoogleFonts.chewy(
                color: const Color(0xFFE57373),
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildIdentitasStep() {
    return Form(
      key: _identitasForm,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          _buildFormTitle('SIAPA NAMA SI ANABUL 🐾🏷️', isRequired: true),
          TextFormField(
            controller: _nameController,
            decoration: InputDecoration(
              hintText: 'Contoh: Milo',
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
            ),
            validator: (v) => v == null || v.trim().isEmpty ? 'Wajib diisi' : null,
            onChanged: (v) => name = v.trim(),
            onSaved: (v) => name = (v ?? '').trim(),
          ),
          const SizedBox(height: 20),
          _buildFormTitle('GENG ANABUL MANA NIH 🐶🐱', isRequired: true),
          Row(
            children: [
              Expanded(
                  child: _buildChoiceChip('Anjing', species, (val) {
                setState(() {
                  species = val;
                  _selectedBreedOption = _popularDogBreeds.first;
                  breed = _popularDogBreeds.first;
                  _otherBreedController.clear();
                  if (!_dogBloodTypes.contains(bloodType)) {
                    bloodType = 'Masih Rahasia Nih 🤫✨';
                  }
                });
              })),
              const SizedBox(width: 12),
              Expanded(
                  child: _buildChoiceChip('Kucing', species, (val) {
                setState(() {
                  species = val;
                  _selectedBreedOption = _popularCatBreeds.first;
                  breed = _popularCatBreeds.first;
                  _otherBreedController.clear();
                  if (!_catBloodTypes.contains(bloodType)) {
                    bloodType = 'Masih Rahasia Nih 🤫✨';
                  }
                });
              })),
            ],
          ),
          const SizedBox(height: 20),
          _buildFormTitle('RAS & KETURUNAN ANABUL 👑🐾', isRequired: true),
          _buildBreedRadioGroup(),
          const SizedBox(height: 20),
          _buildFormTitle('GENDER ♂️♀️', isRequired: true),
          Row(
            children: [
              Expanded(
                  child: _buildChoiceChip(
                'Ganteng',
                (gender == 'Betina' || gender == 'Cantik') ? 'Cantik' : 'Ganteng',
                (val) => setState(() => gender = 'Ganteng'),
                icon: Icons.male,
                iconColor: const Color(0xFF1E88E5),
              )),
              const SizedBox(width: 12),
              Expanded(
                  child: _buildChoiceChip(
                'Cantik',
                (gender == 'Betina' || gender == 'Cantik') ? 'Cantik' : 'Ganteng',
                (val) => setState(() => gender = 'Cantik'),
                icon: Icons.female,
                iconColor: const Color(0xFFE91E63),
              )),
            ],
          ),
          const SizedBox(height: 20),
          _buildFormTitle('HARI ULTAH SI GEMOY 🎂🎉', isRequired: true),
          TextFormField(
            controller: _birthDateController,
            readOnly: true,
            onTap: () => _selectDate(context),
            decoration: InputDecoration(
              hintText: 'Pilih tanggal lahir',
              prefixIcon: const Icon(Icons.calendar_today_outlined,
                  color: Color(0xFFB0C4D9)),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
            ),
            validator: (v) => v == null || v.trim().isEmpty
                ? 'Tanggal lahir wajib dipilih'
                : null,
            onSaved: (v) => birthDate = v ?? '',
          ),
          const SizedBox(height: 20),
          _buildFormTitle('SUDAH SEBERAPA BESAR (USIA) ⏳🐾', isRequired: true),
          TextFormField(
            controller: _ageController,
            readOnly: true,
            decoration: InputDecoration(
              hintText: 'Pilih tanggal lahir di atas untuk menghitung umur',
              helperText: _ageDisplay.isNotEmpty
                  ? 'Perhitungan otomatis: $_ageDisplay'
                  : null,
              helperStyle: GoogleFonts.chewy(
                  color: const Color(0xFF45A5C7),
                  fontSize: 13,
                  fontWeight: FontWeight.bold),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Umur wajib diisi (pilih tanggal lahir)' : null,
            onSaved: (v) => age = v ?? '',
          ),
          const SizedBox(height: 20),
          _buildFormTitle('TIMBANGAN GEMBUL (KG) ⚖️✨', isRequired: true),
          TextFormField(
            controller: _weightController,
            decoration: InputDecoration(
              hintText: 'Contoh: 12.5',
              suffixText: 'kg',
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Berat badan wajib diisi';
              final parsed = double.tryParse(v.trim().replaceAll(',', '.'));
              if (parsed == null || parsed <= 0) return 'Masukkan angka berat badan yang valid';
              return null;
            },
            onSaved: (v) => weight = (v ?? '').trim().replaceAll(',', '.'),
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: const Color(0xFFF8F9FA),
                borderRadius: BorderRadius.circular(12)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('STATUS DATA: BELUM TERSIMPAN',
                    style: GoogleFonts.chewy(color: const Color(0xFF7A93AA), fontSize: 13, letterSpacing: 0.5)),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                      color: const Color(0xFFFFEBEE),
                      borderRadius: BorderRadius.circular(16)),
                  child: Text('WAJIB DIISI',
                      style: GoogleFonts.chewy(
                          color: const Color(0xFFE57373),
                          fontSize: 12,
                          letterSpacing: 0.5)),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildFisikStep() {
    return Form(
      key: _fisikForm,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          _buildFormTitle('OUTFIT BULU & CIRI GEMAS (OPSIONAL) 🎨✨'),
          TextFormField(
            decoration: InputDecoration(
              hintText: 'Contoh: Bulu coklat keemasan',
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
            ),
            onSaved: (v) => colorMarks = v ?? '',
          ),
          const SizedBox(height: 20),
          _buildFormTitle('SUDAH STERIL ATAU BELUM ✂️🩺'),
          Row(
            children: [
              Expanded(
                  child: _buildChoiceChip('Belum Steril', sterilized,
                      (val) => setState(() => sterilized = val))),
              const SizedBox(width: 12),
              Expanded(
                  child: _buildChoiceChip('Sudah Steril', sterilized,
                      (val) => setState(() => sterilized = val))),
            ],
          ),
          const SizedBox(height: 20),
          _buildFormTitle('CHIP IDENTITAS CANGGIH (OPSIONAL) 🛰️🏷️'),
          TextFormField(
            decoration: InputDecoration(
              hintText: 'Contoh: 900123456789012',
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
            ),
            onSaved: (v) => microchipId = v ?? '',
          ),
          const SizedBox(height: 20),
          _buildFormTitle('TIPE DARAH ANABUL (OPSIONAL) 🩸🧬'),
          _buildBloodTypeRadioGroup(),
        ],
      ),
    );
  }

  Widget _buildRiwayatStep() {
    return Form(
      key: _riwayatForm,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          _buildListField<Map<String, String>>(
              'PASPOR VAKSIN 1 TAHUN TERAKHIR 💉🛡️',
              riwayatVaksin,
              () => _showAddMapDialog(
                  'PASPOR VAKSIN 1 TAHUN TERAKHIR 💉🛡️',
                  (val) => setState(() => riwayatVaksin.add(val))),
              (idx) => setState(() => riwayatVaksin.removeAt(idx)),
              (item) => '${item['name']} (${item['date']})'),
          const SizedBox(height: 16),
          _buildListField<String>(
              'PANTANGAN & ALERGI ANABUL 🚫⚠️',
              alergi,
              () => _showAddItemDialog(
                  'PANTANGAN & ALERGI ANABUL 🚫⚠️', (val) => setState(() => alergi.add(val))),
              (idx) => setState(() => alergi.removeAt(idx)),
              (item) => item),
          const SizedBox(height: 16),
          _buildListField<Map<String, String>>(
              'CATATAN KESEHATAN & SAKIT 🩹🩺',
              riwayatPenyakit,
              () => _showAddMapDialog(
                  'CATATAN KESEHATAN & SAKIT 🩹🩺',
                  (val) => setState(() => riwayatPenyakit.add(val))),
              (idx) => setState(() => riwayatPenyakit.removeAt(idx)),
              (item) => '${item['name']} (${item['date']})'),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: const Color(0xFFF2F9FA),
                borderRadius: BorderRadius.circular(16)),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                      color: Colors.white, shape: BoxShape.circle),
                  child: const Icon(Icons.info_outline,
                      color: Color(0xFF45A5C7), size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Data kesehatan membantu dokter 🩺',
                          style: GoogleFonts.chewy(
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0F2646),
                              fontSize: 14,
                              letterSpacing: 0.5)),
                      const SizedBox(height: 4),
                      Text('memahami kondisi anabul sebelum konsultasi dimulai ✨',
                          style: GoogleFonts.chewy(
                              color: const Color(0xFF7A93AA),
                              fontSize: 12,
                              letterSpacing: 0.4)),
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

  Widget _buildChoiceChip(
      String label, String groupValue, Function(String) onSelect,
      {IconData? icon, Color? iconColor}) {
    final isSelected = label == groupValue;
    return GestureDetector(
      onTap: () => onSelect(label),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE6F4F8) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: isSelected
                  ? const Color(0xFF45A5C7)
                  : const Color(0xFFE0E5EC)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
                isSelected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: isSelected
                    ? const Color(0xFF45A5C7)
                    : const Color(0xFFB0C4D9),
                size: 20),
            if (icon != null) ...[
              const SizedBox(width: 8),
              Icon(icon,
                  size: 20,
                  color: iconColor ??
                      (isSelected
                          ? const Color(0xFF45A5C7)
                          : const Color(0xFF7A93AA))),
            ],
            const SizedBox(width: 8),
            Text(label,
                style: GoogleFonts.chewy(
                    color: isSelected
                        ? const Color(0xFF45A5C7)
                        : const Color(0xFF7A93AA),
                    fontSize: 16,
                    letterSpacing: 0.5)),
          ],
        ),
      ),
    );
  }

  Widget _buildBreedRadioChip(
      String label, String groupValue, Function(String) onSelect) {
    final isSelected = label == groupValue;
    return GestureDetector(
      onTap: () => onSelect(label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE6F4F8) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: isSelected
                  ? const Color(0xFF45A5C7)
                  : const Color(0xFFE0E5EC),
              width: isSelected ? 1.5 : 1.0),
        ),
        child: Row(
          children: [
            Icon(
                isSelected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: isSelected
                    ? const Color(0xFF45A5C7)
                    : const Color(0xFFB0C4D9),
                size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.chewy(
                    color: isSelected
                        ? const Color(0xFF45A5C7)
                        : const Color(0xFF0F2646),
                    fontSize: 15,
                    letterSpacing: 0.4),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBreedRadioGroup() {
    final breedList =
        species == 'Anjing' ? _popularDogBreeds : _popularCatBreeds;
    final allOptions = [...breedList, 'Others'];

    final mid = (allOptions.length / 2).ceil();
    final leftCol = allOptions.sublist(0, mid);
    final rightCol = allOptions.sublist(mid);

    final List<Widget> rows = [];
    for (int i = 0; i < mid; i++) {
      final item1 = leftCol[i];
      final item2 = i < rightCol.length ? rightCol[i] : null;

      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildBreedRadioChip(
                  item1,
                  _selectedBreedOption ?? '',
                  (val) {
                    setState(() {
                      _selectedBreedOption = val;
                      if (val != 'Others') {
                        breed = val;
                      } else {
                        breed = _otherBreedController.text.trim();
                      }
                    });
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: item2 != null
                    ? _buildBreedRadioChip(
                        item2,
                        _selectedBreedOption ?? '',
                        (val) {
                          setState(() {
                            _selectedBreedOption = val;
                            if (val != 'Others') {
                              breed = val;
                            } else {
                              breed = _otherBreedController.text.trim();
                            }
                          });
                        },
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
      rows.add(const SizedBox(height: 8));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...rows,
        if (_selectedBreedOption == 'Others') ...[
          const SizedBox(height: 4),
          TextFormField(
            controller: _otherBreedController,
            decoration: InputDecoration(
              labelText: 'Ketikkan Ras Hewan',
              hintText: 'Contoh: Beagle, Munchkin, dll.',
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF45A5C7))),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: Color(0xFF45A5C7), width: 1.5)),
            ),
            validator: (v) => _selectedBreedOption == 'Others' &&
                    (v == null || v.trim().isEmpty)
                ? 'Wajib diisi jika memilih Others'
                : null,
            onChanged: (v) => breed = v.trim(),
            onSaved: (v) {
              if (_selectedBreedOption == 'Others') breed = (v ?? '').trim();
            },
          ),
        ],
      ],
    );
  }

  Widget _buildBloodTypeRadioGroup() {
    final bloodList =
        species == 'Anjing' ? _dogBloodTypes : _catBloodTypes;

    final mid = (bloodList.length / 2).ceil();
    final leftCol = bloodList.sublist(0, mid);
    final rightCol = bloodList.sublist(mid);

    final List<Widget> rows = [];
    for (int i = 0; i < mid; i++) {
      final item1 = leftCol[i];
      final item2 = i < rightCol.length ? rightCol[i] : null;

      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildBreedRadioChip(
                  item1,
                  bloodType,
                  (val) => setState(() => bloodType = val),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: item2 != null
                    ? _buildBreedRadioChip(
                        item2,
                        bloodType,
                        (val) => setState(() => bloodType = val),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
      rows.add(const SizedBox(height: 8));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: rows,
    );
  }

  Widget _buildRingkasanStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFE6F4F8), width: 2),
            ),
            child: petPhoto.isNotEmpty
                ? CircleAvatar(
                    radius: 48,
                    backgroundImage: FileImage(File(petPhoto)),
                  )
                : const CircleAvatar(
                    radius: 48,
                    backgroundColor: Color(0xFF45A5C7),
                    child: Icon(Icons.pets, color: Colors.white, size: 48),
                  ),
          ),
          const SizedBox(height: 32),
          _buildSummaryRow('PANGGILAN SAYANG 🐾🏷️', name),
          const SizedBox(height: 16),
          _buildSummaryRow('GENG ANABUL 🐶🐱', species),
          const SizedBox(height: 16),
          _buildSummaryRow('RAS & SILSILAH 👑✨', breed),
          const SizedBox(height: 16),
          _buildSummaryRow(
            'GENDER ♂️♀️',
            (gender == 'Betina' || gender == 'Cantik') ? 'Cantik' : 'Ganteng',
            valueWidget: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  (gender == 'Betina' || gender == 'Cantik') ? 'Cantik' : 'Ganteng',
                  style: GoogleFonts.chewy(
                    color: const Color(0xFF0F2646),
                    fontSize: 18,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  (gender == 'Betina' || gender == 'Cantik') ? Icons.female : Icons.male,
                  size: 20,
                  color: (gender == 'Betina' || gender == 'Cantik')
                      ? const Color(0xFFE91E63)
                      : const Color(0xFF1E88E5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildSummaryRow('HARI ULTAH GEMAS 🎂🎉', birthDate.isNotEmpty ? birthDate : '-'),
          const SizedBox(height: 16),
          _buildSummaryRow('USIA MANJA ANABUL ⏳✨', _ageDisplay.isNotEmpty ? _ageDisplay : (age.isNotEmpty ? '$age Tahun' : '-')),
          const SizedBox(height: 16),
          _buildSummaryRow('TIMBANGAN GEMBUL ⚖️💖', weight.isNotEmpty ? '$weight kg' : '-'),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {Widget? valueWidget}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.chewy(
            color: const Color(0xFF0F2646),
            fontSize: 17,
            letterSpacing: 0.5,
          ),
        ),
        Flexible(
          child: valueWidget ??
              Text(
                value,
                textAlign: TextAlign.end,
                style: GoogleFonts.chewy(
                  color: const Color(0xFF0F2646),
                  fontSize: 18,
                  letterSpacing: 0.5,
                ),
              ),
        ),
      ],
    );
  }

  Widget _buildListField<T>(String title, List<T> items, VoidCallback onAddPressed, Function(int) onRemove, String Function(T) labelBuilder) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: GoogleFonts.chewy(
                fontSize: 18,
                letterSpacing: 0.5,
                color: const Color(0xFF0F2646))),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE0E5EC)),
          ),
          child: Row(
            children: [
              Expanded(
                child: items.isEmpty
                    ? Text('Belum diisi',
                        style: GoogleFonts.chewy(
                            color: const Color(0xFF7A93AA), fontSize: 14))
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: items.asMap().entries.map((entry) => Chip(
                          label: Text(labelBuilder(entry.value),
                              style: GoogleFonts.chewy(
                                  color: const Color(0xFF0F2646),
                                  fontSize: 14,
                                  letterSpacing: 0.3)),
                          onDeleted: () => onRemove(entry.key),
                          backgroundColor: const Color(0xFFE6F4F8),
                          deleteIconColor: const Color(0xFF45A5C7),
                        )).toList(),
                      ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: onAddPressed,
                icon: const Icon(Icons.add, color: Color(0xFF45A5C7), size: 16),
                label: Text('Tambah',
                    style: GoogleFonts.chewy(
                        color: const Color(0xFF45A5C7),
                        fontSize: 16,
                        letterSpacing: 0.4)),
              )
            ],
          ),
        ),
      ],
    );
  }

  void _showAddItemDialog(String title, Function(String) onAdd) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Tambah $title',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.chewy(
                      fontSize: 20,
                      letterSpacing: 0.5,
                      color: const Color(0xFF0F2646))),
              const SizedBox(height: 24),
              TextField(
                controller: controller,
                decoration: InputDecoration(
                  hintText: 'Masukkan nama $title',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF45A5C7))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF45A5C7))),
                ),
                autofocus: true,
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('Batal',
                      style: GoogleFonts.chewy(
                          color: const Color(0xFF7A93AA),
                          fontSize: 16,
                          letterSpacing: 0.5)),
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () {
                  if (controller.text.isNotEmpty) {
                    onAdd(controller.text);
                    Navigator.pop(ctx);
                  }
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: const Color(0xFF45A5C7),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text('Simpan',
                    style: GoogleFonts.chewy(
                        color: Colors.white,
                        fontSize: 18,
                        letterSpacing: 0.5)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddMapDialog(String title, Function(Map<String, String>) onAdd) {
    final nameController = TextEditingController();
    final dateController = TextEditingController();
    final isVaccine = title.toUpperCase().contains('VAKSINASI');
    final now = DateTime.now();
    final oneYearAgo = DateTime(now.year - 1, now.month, now.day);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Tambah $title',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.chewy(
                      fontSize: 20,
                      letterSpacing: 0.5,
                      color: const Color(0xFF0F2646))),
              const SizedBox(height: 24),
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  hintText: 'Masukkan nama $title',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF45A5C7))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF45A5C7))),
                ),
                autofocus: true,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: dateController,
                readOnly: true,
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: now,
                    firstDate: isVaccine ? oneYearAgo : DateTime(2000),
                    lastDate: now,
                    helpText: isVaccine ? 'PILIH TANGGAL (1 TAHUN TERAKHIR)' : null,
                  );
                  if (date != null) {
                    final d = date.day.toString().padLeft(2, '0');
                    final m = date.month.toString().padLeft(2, '0');
                    final y = date.year;
                    dateController.text = '$d-$m-$y';
                  }
                },
                decoration: InputDecoration(
                  hintText: isVaccine ? 'Tanggal (1 tahun terakhir)' : 'Tanggal (dd-mm-yyyy)',
                  helperText: isVaccine ? 'Maksimal 1 tahun terakhir' : null,
                  suffixIcon: const Icon(Icons.calendar_today, color: Color(0xFF45A5C7)),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF45A5C7))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF45A5C7))),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('Batal',
                      style: GoogleFonts.chewy(
                          color: const Color(0xFF7A93AA),
                          fontSize: 16,
                          letterSpacing: 0.5)),
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () {
                  if (nameController.text.isNotEmpty && dateController.text.isNotEmpty) {
                    onAdd({
                      'name': nameController.text,
                      'date': dateController.text,
                    });
                    Navigator.pop(ctx);
                  }
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: const Color(0xFF45A5C7),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text('Simpan',
                    style: GoogleFonts.chewy(
                        color: Colors.white,
                        fontSize: 18,
                        letterSpacing: 0.5)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
