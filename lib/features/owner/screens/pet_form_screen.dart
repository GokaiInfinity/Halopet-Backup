import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:halopet_mobile/services/supabase_storage_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../database/database_helper.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/pet_provider.dart';

class PetFormScreen extends StatefulWidget {
  const PetFormScreen({super.key, this.pet});
  final Map<String, Object?>? pet;
  @override
  State<PetFormScreen> createState() => _PetFormScreenState();
}

class _PetFormScreenState extends State<PetFormScreen> {
  final form = GlobalKey<FormState>();
  late final TextEditingController name, breed, age, weight, tanggalLahir, warnaCiri;
  late TextEditingController microchipId;
  String bloodType = 'Masih Rahasia Nih 🤫✨';
  String species = 'Kucing';
  String gender = 'Ganteng';
  String statusSteril = 'Belum Steril';
  String _photoPath = '';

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
  late final TextEditingController _otherBreedController;
  String _ageDisplay = '';

  List<String> alergi = [];
  List<Map<String, String>> riwayatVaksin = [];
  List<Map<String, String>> riwayatPenyakit = [];

  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    final p = widget.pet;
    name = TextEditingController(text: '${p?['name'] ?? ''}');
    breed = TextEditingController(text: '${p?['breed'] ?? ''}');
    age = TextEditingController(text: '${p?['age'] ?? ''}');
    weight = TextEditingController(text: '${p?['weight'] ?? ''}');
    tanggalLahir = TextEditingController(text: '${p?['tanggal_lahir'] ?? ''}');
    warnaCiri = TextEditingController(text: '${p?['warna_ciri'] ?? ''}');
    microchipId = TextEditingController(text: '${p?['microchip_id'] ?? ''}');
    bloodType = p != null && p['blood_type'] != null && p['blood_type'].toString().isNotEmpty && p['blood_type'].toString() != 'Tidak Tahu' ? p['blood_type'].toString() : 'Masih Rahasia Nih 🤫✨';
    
    species = p != null ? '${p['species'] ?? 'Kucing'}' : 'Kucing';
    gender = p != null
        ? ('${p['gender']}'.toLowerCase() == 'betina' || '${p['gender']}'.toLowerCase() == 'cantik'
            ? 'Cantik'
            : 'Ganteng')
        : 'Ganteng';
    statusSteril = p != null ? '${p['status_steril'] ?? 'Belum Steril'}' : 'Belum Steril';
    _photoPath = p != null ? '${p['photo'] ?? ''}' : '';

