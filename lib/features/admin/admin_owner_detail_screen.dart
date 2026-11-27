import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/widgets/common_widgets.dart';
import '../../database/database_helper.dart';

class AdminOwnerDetailScreen extends StatefulWidget {
  final Map<String, dynamic> owner;

  const AdminOwnerDetailScreen({super.key, required this.owner});

  @override
  State<AdminOwnerDetailScreen> createState() => _AdminOwnerDetailScreenState();
}

class _AdminOwnerDetailScreenState extends State<AdminOwnerDetailScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _pets = [];
  List<Map<String, dynamic>> _consultations = [];

  int get _ownerId {
    final raw = widget.owner['id'] ?? widget.owner['user_id'];
    return raw is int ? raw : int.tryParse(raw?.toString() ?? '') ?? 0;
  }

  @override
  void initState() {
    super.initState();
    _loadOwnerDetails();
  }

  Future<void> _loadOwnerDetails() async {
    setState(() => _isLoading = true);
    try {
      final petsData = await DatabaseHelper.instance.getPets(_ownerId);
      final consData = await DatabaseHelper.instance.getOwnerConsultations(_ownerId);
      if (mounted) {
        setState(() {
          _pets = List<Map<String, dynamic>>.from(petsData);
          _consultations = List<Map<String, dynamic>>.from(consData);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _deleteUser() async {
    final name = widget.owner['name']?.toString() ?? 'Pengguna';
    final email = widget.owner['email']?.toString() ?? '-';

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
                'Hapus Akun Pengguna?',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFF0F2646)),
              ),
            ),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus akun pengguna "$name" ($email) beserta data hewan dan riwayat konsultasinya secara permanen dari sistem & database?\n\nTindakan ini tidak dapat dibatalkan.',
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
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await DatabaseHelper.instance.deleteUserRegistration(_ownerId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Akun pengguna "$name" berhasil dihapus.'),
            backgroundColor: Colors.red.shade800,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus akun: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.owner['name']?.toString() ?? 'Pengguna';
    final email = widget.owner['email']?.toString() ?? '-';
    final phone = widget.owner['phone']?.toString() ?? '-';
    final photo = widget.owner['photo']?.toString() ?? '';
    final rawCreatedAt = widget.owner['created_at']?.toString() ?? '';

    String joinDate = 'Belum tercatat';
    if (rawCreatedAt.isNotEmpty) {
      try {
        final dt = DateTime.parse(rawCreatedAt);
        joinDate = DateFormat('dd MMMM yyyy', 'id_ID').format(dt);
      } catch (_) {
        joinDate = rawCreatedAt.split('T').first;
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF6F9FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF0F2646), size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Profil Pengguna',
          style: TextStyle(color: Color(0xFF0F2646), fontWeight: FontWeight.w800, fontSize: 18),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _deleteUser,
            tooltip: 'Hapus Akun Pengguna',
            icon: Icon(Icons.delete_outline_rounded, color: Colors.red.shade700, size: 22),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: RefreshIndicator(
                  onRefresh: _loadOwnerDetails,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      // HEADER CARD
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
                            CircleAvatar(
                              radius: 46,
                              backgroundColor: const Color(0xFFE6F0F9),
                              backgroundImage: (photo.isNotEmpty && File(photo).existsSync())
                                  ? FileImage(File(photo))
                                  : null,
                              child: (photo.isEmpty || !File(photo).existsSync())
                                  ? const Icon(Icons.person, size: 48, color: Colors.blue)
                                  : null,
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
                              style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 13),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE3F2FD),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Text(
                                    'Pemilik Hewan',
                                    style: TextStyle(
                                      color: Color(0xFF1976D2),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.green.shade200),
                                  ),
                                  child: Text(
                                    'Aktif',
                                    style: TextStyle(
                                      color: Colors.green.shade800,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // INFORMASI KONTAK & AKUN
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE0E5EC)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Informasi Kontak & Akun',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: Color(0xFF0F2646),
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildInfoRow(Icons.email_outlined, 'Email', email),
                            const Divider(height: 20),
                            _buildInfoRow(Icons.phone_outlined, 'Nomor Telepon', phone),
                            const Divider(height: 20),
                            _buildInfoRow(Icons.calendar_today_outlined, 'Bergabung Sejak', joinDate),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // DAFTAR ANABUL
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Anabul Terdaftar',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: Color(0xFF0F2646),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5E9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${_pets.length} Anabul',
                              style: const TextStyle(
                                color: Color(0xFF2E7D32),
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_pets.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE0E5EC)),
                          ),
                          child: const Center(
                            child: Text(
                              'Belum ada hewan peliharaan yang didaftarkan.',
                              style: TextStyle(color: Color(0xFF7A93AA), fontSize: 13),
                            ),
                          ),
                        )
                      else
                        ..._pets.map((p) => _buildPetCard(p)),

                      const SizedBox(height: 24),

                      // RIWAYAT KONSULTASI
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Riwayat Konsultasi',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: Color(0xFF0F2646),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE3F2FD),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${_consultations.length} Konsultasi',
                              style: const TextStyle(
                                color: Color(0xFF1976D2),
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_consultations.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE0E5EC)),
                          ),
                          child: const Center(
                            child: Text(
                              'Belum pernah melakukan sesi konsultasi.',
                              style: TextStyle(color: Color(0xFF7A93AA), fontSize: 13),
                            ),
                          ),
                        )
                      else
                        ..._consultations.map((c) => _buildConsultationCard(c)),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 20, color: const Color(0xFF45A5C7)),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 11.5)),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF0F2646)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPetCard(Map<String, dynamic> pet) {
    final petName = pet['name']?.toString() ?? 'Anabul';
    final species = pet['species']?.toString() ?? '-';
    final breed = pet['breed']?.toString() ?? '-';
    final gender = pet['gender']?.toString() ?? '-';
    final weight = pet['weight']?.toString() ?? '-';
    final age = pet['age']?.toString() ?? '-';
    final photo = pet['photo']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE0E5EC)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: const Color(0xFFE3F2FD),
            backgroundImage: (photo.isNotEmpty && File(photo).existsSync())
                ? FileImage(File(photo))
                : null,
            child: (photo.isEmpty || !File(photo).existsSync())
                ? const Icon(Icons.pets, color: Colors.blue, size: 26)
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  petName,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF0F2646)),
                ),
                const SizedBox(height: 3),
                Text(
                  '$species • $breed',
                  style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 12),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 12,
                  children: [
                    Text('Gender: $gender', style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
                    Text('Usia: $age thn', style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
                    Text('Berat: $weight kg', style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConsultationCard(Map<String, dynamic> c) {
    final docName = c['doctor_name']?.toString() ?? 'Dokter Hewan';
    final petName = c['pet_name']?.toString() ?? 'Anabul';
    final date = c['schedule_date']?.toString() ?? c['created_at']?.toString() ?? '-';
    final time = c['schedule_time']?.toString() ?? '-';
    final complaint = c['complaint']?.toString() ?? '-';
    final rawStatus = c['status']?.toString().toLowerCase() ?? 'waiting';

    final isExpiredUnpaid = DatabaseHelper.isUnpaidConsultationExpired(c);
    final isExpiredPaid = DatabaseHelper.isPaidConsultationExpired(c);
    final status = isExpiredUnpaid
        ? 'cancelled'
        : (isExpiredPaid ? 'finished' : rawStatus);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE0E5EC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  docName,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Color(0xFF0F2646)),
                ),
              ),
              StatusChip(status),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.pets, size: 13, color: Colors.blue),
              const SizedBox(width: 4),
              Text(petName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0F2646))),
              const SizedBox(width: 12),
              const Icon(Icons.calendar_today, size: 12, color: Color(0xFF7A93AA)),
              const SizedBox(width: 4),
              Text(date.split('T').first, style: const TextStyle(fontSize: 12, color: Color(0xFF7A93AA))),
              if (time != '-') ...[
                const SizedBox(width: 8),
                Text('• $time WIB', style: const TextStyle(fontSize: 12, color: Color(0xFF7A93AA))),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            complaint,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFF475569), fontSize: 12),
          ),
        ],
      ),
    );
  }
}
