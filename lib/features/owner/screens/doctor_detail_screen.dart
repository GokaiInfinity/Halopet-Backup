import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../app/routes.dart';
import '../../../app/theme.dart';
import '../../../core/widgets/common_widgets.dart';

class DoctorDetailScreen extends StatelessWidget {
  const DoctorDetailScreen({super.key, required this.doctor});
  final Map<String, Object?> doctor;

  @override
  Widget build(BuildContext context) {
    final name = doctor['name']?.toString() ?? 'Dokter Hewan';
    final specialist = doctor['specialist']?.toString() ?? 'Dokter Umum';
    final bio = (doctor['bio'] as String?)?.trim() ?? '';
    final license = (doctor['license'] as String?)?.trim() ?? '-';
    final alumnus = (doctor['alumnus'] as String?)?.trim() ?? '';
    final clinicAddress = (doctor['clinic_address'] as String?)?.trim() ??
        (doctor['clinicAddress'] as String?)?.trim() ??
        '';

    final ratingVal = doctor['rating'];
    final ratingNum = (ratingVal is num) ? ratingVal : (num.tryParse('$ratingVal') ?? 5.0);
    final ratingStr = ratingNum.toStringAsFixed(2).replaceAll(RegExp(r'0*$'), '').replaceAll(RegExp(r'\.$'), '');

    final expVal = doctor['experience'];
    final expStr = (expVal != null && '$expVal'.isNotEmpty) ? '$expVal th' : '5 th';

    final feeVal = doctor['consultation_fee'];
    final num feeNum = (feeVal is num) ? feeVal : (num.tryParse('$feeVal') ?? 50000);
    final feeFormatted = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(feeNum);
    final feeShort = 'Rp ${NumberFormat('#,###', 'id_ID').format(feeNum)}';

    final displayAlumnus = alumnus.isNotEmpty ? alumnus : 'Fakultas Kedokteran Hewan';
    final displayClinic = clinicAddress.isNotEmpty ? clinicAddress : 'Klinik Hewan Rekanan HaloPet';

    final isAvailableVal = doctor['is_available_today'];
    final bool isAvailableToday = (isAvailableVal == 1 || isAvailableVal == true);

    final totalTodayVal = doctor['total_schedules_today'];
    final int totalToday = (totalTodayVal is num) ? totalTodayVal.toInt() : (int.tryParse('$totalTodayVal') ?? 0);

    final String statusDetailText;
    final Color statusColor;
    final Color statusBg;

    if (isAvailableToday) {
      statusDetailText = 'Praktik Hari Ini (Tersedia)';
      statusColor = const Color(0xFF16A34A);
      statusBg = const Color(0xFFDCFCE7);
    } else if (totalToday > 0) {
      statusDetailText = 'Jadwal Hari Ini Penuh';
      statusColor = const Color(0xFFEA580C);
      statusBg = const Color(0xFFFFEDD5);
    } else {
      statusDetailText = 'Tidak Praktik Hari Ini';
      statusColor = const Color(0xFF64748B);
      statusBg = const Color(0xFFF1F5F9);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF0F2646)),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        children: [
          // Doctor Avatar & Headline
          Center(
            child: AvatarInitials(
              name,
              radius: 52,
              icon: Icons.medical_services,
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              name,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: Color(0xFF0F2646),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              specialist,
              style: const TextStyle(
                color: Color(0xFF2563EB),
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: statusBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: statusColor.withOpacity(0.3),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    statusDetailText,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),

          // Stat Cards (Rating, Pengalaman, Biaya/Tarif)
          Row(
            children: [
              Expanded(
                child: _statCard(
                  Icons.star_rounded,
                  ratingStr,
                  'Rating',
                  color: const Color(0xFFF59E0B),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statCard(
                  Icons.badge_outlined,
                  expStr,
                  'Pengalaman',
                  color: const Color(0xFF2563EB),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statCard(
                  Icons.payments_outlined,
                  feeShort,
                  'Tarif Konsul',
                  color: const Color(0xFF10B981),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),

          // Informasi Biaya Konsultasi Detail
          const SectionTitle('Biaya Konsultasi'),
          const SizedBox(height: 8),
          InfoCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.payments_rounded, color: Color(0xFF10B981), size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        feeFormatted,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 17,
                          color: Color(0xFF0F2646),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Tarif per sesi konsultasi (Telemedicine)',
                        style: TextStyle(color: Color(0xFF7A93AA), fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Tentang Dokter
          const SectionTitle('Tentang dokter'),
          const SizedBox(height: 8),
          InfoCard(
            padding: const EdgeInsets.all(16),
            child: Text(
              bio.isNotEmpty ? bio : 'Dokter hewan berdedikasi tinggi yang siap membantu pemeriksaan dan konsultasi kesehatan hewan kesayangan Anda.',
              style: const TextStyle(height: 1.6, color: Color(0xFF475569), fontSize: 13.5),
            ),
          ),
          const SizedBox(height: 18),

          // Alumnus / Riwayat Pendidikan
          const SectionTitle('Alumnus / Riwayat Pendidikan'),
          const SizedBox(height: 8),
          InfoCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.school_rounded, color: Color(0xFF2563EB), size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayAlumnus,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: Color(0xFF0F2646),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Pendidikan Kedokteran Hewan',
                        style: TextStyle(color: Color(0xFF7A93AA), fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Tempat Praktik / Domisili Klinik
          const SectionTitle('Tempat Praktik / Domisili'),
          const SizedBox(height: 8),
          InfoCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.location_on_rounded, color: Color(0xFFEA580C), size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayClinic,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: Color(0xFF0F2646),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Klinik & Lokasi Praktik Aktif',
                        style: TextStyle(color: Color(0xFF7A93AA), fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Nomor Izin Praktik (SIP)
          const SectionTitle('Nomor izin'),
          const SizedBox(height: 8),
          InfoCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3E8FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.verified_user_rounded, color: Color(0xFF9333EA), size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        license,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: Color(0xFF0F2646),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Surat Izin Praktik (SIP) Dokter Hewan',
                        style: TextStyle(color: Color(0xFF7A93AA), fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),

          // Tombol Pilih Jadwal
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 0,
            ),
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.booking,
              arguments: doctor,
            ),
            child: const Text(
              'Pilih jadwal',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _statCard(IconData icon, String value, String label, {Color? color}) {
    return InfoCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color ?? AppColors.primary, size: 22),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 16,
                color: Color(0xFF0F2646),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF7A93AA),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
