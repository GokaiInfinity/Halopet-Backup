import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/routes.dart';
import '../../database/database_helper.dart';

// ==== MOCKUP 15: MANAJEMEN OBAT ====
class AdminMedicineManagementScreen extends StatefulWidget {
  const AdminMedicineManagementScreen({super.key});

  @override
  State<AdminMedicineManagementScreen> createState() =>
      _AdminMedicineManagementScreenState();
}

class _AdminMedicineManagementScreenState
    extends State<AdminMedicineManagementScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  late Future<List<Map<String, Object?>>> _medicinesFuture;

  @override
  void initState() {
    super.initState();
    _medicinesFuture = DatabaseHelper.instance.getAllMedicines();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _refreshMedicines() {
    setState(() {
      _medicinesFuture = DatabaseHelper.instance.getAllMedicines();
    });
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
        title: const Text('Manajemen Obat',
            style: TextStyle(
                color: Color(0xFF0F2646), fontWeight: FontWeight.w800)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // SEARCH & FILTER
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) =>
                          setState(() => _searchQuery = value.trim().toLowerCase()),
                      decoration: InputDecoration(
                        hintText: 'Cari obat atau merek...',
                        hintStyle: const TextStyle(color: Color(0xFF7A93AA)),
                        prefixIcon:
                            const Icon(Icons.search, color: Color(0xFF7A93AA)),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide:
                                BorderSide(color: Colors.grey.shade200)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide:
                                BorderSide(color: Colors.grey.shade200)),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(color: Colors.blue)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: const Icon(Icons.tune, color: Color(0xFF0F2646)),
                  ),
                ],
              ),
            ),

            Expanded(
              child: FutureBuilder<List<Map<String, Object?>>>(
                future: _medicinesFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text('Gagal memuat data obat: ${snapshot.error}'),
                    );
                  }
                  final allMedicines = snapshot.data ?? [];
                  final medicines = _searchQuery.isEmpty
                      ? allMedicines
                      : allMedicines.where((med) {
                          final name = (med['name'] ?? '').toString().toLowerCase();
                          final cat = (med['category'] ?? '').toString().toLowerCase();
                          return name.contains(_searchQuery) || cat.contains(_searchQuery);
                        }).toList();

                  if (medicines.isEmpty) {
                    return Center(
                      child: Text(_searchQuery.isEmpty
                          ? 'Belum ada data obat'
                          : 'Obat tidak ditemukan'),
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: medicines.length,
                    itemBuilder: (context, index) {
                      final med = medicines[index];
                      return _buildMedicineItem(
                        (med['name'] ?? '').toString(),
                        '${med['category'] ?? '-'} - Rp ${med['price'] ?? 0}',
                        (med['stock'] as num?)?.toInt() ?? 0,
                        Colors.blue,
                      );
                    },
                  );
                },
              ),
            ),

            // TAMBAH OBAT
            Padding(
              padding: const EdgeInsets.all(24),
              child: ElevatedButton(
                onPressed: () async {
                  final added = await Navigator.pushNamed(
                      context, AppRoutes.adminAddMedicine);
                  if (added == true && mounted) {
                    _refreshMedicines();
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2196F3),
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add, color: Colors.white),
                    SizedBox(width: 8),
                    Text('Tambah Obat',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Colors.white)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMedicineItem(String name, String unit, int stock, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8)),
            child: Icon(Icons.medication, color: color),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: Color(0xFF0F2646))),
                const SizedBox(height: 4),
                Text(unit,
                    style: const TextStyle(
                        color: Color(0xFF7A93AA), fontSize: 12)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: (stock > 0 ? Colors.green : Colors.red).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text('Stok: $stock',
                style: TextStyle(
                    color: stock > 0 ? Colors.green : Colors.red,
                    fontWeight: FontWeight.bold,
                    fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

// ==== MOCKUP 16: TAMBAH OBAT ====
class AdminAddMedicineScreen extends StatefulWidget {
  const AdminAddMedicineScreen({super.key});

  static const List<String> medicineCategories = [
    'Obat Bebas (OTC)',
    'Vitamin & Suplemen',
    'Antiparasit',
    'Antiseptik',
    'Salep / Topikal',
    'Lainnya',
  ];

  @override
  State<AdminAddMedicineScreen> createState() => _AdminAddMedicineScreenState();
}

class _AdminAddMedicineScreenState extends State<AdminAddMedicineScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _unitController = TextEditingController();
  final _stockController = TextEditingController();
  final _priceController = TextEditingController();
  final _descController = TextEditingController();
  String? _selectedCategory;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _unitController.dispose();
    _stockController.dispose();
    _priceController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _saveMedicine() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedCategory == null || _selectedCategory!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kategori obat wajib dipilih.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final stock = int.tryParse(_stockController.text.trim()) ?? 0;
      final price = double.tryParse(_priceController.text.trim()) ?? 0.0;
      await DatabaseHelper.instance.addMedicine({
        'name': _nameController.text.trim(),
        'category': _selectedCategory!,
        'stock': stock,
        'price': price,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Obat berhasil ditambahkan ke inventaris.'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan obat: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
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
        title: const Text('Tambah Obat',
            style: TextStyle(
                color: Color(0xFF0F2646), fontWeight: FontWeight.w800)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // PHOTO UPLOAD
                Center(
                  child: Stack(
                    children: [
                      Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE6F0F9),
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: Colors.blue.withOpacity(0.3), width: 2),
                        ),
                        child: const Icon(Icons.image_outlined,
                            size: 40, color: Colors.blue),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                              color: Colors.blue, shape: BoxShape.circle),
                          child: const Icon(Icons.camera_alt,
                              color: Colors.white, size: 16),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Center(
                    child: Text('Foto Obat',
                        style: TextStyle(
                            color: Color(0xFF7A93AA),
                            fontWeight: FontWeight.w600))),
                const SizedBox(height: 32),

                // FORM
                _buildTextField(
                  'Nama Obat / Merek',
                  'Masukkan nama obat',
                  controller: _nameController,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Nama obat wajib diisi'
                      : null,
                ),
                const SizedBox(height: 16),

                const Text('Kategori',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: _selectedCategory,
                      hint: const Text('Pilih kategori',
                          style: TextStyle(color: Color(0xFF7A93AA))),
                      items: AdminAddMedicineScreen.medicineCategories
                          .map((cat) => DropdownMenuItem<String>(
                                value: cat,
                                child: Text(cat),
                              ))
                          .toList(),
                      onChanged: (value) =>
                          setState(() => _selectedCategory = value),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                _buildTextField(
                  'Bentuk / Satuan',
                  'Contoh: Tablet, Sirup, Salep',
                  controller: _unitController,
                ),
                const SizedBox(height: 16),
                _buildTextField(
                  'Stok',
                  'Masukkan jumlah stok',
                  controller: _stockController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Stok wajib diisi';
                    }
                    final n = int.tryParse(v.trim());
                    if (n == null || n < 0) return 'Stok harus angka >= 0';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                _buildTextField(
                  'Harga',
                  'Masukkan harga',
                  controller: _priceController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Harga wajib diisi';
                    }
                    final n = double.tryParse(v.trim());
                    if (n == null || n <= 0) return 'Harga harus angka > 0';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                _buildTextField(
                  'Keterangan (opsional)',
                  'Masukkan keterangan',
                  controller: _descController,
                ),
                const SizedBox(height: 32),

                ElevatedButton(
                  onPressed: _isSaving ? null : _saveMedicine,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2196F3),
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Simpan Obat',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Colors.white)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(
    String label,
    String hint, {
    required TextEditingController controller,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFF7A93AA)),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.blue)),
          ),
        ),
      ],
    );
  }
}
