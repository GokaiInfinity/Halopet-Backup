import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/routes.dart';
import '../../core/widgets/role_scaffolds.dart';
import '../../providers/auth_provider.dart';
import 'package:halopet_mobile/features/admin/admin_detailed_report_screen.dart';
import 'package:halopet_mobile/database/database_helper.dart';
import '../../services/email_service.dart';

// ==== MOCKUP 17: TRANSAKSI & PEMBAYARAN ====
class AdminTransactionScreen extends StatelessWidget {
  const AdminTransactionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: 'Transaksi & Pembayaran',
      index: 4, // Bottom Nav Index 4 (Laporan/Keuangan)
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
                        hintText: 'Cari transaksi...',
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
              length: 4,
              child: Expanded(
                child: Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      decoration: BoxDecoration(
                          color: const Color(0xFFF0F5FA),
                          borderRadius: BorderRadius.circular(24)),
                      child: TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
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
                          Tab(text: 'Menunggu'),
                          Tab(text: 'Selesai'),
                          Tab(text: 'Dibatalkan'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Expanded(
                      child: FutureBuilder<List<Map<String, dynamic>>>(
                        future: DatabaseHelper.instance.getAdminTransactions(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator());
                          }
                          final tx = snapshot.data ?? [];
                          if (tx.isEmpty) return const Center(child: Text("Belum ada transaksi"));
                          return ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            itemCount: tx.length,
                            itemBuilder: (context, index) {
                              final item = tx[index];
                              Color sColor = Colors.green;
                              String sts = item['status'] ?? '';
                              if (sts == 'waiting' || sts == 'menunggu' || sts == 'scheduled') sColor = Colors.orange;
                              if (sts == 'cancelled' || sts == 'dibatalkan') sColor = Colors.red;
                              
                              return _buildTransactionItem(
                                'INV-${item['id']}',
                                '${item['pet_name']}',
                                '-', // Amount from medical_records or orders if available
                                '${item['created_at']}',
                                sts,
                                sColor
                              );
                            },
                          );
                        }
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionItem(String inv, String pet, String amount,
      String date, String status, Color statusColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(inv,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: Color(0xFF0F2646))),
              Text(status,
                  style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12)),
            ],
          ),
          const SizedBox(height: 4),
          Text(pet,
              style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 13)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(amount,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      color: Color(0xFF0F2646))),
              Text(date,
                  style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

// ==== MOCKUP 18: LAPORAN & STATISTIK ====
class AdminReportScreen extends StatefulWidget {
  const AdminReportScreen({super.key});

  @override
  State<AdminReportScreen> createState() => _AdminReportScreenState();
}

class _AdminReportScreenState extends State<AdminReportScreen> {
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, 1);
    _endDate = DateTime(now.year, now.month + 1, 0); // last day of month
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: 'Laporan & Statistik',
      index: 4, // Bottom Nav Index 4
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // DATE PICKER REMOVED (Replaced by Calendar Icon below)

              // RINGKASAN
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Ringkasan',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: Color(0xFF0F2646))),
                  TextButton.icon(
                    onPressed: () =>
                        Navigator.pushNamed(context, AppRoutes.adminTransactions),
                    icon: const Icon(Icons.receipt_long_outlined,
                        size: 18, color: Color(0xFF2196F3)),
                    label: const Text(
                      'Transaksi & Pembayaran >',
                      style: TextStyle(
                        color: Color(0xFF2196F3),
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FutureBuilder<Map<String, dynamic>>(
                future: DatabaseHelper.instance.getAdminReportStats(
                  startDate: _startDate,
                  endDate: _endDate,
                ),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final stats = snapshot.data ?? {
                    'total_konsultasi': 0,
                    'total_pasien': 0,
                    'pendapatan': 0,
                    'transaksi': 0,
                  };
                  
                  return GridView(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 16,
                      mainAxisExtent: 110, // Fixed height for cards
                    ),
                    children: [
                      _buildStatCard(
                        'Total Konsultasi',
                        '${stats['total_konsultasi']}',
                        '+0%',
                        Colors.green,
                        onTap: () => Navigator.pushNamed(
                          context,
                          AppRoutes.adminConsultations,
                          arguments: {
                            'startDate': _startDate,
                            'endDate': _endDate,
                          },
                        ),
                      ),
                      _buildStatCard(
                        'Total Pasien',
                        '${stats['total_pasien']}',
                        '+0%',
                        Colors.green,
                        onTap: () => Navigator.pushNamed(
                          context,
                          AppRoutes.adminFilteredPatients,
                          arguments: {
                            'startDate': _startDate,
                            'endDate': _endDate,
                          },
                        ),
                      ),
                      _buildStatCard(
                        'Pendapatan',
                        'Rp ${stats['pendapatan']}',
                        '+0%',
                        Colors.green,
                        onTap: () => Navigator.pushNamed(
                            context, AppRoutes.adminTransactions),
                      ),
                      _buildStatCard(
                        'Transaksi',
                        '${stats['transaksi']}',
                        '+0%',
                        Colors.green,
                        onTap: () => Navigator.pushNamed(
                            context, AppRoutes.adminTransactions),
                      ),
                    ],
                  );
                }
              ),
              const SizedBox(height: 32),

              _buildRevenueChartSection(),
              const SizedBox(height: 32),

              Center(
                child: TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AdminDetailedReportScreen(),
                      ),
                    );
                  },
                  child: const Text('Lihat Detail Laporan',
                      style: TextStyle(
                          color: Color(0xFF2B8CB5),
                          fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, String percent,
      Color percentColor, {VoidCallback? onTap}) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            color: Color(0xFF7A93AA), fontSize: 12)),
                  ),
                  if (onTap != null)
                    const Icon(Icons.chevron_right,
                        size: 16, color: Color(0xFF7A93AA)),
                ],
              ),
              const SizedBox(height: 8),
              Text(value,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      color: Color(0xFF0F2646))),
              const SizedBox(height: 4),
              Text(percent,
                  style: TextStyle(
                      color: percentColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }

Widget _buildRevenueChartSection() {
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

        final data = snapshot.data ?? [];
        double maxRevenue = 1;
        double totalRevenue = 0;

        for (var row in data) {
          final r = (row['total_revenue'] as num?)?.toDouble() ?? 0;
          if (r > maxRevenue) maxRevenue = r;
          totalRevenue += r;
        }

        final revenueBars = <BarChartGroupData>[];
        for (int i = 0; i < data.length; i++) {
          final revenue = (data[i]['total_revenue'] as num?)?.toDouble() ?? 0;
          revenueBars.add(BarChartGroupData(
            x: i,
            showingTooltipIndicators: [0],
            barRods: [
              BarChartRodData(
                toY: revenue == 0 ? (maxRevenue * 0.02) : revenue,
                gradient: const LinearGradient(
                  colors: [Color(0xFF4CAF50), Color(0xFF81C784)],
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                ),
                width: 14,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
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

        Widget leftRevenueLabel(double value, TitleMeta meta) {
          final label = value == 0 
              ? '0'
              : value >= 1000000
              ? '${(value / 1000000).toStringAsFixed(1)}jt'
              : '${(value / 1000).toStringAsFixed(0)}k';
          return SideTitleWidget(
            axisSide: meta.axisSide,
            space: 4,
            child: Text(label,
                style:
                    const TextStyle(fontSize: 9, color: Color(0xFF7A93AA))),
          );
        }

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _startDate != null && _endDate != null
                        ? 'Grafik Pendapatan (${_startDate!.day}/${_startDate!.month} - ${_endDate!.day}/${_endDate!.month})'
                        : 'Grafik Pendapatan',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F2646),
                    ),
                  ),
                  Row(
                    children: [
                      if (totalRevenue > 0)
                        Text(
                          'Total: ${NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(totalRevenue)}',
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF7A93AA)),
                        ),
                      const SizedBox(width: 8),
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
                        icon: const Icon(Icons.calendar_today, color: Colors.blue, size: 20),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 190,
                child: data.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.show_chart,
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
                          maxY: maxRevenue * 1.3,
                          barTouchData: BarTouchData(
                            enabled: false,
                            touchTooltipData: BarTouchTooltipData(
                              getTooltipColor: (_) => Colors.transparent,
                              tooltipPadding: EdgeInsets.zero,
                              tooltipMargin: 4,
                              getTooltipItem: (group, gi, rod, ri) {
                                final val = rod.toY < (maxRevenue * 0.05) ? 0 : rod.toY;
                                final label = val >= 1000000 
                                    ? '${(val / 1000000).toStringAsFixed(1)}jt'
                                    : val >= 1000 
                                        ? '${(val / 1000).toStringAsFixed(0)}k' 
                                        : val.toInt().toString();
                                return BarTooltipItem(
                                  label,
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
                            horizontalInterval: maxRevenue / 4,
                            getDrawingHorizontalLine: (v) => FlLine(
                              color: const Color(0xFFE5E9F0),
                              strokeWidth: 1,
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                            topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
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
                                reservedSize: 44,
                                interval: maxRevenue / 4,
                                getTitlesWidget: leftRevenueLabel,
                              ),
                            ),
                          ), // closes FlTitlesData
                          barGroups: revenueBars,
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


// ==== MOCKUP 19: PENGATURAN SISTEM ====
class AdminSettingsScreen extends StatelessWidget {
  const AdminSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: 'Pengaturan Sistem',
      index: 5, // Bottom Nav Index 5 (Akun)
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            _buildSettingItem(Icons.support_agent, 'Tiket Bantuan',
                'Kelola tiket pengaduan pengguna',
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.adminTickets)),
            _buildSettingItem(Icons.person_outline, 'Profil Admin',
                'Kelola informasi akun admin'),
            _buildSettingItem(Icons.notifications_none, 'Pengaturan Notifikasi',
                'Pengaturan notifikasi sistem',
                onTap: () => Navigator.pushNamed(context, AppRoutes.adminNotificationSettings)),
            _buildSettingItem(
                Icons.api, 'Integrasi', 'API & integrasi pihak ketiga',
                onTap: () => Navigator.pushNamed(context, AppRoutes.adminIntegration)),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await context.read<AuthProvider>().logout();
                  if (context.mounted) {
                    Navigator.pushNamedAndRemoveUntil(
                        context, AppRoutes.login, (route) => false);
                  }
                },
                icon: const Icon(Icons.logout),
                label: const Text('Keluar'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingItem(IconData icon, String title, String subtitle,
      {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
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
            Icon(icon, color: const Color(0xFF0F2646)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F2646))),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: const TextStyle(
                          color: Color(0xFF7A93AA), fontSize: 12)),
                ],
              ),
            ),
            if (onTap != null)
              const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}

// ==== MOCKUP: PENGATURAN INTEGRASI ====
class AdminIntegrationScreen extends StatefulWidget {
  const AdminIntegrationScreen({super.key});

  @override
  State<AdminIntegrationScreen> createState() => _AdminIntegrationScreenState();
}

class _AdminIntegrationScreenState extends State<AdminIntegrationScreen> {
  final TextEditingController _smtpUserCtrl = TextEditingController();
  final TextEditingController _smtpPassCtrl = TextEditingController();
  bool _obscurePass = true;
  bool _loadingSmtp = true;

  @override
  void initState() {
    super.initState();
    _loadSmtp();
  }

  Future<void> _loadSmtp() async {
    final cfg = await EmailService.getSmtpConfig();
    if (mounted) {
      setState(() {
        _smtpUserCtrl.text = cfg['user'] ?? '';
        _smtpPassCtrl.text = cfg['pass'] ?? '';
        _loadingSmtp = false;
      });
    }
  }

  @override
  void dispose() {
    _smtpUserCtrl.dispose();
    _smtpPassCtrl.dispose();
    super.dispose();
  }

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
        title: const Text('Integrasi', style: TextStyle(color: Color(0xFF0F2646), fontWeight: FontWeight.w800)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Notifikasi Email (SMTP Gmail)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF0F2646))),
            const SizedBox(height: 8),
            const Text(
              'Konfigurasi akun Gmail & 16-digit App Password Google untuk pengiriman otomatis email penerimaan dan penolakan registrasi dokter/admin.',
              style: TextStyle(color: Color(0xFF7A93AA), fontSize: 13),
            ),
            const SizedBox(height: 16),
            if (_loadingSmtp)
              const Center(child: CircularProgressIndicator())
            else ...[
              const Text('Email Gmail Pengirim', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 8),
              TextField(
                controller: _smtpUserCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: 'contoh: halopet.id@gmail.com',
                  prefixIcon: const Icon(Icons.email_outlined, color: Color(0xFF45A5C7)),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                ),
              ),
              const SizedBox(height: 16),
              const Text('App Password Gmail (16 Digit)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 8),
              TextField(
                controller: _smtpPassCtrl,
                obscureText: _obscurePass,
                decoration: InputDecoration(
                  hintText: '16 digit sandi aplikasi Google',
                  prefixIcon: const Icon(Icons.key_outlined, color: Color(0xFF45A5C7)),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePass ? Icons.visibility_off : Icons.visibility, color: Colors.grey, size: 20),
                    onPressed: () => setState(() => _obscurePass = !_obscurePass),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    await EmailService.saveSmtpConfig(
                      user: _smtpUserCtrl.text.trim(),
                      pass: _smtpPassCtrl.text.trim(),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Konfigurasi SMTP Gmail berhasil disimpan!'),
                          backgroundColor: Color(0xFF2E7D32),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.save_outlined, color: Colors.white, size: 18),
                  label: const Text('Simpan Konfigurasi Email SMTP', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF45A5C7),
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                ),
              ),
            ],
            const Divider(height: 48),
            const Text('Payment Gateway', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF0F2646))),
            const SizedBox(height: 8),
            const Text('Kelola integrasi dengan pihak ketiga untuk sistem pembayaran (Midtrans).', style: TextStyle(color: Color(0xFF7A93AA))),
            const SizedBox(height: 24),
            
            _buildKeyField('Merchant ID', 'M484636348'),
            const SizedBox(height: 16),
            _buildKeyField('Client Key', 'Mid-client-Jx_1dcTV51vSN9Ae'),
            const SizedBox(height: 16),
            _buildKeyField('Server Key', 'Mid-server-0Fe0042EwKPiqeau9Q1a7YjV', isObscured: true),
            
            const SizedBox(height: 32),
            const Text('Setting URL endpoints', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F2646))),
            const SizedBox(height: 16),
            _buildUrlField('Payment Notification URL', 'http://10.0.2.2:3000/api/payment/webhook'),
            const SizedBox(height: 16),
            _buildUrlField('Finish Redirect URL', 'halopet://payment-success'),
          ],
        ),
      ),
    );
  }

  Widget _buildKeyField(String label, String value, {bool isObscured = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        const SizedBox(height: 8),
        TextField(
          controller: TextEditingController(text: value),
          readOnly: true,
          obscureText: isObscured,
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.grey.shade50,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
            suffixIcon: IconButton(
              icon: const Icon(Icons.copy, color: Colors.grey, size: 20),
              onPressed: () {},
            )
          ),
        ),
      ],
    );
  }
  
  Widget _buildUrlField(String label, String url) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300)
          ),
          child: Row(
            children: [
              const Icon(Icons.link, color: Colors.grey, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(url, style: const TextStyle(color: Colors.black87))),
            ],
          ),
        )
      ],
    );
  }
}

