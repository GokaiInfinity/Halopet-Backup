import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/routes.dart';
import '../../database/database_helper.dart';
import '../../providers/auth_provider.dart';

// ==== HALAMAN CATATAN MEDIS DOKTER ====
class DoctorMedicalNotesScreen extends StatefulWidget {
  final int? petId;
  final String? petName;

  const DoctorMedicalNotesScreen({
    super.key,
    this.petId,
    this.petName,
  });

  @override
  State<DoctorMedicalNotesScreen> createState() =>
      _DoctorMedicalNotesScreenState();
}

class _DoctorMedicalNotesScreenState extends State<DoctorMedicalNotesScreen> {
  List<Map<String, dynamic>> _records = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _selectedCategory = 'Semua';
  final TextEditingController _searchController = TextEditingController();

  final List<String> _categories = [
    'Semua',
    'Pemeriksaan Rutin',
    'Diagnosis',
    'Tindakan & Terapi',
    'Catatan Khusus',
  ];

  @override
  void initState() {
    super.initState();
    _loadRecords();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRecords() async {
    setState(() => _isLoading = true);
    final user = context.read<AuthProvider>().user;
    if (user != null) {
      final doc = await DatabaseHelper.instance.getDoctorByUser(user.id);
      if (doc != null) {
        final docId = doc['id'] as int;
        final list = await DatabaseHelper.instance.getDoctorMedicalRecords(
          docId,
          petId: widget.petId,
        );
        if (mounted) {
          setState(() {
            _records = list;
            _isLoading = false;
          });
        }
        return;
      }
    }
    if (mounted) setState(() => _isLoading = false);
  }

  List<Map<String, dynamic>> get _filteredRecords {
    return _records.where((r) {
      final pet = (r['pet_name'] ?? '').toString().toLowerCase();
      final owner = (r['owner_name'] ?? '').toString().toLowerCase();
      final diag = (r['diagnosis'] ?? '').toString().toLowerCase();
      final treat = (r['treatment'] ?? '').toString().toLowerCase();
      final med = (r['medicine'] ?? '').toString().toLowerCase();
      final notes = (r['notes'] ?? '').toString().toLowerCase();

      final query = _searchQuery.toLowerCase().trim();
      final matchesSearch = query.isEmpty ||
          pet.contains(query) ||
          owner.contains(query) ||
          diag.contains(query) ||
          treat.contains(query) ||
          med.contains(query) ||
          notes.contains(query);

      if (!matchesSearch) return false;

      if (_selectedCategory == 'Semua') return true;
      if (_selectedCategory == 'Pemeriksaan Rutin') {
        return diag.contains('rutin') ||
            diag.contains('pemeriksaan') ||
            notes.contains('sehat');
      }
      if (_selectedCategory == 'Diagnosis') {
        return diag.isNotEmpty && !diag.contains('rutin');
      }
      if (_selectedCategory == 'Tindakan & Terapi') {
        return treat.isNotEmpty || med.isNotEmpty;
      }
      if (_selectedCategory == 'Catatan Khusus') {
        return notes.isNotEmpty;
      }
      return true;
    }).toList();
  }

  int get _thisMonthCount {
    final now = DateTime.now();
    return _records.where((r) {
      final dateStr = r['date']?.toString() ?? '';
      try {
        final d = DateTime.parse(dateStr.split(' ')[0]);
        return d.year == now.year && d.month == now.month;
      } catch (_) {
        return false;
      }
    }).length;
  }

  int get _uniquePatientsCount {
    final petIds = <dynamic>{};
    for (final r in _records) {
      if (r['pet_id'] != null) petIds.add(r['pet_id']);
    }
    return petIds.length;
  }

  String _formatDateTime(String? raw) {
    if (raw == null || raw.isEmpty) return '-';
    try {
      final parsed = DateTime.parse(raw);
      final df = DateFormat('d MMM yyyy, HH:mm', 'id_ID');
      return '${df.format(parsed)} WIB';
    } catch (_) {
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
  }

  Future<void> _deleteRecord(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Catatan Medis?'),
        content: const Text(
          'Catatan medis ini akan dihapus secara permanen dari rekam medis pasien.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      if (!mounted) return;
      final user = context.read<AuthProvider>().user;
      await DatabaseHelper.instance.deleteDoctorMedicalRecord(
        id,
        userId: user?.id,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Catatan medis berhasil dihapus')),
      );
      _loadRecords();
    }
  }

  void _showDetailModal(Map<String, dynamic> r) {
    final petName = r['pet_name'] ?? 'Pasien';
    final species = r['pet_species'] ?? '-';
    final breed = r['pet_breed'] ?? '-';
    final ownerName = r['owner_name'] ?? '-';
    final ownerPhone = r['owner_phone'] ?? '-';
    final diagnosis = r['diagnosis'] ?? '-';
    final treatment = r['treatment'] ?? '';
    final medicine = r['medicine'] ?? '';
    final notes = r['notes'] ?? '';
    final observation = r['observation'] ?? '';
    final advice = r['advice'] ?? '';
    final warningSigns = r['warning_signs'] ?? '';
    final followUp = r['follow_up'] ?? '';

    final temp = r['temperature'] as num? ?? 0;
    final heart = r['heart_rate'] as num? ?? 0;
    final resp = r['respiratory_rate'] as num? ?? 0;
    final weight = r['weight_at_visit'] as num? ?? 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 48,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 24,
                      backgroundColor: Color(0xFFE3F2FD),
                      child: Icon(Icons.pets, color: Color(0xFF2196F3)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            petName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F2646),
                            ),
                          ),
                          Text(
                            '$species • $breed (Pemilik: $ownerName)',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF7A93AA),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _deleteRecord(r['id'] as int);
                      },
                    ),
                  ],
                ),
              ),
              const Divider(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDetailField(
                      'Waktu Pemeriksaan',
                      _formatDateTime(r['date']?.toString()),
                      icon: Icons.access_time,
                    ),
                    _buildDetailField(
                      'Diagnosis',
                      diagnosis,
                      icon: Icons.health_and_safety_outlined,
                      isHighlight: true,
                    ),

                    // Vital signs grid if any
                    if (temp > 0 || heart > 0 || resp > 0 || weight > 0) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Tanda Vital',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF7A93AA),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (temp > 0)
                            _buildVitalChip('Suhu', '$temp °C', Icons.thermostat),
                          if (heart > 0)
                            _buildVitalChip(
                                'Detak Jantung', '$heart bpm', Icons.favorite),
                          if (resp > 0)
                            _buildVitalChip(
                                'Pernapasan', '$resp rpm', Icons.air),
                          if (weight > 0)
                            _buildVitalChip(
                                'Berat', '$weight kg', Icons.monitor_weight),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],

                    if (treatment.toString().isNotEmpty)
                      _buildDetailField(
                        'Tindakan / Terapi',
                        treatment.toString(),
                        icon: Icons.medical_services_outlined,
                      ),
                    if (medicine.toString().isNotEmpty)
                      _buildDetailField(
                        'Obat & Resep',
                        medicine.toString(),
                        icon: Icons.medication_outlined,
                      ),
                    if (notes.toString().isNotEmpty)
                      _buildDetailField(
                        'Catatan Dokter',
                        notes.toString(),
                        icon: Icons.notes_outlined,
                      ),
                    if (observation.toString().isNotEmpty)
                      _buildDetailField(
                        'Observasi Klinis',
                        observation.toString(),
                        icon: Icons.remove_red_eye_outlined,
                      ),
                    if (advice.toString().isNotEmpty)
                      _buildDetailField(
                        'Saran & Perawatan',
                        advice.toString(),
                        icon: Icons.tips_and_updates_outlined,
                      ),
                    if (warningSigns.toString().isNotEmpty)
                      _buildDetailField(
                        'Tanda Bahaya',
                        warningSigns.toString(),
                        icon: Icons.warning_amber_rounded,
                        color: Colors.red.shade700,
                      ),
                    if (followUp.toString().isNotEmpty)
                      _buildDetailField(
                        'Instruksi Lanjutan / Kontrol',
                        followUp.toString(),
                        icon: Icons.event_repeat_outlined,
                      ),

                    const SizedBox(height: 12),
                    if (ownerPhone.toString().isNotEmpty && ownerPhone != '-')
                      Row(
                        children: [
                          const Icon(Icons.phone_outlined,
                              size: 16, color: Color(0xFF7A93AA)),
                          const SizedBox(width: 8),
                          Text(
                            'Kontak Pemilik: $ownerPhone',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF7A93AA),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text('Tutup'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVitalChip(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: const Color(0xFF2196F3)),
          const SizedBox(width: 6),
          Text(
            '$label: ',
            style: const TextStyle(fontSize: 11, color: Color(0xFF7A93AA)),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F2646),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailField(String label, String text,
      {IconData? icon, bool isHighlight = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: color ?? const Color(0xFF7A93AA)),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: color ?? const Color(0xFF7A93AA),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isHighlight
                  ? const Color(0xFFE3F2FD).withOpacity(0.4)
                  : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isHighlight
                    ? const Color(0xFF90CAF9)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isHighlight ? FontWeight.bold : FontWeight.w500,
                color: isHighlight
                    ? const Color(0xFF1976D2)
                    : (color ?? const Color(0xFF0F2646)),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios,
              color: Color(0xFF0F2646), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          children: [
            const Text(
              'Catatan Medis Pasien',
              style: TextStyle(
                color: Color(0xFF0F2646),
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            if (widget.petName != null)
              Text(
                'Pasien: ${widget.petName}',
                style: const TextStyle(
                  color: Color(0xFF7A93AA),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Tambah Catatan Medis',
            icon: const Icon(Icons.add_circle, color: Color(0xFF2196F3), size: 26),
            onPressed: () async {
              final res = await Navigator.pushNamed(
                context,
                AppRoutes.doctorAddNote,
                arguments: widget.petId != null ? {'pet_id': widget.petId} : null,
              );
              if (res == true) _loadRecords();
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadRecords,
          child: Column(
            children: [
              // STATS BAR
              Container(
                color: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildSummaryCard(
                        'Total Catatan',
                        _records.length.toString(),
                        Icons.description_outlined,
                        Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildSummaryCard(
                        'Pasien Ditangani',
                        _uniquePatientsCount.toString(),
                        Icons.pets,
                        Colors.teal,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildSummaryCard(
                        'Bulan Ini',
                        _thisMonthCount.toString(),
                        Icons.calendar_today_outlined,
                        Colors.orange,
                      ),
                    ),
                  ],
                ),
              ),

              // SEARCH & FILTER
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                child: Column(
                  children: [
                    // Search box
                    Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          const Icon(Icons.search,
                              color: Color(0xFF7A93AA), size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              onChanged: (val) {
                                setState(() => _searchQuery = val);
                              },
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                hintText: 'Cari hewan, pemilik, diagnosis...',
                                hintStyle: TextStyle(
                                  color: Color(0xFF7A93AA),
                                  fontSize: 13,
                                ),
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                          if (_searchQuery.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                              child: const Icon(Icons.close,
                                  size: 18, color: Color(0xFF7A93AA)),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Categories horizontal scroll
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _categories.map((cat) {
                          final isSelected = _selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              selected: isSelected,
                              label: Text(cat),
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: isSelected
                                    ? Colors.white
                                    : const Color(0xFF556982),
                              ),
                              selectedColor: const Color(0xFF2196F3),
                              backgroundColor: const Color(0xFFF1F5F9),
                              checkmarkColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: BorderSide(
                                  color: isSelected
                                      ? const Color(0xFF2196F3)
                                      : Colors.transparent,
                                ),
                              ),
                              onSelected: (_) {
                                setState(() => _selectedCategory = cat);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1, color: Color(0xFFE2E8F0)),

              // LIST RECORDS
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _filteredRecords.isEmpty
                        ? _buildEmptyState()
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _filteredRecords.length,
                            itemBuilder: (context, index) {
                              final item = _filteredRecords[index];
                              return _buildRecordCard(item);
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final res = await Navigator.pushNamed(
            context,
            AppRoutes.doctorAddNote,
            arguments: widget.petId != null ? {'pet_id': widget.petId} : null,
          );
          if (res == true) _loadRecords();
        },
        backgroundColor: const Color(0xFF2196F3),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Tambah Catatan',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
      String title, String count, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF7A93AA),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            count,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: Color(0xFF0F2646),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordCard(Map<String, dynamic> r) {
    final petName = r['pet_name'] ?? 'Pasien';
    final species = r['pet_species'] ?? '';
    final breed = r['pet_breed'] ?? '';
    final ownerName = r['owner_name'] ?? 'Pemilik';
    final diagnosis = r['diagnosis'] ?? '-';
    final treatment = r['treatment'] ?? '';
    final notes = r['notes'] ?? '';
    final temp = r['temperature'] as num? ?? 0;
    final weight = r['weight_at_visit'] as num? ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _showDetailModal(r),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row: date & badge
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined,
                            size: 13, color: Color(0xFF7A93AA)),
                        const SizedBox(width: 6),
                        Text(
                          _formatDateTime(r['date']?.toString()),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF7A93AA),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE3F2FD),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Rekam Medis',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1976D2),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Pet and owner
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CircleAvatar(
                      radius: 20,
                      backgroundColor: Color(0xFFF1F5F9),
                      child: Icon(Icons.pets,
                          size: 20, color: Color(0xFF2196F3)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                petName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: Color(0xFF0F2646),
                                ),
                              ),
                              if (species.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Text(
                                  '($species • $breed)',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF7A93AA),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Pemilik: $ownerName',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF7A93AA),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios,
                        size: 14, color: Color(0xFFCBD5E1)),
                  ],
                ),

                const SizedBox(height: 12),
                // Diagnosis highlight
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.health_and_safety_outlined,
                          size: 16, color: Color(0xFF2196F3)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Diagnosis: $diagnosis',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F2646),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Vitals or treatment preview
                if (temp > 0 || weight > 0 || treatment.toString().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (temp > 0)
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: Text(
                            'Suhu: $temp°C',
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF7A93AA)),
                          ),
                        ),
                      if (weight > 0)
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: Text(
                            'Berat: $weight kg',
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF7A93AA)),
                          ),
                        ),
                      if (treatment.toString().isNotEmpty)
                        Expanded(
                          child: Text(
                            'Terapi: $treatment',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF556982)),
                          ),
                        ),
                    ],
                  ),
                ],

                if (notes.toString().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Catatan: $notes',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF7A93AA),
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: Color(0xFFE3F2FD),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.medical_information_outlined,
                size: 40,
                color: Color(0xFF2196F3),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Belum Ada Catatan Medis',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Color(0xFF0F2646),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _searchQuery.isNotEmpty
                  ? 'Tidak ada catatan medis yang cocok dengan pencarian "$_searchQuery".'
                  : 'Catatan medis dari hasil konsultasi atau pemeriksaan dokter akan tersimpan di sini.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 13),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () async {
                final res = await Navigator.pushNamed(
                  context,
                  AppRoutes.doctorAddNote,
                  arguments:
                      widget.petId != null ? {'pet_id': widget.petId} : null,
                );
                if (res == true) _loadRecords();
              },
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Buat Catatan Medis Baru'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2196F3),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==== MOCKUP 16 / HALAMAN FORM TAMBAH CATATAN MEDIS ====
class DoctorAddNoteScreen extends StatefulWidget {
  final Map<String, dynamic>? args;
  const DoctorAddNoteScreen({super.key, this.args});

  @override
  State<DoctorAddNoteScreen> createState() => _DoctorAddNoteScreenState();
}

class _DoctorAddNoteScreenState extends State<DoctorAddNoteScreen> {
  final _formKey = GlobalKey<FormState>();

  int? _selectedPetId;
  String _selectedCategory = 'Pemeriksaan Rutin';

  final TextEditingController _diagnosisCtrl = TextEditingController();
  final TextEditingController _treatmentCtrl = TextEditingController();
  final TextEditingController _medicineCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  final TextEditingController _tempCtrl = TextEditingController();
  final TextEditingController _heartRateCtrl = TextEditingController();
  final TextEditingController _respRateCtrl = TextEditingController();
  final TextEditingController _weightCtrl = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();

  List<Map<String, dynamic>> _pets = [];
  bool _isLoadingPets = true;
  bool _isSaving = false;

  final List<String> _categories = [
    'Pemeriksaan Rutin',
    'Diagnosis & Konsultasi',
    'Tindakan & Terapi',
    'Catatan Observasi',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.args != null && widget.args!['pet_id'] != null) {
      _selectedPetId = widget.args!['pet_id'] as int;
    }
    _loadPets();
  }

  @override
  void dispose() {
    _diagnosisCtrl.dispose();
    _treatmentCtrl.dispose();
    _medicineCtrl.dispose();
    _notesCtrl.dispose();
    _tempCtrl.dispose();
    _heartRateCtrl.dispose();
    _respRateCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPets() async {
    final user = context.read<AuthProvider>().user;
    if (user != null) {
      final doc = await DatabaseHelper.instance.getDoctorByUser(user.id);
      if (doc != null) {
        final docId = doc['id'] as int;
        final list =
            await DatabaseHelper.instance.getDoctorAvailablePets(docId);
        if (mounted) {
          setState(() {
            _pets = list;
            _isLoadingPets = false;
            if (_selectedPetId == null && _pets.isNotEmpty) {
              _selectedPetId = _pets.first['id'] as int;
            }
          });
        }
        return;
      }
    }
    if (mounted) setState(() => _isLoadingPets = false);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _saveNote() async {
    if (_selectedPetId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih pasien terlebih dahulu')),
      );
      return;
    }

    if (_diagnosisCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan isi diagnosis atau keluhan utama')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final user = context.read<AuthProvider>().user;
      final doc = await DatabaseHelper.instance.getDoctorByUser(user!.id);
      final docId = doc!['id'] as int;

      final dt = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      await DatabaseHelper.instance.addDoctorMedicalRecord(
        doctorId: docId,
        petId: _selectedPetId!,
        diagnosis: _diagnosisCtrl.text.trim(),
        treatment: _treatmentCtrl.text.trim(),
        medicine: _medicineCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        date: dt.toIso8601String(),
        temperature: double.tryParse(_tempCtrl.text) ?? 0.0,
        weightAtVisit: double.tryParse(_weightCtrl.text) ?? 0.0,
        heartRate: int.tryParse(_heartRateCtrl.text) ?? 0,
        respiratoryRate: int.tryParse(_respRateCtrl.text) ?? 0,
        userId: user.id,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Catatan medis pasien berhasil disimpan'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan catatan: $e'),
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
    final formattedDate = DateFormat('d MMMM yyyy', 'id_ID').format(_selectedDate);
    final formattedTime =
        '${_selectedTime.hour.toString().padLeft(2, '0')}:${_selectedTime.minute.toString().padLeft(2, '0')} WIB';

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
        title: const Text(
          'Tambah Catatan Medis',
          style: TextStyle(
            color: Color(0xFF0F2646),
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _isLoadingPets
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // PILIH PASIEN
                      const Text(
                        'Pilih Pasien *',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F2646),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFFE0E5EC)),
                          borderRadius: BorderRadius.circular(12),
                          color: const Color(0xFFF8FAFC),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _selectedPetId,
                            isExpanded: true,
                            hint: const Text('Pilih pasien hewan'),
                            items: _pets.map((p) {
                              final name = p['name'] ?? 'Hewan';
                              final breed = p['breed'] ?? '-';
                              final owner = p['owner_name'] ?? 'Pemilik';
                              return DropdownMenuItem<int>(
                                value: p['id'] as int,
                                child: Text(
                                  '$name ($breed) - Pemilik: $owner',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF0F2646),
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setState(() => _selectedPetId = val);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // KATEGORI CATATAN
                      const Text(
                        'Jenis / Kategori Catatan',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F2646),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFFE0E5EC)),
                          borderRadius: BorderRadius.circular(12),
                          color: const Color(0xFFF8FAFC),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedCategory,
                            isExpanded: true,
                            items: _categories.map((c) {
                              return DropdownMenuItem<String>(
                                value: c,
                                child: Text(
                                  c,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF0F2646),
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedCategory = val);
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // DIAGNOSIS / KELUHAN
                      const Text(
                        'Diagnosis / Keluhan Utama *',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F2646),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _diagnosisCtrl,
                        decoration: InputDecoration(
                          hintText:
                              'Contoh: Dermatitis alergi, Demam ringan, dll.',
                          hintStyle: const TextStyle(
                            color: Color(0xFF7A93AA),
                            fontSize: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: Color(0xFFE0E5EC)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: Color(0xFFE0E5EC)),
                          ),
                          contentPadding: const EdgeInsets.all(14),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // TANDA VITAL (OPSIONAL)
                      const Text(
                        'Tanda Vital Pasien (Opsional)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F2646),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _buildSmallInputField(
                              controller: _tempCtrl,
                              label: 'Suhu (°C)',
                              hint: '38.5',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildSmallInputField(
                              controller: _weightCtrl,
                              label: 'Berat (kg)',
                              hint: '4.2',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _buildSmallInputField(
                              controller: _heartRateCtrl,
                              label: 'Detak Jantung (bpm)',
                              hint: '120',
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildSmallInputField(
                              controller: _respRateCtrl,
                              label: 'Pernapasan (rpm)',
                              hint: '25',
                              keyboardType: TextInputType.number,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // TINDAKAN & TERAPI
                      const Text(
                        'Tindakan / Terapi Medis',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F2646),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _treatmentCtrl,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText:
                              'Pembersihan luka, nebulizer, injeksi vitamin, dll.',
                          hintStyle: const TextStyle(
                            color: Color(0xFF7A93AA),
                            fontSize: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: Color(0xFFE0E5EC)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: Color(0xFFE0E5EC)),
                          ),
                          contentPadding: const EdgeInsets.all(14),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // OBAT & RESEP
                      const Text(
                        'Resep Obat & Dosis',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F2646),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _medicineCtrl,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText:
                              'Contoh: Amoxicillin 100mg 2x1 hari sesudah makan',
                          hintStyle: const TextStyle(
                            color: Color(0xFF7A93AA),
                            fontSize: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: Color(0xFFE0E5EC)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: Color(0xFFE0E5EC)),
                          ),
                          contentPadding: const EdgeInsets.all(14),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // CATATAN KHUSUS / SARAN
                      const Text(
                        'Catatan Dokter / Pantangan',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F2646),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _notesCtrl,
                        maxLines: 4,
                        decoration: InputDecoration(
                          hintText:
                              'Tulis catatan observasi, saran perawatan, pantangan makanan di sini...',
                          hintStyle: const TextStyle(
                            color: Color(0xFF7A93AA),
                            fontSize: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: Color(0xFFE0E5EC)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: Color(0xFFE0E5EC)),
                          ),
                          contentPadding: const EdgeInsets.all(14),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // TANGGAL & WAKTU
                      const Text(
                        'Tanggal & Waktu Pemeriksaan',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F2646),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: _pickDate,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                      color: const Color(0xFFE0E5EC)),
                                  borderRadius: BorderRadius.circular(12),
                                  color: const Color(0xFFF8FAFC),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.calendar_month_outlined,
                                        size: 18, color: Color(0xFF2196F3)),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        formattedDate,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF0F2646),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkWell(
                              onTap: _pickTime,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                      color: const Color(0xFFE0E5EC)),
                                  borderRadius: BorderRadius.circular(12),
                                  color: const Color(0xFFF8FAFC),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.access_time,
                                        size: 18, color: Color(0xFF2196F3)),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        formattedTime,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF0F2646),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),

                      // BUTTON SIMPAN
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isSaving ? null : _saveNote,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2196F3),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _isSaving
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text(
                                  'Simpan Catatan Medis',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildSmallInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required TextInputType keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF7A93AA),
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 13),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE0E5EC)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE0E5EC)),
            ),
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          ),
        ),
      ],
    );
  }
}
