import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/routes.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/role_scaffolds.dart';
import '../../providers/auth_provider.dart';
import '../../providers/consultation_provider.dart';
import '../../database/database_helper.dart';

class DoctorConsultationsScreen extends StatefulWidget {
  const DoctorConsultationsScreen({super.key});

  @override
  State<DoctorConsultationsScreen> createState() =>
      _DoctorConsultationsScreenState();
}

class _DoctorConsultationsScreenState extends State<DoctorConsultationsScreen> {
  @override
  void initState() {
    super.initState();
    _loadConsultations();
  }

  Future<void> _loadConsultations() async {
    final userId = context.read<AuthProvider>().user!.id;
    final doctor = await DatabaseHelper.instance.getDoctorByUser(userId);
    if (doctor != null && mounted) {
      context.read<ConsultationProvider>().loadDoctor(doctor['id'] as int);
    }
  }

  bool _canEnterConsultation(Map<String, dynamic> c) {
    return DatabaseHelper.canEnterConsultation(c);
  }

  String _formatDate(String? rawDate, String? rawCreatedAt) {
    if (rawDate != null && rawDate.isNotEmpty) {
      final trimmed = rawDate.trim();
      final dt = DateTime.tryParse(trimmed);
      if (dt != null) {
        const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
        return '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]} ${dt.year}';
      }
      final parts = trimmed.split('-');
      if (parts.length == 3 && parts[0].length == 4) {
        const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
        final mIdx = int.tryParse(parts[1]) ?? 1;
        return '${parts[2]} ${months[mIdx - 1]} ${parts[0]}';
      }
      return trimmed;
    }
    if (rawCreatedAt != null && rawCreatedAt.isNotEmpty) {
      final dt = DateTime.tryParse(rawCreatedAt.trim());
      if (dt != null) {
        const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
        return '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]} ${dt.year}';
      }
    }
    return '-';
  }