// ==== MOCKUP 20: PENGGUNA & AKSES ====
class AdminUserAccessScreen extends StatefulWidget {
  const AdminUserAccessScreen({super.key});

  @override
  State<AdminUserAccessScreen> createState() => _AdminUserAccessScreenState();
}

class _AdminUserAccessScreenState extends State<AdminUserAccessScreen> {
  Key _refreshKey = UniqueKey();

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final initialIndex = args?['initialIndex'] as int? ?? 0;

    return AdminScaffold(
      title: 'Pengguna & Akses',
      index: 1, // Bottom Nav Index 1 (Pengguna)
      body: SafeArea(
        child: Column(
          children: [
            // TABS
            DefaultTabController(
              initialIndex: initialIndex,
              length: 4,
              child: Expanded(
                child: Column(
                  children: [
                    Container(
                      margin:
                          const EdgeInsets.only(top: 24, left: 24, right: 24),
                      decoration: BoxDecoration(
                          color: const Color(0xFFF0F5FA),
                          borderRadius: BorderRadius.circular(24)),
                      child: TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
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
                          Tab(text: 'Admin'),
                          Tab(text: 'Dokter'),
                          Tab(text: 'Pemilik Hewan'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Expanded(
                      child: FutureBuilder<List<Map<String, dynamic>>>(
                        key: _refreshKey,
                        future: DatabaseHelper.instance.getAllUsers(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator());
                          }
                          final users = snapshot.data ?? [];
                          if (users.isEmpty) return const Center(child: Text("Belum ada data pengguna"));
                          
                          return TabBarView(
                            children: [
                              _buildUserList(users),
                              _buildUserList(users.where((u) => u['role'] == 'admin').toList()),
                              _buildDoctorSection(users.where((u) => u['role'] == 'doctor').toList()),
                              _buildUserList(users.where((u) => u['role'] == 'owner').toList()),
                            ],
                          );
                        }
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDoctorSection(List<Map<String, dynamic>> doctors) {
    return Column(
      children: [
        Expanded(
          child: doctors.isEmpty
              ? const Center(child: Text("Belum ada dokter terdaftar"))
              : _buildUserList(doctors),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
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
    );
  }

  Widget _buildUserList(List<Map<String, dynamic>> users) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: users.length,
      itemBuilder: (context, index) {
        final user = users[index];
        final isDoctor = user['role'] == 'doctor';
        final isAdmin = user['role'] == 'admin';
        final bool isActive;
        if (isDoctor) {
          final verifiedVal = user['verified'] ?? user['doctor_verified'];
          isActive = (verifiedVal == 1 || verifiedVal == true);
        } else if (isAdmin) {
          final verifiedVal = user['user_verified'] ?? user['verified'];
          isActive = (verifiedVal == null ? true : (verifiedVal == 1 || verifiedVal == true));
        } else {
          final activeVal = user['isActive'];
          isActive = (activeVal == null ? true : (activeVal == 1 || activeVal == true));
        }

        return _buildUserItem(user, isActive, isDoctor, isAdmin);
      },
    );
  }

  Future<void> _confirmDeleteAccount(Map<String, dynamic> user, bool isDoctor, bool isAdmin) async {
    final name = user['name']?.toString() ?? 'Pengguna';
    final email = user['email']?.toString() ?? '-';
    final roleLabel = isDoctor ? 'Dokter' : (isAdmin ? 'Admin' : 'Pengguna');

    if (email.trim().toLowerCase() == 'admin@halopet.com') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Akun Owner / Super Admin utama (admin@halopet.com) tidak dapat dihapus.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.delete_forever_outlined, color: Colors.red),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Hapus Akun $roleLabel?',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFF0F2646)),
              ),
            ),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus akun ${roleLabel.toLowerCase()} "$name" ($email) secara permanen dari sistem & database?\n\nTindakan ini tidak dapat dibatalkan.',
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
      final rawId = user['id'];
      final userId = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '') ?? 0;
      final rawDocId = user['doctor_id'];
      final docId = rawDocId is int ? rawDocId : int.tryParse(rawDocId?.toString() ?? '');

      if (isDoctor) {
        await DatabaseHelper.instance.deleteDoctorRegistration(docId ?? userId);
      } else {
        await DatabaseHelper.instance.deleteUserRegistration(userId);
      }

      if (mounted) {
        setState(() {
          _refreshKey = UniqueKey();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Akun ${roleLabel.toLowerCase()} "$name" berhasil dihapus secara permanen.'),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus akun: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _buildUserItem(Map<String, dynamic> user, bool isActive, bool isDoctor, bool isAdmin) {
    final currentUserId = context.watch<AuthProvider>().user?.id;
    final rawId = user['id'];
    final targetUserId = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
    final isSelf = currentUserId != null && targetUserId != null && currentUserId == targetUserId;

    final rawName = user['name']?.toString() ?? 'Unknown';
    final name = rawName.startsWith('drh.') ? 'Drh.${rawName.substring(4)}' : rawName;
    final email = user['email']?.toString() ?? '';
    final isTargetOwner = email.trim().toLowerCase() == 'admin@halopet.com';
    final role = isTargetOwner ? 'Owner (Super Admin)' : (user['role']?.toString() ?? 'owner');
    final specialist = user['specialist']?.toString();
    final department = user['department']?.toString();
    final rawVerif = isDoctor
        ? (user['verified'] ?? user['doctor_verified'])
        : (user['user_verified'] ?? user['verified']);
    final isRejected = (isDoctor || isAdmin) && (rawVerif == -1 || rawVerif == '-1');
    final canDelete = !isSelf && !isTargetOwner;

    return GestureDetector(
      onTap: () async {
        if (isDoctor) {
          final res = await Navigator.pushNamed(
            context,
            AppRoutes.adminDoctorDetail,
            arguments: user,
          );
          if (res == true && mounted) {
            setState(() {
              _refreshKey = UniqueKey();
            });
          }
        } else if (isAdmin) {
          final res = await Navigator.pushNamed(
            context,
            AppRoutes.adminUserDetail,
            arguments: user,
          );
          if (res == true && mounted) {
            setState(() {
              _refreshKey = UniqueKey();
            });
          }
        } else {
          final res = await Navigator.pushNamed(
            context,
            AppRoutes.adminOwnerDetail,
            arguments: user,
          );
          if (res == true && mounted) {
            setState(() {
              _refreshKey = UniqueKey();
            });
          }
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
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
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: isDoctor 
                  ? const Color(0xFFE6F4F8) 
                  : (isAdmin ? const Color(0xFFE8F4FD) : const Color(0xFFE6F0F9)),
              child: Icon(
                isDoctor 
                    ? Icons.medical_services_outlined 
                    : (isAdmin ? Icons.admin_panel_settings_outlined : Icons.person),
                color: isDoctor 
                    ? const Color(0xFF45A5C7) 
                    : (isAdmin ? const Color(0xFF0F2646) : Colors.blue),
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F2646),
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    email,
                    style: const TextStyle(color: Color(0xFF7A93AA), fontSize: 12),
                  ),
                  if (isDoctor && specialist != null && specialist.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Spesialis: $specialist',
                      style: const TextStyle(
                        color: Color(0xFF45A5C7),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ] else if (isAdmin && department != null && department.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Divisi: $department',
                      style: const TextStyle(
                        color: Color(0xFF0F2646),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  role,
                  style: const TextStyle(
                    color: Color(0xFF0F2646),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: isActive
                        ? Colors.green.shade50
                        : (isRejected
                            ? Colors.red.shade50
                            : ((isDoctor || isAdmin) ? Colors.amber.shade50 : Colors.red.shade50)),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isActive
                          ? Colors.green.shade200
                          : (isRejected
                              ? Colors.red.shade200
                              : ((isDoctor || isAdmin) ? Colors.amber.shade300 : Colors.red.shade200)),
                    ),
                  ),
                  child: Text(
                    isActive
                        ? 'Aktif'
                        : (isRejected
                            ? 'Non-Aktif'
                            : ((isDoctor || isAdmin) ? 'Non-Aktif (Belum Terverifikasi)' : 'Non-Aktif')),
                    style: TextStyle(
                      color: isActive
                          ? Colors.green.shade800
                          : (isRejected
                              ? Colors.red.shade800
                              : ((isDoctor || isAdmin) ? Colors.orange.shade900 : Colors.red)),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            if (canDelete) ...[
              const SizedBox(width: 6),
              IconButton(
                onPressed: () => _confirmDeleteAccount(user, isDoctor, isAdmin),
                tooltip: isDoctor ? 'Hapus Akun Dokter' : (isAdmin ? 'Hapus Akun Admin' : 'Hapus Akun Pengguna'),
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(6),
                icon: Icon(Icons.delete_outline_rounded, size: 20, color: Colors.red.shade600),
              ),
            ],
            const SizedBox(width: 4),
            const Icon(Icons.arrow_forward_ios, size: 14, color: Color(0xFFB0C4D9)),
          ],
        ),
      ),
    );
  }
}
