import 'package:flutter/material.dart';

import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../app/routes.dart';
import '../../core/widgets/role_scaffolds.dart';
import '../../database/database_helper.dart';
import '../../utils/pdf_admin_report_generator.dart';

// ==== MOCKUP 07: DASHBOARD ADMIN ====
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  DateTime? _startDate;
  DateTime? _endDate;

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 11) {
      return 'Selamat pagi, Admin! 👋';
    } else if (hour < 15) {
      return 'Selamat siang, Admin! ☀️';
    } else if (hour < 18) {
      return 'Selamat sore, Admin! 🌤️';
    } else {
      return 'Selamat malam, Admin! 🌙';
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: '',
      index: 0,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // HEADER
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.menu, color: Color(0xFF0F2646)),
                    onPressed: () {},
                  ),
                  Row(
                    children: [
                      Stack(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.notifications_outlined,
                                color: Color(0xFF0F2646)),
                            onPressed: () => Navigator.pushNamed(
                                context, AppRoutes.adminNotifications),
                          ),
                          Positioned(
                            right: 12,
                            top: 12,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                  color: Colors.red, shape: BoxShape.circle),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 8),
                      const CircleAvatar(
                        radius: 18,
                        backgroundColor: Color(0xFFE6F0F9),
                        child: Icon(Icons.person, color: Colors.blue, size: 20),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // GREETING
              Text(_getGreeting(),
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF0F2646))),
              const SizedBox(height: 4),
              const Text('Berikut ringkasan aktivitas hari ini.',
                  style: TextStyle(color: Color(0xFF7A93AA))),
              const SizedBox(height: 24),

              // RINGKASAN HARI INI
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _startDate != null && _endDate != null
                        ? 'Ringkasan (${_startDate!.day}/${_startDate!.month} - ${_endDate!.day}/${_endDate!.month})'
                        : 'Ringkasan',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: Color(0xFF0F2646))),
                  IconButton(
                    onPressed: () async {
                      final DateTime? pickedStart = await showDatePicker(
                        context: context,
                        initialDate: _startDate ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030),
                        helpText: 'Pilih Tanggal Mulai',
                      );
                      
                      if (pickedStart != null) {
                        final DateTime? pickedEnd = await showDatePicker(
                          context: context,
                          initialDate: _endDate != null && _endDate!.isAfter(pickedStart) ? _endDate! : pickedStart,
                          firstDate: pickedStart,
                          lastDate: DateTime(2030),
                          helpText: 'Pilih Tanggal Akhir',
                        );
                        
                        if (pickedEnd != null) {
                          setState(() {
                            _startDate = pickedStart;
                            _endDate = pickedEnd;
                          });
                        }
                      }
                    },
                    icon: const Icon(Icons.date_range, color: Color(0xFF2196F3)),
                  )
                ],
              ),
              const SizedBox(height: 16),
              FutureBuilder<Map<String, int>>(
                future: DatabaseHelper.instance.getAdminDashboardSummary(
                  startDate: _startDate,
                  endDate: _endDate,
                ),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final stats = snapshot.data ?? {
                    'total_konsultasi': 0,
                    'konsultasi_hari_ini': 0,
                    'jumlah_pasien': 0,
                    'jumlah_dokter': 0,
                    'jumlah_pemilik': 0,
                    'total_pendapatan': 0,
                  };
                  return Column(
                    children: [
                      _buildAdaptiveChartSection(),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Total Pendapatan', style: TextStyle(color: Color(0xFF7A93AA), fontSize: 12)),
                              Text(
                                NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(stats['total_pendapatan'] ?? 0),
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.green,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.bar_chart, color: Colors.blue),
                                onPressed: () {
                                  _showChartDialog(context, stats, _startDate, _endDate);
                                },
                              ),
                              const SizedBox(width: 8),
                              TextButton.icon(
                                onPressed: () async {
                              await PdfAdminReportGenerator.generateAndShareReport(
                                stats: stats,
                                startDate: _startDate,
                                endDate: _endDate,
                              );
                            },
                            icon: const Icon(Icons.picture_as_pdf, color: Colors.red),
                            label: const Text('Ekspor Laporan (PDF)'),
                          ),
                          ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: _buildSummaryItem(
                              '${stats['total_konsultasi'] ?? stats['konsultasi_hari_ini'] ?? 0}',
                              'Konsultasi',
                              onTap: () {
                                Navigator.pushNamed(context, AppRoutes.adminConsultations, arguments: {
                                  'startDate': _startDate,
                                  'endDate': _endDate,
                                });
                              },
                            ),
                          ),
                          Expanded(
                            child: _buildSummaryItem(
                              '${stats['jumlah_pasien'] ?? 0}',
                              'Jumlah\nPasien',
                              onTap: () {
                                Navigator.pushNamed(context, AppRoutes.adminFilteredPatients, arguments: {
                                  'startDate': _startDate,
                                  'endDate': _endDate,
                                });
                              },
                            ),
                          ),
                          Expanded(
                            child: _buildSummaryItem(
                              '${stats['jumlah_dokter'] ?? 0}',
                              'Jumlah\nDokter',
                              onTap: () {
                                Navigator.pushNamed(context, AppRoutes.adminDoctors, arguments: {
                                  'startDate': _startDate,
                                  'endDate': _endDate,
                                });
                              },
                            ),
                          ),
                          Expanded(
                            child: _buildSummaryItem(
                              '${stats['jumlah_pemilik'] ?? 0}',
                              'Jumlah\nPemilik Hewan',
                              onTap: () {
                                Navigator.pushNamed(context, AppRoutes.adminUsers, arguments: {
                                  'initialIndex': 3,
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 32),

              // AKTIVITAS TERBARU
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Aktivitas Terbaru',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: Color(0xFF0F2646))),
                  TextButton(
                      onPressed: () => Navigator.pushNamed(context, AppRoutes.adminNotifications),
                      child: const Text('Lihat semua >',
                          style: TextStyle(
                              color: Color(0xFF2196F3),
                              fontWeight: FontWeight.bold))),
                ],
              ),
              const SizedBox(height: 16),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: DatabaseHelper.instance.getAdminRecentActivities(limit: 5),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }
                  final activities = snapshot.data ?? [];
                  if (activities.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: const Center(
                        child: Text(
                          'Belum ada aktivitas tercatat',
                          style: TextStyle(color: Color(0xFF7A93AA)),
                        ),
                      ),
                    );
                  }

                  return Column(
                    children: activities.map((act) => _buildActivityItem(context, act)).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showChartDialog(BuildContext context, Map<String, int> stats, DateTime? startDate, DateTime? endDate) {
    final String dateString = (startDate != null && endDate != null)
        ? '${DateFormat('dd MMM yyyy').format(startDate)} - ${DateFormat('dd MMM yyyy').format(endDate)}'
        : 'Hari ini (${DateFormat('dd MMM yyyy').format(DateTime.now())})';

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Grafik Status Konsultasi', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 4),
              Text('Periode: $dateString', style: const TextStyle(fontSize: 13, color: Colors.grey)),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            height: 250,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _buildMiniBarChart('Selesai', stats['status_finished'] ?? 0, stats['konsultasi_hari_ini'] ?? 1, Colors.green, maxHeight: 180, width: 35),
                _buildMiniBarChart('Batal', stats['status_cancelled'] ?? 0, stats['konsultasi_hari_ini'] ?? 1, Colors.red, maxHeight: 180, width: 35),
                _buildMiniBarChart('Jadwal', stats['status_scheduled'] ?? 0, stats['konsultasi_hari_ini'] ?? 1, Colors.orange, maxHeight: 180, width: 35),
                _buildMiniBarChart('Tunggu', stats['status_menunggu'] ?? 0, stats['konsultasi_hari_ini'] ?? 1, Colors.blue, maxHeight: 180, width: 35),
                _buildMiniBarChart('Blm. Lunas', stats['status_belum_lunas'] ?? 0, stats['konsultasi_hari_ini'] ?? 1, Colors.purple, maxHeight: 180, width: 35),
                if ((stats['status_progress'] ?? 0) > 0)
                  _buildMiniBarChart('Progress', stats['status_progress'] ?? 0, stats['konsultasi_hari_ini'] ?? 1, Colors.grey, maxHeight: 180, width: 35),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
          ],
        );
      }
    );
  }

  Widget _buildMiniBarChart(String label, int count, int total, Color color, {double maxHeight = 30.0, double width = 16.0}) {
    total = total == 0 ? 1 : total; // Mencegah division by zero
    double height = (count / total) * maxHeight;
    if (height < 4 && count > 0) height = 4; // Minimal height agar terlihat
    
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text('$count', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }

  Widget _buildSummaryItem(String value, String label, {VoidCallback? onTap}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        hoverColor: Colors.blue.withOpacity(0.05),
        highlightColor: Colors.blue.withOpacity(0.1),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
          child: Column(
            children: [
              Text(value,
                  style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF0F2646))),
              const SizedBox(height: 4),
              Text(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF7A93AA))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActivityItem(BuildContext context, Map<String, dynamic> act) {
    final type = act['activity_type']?.toString() ?? '';
    IconData icon;
    Color color;

    switch (type) {
      case 'consultation':
        icon = Icons.chat_bubble_outline_rounded;
        color = const Color(0xFF2196F3);
        break;
      case 'payment':
        icon = Icons.account_balance_wallet_outlined;
        color = const Color(0xFF10B981);
        break;
      case 'doctor_registration':
        icon = Icons.medical_services_outlined;
        color = const Color(0xFF8B5CF6);
        break;
      case 'user_registration':
        icon = Icons.person_add_outlined;
        color = const Color(0xFFF59E0B);
        break;
      default:
        icon = Icons.notifications_active_outlined;
        color = const Color(0xFF2196F3);
    }

    final title = act['title']?.toString() ?? 'Aktivitas';
    final subtitle = act['subtitle']?.toString() ?? '';
    final timeStr = formatActivityTime(act['created_at']);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => handleAdminActivityTap(
            context,
            act,
            onRefresh: () {
              if (mounted) setState(() {});
            },
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F2646),
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Color(0xFF7A93AA),
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.access_time_rounded, size: 12, color: Colors.grey.shade400),
                          const SizedBox(width: 4),
                          Text(
                            timeStr,
                            style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.chevron_right, color: Color(0xFF7A93AA), size: 20),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAdaptiveChartSection() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: DatabaseHelper.instance.getAdminChartData(
        startDate: _startDate,
        endDate: _endDate,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 280,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        
        if (snapshot.hasError) {
          return SizedBox(
            height: 280,
            child: Center(child: Text('Error: ${snapshot.error}')),
          );
        }

        final data = snapshot.data ?? [];
        double maxConsultations = 1;
        
        for (var row in data) {
          final c = (row['total_consultations'] as num?)?.toDouble() ?? 0;
          if (c > maxConsultations) maxConsultations = c;
        }

        final consultationBars = <BarChartGroupData>[];
        for (int i = 0; i < data.length; i++) {
          final consultations =
              (data[i]['total_consultations'] as num?)?.toDouble() ?? 0;
          consultationBars.add(BarChartGroupData(
            x: i,
            showingTooltipIndicators: [0],
            barRods: [
              BarChartRodData(
                toY: consultations == 0 ? 0.05 : consultations,
                gradient: const LinearGradient(
                  colors: [Color(0xFF2196F3), Color(0xFF64B5F6)],
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                ),
                width: 14,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(6)),
              ),
            ],
          ));
        }

        Widget bottomLabel(double value, TitleMeta meta) {
          final idx = value.toInt();
          if (idx < 0 || idx >= data.length) return const SizedBox.shrink();
          final parts = (data[idx]['date'] as String).split('-');
          if (parts.length != 3) return const SizedBox.shrink();
          if (data.length > 8 &&
              idx != 0 &&
              idx != data.length - 1 &&
              idx % (data.length ~/ 4) != 0) {
            return const SizedBox.shrink();
          }
          return SideTitleWidget(
            axisSide: meta.axisSide,
            space: 6,
            child: Text('${parts[2]}/${parts[1]}',
                style:
                    const TextStyle(fontSize: 10, color: Color(0xFF7A93AA))),
          );
        }

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE5E9F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Grafik Konsultasi',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F2646),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 190,
                child: data.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.bar_chart,
                                size: 48,
                                color: Colors.grey.shade300),
                            const SizedBox(height: 8),
                            const Text(
                              'Belum ada data pada periode ini',
                              style: TextStyle(
                                  color: Color(0xFF7A93AA), fontSize: 13),
                            ),
                          ],
                        ),
                      )
                    : BarChart(
                        BarChartData(
                          maxY: maxConsultations * 1.3,
                          barTouchData: BarTouchData(
                            enabled: false,
                            touchTooltipData: BarTouchTooltipData(
                              getTooltipColor: (_) => Colors.transparent,
                              tooltipPadding: EdgeInsets.zero,
                              tooltipMargin: 4,
                              getTooltipItem:
                                  (group, gi, rod, ri) {
                                final val = rod.toY < 0.1 ? 0 : rod.toY.toInt();
                                return BarTooltipItem(
                                '$val',
                                const TextStyle(
                                    color: Color(0xFF0F2646),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 10),
                              );
                            },
                            ),
                          ),
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: false,
                            horizontalInterval:
                                (maxConsultations / 4).ceilToDouble(),
                            getDrawingHorizontalLine: (v) => FlLine(
                              color: const Color(0xFFE5E9F0),
                              strokeWidth: 1,
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            rightTitles: const AxisTitles(
                                sideTitles:
                                    SideTitles(showTitles: false)),
                            topTitles: const AxisTitles(
                                sideTitles:
                                    SideTitles(showTitles: false)),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 28,
                                interval: 1,
                                getTitlesWidget: bottomLabel,
                              ),
                            ),
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 28,
                                interval:
                                    (maxConsultations / 4).ceilToDouble(),
                                getTitlesWidget: (v, meta) {
                                  // Show 0 label so baseline is clear
                                  if (v % 1 != 0 && v != 0) return const SizedBox.shrink(); 
                                  return SideTitleWidget(
                                    axisSide: meta.axisSide,
                                    space: 4,
                                    child: Text('${v.toInt()}',
                                        style: const TextStyle(
                                            fontSize: 9,
                                            color: Color(0xFF7A93AA))),
                                  );
                                },
                              ),
                            ),
                          ),
                          barGroups: consultationBars,
                        ),
                      ),
              ),
              Align(
                alignment: Alignment.center,
                child: TextButton(
                  onPressed: () =>
                      Navigator.pushNamed(context, AppRoutes.adminReports),
                  child: const Text(
                    'Lihat Detail Laporan',
                    style: TextStyle(
                      color: Color(0xFF2196F3),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ==== HELPER WAKTU AKTIVITAS ====
String formatActivityTime(dynamic rawDate) {
  if (rawDate == null) return '';
  DateTime? dt;
  if (rawDate is DateTime) {
    dt = rawDate;
  } else if (rawDate is String) {
    try {
      dt = DateTime.parse(rawDate);
    } catch (_) {
      return rawDate;
    }
  }
  if (dt == null) return '';

  final now = DateTime.now();
  final diff = now.difference(dt);
  if (diff.inMinutes < 1) {
    return 'Baru saja';
  } else if (diff.inMinutes < 60) {
    return '${diff.inMinutes} mnt lalu';
  } else if (diff.inHours < 24 && dt.day == now.day) {
    return 'Hari ini ${DateFormat('HH:mm').format(dt)}';
  } else if (diff.inDays == 1 || (diff.inHours < 48 && dt.day == now.day - 1)) {
    return 'Kemarin ${DateFormat('HH:mm').format(dt)}';
  } else {
    return DateFormat('dd MMM yyyy, HH:mm').format(dt);
  }
}

Future<void> handleAdminActivityTap(
  BuildContext context,
  Map<String, dynamic> act, {
  VoidCallback? onRefresh,
}) async {
  final type = act['activity_type']?.toString() ?? '';
  final role = act['user_role']?.toString() ?? act['method']?.toString().toLowerCase() ?? '';
  final isDoctorReg = type == 'doctor_registration' || role == 'doctor';

  if (isDoctorReg) {
    Map<String, dynamic>? doctorData;
    if (act['user_data'] is Map) {
      doctorData = Map<String, dynamic>.from(act['user_data'] as Map);
    } else {
      final refId = act['ref_id'];
      final allUsers = await DatabaseHelper.instance.getAllUsers();
      final match = allUsers.where((u) =>
          u['role'] == 'doctor' &&
          (u['doctor_id'] == refId || u['id'] == refId || u['user_id'] == refId));
      if (match.isNotEmpty) {
        doctorData = Map<String, dynamic>.from(match.first);
      }
    }

    if (doctorData != null && context.mounted) {
      await Navigator.pushNamed(
        context,
        AppRoutes.adminDoctorDetail,
        arguments: doctorData,
      );
      onRefresh?.call();
      return;
    }
  }

  final isAdminReg = role == 'admin';
  if (isAdminReg) {
    Map<String, dynamic>? adminData;
    if (act['user_data'] is Map) {
      adminData = Map<String, dynamic>.from(act['user_data'] as Map);
    } else {
      final refId = act['ref_id'];
      final allUsers = await DatabaseHelper.instance.getAllUsers();
      final match = allUsers.where((u) =>
          u['role'] == 'admin' &&
          (u['id'] == refId || u['user_id'] == refId));
      if (match.isNotEmpty) {
        adminData = Map<String, dynamic>.from(match.first);
      }
    }

    if (adminData != null && context.mounted) {
      await Navigator.pushNamed(
        context,
        AppRoutes.adminUserDetail,
        arguments: adminData,
      );
      onRefresh?.call();
      return;
    }
  }

  if (context.mounted) {
    showAdminActivityDetailModal(context, act);
  }
}

// ==== DETAIL AKTIVITAS MODAL BOTTOM SHEET ====
void showAdminActivityDetailModal(BuildContext context, Map<String, dynamic> act) {
  final type = act['activity_type']?.toString() ?? 'activity';
  IconData icon;
  Color themeColor;
  String typeLabel;

  switch (type) {
    case 'consultation':
      icon = Icons.chat_bubble_outline_rounded;
      themeColor = const Color(0xFF2196F3);
      typeLabel = 'Konsultasi';
      break;
    case 'payment':
      icon = Icons.account_balance_wallet_outlined;
      themeColor = const Color(0xFF10B981);
      typeLabel = 'Pembayaran';
      break;
    case 'doctor_registration':
      icon = Icons.medical_services_outlined;
      themeColor = const Color(0xFF8B5CF6);
      typeLabel = 'Registrasi Dokter';
      break;
    case 'user_registration':
      icon = Icons.person_add_outlined;
      themeColor = const Color(0xFFF59E0B);
      typeLabel = 'Registrasi Pengguna';
      break;
    default:
      icon = Icons.notifications_active_outlined;
      themeColor = const Color(0xFF2196F3);
      typeLabel = 'Aktivitas Sistem';
  }

  final String title = act['title']?.toString() ?? 'Detail Aktivitas';
  final String refId = act['ref_id']?.toString() ?? '-';
  final String status = act['status']?.toString().toLowerCase() ?? '';

  Color statusBg;
  Color statusFg;
  String statusText;

  switch (status) {
    case 'completed':
    case 'selesai':
      statusBg = const Color(0xFFECFDF5);
      statusFg = const Color(0xFF10B981);
      statusText = 'Selesai';
      break;
    case 'paid':
    case 'lunas':
      statusBg = const Color(0xFFECFDF5);
      statusFg = const Color(0xFF10B981);
      statusText = 'Lunas';
      break;
    case 'active':
    case 'berlangsung':
      statusBg = const Color(0xFFEFF6FF);
      statusFg = const Color(0xFF2196F3);
      statusText = 'Berlangsung';
      break;
    case 'pending':
    case 'menunggu':
      statusBg = const Color(0xFFFFFBEB);
      statusFg = const Color(0xFFF59E0B);
      statusText = 'Menunggu';
      break;
    case 'verified':
    case 'terverifikasi':
      statusBg = const Color(0xFFF0FDFA);
      statusFg = const Color(0xFF0D9488);
      statusText = 'Terverifikasi';
      break;
    case 'cancelled':
    case 'batal':
      statusBg = const Color(0xFFFEF2F2);
      statusFg = const Color(0xFFEF4444);
      statusText = 'Dibatalkan';
      break;
    default:
      statusBg = const Color(0xFFF1F5F9);
      statusFg = const Color(0xFF64748B);
      statusText = status.isNotEmpty ? status.toUpperCase() : 'Tercatat';
  }

  DateTime? parsedDate;
  if (act['created_at'] is DateTime) {
    parsedDate = act['created_at'];
  } else if (act['created_at'] is String) {
    try {
      parsedDate = DateTime.parse(act['created_at']);
    } catch (_) {}
  }
  final dateFormatted = parsedDate != null
      ? DateFormat('EEEE, dd MMMM yyyy - HH:mm', 'id_ID').format(parsedDate)
      : (act['created_at']?.toString() ?? '-');

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (modalContext) {
      return Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Header bar: Icon, Type Badge & Close button
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: themeColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(icon, color: themeColor, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: themeColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            typeLabel.toUpperCase(),
                            style: TextStyle(
                              color: themeColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F2646),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Color(0xFF7A93AA)),
                    onPressed: () => Navigator.pop(modalContext),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Status & Reference ID Bar
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ID Referensi',
                          style: TextStyle(fontSize: 11, color: Color(0xFF7A93AA)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          refId,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F2646),
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: statusFg.withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(color: statusFg, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            statusText,
                            style: TextStyle(
                              color: statusFg,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Detail List Container
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  children: [
                    _buildModalDetailRow(Icons.calendar_today_outlined, 'Waktu Transaksi', dateFormatted),
                    if (act['doctor_name'] != null) ...[
                      const Divider(height: 16),
                      _buildModalDetailRow(Icons.medical_services_outlined, 'Dokter', act['doctor_name']),
                    ],
                    if (act['owner_name'] != null) ...[
                      const Divider(height: 16),
                      _buildModalDetailRow(Icons.person_outline_rounded, 'Pemilik Anabul', act['owner_name']),
                    ],
                    if (act['pet_name'] != null) ...[
                      const Divider(height: 16),
                      _buildModalDetailRow(Icons.pets_outlined, 'Nama Anabul', act['pet_name']),
                    ],
                    if (act['amount'] != null) ...[
                      const Divider(height: 16),
                      _buildModalDetailRow(
                        Icons.payments_outlined,
                        'Biaya / Nominal',
                        NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(act['amount']),
                        valueColor: const Color(0xFF10B981),
                        isBold: true,
                      ),
                    ],
                    if (act['method'] != null) ...[
                      const Divider(height: 16),
                      _buildModalDetailRow(Icons.credit_card_outlined, 'Metode Pembayaran', act['method']),
                    ],
                    if (act['complaint'] != null && act['complaint'].toString().isNotEmpty) ...[
                      const Divider(height: 16),
                      _buildModalDetailRow(Icons.description_outlined, 'Keluhan / Catatan', act['complaint']),
                    ],
                    if (act['role'] != null) ...[
                      const Divider(height: 16),
                      _buildModalDetailRow(Icons.badge_outlined, 'Role Akun', act['role'].toString().toUpperCase()),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(modalContext),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      child: const Text('Tutup', style: TextStyle(color: Color(0xFF7A93AA))),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(modalContext);
                        if (type == 'consultation' || type == 'payment') {
                          Navigator.pushNamed(context, AppRoutes.adminConsultations);
                        } else {
                          Navigator.pushNamed(context, AppRoutes.adminUsers);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: themeColor,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      child: Text(
                        (type == 'consultation' || type == 'payment')
                            ? 'Manajemen Konsultasi'
                            : 'Manajemen Pengguna',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

Widget _buildModalDetailRow(
  IconData icon,
  String label,
  String value, {
  Color? valueColor,
  bool isBold = false,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: const Color(0xFF7A93AA)),
        const SizedBox(width: 10),
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF7A93AA)),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: valueColor ?? const Color(0xFF0F2646),
            ),
          ),
        ),
      ],
    ),
  );
}

// ==== MOCKUP 08: NOTIFIKASI & LOG AKTIVITAS ====
class AdminNotificationScreen extends StatefulWidget {
  const AdminNotificationScreen({super.key});

  @override
  State<AdminNotificationScreen> createState() => _AdminNotificationScreenState();
}

class _AdminNotificationScreenState extends State<AdminNotificationScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Color(0xFF0F2646), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Semua Aktivitas & Notifikasi',
            style: TextStyle(color: Color(0xFF0F2646), fontWeight: FontWeight.w800, fontSize: 18)),
        centerTitle: true,
      ),
      body: DefaultTabController(
        length: 4,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: const TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: Colors.white,
                unselectedLabelColor: Color(0xFF7A93AA),
                indicator: BoxDecoration(
                  color: Color(0xFF2196F3),
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelPadding: EdgeInsets.symmetric(horizontal: 20),
                tabs: [
                  Tab(text: 'Semua'),
                  Tab(text: 'Konsultasi'),
                  Tab(text: 'Pembayaran'),
                  Tab(text: 'Pengguna'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: DatabaseHelper.instance.getAdminRecentActivities(limit: 50),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final allActivities = snapshot.data ?? [];

                  final consultationActivities = allActivities
                      .where((a) => a['activity_type'] == 'consultation')
                      .toList();
                  final paymentActivities = allActivities
                      .where((a) => a['activity_type'] == 'payment')
                      .toList();
                  final userActivities = allActivities
                      .where((a) =>
                          a['activity_type'] == 'doctor_registration' ||
                          a['activity_type'] == 'user_registration')
                      .toList();

                  return TabBarView(
                    children: [
                      _buildActivityListView(context, allActivities, 'Belum ada aktivitas tercatat'),
                      _buildActivityListView(context, consultationActivities, 'Belum ada aktivitas konsultasi'),
                      _buildActivityListView(context, paymentActivities, 'Belum ada aktivitas pembayaran'),
                      _buildActivityListView(context, userActivities, 'Belum ada aktivitas registrasi pengguna'),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityListView(
    BuildContext context,
    List<Map<String, dynamic>> activities,
    String emptyMessage,
  ) {
    if (activities.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox_outlined, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(
              emptyMessage,
              style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 14),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      itemCount: activities.length,
      itemBuilder: (context, index) {
        final act = activities[index];
        final type = act['activity_type']?.toString() ?? '';
        IconData icon;
        Color color;

        switch (type) {
          case 'consultation':
            icon = Icons.chat_bubble_outline_rounded;
            color = const Color(0xFF2196F3);
            break;
          case 'payment':
            icon = Icons.account_balance_wallet_outlined;
            color = const Color(0xFF10B981);
            break;
          case 'doctor_registration':
            icon = Icons.medical_services_outlined;
            color = const Color(0xFF8B5CF6);
            break;
          case 'user_registration':
            icon = Icons.person_add_outlined;
            color = const Color(0xFFF59E0B);
            break;
          default:
            icon = Icons.notifications_active_outlined;
            color = const Color(0xFF2196F3);
        }

        final title = act['title']?.toString() ?? 'Aktivitas';
        final subtitle = act['subtitle']?.toString() ?? '';
        final timeStr = formatActivityTime(act['created_at']);

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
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
              borderRadius: BorderRadius.circular(16),
              onTap: () => handleAdminActivityTap(
                context,
                act,
                onRefresh: () {
                  if (mounted) setState(() {});
                },
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: color, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F2646),
                              fontSize: 14,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              color: Color(0xFF7A93AA),
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(Icons.access_time_rounded, size: 12, color: Colors.grey.shade400),
                              const SizedBox(width: 4),
                              Text(
                                timeStr,
                                style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.chevron_right, color: Color(0xFF7A93AA), size: 20),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