  String _formatTime(String? rawTime, String? rawCreatedAt) {
    if (rawTime != null && rawTime.trim().isNotEmpty && rawTime.trim() != '-') {
      final trimmed = rawTime.trim();
      return trimmed.contains('WIB') ? trimmed : '$trimmed WIB';
    }
    if (rawCreatedAt != null && rawCreatedAt.isNotEmpty) {
      final dt = DateTime.tryParse(rawCreatedAt.trim());
      if (dt != null) {
        final h = dt.hour.toString().padLeft(2, '0');
        final m = dt.minute.toString().padLeft(2, '0');
        return '$h:$m WIB';
      }
    }
    return '-';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ConsultationProvider>();

    return DoctorScaffold(
      title: 'Konsultasi',
      index: 3, 
      body: p.loading
          ? const Center(child: CircularProgressIndicator())
          : p.items.isEmpty
              ? const EmptyState(
                  title: 'Belum ada konsultasi',
                  message: 'Tidak ada sesi konsultasi saat ini.',
                  icon: Icons.chat_bubble_outline)
              : ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: p.items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final c = p.items[i];
                    final rawStatus = (c['status'] as String?) ?? '';
                    final isExpiredUnpaid = DatabaseHelper.isUnpaidConsultationExpired(c);
                    final isExpiredPaid = DatabaseHelper.isPaidConsultationExpired(c);
                    final status = isExpiredUnpaid
                        ? 'cancelled'
                        : (rawStatus.toLowerCase() == 'refunded'
                            ? 'refunded'
                            : (isExpiredPaid ? 'finished' : rawStatus));
                    final st = status.toUpperCase();
                    final isCancelled = st == 'CANCELLED' || st == 'BATAL' || st == 'DIBATALKAN';
                    final isFinished = st == 'FINISHED' || st == 'COMPLETED' || st == 'SELESAI';
                    final isRefunded = st == 'REFUNDED';
                    final canEnter = !isCancelled && (isFinished || isRefunded || _canEnterConsultation(c));

                    final ownerName = c['owner_name'] as String? ?? 'Pemilik';
                    final petName = c['pet_name'] as String? ?? 'Hewan';
                    final formattedDate = _formatDate(c['schedule_date'] as String?, c['created_at'] as String?);
                    final formattedTime = _formatTime(c['schedule_time'] as String?, c['created_at'] as String?);

                    Color statusColor = Colors.orange;
                    if (isFinished) {
                      statusColor = Colors.green;
                    } else if (isCancelled) {
                      statusColor = Colors.red;
                    } else if (isRefunded) {
                      statusColor = const Color(0xFF7B1FA2);
                    }

                    return Card(
                      color: Colors.white,
                      elevation: 2,
                      margin: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  ownerName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0F2646)),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: statusColor.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    isRefunded ? 'REFUND 100%' : st,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              runSpacing: 6,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.pets, size: 14, color: Color(0xFF2196F3)),
                                    const SizedBox(width: 4),
                                    Text(
                                      petName,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0F2646),
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.calendar_today, size: 13, color: Color(0xFF7A93AA)),
                                    const SizedBox(width: 4),
                                    Text(
                                      formattedDate,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF556982),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                                if (formattedTime.isNotEmpty && formattedTime != '-')
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.access_time, size: 13, color: Color(0xFF7A93AA)),
                                      const SizedBox(width: 4),
                                      Text(
                                        formattedTime,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF556982),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            if (isRefunded) ...[
                              Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF3E5F5),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFCE93D8)),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.info_outline, size: 16, color: Color(0xFF7B1FA2)),
                                    SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Konsultasi tidak dijawab hingga batas waktu berakhir. Dana dikembalikan 100% ke pemilik.',
                                        style: TextStyle(fontSize: 11, color: Color(0xFF4A148C), fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            if (canEnter && !isFinished && !isCancelled && !isRefunded) ...[
                              Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF7ED),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFFDBA74)),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.alarm_on, size: 14, color: Color(0xFFEA580C)),
                                    SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Segera bersiap-siap! Waktu sesi konsultasi telah tiba.',
                                        style: TextStyle(fontSize: 11, color: Color(0xFF9A3412), fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            SizedBox(
                              width: double.infinity,
                              child: Builder(
                                builder: (context) {
                                  String buttonText = 'Belum Waktunya';
                                  if (isCancelled) {
                                    buttonText = 'Konsultasi Dibatalkan';
                                  } else if (isRefunded) {
                                    buttonText = 'Sesi Berakhir (Refund 100%)';
                                  } else if (isFinished) {
                                    buttonText = 'Lihat Riwayat Konsultasi';
                                  } else if (canEnter) {
                                    buttonText = 'Masuk Ruang Konsultasi';
                                  }

                                  return ElevatedButton(
                                    onPressed: isCancelled
                                        ? () {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                content: Text('Konsultasi ini telah dibatalkan.'),
                                                backgroundColor: Colors.red,
                                                behavior: SnackBarBehavior.floating,
                                              ),
                                            );
                                          }
                                        : canEnter
                                            ? () {
                                                Navigator.pushNamed(
                                                    context, AppRoutes.consultationRoom,
                                                    arguments: {
                                                      'consultation_id': c['id'],
                                                      'chat_title': c['pet_name']?.toString() ?? 'Hewan',
                                                      'chat_subtitle': c['owner_name']?.toString() ?? 'Pemilik',
                                                      'status': c['status'],
                                                      'pet_id': c['pet_id'],
                                                      'doctor_id': c['doctor_id'],
                                                    });
                                              }
                                            : () {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                        'Waktu konsultasi belum tiba. Ruang konsultasi dapat dibuka 5 menit sebelum jadwal (${c['schedule_time'] ?? '-'}).'),
                                                    backgroundColor: const Color(0xFFE65100),
                                                    behavior: SnackBarBehavior.floating,
                                                  ),
                                                );
                                              },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: isCancelled
                                          ? Colors.grey
                                          : (canEnter ? null : Colors.grey),
                                      foregroundColor: Colors.white,
                                      disabledBackgroundColor: Colors.grey.shade300,
                                    ),
                                    child: Text(buttonText),
                                  );
                                }
                              ),
                            )
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
