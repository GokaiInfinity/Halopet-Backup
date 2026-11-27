import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../app/routes.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/role_scaffolds.dart';
import '../../../providers/doctor_provider.dart';

class DoctorListScreen extends StatefulWidget {
  const DoctorListScreen({super.key, this.consultationArgs});
  final Map<String, dynamic>? consultationArgs;
  @override
  State<DoctorListScreen> createState() => _DoctorListScreenState();
}

class _DoctorListScreenState extends State<DoctorListScreen> {
  String searchQuery = '';
  String? selectedSpecialist;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => context.read<DoctorProvider>().load());
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<DoctorProvider>();
    return OwnerScaffold(
      title: 'Cari dokter',
      index: -1,
      body: (p.loading && p.doctors.isEmpty)
          ? const Center(child: CircularProgressIndicator())
          : (p.error != null && p.doctors.isEmpty)
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.wifi_off_rounded, size: 56, color: Color(0xFF7A93AA)),
                        const SizedBox(height: 14),
                        const Text(
                          'Gagal Memuat Daftar Dokter',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 17,
                            color: Color(0xFF0F2646),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Koneksi internet bermasalah atau server sedang sibuk. Silakan coba beberapa saat lagi.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: () => context.read<DoctorProvider>().load(forceRefresh: true),
                          icon: const Icon(Icons.refresh, color: Colors.white),
                          label: const Text('Coba Lagi', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF45A5C7),
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      color: const Color(0xFF45A5C7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            onChanged: (val) => setState(() => searchQuery = val),
                            decoration: InputDecoration(
                              hintText: 'Cari dokter atau spesialis...',
                              prefixIcon: const Icon(Icons.search,
                                  color: Color(0xFF7A93AA)),
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: BorderSide.none),
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 0),
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.tune,
                                    color: Color(0xFF45A5C7)),
                                onPressed: () {},
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: () => context.read<DoctorProvider>().load(forceRefresh: true),
                        child: p.doctors.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 80),
                                  EmptyState(
                                    title: 'Belum ada dokter',
                                    message: 'Belum ada data dokter terverifikasi saat ini.',
                                    icon: Icons.medical_services_outlined,
                                  ),
                                ],
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.all(16),
                                itemCount: p.doctors.length,
                                itemBuilder: (context, index) {
                                  final doctor = p.doctors[index];
                                  final name = doctor['name'] as String;
                                  final spec = doctor['specialist'] as String;

                                  if (searchQuery.isNotEmpty &&
                                      !name
                                          .toLowerCase()
                                          .contains(searchQuery.toLowerCase()) &&
                                      !spec
                                          .toLowerCase()
                                          .contains(searchQuery.toLowerCase())) {
                                    return const SizedBox();
                                  }

                                  return Card(
                                    elevation: 0,
                                    margin: const EdgeInsets.only(bottom: 12),
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        side: const BorderSide(color: Color(0xFFE6F4F8))),
                                    child: ListTile(
                                      contentPadding: const EdgeInsets.all(16),
                                      leading: AvatarInitials(name,
                                          radius: 29, icon: Icons.medical_services),
                                      title: Text(name,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold, fontSize: 16)),
                                      subtitle: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const SizedBox(height: 4),
                                          Text(spec,
                                              style: const TextStyle(
                                                  color: Color(0xFF7A93AA))),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              const Icon(Icons.star,
                                                  color: Color(0xFFFFC107), size: 16),
                                              const SizedBox(width: 4),
                                              Text(
                                                  '${(doctor['rating'] as num).toStringAsFixed(2).replaceAll(RegExp(r'0*$'), '').replaceAll(RegExp(r'\.$'), '')} (${doctor['experience']} thn)',
                                                  style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.bold)),
                                            ],
                                          ),
                                        ],
                                      ),
                                      trailing: Builder(
                                        builder: (context) {
                                          final feeVal = doctor['consultation_fee'];
                                          final num feeNum = (feeVal is num) ? feeVal : (num.tryParse('$feeVal') ?? 50000);
                                          final feeFormatted = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(feeNum);

                                          final isAvailableVal = doctor['is_available_today'];
                                          final bool isAvailableToday = (isAvailableVal == 1 || isAvailableVal == true);

                                          final totalTodayVal = doctor['total_schedules_today'];
                                          final int totalToday = (totalTodayVal is num) ? totalTodayVal.toInt() : (int.tryParse('$totalTodayVal') ?? 0);

                                          final String statusText;
                                          final Color statusColor;
                                          final Color statusBg;

                                          if (isAvailableToday) {
                                            statusText = 'Tersedia';
                                            statusColor = const Color(0xFF16A34A);
                                            statusBg = const Color(0xFFDCFCE7);
                                          } else if (totalToday > 0) {
                                            statusText = 'Penuh';
                                            statusColor = const Color(0xFFEA580C);
                                            statusBg = const Color(0xFFFFEDD5);
                                          } else {
                                            statusText = 'Tidak Tersedia';
                                            statusColor = const Color(0xFF64748B);
                                            statusBg = const Color(0xFFF1F5F9);
                                          }

                                          return Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: statusBg,
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Container(
                                                      width: 6,
                                                      height: 6,
                                                      decoration: BoxDecoration(
                                                        color: statusColor,
                                                        shape: BoxShape.circle,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      statusText,
                                                      style: TextStyle(
                                                        color: statusColor,
                                                        fontWeight: FontWeight.bold,
                                                        fontSize: 11,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(height: 5),
                                              Text(
                                                feeFormatted,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13.5,
                                                  color: Color(0xFF0F2646),
                                                ),
                                              ),
                                            ],
                                          );
                                        },
                                      ),
                                      onTap: () {
                                        final doctorData =
                                            Map<String, Object?>.from(doctor);
                                        if (widget.consultationArgs != null) {
                                          doctorData['consultationArgs'] =
                                              widget.consultationArgs;
                                          if (widget.consultationArgs!['pet_id'] != null) {
                                            doctorData['pet_id'] = widget.consultationArgs!['pet_id'];
                                          }
                                          if (widget.consultationArgs!['selected_pet'] != null) {
                                            doctorData['selected_pet'] = widget.consultationArgs!['selected_pet'];
                                          }
                                          if (widget.consultationArgs!['is_control'] != null) {
                                            doctorData['is_control'] = widget.consultationArgs!['is_control'];
                                          }
                                          if (widget.consultationArgs!['complaint'] != null) {
                                            doctorData['complaint'] = widget.consultationArgs!['complaint'];
                                          }
                                        }
                                        Navigator.pushNamed(
                                            context, AppRoutes.doctorDetail,
                                            arguments: doctorData);
                                      },
                                    ),
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
