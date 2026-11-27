import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../app/routes.dart';
import '../../../app/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/role_scaffolds.dart';
import '../../../database/database_helper.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/consultation_provider.dart';

class OwnerConsultationsScreen extends StatefulWidget {
  const OwnerConsultationsScreen({super.key});
  @override
  State<OwnerConsultationsScreen> createState() =>
      _OwnerConsultationsScreenState();
}

class _OwnerConsultationsScreenState extends State<OwnerConsultationsScreen> {
  bool _noticeChecked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context
            .read<ConsultationProvider>()
            .loadOwner(context.read<AuthProvider>().user!.id);
        _checkNoticeArgument();
      }
    });
  }

  void _checkNoticeArgument() {
    if (_noticeChecked) return;
    _noticeChecked = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map && args['notice'] != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.access_time_filled, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  args['notice'].toString(),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFFE65100),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  bool _canEnterConsultation(Map<String, dynamic> c) {
    return DatabaseHelper.canEnterConsultation(c);
  }

  void _showNotYetTimeDialog(BuildContext context, Map<String, dynamic> c) {
    final time = c['schedule_time']?.toString() ?? '-';
    final date = _formatDate(c['schedule_date'] as String?, c['created_at'] as String?);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.access_time_rounded, color: Color(0xFFE65100), size: 26),
            SizedBox(width: 10),
            Text('Belum Waktunya',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Color(0xFF0F2646))),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF6F8FB),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE0E5EC)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c['doctor_name']?.toString() ?? 'Dokter',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Color(0xFF0F2646)),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.calendar_today,
                          size: 14, color: Color(0xFF7A93AA)),
                      const SizedBox(width: 6),
                      Text(date,
                          style: const TextStyle(
                              fontSize: 13, color: Color(0xFF555555))),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.schedule,
                          size: 14, color: Color(0xFF7A93AA)),
                      const SizedBox(width: 6),
                      Text(time,
                          style: const TextStyle(
                              fontSize: 13, color: Color(0xFF555555))),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Ruang konsultasi dan persiapan konsultasi baru dapat dibuka mulai 5 menit sebelum jadwal sesi dimulai.',
              style: TextStyle(
                  color: Color(0xFF555555), fontSize: 13, height: 1.4),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F2646),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child:
                const Text('Mengerti', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ConsultationProvider>();
    return OwnerScaffold(
        title: 'Konsultasi',
        index: 2,
        body: p.loading
            ? const Center(child: CircularProgressIndicator())
            : p.items.isEmpty
                ? const EmptyState(
                    title: 'Belum ada konsultasi',
                    message: 'Pilih dokter dan jadwal untuk memulai.',
                    icon: Icons.chat_bubble_outline)
                : ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: p.items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final c = p.items[i];
                      final rawStatus = c['status']?.toString().toLowerCase() ?? '';
                      final isExpiredUnpaid = DatabaseHelper.isUnpaidConsultationExpired(c);
                      final isExpiredPaid = DatabaseHelper.isPaidConsultationExpired(c);
                      final status = isExpiredUnpaid
                          ? 'cancelled'
                          : (rawStatus == 'refunded'
                              ? 'refunded'
                              : (isExpiredPaid ? 'finished' : rawStatus));
                      final canEnter = _canEnterConsultation(c);
                      final isUpcoming = status == 'scheduled' ||
                          status == 'accepted' ||
                          status == 'in_progress';
                      final time = c['schedule_time']?.toString() ?? '-';
                      final date = _formatDate(c['schedule_date'] as String?, c['created_at'] as String?);

                      return InfoCard(
                          onTap: (!canEnter && isUpcoming)
                              ? () => _showNotYetTimeDialog(context, c)
                              : null,
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Row(children: [
                              Expanded(
                                  child: Text('${c['doctor_name']}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 17))),
                              StatusChip(status)
                            ]),
                            const SizedBox(height: 8),
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              runSpacing: 4,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.pets, size: 13, color: Color(0xFF2196F3)),
                                    const SizedBox(width: 4),
                                    Text('${c['pet_name'] ?? 'Anabul'}',
                                        style: GoogleFonts.chewy(
                                            color: AppColors.text,
                                            fontSize: 13,
                                            letterSpacing: 0.5)),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.calendar_today, size: 12, color: AppColors.muted),
                                    const SizedBox(width: 4),
                                    Text(date,
                                        style: const TextStyle(
                                            color: AppColors.muted, fontSize: 12)),
                                  ],
                                ),
                                if (time != '-' && time.isNotEmpty)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.access_time, size: 12, color: AppColors.muted),
                                      const SizedBox(width: 4),
                                      Text(time.contains('WIB') ? time : '$time WIB',
                                          style: const TextStyle(
                                              color: AppColors.muted, fontSize: 12)),
                                    ],
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text('${c['complaint']}',
                                maxLines: 2, overflow: TextOverflow.ellipsis),
                            if (isExpiredUnpaid) ...[
                              Container(
                                margin: const EdgeInsets.only(top: 10),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF2F2),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFFFECACA)),
                                ),
                                child: const Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.timer_off_outlined,
                                        size: 18, color: Color(0xFFDC2626)),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Dibatalkan Otomatis',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                              color: Color(0xFFB91C1C),
                                            ),
                                          ),
                                          SizedBox(height: 2),
                                          Text(
                                            'Pembayaran belum diselesaikan hingga jam konsultasi selesai.',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFF7F1D1D),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            if (!canEnter && isUpcoming) ...[
                              Container(
                                margin: const EdgeInsets.only(top: 10),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF8E1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFFFFD54F)),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.access_time_filled,
                                        size: 18, color: Color(0xFFF57C00)),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Belum Waktunya Konsultasi',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                              color: Color(0xFFE65100),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Ruang konsultasi dapat diakses 5 menit sebelum jadwal (${c['schedule_time'] ?? '-'}).',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFF8D6E63),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            if (status == 'waiting_payment') ...[
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: () {
                                  Navigator.pushNamed(
                                      context, AppRoutes.payment,
                                      arguments: {
                                        'consultationId': c['id'],
                                        'doctor': {'name': c['doctor_name']},
                                        'method': c['method'] ?? 'Chat',
                                      });
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFE65100),
                                  minimumSize: const Size(double.infinity, 42),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  elevation: 0,
                                ),
                                child: const Text(
                                  'Bayar Sekarang',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                              _buildCancelButton(context, c),
                            ] else if (status == 'scheduled') ...[
                              Container(
                                margin: const EdgeInsets.only(top: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F8E9),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFDCEDC8)),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.shield_outlined, size: 14, color: Color(0xFF558B2F)),
                                    SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Refund 100% jika dibatalkan maks. 30 menit sebelum jadwal.',
                                        style: TextStyle(fontSize: 11, color: Color(0xFF33691E), fontWeight: FontWeight.w500),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (canEnter) ...[
                                Container(
                                  margin: const EdgeInsets.only(bottom: 8),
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
                                          'Segera bersiap-siap! Sesi konsultasi telah dibuka.',
                                          style: TextStyle(fontSize: 11, color: Color(0xFF9A3412), fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                ElevatedButton(
                                  onPressed: () {
                                    Navigator.pushNamed(
                                        context, AppRoutes.consultationPrep,
                                        arguments: c);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF4CAF50),
                                    minimumSize: const Size(double.infinity, 36),
                                  ),
                                  child: const Text('Persiapan Konsultasi & Masuk',
                                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                ),
                              ]
                              else
                                ElevatedButton.icon(
                                  onPressed: () =>
                                      _showNotYetTimeDialog(context, c),
                                  icon: const Icon(Icons.access_time,
                                      size: 16, color: Color(0xFFE65100)),
                                  label: const Text('Belum Waktunya',
                                      style: TextStyle(
                                          color: Color(0xFFE65100),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFFF3E0),
                                    elevation: 0,
                                    side: const BorderSide(
                                        color: Color(0xFFFFB74D)),
                                    minimumSize: const Size(double.infinity, 36),
                                  ),
                                ),
                              _buildCancelButton(context, c),
                            ] else if (status == 'in_progress' ||
                                status == 'accepted') ...[
                              const SizedBox(height: 12),
                              if (canEnter)
                                ElevatedButton(
                                  onPressed: () {
                                    Navigator.pushNamed(
                                        context, AppRoutes.consultationRoom,
                                        arguments: c);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2196F3),
                                    minimumSize: const Size(double.infinity, 36),
                                  ),
                                  child: const Text('Masuk Ruang Konsultasi',
                                      style: TextStyle(color: Colors.white)),
                                )
                              else
                                ElevatedButton.icon(
                                  onPressed: () =>
                                      _showNotYetTimeDialog(context, c),
                                  icon: const Icon(Icons.access_time,
                                      size: 16, color: Color(0xFFE65100)),
                                  label: const Text('Belum Waktunya',
                                      style: TextStyle(
                                          color: Color(0xFFE65100),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFFF3E0),
                                    elevation: 0,
                                    side: const BorderSide(
                                        color: Color(0xFFFFB74D)),
                                    minimumSize: const Size(double.infinity, 36),
                                  ),
                                ),
                            ] else if (status == 'finished') ...[
                              const SizedBox(height: 12),
                              Row(children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => Navigator.pushNamed(
                                        context, AppRoutes.consultationResult,
                                        arguments: c),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(
                                          color: Color(0xFF45A5C7)),
                                      minimumSize:
                                          const Size(double.infinity, 36),
                                    ),
                                    child: const Text('Hasil',
                                        style: TextStyle(
                                            color: Color(0xFF45A5C7))),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: () => Navigator.pushNamed(
                                        context, AppRoutes.monitoringLog,
                                        arguments: c),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF0F2646),
                                      minimumSize:
                                          const Size(double.infinity, 36),
                                    ),
                                    child: const Text('Monitoring',
                                        style: TextStyle(color: Colors.white)),
                                  ),
                                ),
                              ]),
                              if (c['review_id'] == null) ...[
                                const SizedBox(height: 8),
                                ElevatedButton(
                                  onPressed: () async {
                                    await Navigator.pushNamed(
                                        context, AppRoutes.reviewForm,
                                        arguments: c);
                                    if (context.mounted) {
                                      final userId = context.read<AuthProvider>().user?.id;
                                      if (userId != null) {
                                        context.read<ConsultationProvider>().loadOwner(userId);
                                      }
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.amber,
                                    minimumSize:
                                        const Size(double.infinity, 36),
                                  ),
                                  child: const Text('Beri Ulasan',
                                      style: TextStyle(color: Colors.white)),
                                )
                              ]
                            ] else if (status == 'refunded') ...[
                              Container(
                                margin: const EdgeInsets.only(top: 10),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF3E5F5),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: const Color(0xFFCE93D8)),
                                ),
                                child: const Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.monetization_on_outlined,
                                        size: 20, color: Color(0xFF7B1FA2)),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Pengembalian Dana 100% (Refund Otomatis)',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12.5,
                                              color: Color(0xFF6A1B9A),
                                            ),
                                          ),
                                          SizedBox(height: 2),
                                          Text(
                                            'Dokter tidak memulai konsultasi (tidak menjawab chat) hingga batas waktu jadwal selesai. Uang Anda dikembalikan 100%.',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: Color(0xFF4A148C),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pushNamed(
                                      context, AppRoutes.consultationRoom,
                                      arguments: c);
                                },
                                icon: const Icon(Icons.chat_bubble_outline,
                                    size: 16, color: Color(0xFF7B1FA2)),
                                label: const Text('Lihat Ruang Chat',
                                    style: TextStyle(
                                        color: Color(0xFF7B1FA2),
                                        fontWeight: FontWeight.bold)),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(
                                      color: Color(0xFFCE93D8)),
                                  minimumSize:
                                      const Size(double.infinity, 36),
                                ),
                              ),
                            ] else if (status == 'cancelled' ||
                                status == 'batal' ||
                                status == 'dibatalkan') ...[
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Konsultasi ini telah dibatalkan.'),
                                      backgroundColor: Colors.red,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.grey,
                                  foregroundColor: Colors.white,
                                  minimumSize:
                                      const Size(double.infinity, 36),
                                ),
                                child: const Text('Konsultasi Dibatalkan'),
                              ),
                            ]
                          ]));
                    }));
  }

  Widget _buildCancelButton(BuildContext context, Map<String, dynamic> c) {
    final id = c['id'] as int;
    final status = c['status']?.toString().toLowerCase() ?? '';
    final isPaid = status == 'scheduled' || status == 'accepted' || status == 'in_progress';

    return Padding(
      padding: const EdgeInsets.only(top: 8.0),
      child: OutlinedButton(
        onPressed: () {
          final refund = isPaid
              ? DatabaseHelper.checkRefundEligibility(c)
              : {
                  'isEligible': true,
                  'refundPercent': 100,
                  'title': 'Batalkan Konsultasi',
                  'message': 'Konsultasi ini belum dibayar. Jadwal akan dilepaskan kembali.',
                };

          final isEligible = refund['isEligible'] == true;
          final auth = context.read<AuthProvider>();
          final user = auth.user;
          final bankNameCtrl = TextEditingController(text: user?.bankName ?? '');
          final bankAccCtrl = TextEditingController(text: user?.bankAccount ?? '');
          final bankAccNameCtrl = TextEditingController(text: user?.bankAccountName ?? '');

          showDialog(
            context: context,
            builder: (ctx) => StatefulBuilder(
              builder: (ctx, setDialogState) => AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                title: Row(
                  children: [
                    Icon(
                      isPaid
                          ? (isEligible ? Icons.monetization_on_outlined : Icons.warning_amber_rounded)
                          : Icons.cancel_outlined,
                      color: isPaid ? (isEligible ? const Color(0xFF10B981) : Colors.red) : Colors.red,
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isPaid ? 'Batalkan & Refund' : 'Batalkan Konsultasi?',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                      ),
                    ),
                  ],
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Apakah Anda yakin ingin membatalkan jadwal konsultasi ini?',
                        style: TextStyle(fontSize: 13.5, color: Color(0xFF334155)),
                      ),
                      if (isPaid) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isEligible ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isEligible ? const Color(0xFFA7F3D0) : const Color(0xFFFECACA),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    isEligible ? Icons.check_circle : Icons.error,
                                    size: 16,
                                    color: isEligible ? const Color(0xFF059669) : const Color(0xFFDC2626),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    isEligible ? 'Refund 100% (Dana Kembali Penuh)' : 'Uang Tidak Kembali (0% Refund)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12.5,
                                      color: isEligible ? const Color(0xFF059669) : const Color(0xFFDC2626),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                refund['message'].toString(),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isEligible ? const Color(0xFF065F46) : const Color(0xFF991B1B),
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isEligible) ...[
                          const SizedBox(height: 12),
                          if (user != null && user.bankAccount.isNotEmpty) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDF4),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFF86EFAC)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(Icons.account_balance, size: 14, color: Color(0xFF16A34A)),
                                      SizedBox(width: 6),
                                      Text(
                                        'Rekening Tujuan Refund:',
                                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${user.bankName.isNotEmpty ? user.bankName : "Bank"} - ${user.bankAccount}',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                                  ),
                                  if (user.bankAccountName.isNotEmpty)
                                    Text(
                                      'a.n. ${user.bankAccountName}',
                                      style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
                                    ),
                                ],
                              ),
                            ),
                          ] else ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFFCBD5E1)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(Icons.account_balance_outlined, size: 14, color: Color(0xFF0284C7)),
                                      SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'Nomor Rekening Pemilik (Opsional):',
                                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Masukkan nomor rekening Anda untuk tujuan transfer pengembalian dana 100%:',
                                    style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        flex: 4,
                                        child: TextField(
                                          controller: bankNameCtrl,
                                          style: const TextStyle(fontSize: 12),
                                          decoration: InputDecoration(
                                            hintText: 'Bank (BCA/dll)',
                                            hintStyle: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                            isDense: true,
                                            filled: true,
                                            fillColor: Colors.white,
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        flex: 6,
                                        child: TextField(
                                          controller: bankAccCtrl,
                                          keyboardType: TextInputType.number,
                                          style: const TextStyle(fontSize: 12),
                                          decoration: InputDecoration(
                                            hintText: 'No. Rekening',
                                            hintStyle: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                            isDense: true,
                                            filled: true,
                                            fillColor: Colors.white,
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: bankAccNameCtrl,
                                    style: const TextStyle(fontSize: 12),
                                    decoration: InputDecoration(
                                      hintText: 'Atas Nama (sesuai rekening)',
                                      hintStyle: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                      isDense: true,
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                        const SizedBox(height: 12),
                        const Text(
                          'Ketentuan Refund: Pembatalan maksimal 30 menit sebelum jadwal sesi dikembalikan 100%. Kurang dari 30 menit, dana tidak dapat dikembalikan.',
                          style: TextStyle(fontSize: 11, color: Color(0xFF64748B), fontStyle: FontStyle.italic),
                        ),
                      ],
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Urungkan', style: TextStyle(color: Colors.grey)),
                  ),
                  ElevatedButton(
                    onPressed: () async {
                      if (isPaid && isEligible) {
                        final bName = bankNameCtrl.text.trim();
                        final bAcc = bankAccCtrl.text.trim();
                        final bAccName = bankAccNameCtrl.text.trim();
                        if (bAcc.isNotEmpty && (user == null || user.bankAccount != bAcc || user.bankName != bName)) {
                          await auth.updateBankAccount(
                            bankName: bName.isNotEmpty ? bName : 'Bank',
                            bankAccount: bAcc,
                            bankAccountName: bAccName.isNotEmpty ? bAccName : (user?.name ?? ''),
                          );
                        }
                      }
                      if (context.mounted) {
                        context.read<ConsultationProvider>().updateStatus(id, 'cancelled');
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isPaid
                                  ? (isEligible
                                      ? 'Konsultasi dibatalkan. Pengajuan refund 100% berhasil diproses.'
                                      : 'Konsultasi dibatalkan. Sesuai kebijakan, dana tidak dapat dikembalikan.')
                                  : 'Konsultasi berhasil dibatalkan.',
                            ),
                            backgroundColor: isPaid && isEligible ? const Color(0xFF059669) : Colors.red.shade700,
                          ),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Ya, Batalkan', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          );
        },
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.red,
          side: const BorderSide(color: Colors.red),
          minimumSize: const Size(double.infinity, 36),
        ),
        child: const Text('Batalkan Konsultasi'),
      ),
    );
  }
}

String _formatDate(String? raw, [String? fallbackCreatedAt]) {
  if (raw != null && raw.isNotEmpty) {
    try {
      final parts = raw.split(' ')[0].split('-');
      if (parts.length == 3 && parts[0].length == 4) {
        return '${parts[2]}-${parts[1]}-${parts[0]}';
      }
    } catch (_) {}
    return raw;
  }
  if (fallbackCreatedAt != null && fallbackCreatedAt.isNotEmpty) {
    try {
      final dt = DateTime.tryParse(fallbackCreatedAt);
      if (dt != null) {
        return '${dt.day.toString().padLeft(2, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.year}';
      }
    } catch (_) {}
  }
  return '-';
}
