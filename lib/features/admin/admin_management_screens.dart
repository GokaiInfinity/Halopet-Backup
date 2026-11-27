import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/widgets/role_scaffolds.dart';
import '../../database/database_helper.dart';
import '../../services/email_service.dart';
import '../auth/screens/doctor_register_screen.dart';

// ==== MOCKUP 09: MANAJEMEN PASIEN ====
class AdminPatientManagementScreen extends StatefulWidget {
  const AdminPatientManagementScreen({super.key});

  @override
  State<AdminPatientManagementScreen> createState() => _AdminPatientManagementScreenState();
}

class _AdminPatientManagementScreenState extends State<AdminPatientManagementScreen> {
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    if (args != null) {
      _startDate = args['startDate'] as DateTime?;
      _endDate = args['endDate'] as DateTime?;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: 'Manajemen Pasien',
      index: 2, // Bottom Nav Index 2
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
                      decoration: InputDecoration(
                        hintText: 'Cari nama anabul atau pemilik...',
                        hintStyle: const TextStyle(color: Color(0xFF7A93AA)),
                        prefixIcon:
                            const Icon(Icons.search, color: Color(0xFF7A93AA)),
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

            // TABS
            DefaultTabController(
              length: 3,
              child: Expanded(
                child: Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      decoration: BoxDecoration(
                          color: const Color(0xFFF0F5FA),
                          borderRadius: BorderRadius.circular(24)),
                      child: TabBar(
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                            color: const Color(0xFF2196F3),
                            borderRadius: BorderRadius.circular(24)),
                        labelColor: Colors.white,
                        unselectedLabelColor: const Color(0xFF7A93AA),
                        dividerColor: Colors.transparent,
                        labelStyle:
                            const TextStyle(fontWeight: FontWeight.bold),
                        tabs: const [
                          Tab(text: 'Semua'),
                          Tab(text: 'Aktif'),
                          Tab(text: 'Nonaktif'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Expanded(
                      child: FutureBuilder<List<Map<String, dynamic>>>(
                        future: DatabaseHelper.instance.getAdminPatients(startDate: _startDate, endDate: _endDate),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator());
                          }
                          final patients = snapshot.data ?? [];
                          return TabBarView(
                            children: [
                              _buildPatientList(patients),
                              _buildPatientList(patients), // Simulasi aktif (mock)
                              _buildPatientList([]), // Simulasi nonaktif (mock)
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // TAMBAH PASIEN (if needed, though mockup has a + floating action or button at bottom)
            Padding(
              padding: const EdgeInsets.all(24),
              child: ElevatedButton(
                onPressed: () {},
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
                    Text('Tambah Pasien',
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

  Widget _buildPatientList(List<Map<String, dynamic>> patients) {
    if (patients.isEmpty) return const Center(child: Text("Tidak ada data pasien"));
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: patients.length,
      itemBuilder: (context, index) {
        final patient = patients[index];
        final species = patient['species']?.toString().trim() ?? '';
        final breed = patient['breed']?.toString().trim() ?? '';
        final displayBreed = (species.isNotEmpty && breed.isNotEmpty)
            ? '$species • $breed'
            : (species.isNotEmpty ? species : (breed.isNotEmpty ? breed : 'Unknown'));

        return _buildPatientItem(
          context,
          patient['name'] ?? 'Unknown',
          displayBreed,
          patient['owner_name'] ?? 'Unknown',
          true,
          (val) {
            // mock toggle
          },
          species: species,
        );
      },
    );
  }

  Widget _buildPatientItem(BuildContext context, String name, String breed,
      String owner, bool isActive, ValueChanged<bool> onToggle,
      {String species = ''}) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, AppRoutes.adminPatientDetail),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 25,
              backgroundColor: const Color(0xFFE6F0F9),
              child: Icon(
                  species.toLowerCase().contains('anjing') ||
                          species.toLowerCase().contains('dog') ||
                          name == 'Bella'
                      ? Icons.pets
                      : Icons.catching_pokemon,
                  color: Colors.blue),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: Color(0xFF0F2646))),
                  const SizedBox(height: 4),
                  Text(breed,
                      style: const TextStyle(
                          color: Color(0xFF7A93AA), fontSize: 12)),
                  const SizedBox(height: 2),
                  Text('Pemilik: $owner',
                      style: const TextStyle(
                          color: Color(0xFF7A93AA), fontSize: 12)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Switch(
                  value: isActive,
                  activeColor: Colors.green,
                  onChanged: onToggle,
                ),
                Text(
                  isActive ? 'Aktif' : 'Nonaktif',
                  style: TextStyle(
                    color: isActive ? Colors.green : Colors.red,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ==== MOCKUP 10: DETAIL PASIEN ====
class AdminPatientDetailScreen extends StatelessWidget {
  const AdminPatientDetailScreen({super.key});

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
        title: const Text('Detail Pasien',
            style: TextStyle(
                color: Color(0xFF0F2646), fontWeight: FontWeight.w800)),
        centerTitle: true,
        actions: [
          IconButton(
              icon: const Icon(Icons.more_horiz, color: Color(0xFF0F2646)),
              onPressed: () {}),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // HEADER INFO
              Row(
                children: [
                  const CircleAvatar(
                      radius: 40,
                      backgroundColor: Color(0xFFE6F0F9),
                      child: Icon(Icons.pets, color: Colors.blue, size: 40)),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Milo',
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF0F2646))),
                      const SizedBox(height: 4),
                      const Text('Golden Retriever • Ganteng',
                          style: TextStyle(
                              color: Color(0xFF7A93AA), fontSize: 13)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(12)),
                        child: const Text('Aktif',
                            style: TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                                fontSize: 10)),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // INFORMASI PEMILIK
              const Text('Informasi Pemilik',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: Color(0xFF0F2646))),
              const SizedBox(height: 16),
              _buildDetailRow('Nama', 'Adel Pratama'),
              _buildDetailRow('Email', 'adel.pratama@email.com'),
              _buildDetailRow('No. Telepon', '0812xxxxxxxxx'),
              _buildDetailRow('Alamat', 'Jakarta, Indonesia'),
              const SizedBox(height: 32),

              // INFORMASI HEWAN
              const Text('Informasi Hewan',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: Color(0xFF0F2646))),
              const SizedBox(height: 16),
              _buildDetailRow('Tanggal Lahir', '12 Jan 2021'),
              _buildDetailRow('Berat', '25 kg'),
              _buildDetailRow('Riwayat Alergi', 'Tidak ada'),
              _buildDetailRow('Golongan Darah', 'DEA 1.1+'),
              const SizedBox(height: 40),

              // AKSI
              const Text('Aksi',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: Color(0xFF0F2646))),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {},
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.blue),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Edit Data',
                          style: TextStyle(
                              color: Colors.blue, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {},
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.red),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Nonaktifkan',
                          style: TextStyle(
                              color: Colors.red, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Color(0xFF7A93AA))),
          Text(value,
              style: const TextStyle(
                  color: Color(0xFF0F2646), fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

// ==== MOCKUP 11: MANAJEMEN DOKTER ====
class AdminDoctorManagementScreen extends StatefulWidget {
  const AdminDoctorManagementScreen({super.key});

  @override
  State<AdminDoctorManagementScreen> createState() => _AdminDoctorManagementScreenState();
}

class _AdminDoctorManagementScreenState extends State<AdminDoctorManagementScreen> {
  Key _refreshKey = UniqueKey();

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final startDate = args?['startDate'] as DateTime?;
    final endDate = args?['endDate'] as DateTime?;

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
        title: const Text('Manajemen Dokter',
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
                      decoration: InputDecoration(
                        hintText: 'Cari dokter atau spesialis...',
                        hintStyle: const TextStyle(color: Color(0xFF7A93AA)),
                        prefixIcon:
                            const Icon(Icons.search, color: Color(0xFF7A93AA)),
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

            // TABS
            DefaultTabController(
              length: 3,
              child: Expanded(
                child: Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      decoration: BoxDecoration(
                          color: const Color(0xFFF0F5FA),
                          borderRadius: BorderRadius.circular(24)),
                      child: TabBar(
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                            color: const Color(0xFF2196F3),
                            borderRadius: BorderRadius.circular(24)),
                        labelColor: Colors.white,
                        unselectedLabelColor: const Color(0xFF7A93AA),
                        dividerColor: Colors.transparent,
                        labelStyle:
                            const TextStyle(fontWeight: FontWeight.bold),
                        tabs: const [
                          Tab(text: 'Semua'),
                          Tab(text: 'Aktif'),
                          Tab(text: 'Nonaktif'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Expanded(
                      child: FutureBuilder<List<Map<String, dynamic>>>(
                        key: _refreshKey,
                        future: DatabaseHelper.instance.getAdminDoctors(startDate: startDate, endDate: endDate),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator());
                          }
                          final doctors = snapshot.data ?? [];
                          if (doctors.isEmpty) return const Center(child: Text("Tidak ada dokter"));
                          return ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            itemCount: doctors.length,
                            itemBuilder: (context, index) {
                              final doctor = doctors[index];
                              return _buildDoctorItem(doctor, doctor['verified'] == 1);
                            },
                          );
                        }
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // TAMBAH DOKTER
            Padding(
              padding: const EdgeInsets.all(24),
              child: ElevatedButton(
                onPressed: () async {
                  final res = await Navigator.pushNamed(
                      context, AppRoutes.adminAddDoctor);
                  if (res == true && mounted) {
                    setState(() {
                      _refreshKey = UniqueKey();
                    });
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
                    Text('Tambah Dokter',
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

  Widget _buildDoctorItem(Map<String, dynamic> doctor, bool isActive) {
    final verifiedVal = doctor['verified'] ?? doctor['doctor_verified'];
    final isRejected = (verifiedVal == -1 || verifiedVal == '-1');
    final isPending = !isActive && !isRejected;

    return GestureDetector(
      onTap: () async {
        final res = await Navigator.pushNamed(context, AppRoutes.adminDoctorDetail, arguments: doctor);
        if (res == true && mounted) {
          setState(() {
            _refreshKey = UniqueKey();
          });
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 25,
            backgroundColor: Color(0xFFE6F0F9),
            child: Icon(Icons.person, color: Colors.blue),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(doctor['name'] ?? 'Dokter',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: Color(0xFF0F2646))),
                const SizedBox(height: 4),
                Text(doctor['specialist'] ?? 'Spesialis',
                    style: const TextStyle(
                        color: Color(0xFF7A93AA), fontSize: 12)),
                const SizedBox(height: 4),
                Text('Rp ${doctor['consultation_fee'] ?? 0}',
                    style: const TextStyle(
                        color: Color(0xFF0F2646), fontSize: 12, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (isPending)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => _rejectDoctorDialog(doctor),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Text('Tolak', style: TextStyle(color: Colors.red.shade700, fontSize: 11.5, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () => _toggleDoctorStatus(doctor, true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.green.shade600,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text('Terima', style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                )
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isActive ? 'Aktif' : 'Non-Aktif',
                      style: TextStyle(
                        color: isActive ? Colors.green : Colors.red,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    Switch(
                      value: isActive,
                      activeColor: Colors.green,
                      onChanged: (bool value) {
                        _toggleDoctorStatus(doctor, value);
                      },
                    ),
                  ],
                ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: () {
                      _showEditFeeDialog(doctor);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: const Text(
                        'Atur Harga',
                        style: TextStyle(color: Colors.blue, fontSize: 11.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () {
                      _deleteDoctorDialog(doctor);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.delete_outline_rounded, size: 14, color: Colors.red.shade700),
                          const SizedBox(width: 3),
                          Text(
                            'Hapus',
                            style: TextStyle(color: Colors.red.shade700, fontSize: 11.5, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            ],
          ),
        ],
      ),
      ),
    );
  }

  Future<void> _deleteDoctorDialog(Map<String, dynamic> doctor) async {
    final rawId = doctor['id'] ?? doctor['doctor_id'] ?? doctor['user_id'];
    final doctorId = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
    if (doctorId == null) return;
    final doctorName = doctor['name']?.toString() ?? 'Dokter';
    final doctorEmail = doctor['email']?.toString() ?? '-';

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
          'Apakah Anda yakin ingin menghapus akun dokter "$doctorName" ($doctorEmail) secara permanen dari sistem & database?\n\nTindakan ini tidak dapat dibatalkan.',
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

    try {
      await DatabaseHelper.instance.deleteDoctorRegistration(doctorId);
      if (mounted) {
        setState(() {
          _refreshKey = UniqueKey();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Akun dokter "$doctorName" berhasil dihapus secara permanen.'),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus akun dokter: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _rejectDoctorDialog(Map<String, dynamic> doctor) async {
    final doctorId = doctor['id'] ?? doctor['doctor_id'];
    if (doctorId == null) return;
    final doctorName = doctor['name']?.toString() ?? 'Dokter';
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
            Text(
              'Registrasi $doctorName akan ditolak dan notifikasi email penolakan akan dikirimkan.',
              style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 13.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Alasan penolakan (opsional)...',
                hintStyle: const TextStyle(fontSize: 12, color: Colors.grey),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700),
            child: const Text('Ya, Tolak', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    if (mounted) {
      await EmailService.ensureSmtpConfigured(context);
    }

    await DatabaseHelper.instance.updateDoctorVerification(doctorId as int, -1);

    String? doctorEmail = doctor['email']?.toString();
    if (doctorEmail == null || doctorEmail.isEmpty) {
      final docRow = await (await DatabaseHelper.instance.database).rawQuery(
        'SELECT u.email, u.name FROM users u JOIN doctors d ON d.user_id = u.id WHERE d.id = ?',
        [doctorId],
      );
      if (docRow.isNotEmpty) {
        doctorEmail = docRow.first['email']?.toString();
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
      setState(() {
        _refreshKey = UniqueKey();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(emailSent
              ? 'Registrasi $doctorName ditolak & email penolakan dikirim ke $doctorEmail.'
              : 'Registrasi $doctorName telah ditolak.'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  void _toggleDoctorStatus(Map<String, dynamic> doctor, bool newValue) async {
    final doctorId = doctor['id'] ?? doctor['doctor_id'];
    if (doctorId == null) return;
    final doctorName = doctor['name']?.toString() ?? 'Dokter';
    final commentCtrl = TextEditingController();

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          newValue ? 'Terima & Aktifkan Dokter?' : 'Nonaktifkan Dokter?',
          style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              newValue
                  ? 'Registrasi $doctorName akan diterima dan akun dokter diaktifkan.'
                  : 'Akun $doctorName akan dinonaktifkan sementara.',
              style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 13.5),
            ),
            const SizedBox(height: 12),
            Text(
              newValue ? 'Komentar / Catatan Penerimaan (Opsional):' : 'Komentar / Alasan Penonaktifan (Opsional):',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: Color(0xFF0F2646)),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: commentCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: newValue
                    ? 'Contoh: Dokumen lengkap, selamat bergabung di HaloPet!'
                    : 'Contoh: Akun dinonaktifkan sementara...',
                hintStyle: const TextStyle(fontSize: 12, color: Colors.grey),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: newValue ? const Color(0xFF2E7D32) : Colors.red,
            ),
            child: Text(
              newValue ? 'Ya, Terima & Aktifkan' : 'Ya, Nonaktifkan',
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

    await DatabaseHelper.instance.updateDoctorVerification(doctorId as int, newValue ? 1 : -1);

    // Kirim email notifikasi hasil verifikasi / aktivasi ke dokter
    String? doctorEmail = doctor['email']?.toString();
    if (doctorEmail == null || doctorEmail.isEmpty) {
      final docRow = await (await DatabaseHelper.instance.database).rawQuery(
        'SELECT u.email, u.name FROM users u JOIN doctors d ON d.user_id = u.id WHERE d.id = ?',
        [doctorId],
      );
      if (docRow.isNotEmpty) {
        doctorEmail = docRow.first['email']?.toString();
      }
    }

    bool emailSent = false;
    if (doctorEmail != null && doctorEmail.isNotEmpty) {
      emailSent = await EmailService.sendVerificationResultEmail(
        toEmail: doctorEmail,
        name: doctorName,
        role: 'doctor',
        isApproved: newValue,
        isRejection: false,
        reason: commentCtrl.text.trim(),
      );
    }

    if (mounted) {
      setState(() {
        _refreshKey = UniqueKey();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(newValue
              ? (emailSent
                  ? 'Registrasi $doctorName diterima & email penerimaan dikirim!'
                  : 'Registrasi $doctorName diterima & diaktifkan!')
              : (emailSent
                  ? 'Status $doctorName dinonaktifkan & email dikirim.'
                  : 'Status $doctorName berhasil dinonaktifkan.')),
          backgroundColor: newValue ? const Color(0xFF2E7D32) : Colors.red,
        ),
      );
    }
  }

  void _showEditFeeDialog(Map<String, dynamic> doctor) {
    final feeController = TextEditingController(text: (doctor['consultation_fee'] ?? 50000).toString());
    
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Atur Harga: ${doctor['name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Harga Konsultasi Baru (Rp)', style: TextStyle(fontSize: 14)),
              const SizedBox(height: 8),
              TextField(
                controller: feeController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  prefixText: 'Rp ',
                ),
              )
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () async {
                // Remove any dots or commas that the user might have entered
                final cleanedText = feeController.text.replaceAll(RegExp(r'[^0-9]'), '');
                final newFee = double.tryParse(cleanedText);
                if (newFee != null) {
                  await DatabaseHelper.instance.updateDoctorFee(doctor['id'], newFee);
                  if (context.mounted) {
                    Navigator.pop(context);
                    setState(() {
                      _refreshKey = UniqueKey();
                    });
                  }
                }
              },
              child: const Text('Simpan'),
            )
          ],
        );
      }
    );
  }
}

// ==== MOCKUP 12: TAMBAH DOKTER ====
class AdminAddDoctorScreen extends StatelessWidget {
  const AdminAddDoctorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const DoctorRegisterScreen(isAdminAdd: true);
  }
}