    final rawAlergi = p?['alergi']?.toString() ?? '';
    if (rawAlergi.isNotEmpty && rawAlergi != '-') {
      alergi = rawAlergi
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty && e != '-')
          .toList();
    }

    final currentBreed = p?['breed']?.toString() ?? '';
    final listToCheck = (species == 'Anjing') ? _popularDogBreeds : _popularCatBreeds;
    if (currentBreed.isNotEmpty) {
      if (listToCheck.contains(currentBreed)) {
        _selectedBreedOption = currentBreed;
        _otherBreedController = TextEditingController();
      } else {
        _selectedBreedOption = 'Others';
        _otherBreedController = TextEditingController(text: currentBreed);
      }
    } else {
      _selectedBreedOption = listToCheck.first;
      breed.text = listToCheck.first;
      _otherBreedController = TextEditingController();
    }

    // Hitung umur detail jika tanggalLahir ada
    if (tanggalLahir.text.isNotEmpty) {
      try {
        final parts = tanggalLahir.text.split('-');
        if (parts.length == 3) {
          final dt = DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
          _calculateDetailedAge(dt);
        }
      } catch (e) {
        // ignore
      }
    }

    if (p != null) {
      final petId = p['id'] as int;
      Future.microtask(() async {
        if (!mounted) return;
        final pProvider = context.read<PetProvider>();
        await pProvider.loadDetails(petId);
        final freshPet = await DatabaseHelper.instance.getPet(petId);
        if (!mounted) return;
        setState(() {
          if (freshPet != null && alergi.isEmpty) {
            final raw = freshPet['alergi']?.toString() ?? '';
            if (raw.isNotEmpty && raw != '-') {
              alergi = raw
                  .split(',')
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty && e != '-')
                  .toList();
            }
          }
          riwayatVaksin = pProvider.vaccinations.map((e) => {
            'name': e['name'].toString(),
            'date': e['date'].toString(),
            'brand': e['brand']?.toString() ?? '',
            'batch_number': e['batch_number']?.toString() ?? ''
          }).toList();
          riwayatPenyakit = pProvider.diseases.map((e) => {
            'name': e['name'].toString(),
            'date': e['date'].toString()
          }).toList();
        });
      });
    }
  }

  void _calculateDetailedAge(DateTime birthDateTime) {
    final now = DateTime.now();
    if (birthDateTime.isAfter(now)) {
      age.text = '0';
      _ageDisplay = '0 hari';
      return;
    }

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

    final parts = <String>[];
    if (years > 0) parts.add('$years tahun');
    if (months > 0) parts.add('$months bulan');
    if (days > 0 || parts.isEmpty) parts.add('$days hari');

    _ageDisplay = parts.join(' ');
    age.text = years.toString();
  }

  @override
  void dispose() {
    _otherBreedController.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    if (_selectedBreedOption == 'Others') {
      breed.text = _otherBreedController.text.trim();
    } else if (_selectedBreedOption != null) {
      breed.text = _selectedBreedOption!;
    }
    if (breed.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih ras anabul terlebih dahulu.')),
      );
      return;
    }
    setState(() => isLoading = true);
    
    final ownerId = context.read<AuthProvider>().user!.id;
    final oldPhoto = widget.pet?['photo'] as String? ?? '';
    
    String finalPhoto = _photoPath;
    if (finalPhoto.isNotEmpty && !finalPhoto.startsWith('http')) {
      final uploadedUrl = await SupabaseStorageService.uploadImage(File(finalPhoto));
      if (uploadedUrl != null) {
        finalPhoto = uploadedUrl;
        
        // Jika berhasil upload foto baru, hapus foto lama dari bucket
        if (oldPhoto.isNotEmpty && oldPhoto.startsWith('http')) {
          await SupabaseStorageService.deleteImage(oldPhoto);
        }
      }
    } else if (finalPhoto.isEmpty && oldPhoto.isNotEmpty && oldPhoto.startsWith('http')) {
      // Jika foto hewan dihapus, hapus foto lama dari bucket
      await SupabaseStorageService.deleteImage(oldPhoto);
    }

    final savedId = await context.read<PetProvider>().save({
      'owner_id': ownerId,
      'name': name.text,
      'species': species,
      'breed': breed.text,
      'gender': gender,
      'age': int.tryParse(age.text) ?? 0,
      'weight': double.tryParse(weight.text) ?? 0,
      'tanggal_lahir': tanggalLahir.text,
      'warna_ciri': warnaCiri.text,
      'status_steril': statusSteril,
      'alergi': alergi.join(', '),
      'microchip_id': microchipId.text,
      'blood_type': bloodType,
      'photo': finalPhoto
    }, id: widget.pet?['id'] as int?);

    if (savedId != null) {
      // Sync vaccinations
      final petProvider = context.read<PetProvider>();
      final oldVacNames = petProvider.vaccinations.map((e) => '${e['name']} (${e['date']})').toSet();
      final oldDisNames = petProvider.diseases.map((e) => '${e['name']} (${e['date']})').toSet();
      await petProvider.clearVaccinations(savedId);
      for (final v in riwayatVaksin) {
        final key = '${v['name']} (${v['date']})';
        await petProvider.saveVaccination({
          'pet_id': savedId,
          'name': v['name'],
          'date': v['date'],
          'brand': v['brand'],
          'batch_number': v['batch_number'],
          'status': 'Aktif'
        }, logActivity: !oldVacNames.contains(key));
      }
      // Sync diseases
      await petProvider.clearDiseases(savedId);
      for (final p in riwayatPenyakit) {
        final key = '${p['name']} (${p['date']})';
        await petProvider.saveDisease({
          'pet_id': savedId,
          'name': p['name'],
          'date': p['date'],
          'status': 'Sembuh'
        }, logActivity: !oldDisNames.contains(key));
      }
    }

    setState(() => isLoading = false);
    if (savedId != null && mounted) Navigator.pop(context);
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Text(title,
          style: GoogleFonts.chewy(
              fontSize: 22,
              letterSpacing: 0.5,
              color: const Color(0xFF0F2646))),
    );
  }

  Widget _buildChoiceChip(String label, String groupValue, Function(String) onSelected) {
    final selected = label == groupValue;
    return InkWell(
      onTap: () => onSelected(label),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF45A5C7) : Colors.white,
          border: Border.all(color: selected ? const Color(0xFF45A5C7) : const Color(0xFFE0E5EC)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(label, style: TextStyle(
            color: selected ? Colors.white : const Color(0xFF7A93AA),
            fontWeight: FontWeight.bold,
          )),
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
                style: TextStyle(
                    color: isSelected
                        ? const Color(0xFF45A5C7)
                        : const Color(0xFF0F2646),
                    fontSize: 13,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.w500),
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
                        breed.text = val;
                      } else {
                        breed.text = _otherBreedController.text.trim();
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
                              breed.text = val;
                            } else {
                              breed.text = _otherBreedController.text.trim();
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
          const SizedBox(height: 6),
          TextFormField(
            controller: _otherBreedController,
            decoration: const InputDecoration(
              labelText: 'Ketikkan Ras Anabul',
              hintText: 'Contoh: Beagle, Munchkin, dll.',
            ),
            validator: (v) => _selectedBreedOption == 'Others' &&
                    (v == null || v.trim().isEmpty)
                ? 'Wajib diisi jika memilih Others'
                : null,
            onChanged: (v) => breed.text = v.trim(),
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

  Widget _buildListField<T>(String title, List<T> items, VoidCallback onAddPressed, Function(int) onRemove, String Function(T) labelBuilder, {Function(int)? onEdit}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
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
                    ? const Text('Belum diisi', style: TextStyle(color: Color(0xFF7A93AA)))
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: items.asMap().entries.map((entry) => InputChip(
                          label: Text(labelBuilder(entry.value)),
                          onDeleted: () => onRemove(entry.key),
                          onPressed: onEdit != null ? () => onEdit(entry.key) : null,
                          backgroundColor: const Color(0xFFE6F4F8),
                          deleteIconColor: const Color(0xFF45A5C7),
                          labelStyle: const TextStyle(color: Color(0xFF0F2646), fontSize: 12),
                        )).toList(),
                      ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: onAddPressed,
                icon: const Icon(Icons.add, color: Color(0xFF45A5C7), size: 16),
                label: const Text('Tambah', style: TextStyle(color: Color(0xFF45A5C7))),
              )
            ],
          ),
        ),
      ],
    );
  }

  void _showAddItemDialog(String title, Function(String) onSave, {String? initialValue}) {
    final controller = TextEditingController(text: initialValue);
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
              Text(initialValue != null ? 'Edit $title' : 'Tambah $title', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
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
                  child: const Text('Batal', style: TextStyle(color: Color(0xFF7A93AA), fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () {
                  if (controller.text.isNotEmpty) {
                    onSave(controller.text);
                    Navigator.pop(ctx);
                  }
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: const Color(0xFF45A5C7),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Simpan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddMapDialog(String title, Function(Map<String, String>) onSave, {Map<String, String>? initialValue}) {
    final nameController = TextEditingController(text: initialValue?['name'] ?? '');
    final dateController = TextEditingController(text: initialValue?['date'] ?? '');
    final brandController = TextEditingController(text: initialValue?['brand'] ?? '');
    final batchController = TextEditingController(text: initialValue?['batch_number'] ?? '');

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
              Text(initialValue != null ? 'Edit $title' : 'Tambah $title', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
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
                  final isVaccine = title.toUpperCase().contains('VAKSINASI');
                  final now = DateTime.now();
                  final oneYearAgo = DateTime(now.year - 1, now.month, now.day);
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
                  hintText: 'Tanggal (dd-mm-yyyy)',
                  suffixIcon: const Icon(Icons.calendar_today, color: Color(0xFF45A5C7)),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF45A5C7))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF45A5C7))),
                ),
              ),
              if (title == 'Riwayat Vaksinasi') ...[
                const SizedBox(height: 16),
                TextField(
                  controller: brandController,
                  decoration: InputDecoration(
                    hintText: 'Merek Vaksin (opsional)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF45A5C7))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF45A5C7))),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: batchController,
                  decoration: InputDecoration(
                    hintText: 'Nomor Batch (opsional)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF45A5C7))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF45A5C7))),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal', style: TextStyle(color: Color(0xFF7A93AA), fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () {
                  if (nameController.text.isNotEmpty && dateController.text.isNotEmpty) {
                    final data = {
                      'name': nameController.text,
                      'date': dateController.text,
                    };
                    if (title == 'Riwayat Vaksinasi') {
                      if (brandController.text.isNotEmpty) data['brand'] = brandController.text;
                      if (batchController.text.isNotEmpty) data['batch_number'] = batchController.text;
                    }
                    onSave(data);
                    Navigator.pop(ctx);
                  }
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: const Color(0xFF45A5C7),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Simpan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: Text(widget.pet == null ? 'Tambah Anabul' : 'Edit Anabul',
              style: GoogleFonts.chewy(
                  fontSize: 22,
                  letterSpacing: 0.5,
                  color: const Color(0xFF0F2646)))),
      body: Form(
          key: form,
          child: ListView(padding: const EdgeInsets.all(20), children: [
            Center(
              child: Stack(
                children: [
                  Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFE6F4F8), width: 3),
                    ),
                    child: _photoPath.isNotEmpty && (_photoPath.startsWith('http') || File(_photoPath).existsSync())
                        ? ClipOval(
                            child: _photoPath.startsWith('http')
                                ? Image.network(
                                    _photoPath,
                                    width: 92,
                                    height: 92,
                                    fit: BoxFit.cover,
                                  )
                                : Image.file(
                                    File(_photoPath),
                                    width: 92,
                                    height: 92,
                                    fit: BoxFit.cover,
                                  ),
                          )
                        : const CircleAvatar(
                            radius: 46,
                            backgroundColor: Color(0xFFE8E2D6),
                            child: Icon(Icons.pets, color: Colors.white, size: 46),
                          ),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: InkWell(
                      onTap: () async {
                        final picker = ImagePicker();
                        final pickedFile = await picker.pickImage(source: ImageSource.gallery);
                        if (pickedFile != null) {
                          setState(() => _photoPath = pickedFile.path);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          color: Color(0xFF45A5C7),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            
            _buildSectionTitle('PAWCARE ID'),
            TextFormField(
                controller: name,
                decoration: const InputDecoration(labelText: 'PET NAME *'),
                validator: (v) =>
                    v == null || v.isEmpty ? 'Wajib diisi' : null),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
                value: (species == 'Anjing' || species == 'Kucing') ? species : 'Kucing',
                decoration: const InputDecoration(labelText: 'JENIS ANABUL *'),
                items: ['Kucing', 'Anjing']
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      species = v;
                      final list = (species == 'Anjing') ? _popularDogBreeds : _popularCatBreeds;
                      _selectedBreedOption = list.first;
                      breed.text = list.first;
                      _otherBreedController.clear();
                      final validBloodList = (species == 'Anjing') ? _dogBloodTypes : _catBloodTypes;
                      if (!validBloodList.contains(bloodType)) {
                        bloodType = 'Masih Rahasia Nih 🤫✨';
                      }
                    });
                  }
                }),
            const SizedBox(height: 14),
            const Text('RAS *', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
            const SizedBox(height: 8),
            _buildBreedRadioGroup(),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
                value: gender,
                decoration: const InputDecoration(labelText: 'JENIS KELAMIN *'),
                items: const [
                  DropdownMenuItem(
                    value: 'Ganteng',
                    child: Row(
                      children: [
                        Icon(Icons.male, color: Color(0xFF1E88E5), size: 20),
                        SizedBox(width: 8),
                        Text('Ganteng'),
                      ],
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'Cantik',
                    child: Row(
                      children: [
                        Icon(Icons.female, color: Color(0xFFE91E63), size: 20),
                        SizedBox(width: 8),
                        Text('Cantik'),
                      ],
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => gender = v!)),
            const SizedBox(height: 14),
            TextFormField(
              controller: tanggalLahir,
              readOnly: true,
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: DateTime.now(),
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now(),
                );
                if (date != null) {
                  final d = date.day.toString().padLeft(2, '0');
                  final m = date.month.toString().padLeft(2, '0');
                  final y = date.year;
                  setState(() {
                    tanggalLahir.text = '$d-$m-$y';
                    _calculateDetailedAge(date);
                  });
                }
              },
              validator: (v) =>
                  v == null || v.isEmpty ? 'Tanggal lahir wajib dipilih untuk menghitung umur' : null,
              decoration: const InputDecoration(
                labelText: 'TANGGAL LAHIR *',
                hintText: 'Pilih tanggal lahir',
                suffixIcon: Icon(Icons.calendar_today),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: age,
              readOnly: true,
              decoration: InputDecoration(
                labelText: 'UMUR *',
                hintText: 'Otomatis dihitung dari tanggal lahir',
                helperText: _ageDisplay.isNotEmpty ? 'Perhitungan: $_ageDisplay' : null,
                helperStyle: const TextStyle(color: Color(0xFF45A5C7), fontWeight: FontWeight.bold),
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Umur wajib diisi (pilih tanggal lahir)' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
                controller: weight,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'BERAT BADAN (KG) *',
                  hintText: 'Contoh: 12.5',
                  suffixText: 'kg',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Berat badan wajib diisi';
                  final parsed = double.tryParse(v.trim().replaceAll(',', '.'));
                  if (parsed == null || parsed <= 0) return 'Masukkan berat badan valid';
                  return null;
                }),
            
            _buildSectionTitle('FISIK'),
            TextField(
              controller: warnaCiri,
              decoration: const InputDecoration(labelText: 'WARNA / CIRI FISIK (OPSIONAL)'),
            ),
            const SizedBox(height: 14),
            const Text('STATUS STERIL', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildChoiceChip('Belum Steril', statusSteril, (val) => setState(() => statusSteril = val)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildChoiceChip('Sudah Steril', statusSteril, (val) => setState(() => statusSteril = val)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: microchipId,
              decoration: const InputDecoration(labelText: 'NOMOR MICROCHIP (OPSIONAL)'),
            ),
            const SizedBox(height: 14),
            const Text('GOLONGAN DARAH (OPSIONAL)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
            const SizedBox(height: 8),
            _buildBloodTypeRadioGroup(),

            _buildSectionTitle('PETFOLIO'),
            _buildListField<Map<String, String>>(
              'RIWAYAT VAKSINASI 1 TAHUN TERAKHIR', 
              riwayatVaksin, 
              () => _showAddMapDialog('RIWAYAT VAKSINASI 1 TAHUN TERAKHIR', (val) => setState(() => riwayatVaksin.add(val))), 
              (idx) => setState(() => riwayatVaksin.removeAt(idx)), 
              (item) => '${item['name']} (${item['date']})',
              onEdit: (idx) => _showAddMapDialog('RIWAYAT VAKSINASI 1 TAHUN TERAKHIR', (val) => setState(() => riwayatVaksin[idx] = val), initialValue: riwayatVaksin[idx])
            ),
            const SizedBox(height: 16),
            _buildListField<String>(
              'ALERGI', 
              alergi, 
              () => _showAddItemDialog('ALERGI', (val) => setState(() => alergi.add(val))), 
              (idx) => setState(() => alergi.removeAt(idx)), 
              (item) => item,
              onEdit: (idx) => _showAddItemDialog('ALERGI', (val) => setState(() => alergi[idx] = val), initialValue: alergi[idx])
            ),
            const SizedBox(height: 16),
            _buildListField<Map<String, String>>(
              'RIWAYAT PENYAKIT', 
              riwayatPenyakit, 
              () => _showAddMapDialog('RIWAYAT PENYAKIT', (val) => setState(() => riwayatPenyakit.add(val))), 
              (idx) => setState(() => riwayatPenyakit.removeAt(idx)), 
              (item) => '${item['name']} (${item['date']})',
              onEdit: (idx) => _showAddMapDialog('Riwayat Penyakit', (val) => setState(() => riwayatPenyakit[idx] = val), initialValue: riwayatPenyakit[idx])
            ),
            
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: isLoading ? null : save, 
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                backgroundColor: const Color(0xFF45A5C7),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: isLoading 
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text('Simpan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))
            )
          ])));
}
