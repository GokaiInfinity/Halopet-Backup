import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../database/database_helper.dart';
import '../../../providers/auth_provider.dart';

class UserActivityLogScreen extends StatefulWidget {
  const UserActivityLogScreen({super.key});

  @override
  State<UserActivityLogScreen> createState() => _UserActivityLogScreenState();
}

class _UserActivityLogScreenState extends State<UserActivityLogScreen> {
  String _selectedCategory = 'semua';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  Key _refreshKey = UniqueKey();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _formatTimestamp(String rawDate) {
    if (rawDate.trim().isEmpty) return 'Tercatat di sistem';
    try {
      final dt = DateTime.parse(rawDate);
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 1) {
        return 'Baru saja';
      } else if (diff.inMinutes < 60) {
        return '${diff.inMinutes} menit lalu';
      } else if (diff.inHours < 24 && dt.day == now.day && dt.month == now.month && dt.year == now.year) {
        return 'Hari ini, ${DateFormat('HH:mm').format(dt)}';
      } else if (diff.inHours < 48 && dt.day == now.subtract(const Duration(days: 1)).day) {
        return 'Kemarin, ${DateFormat('HH:mm').format(dt)}';
      }
      return DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(dt);
    } catch (_) {
      return rawDate;
    }
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'profil':
        return Icons.person_outline_rounded;
      case 'hewan':
        return Icons.pets_rounded;
      case 'kesehatan':
        return Icons.medical_information_outlined;
      case 'konsultasi':
        return Icons.chat_bubble_outline_rounded;
      default:
        return Icons.history_edu_outlined;
    }
  }

  String _getCategoryLabel(String category) {
    switch (category) {
      case 'profil':
        return 'Profil & Akun';
      case 'hewan':
        return 'Data Anabul';
      case 'kesehatan':
        return 'Kesehatan & Vaksin';
      case 'konsultasi':
        return 'Konsultasi';
      default:
        return 'Sistem';
    }
  }

  Color _getActionColor(String actionType) {
    switch (actionType) {
      case 'create':
        return const Color(0xFF10B981);
      case 'delete':
        return const Color(0xFFEF4444);
      case 'update':
      default:
        return const Color(0xFF2196F3);
    }
  }

  String _getActionLabel(String actionType) {
    switch (actionType) {
      case 'create':
        return 'Ditambahkan';
      case 'delete':
        return 'Dihapus';
      case 'update':
      default:
        return 'Diperbarui';
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Color(0xFF0F2646), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Log Riwayat Perubahan Data',
          style: TextStyle(
            color: Color(0xFF0F2646),
            fontWeight: FontWeight.w800,
            fontSize: 17,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Muat Ulang',
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF45A5C7)),
            onPressed: () {
              setState(() {
                _refreshKey = UniqueKey();
              });
            },
          ),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<List<Map<String, dynamic>>>(
          key: _refreshKey,
          future: DatabaseHelper.instance.getUserActivityLogs(user.id),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final allLogs = snapshot.data ?? [];
            final filteredLogs = allLogs.where((log) {
              final cat = log['category']?.toString() ?? '';
              final matchesCat =
                  _selectedCategory == 'semua' || cat == _selectedCategory;
              if (!matchesCat) return false;

              if (_searchQuery.trim().isEmpty) return true;
              final q = _searchQuery.toLowerCase();
              final title = (log['title']?.toString() ?? '').toLowerCase();
              final desc = (log['description']?.toString() ?? '').toLowerCase();
              final changes =
                  (log['changes'] as List?)?.cast<Map<String, String>>() ?? [];
              final matchesChanges = changes.any((c) =>
                  (c['field'] ?? '').toLowerCase().contains(q) ||
                  (c['old'] ?? '').toLowerCase().contains(q) ||
                  (c['new'] ?? '').toLowerCase().contains(q));
              return title.contains(q) || desc.contains(q) || matchesChanges;
            }).toList();

            final totalCount = allLogs.length;
            final profileCount =
                allLogs.where((l) => l['category'] == 'profil').length;
            final petCount =
                allLogs.where((l) => l['category'] == 'hewan').length;
            final healthCount =
                allLogs.where((l) => l['category'] == 'kesehatan').length;

            return Column(
              children: [
                // HEADER SUMMARY & SEARCH
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Ringkasan Statistik Log
                      Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 12, horizontal: 16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F7FA),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFD6EAF2)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildMiniStat('Total Log', '$totalCount',
                                const Color(0xFF0F2646)),
                            Container(
                                width: 1,
                                height: 28,
                                color: const Color(0xFFD6EAF2)),
                            _buildMiniStat('Profil', '$profileCount',
                                const Color(0xFF2196F3)),
                            Container(
                                width: 1,
                                height: 28,
                                color: const Color(0xFFD6EAF2)),
                            _buildMiniStat(
                                'Anabul', '$petCount', const Color(0xFF10B981)),
                            Container(
                                width: 1,
                                height: 28,
                                color: const Color(0xFFD6EAF2)),
                            _buildMiniStat('Kesehatan', '$healthCount',
                                const Color(0xFFF59E0B)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Search Bar
                      TextField(
                        controller: _searchController,
                        onChanged: (val) => setState(() => _searchQuery = val),
                        decoration: InputDecoration(
                          hintText:
                              'Cari perubahan data, nama anabul, atau field...',
                          hintStyle: const TextStyle(
                              color: Color(0xFF7A93AA), fontSize: 13),
                          prefixIcon: const Icon(Icons.search,
                              color: Color(0xFF7A93AA), size: 20),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear,
                                      size: 18, color: Color(0xFF7A93AA)),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: const Color(0xFFF8F9FA),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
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
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: Color(0xFF45A5C7)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Filter Kategori Chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildCategoryChip('semua', 'Semua'),
                            const SizedBox(width: 8),
                            _buildCategoryChip('profil', 'Profil & Akun'),
                            const SizedBox(width: 8),
                            _buildCategoryChip('hewan', 'Data Anabul'),
                            const SizedBox(width: 8),
                            _buildCategoryChip(
                                'kesehatan', 'Kesehatan & Vaksin'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // LIST LOG PERUBAHAN DATA
                Expanded(
                  child: filteredLogs.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFE6F4F8),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.history_edu_outlined,
                                    size: 48,
                                    color: Color(0xFF45A5C7),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'Belum ada riwayat perubahan data',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: Color(0xFF0F2646),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Setiap perubahan yang Anda lakukan pada profil akun, data anabul peliharaan, maupun riwayat kesehatan akan tercatat secara otomatis di sini.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFF7A93AA),
                                    fontSize: 12.5,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(20),
                          itemCount: filteredLogs.length,
                          itemBuilder: (context, index) {
                            final log = filteredLogs[index];
                            return _buildLogCard(context, log);
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildMiniStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 16,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF7A93AA),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryChip(String value, String label) {
    final isSelected = _selectedCategory == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedCategory = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF45A5C7) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color:
                isSelected ? const Color(0xFF45A5C7) : const Color(0xFFE0E5EC),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : const Color(0xFF7A93AA),
          ),
        ),
      ),
    );
  }

  Widget _buildLogCard(BuildContext context, Map<String, dynamic> log) {
    final category = log['category']?.toString() ?? 'umum';
    final actionType = log['action_type']?.toString() ?? 'update';
    final title = log['title']?.toString() ?? 'Perubahan Data';
    final description = log['description']?.toString() ?? '';
    final createdAt = _formatTimestamp(log['created_at']?.toString() ?? '');
    final changes =
        (log['changes'] as List?)?.cast<Map<String, String>>() ?? [];

    final actionColor = _getActionColor(actionType);
    final actionLabel = _getActionLabel(actionType);
    final catIcon = _getCategoryIcon(category);
    final catLabel = _getCategoryLabel(category);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E9F0)),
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
          onTap: () => _showLogDetailSheet(context, log),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Baris Atas: Kategori, Badge Aksi, & Waktu
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: actionColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(catIcon, color: actionColor, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  catLabel,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: actionColor.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  actionLabel,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: actionColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: Color(0xFF0F2646),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                if (description.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF5A7184),
                      height: 1.4,
                    ),
                  ),
                ],

                // Detail Field Perubahan (Nilai Lama -> Nilai Baru)
                if (changes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Rincian Data:',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF475569),
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...changes.map((c) {
                          final field = c['field'] ?? '-';
                          final oldVal = c['old'] ?? '-';
                          final newVal = c['new'] ?? '-';
                          final showOld =
                              actionType == 'update' && oldVal != '-';
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 5),
                                  child: Icon(Icons.circle,
                                      size: 5, color: Color(0xFF45A5C7)),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: RichText(
                                    text: TextSpan(
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF0F2646),
                                      ),
                                      children: [
                                        TextSpan(
                                          text: '$field: ',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700),
                                        ),
                                        if (showOld) ...[
                                          TextSpan(
                                            text: oldVal,
                                            style: const TextStyle(
                                              color: Color(0xFF94A3B8),
                                              decoration:
                                                  TextDecoration.lineThrough,
                                            ),
                                          ),
                                          const TextSpan(
                                            text: '  →  ',
                                            style: TextStyle(
                                              color: Color(0xFF45A5C7),
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                        TextSpan(
                                          text: newVal,
                                          style: TextStyle(
                                            color: actionType == 'delete'
                                                ? const Color(0xFFEF4444)
                                                : const Color(0xFF0F2646),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.access_time_rounded,
                            size: 13, color: Colors.grey.shade400),
                        const SizedBox(width: 4),
                        Text(
                          createdAt,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const Text(
                      'Lihat Detail >',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF45A5C7),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showLogDetailSheet(BuildContext context, Map<String, dynamic> log) {
    final category = log['category']?.toString() ?? 'umum';
    final actionType = log['action_type']?.toString() ?? 'update';
    final title = log['title']?.toString() ?? 'Perubahan Data';
    final description = log['description']?.toString() ?? '';
    final createdAt = _formatTimestamp(log['created_at']?.toString() ?? '');
    final changes =
        (log['changes'] as List?)?.cast<Map<String, String>>() ?? [];

    final actionColor = _getActionColor(actionType);
    final actionLabel = _getActionLabel(actionType);
    final catLabel = _getCategoryLabel(category);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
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
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: actionColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$catLabel • $actionLabel',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: actionColor,
                        ),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close, color: Color(0xFF7A93AA)),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F2646),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded,
                        size: 14, color: Color(0xFF7A93AA)),
                    const SizedBox(width: 6),
                    Text(
                      createdAt,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF7A93AA),
                      ),
                    ),
                  ],
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF475569),
                      height: 1.4,
                    ),
                  ),
                ],
                if (changes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Detail Perubahan Data',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: Color(0xFF0F2646),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      children: changes.map((c) {
                        final field = c['field'] ?? '-';
                        final oldVal = c['old'] ?? '-';
                        final newVal = c['new'] ?? '-';
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 120,
                                child: Text(
                                  field,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    if (actionType == 'update' &&
                                        oldVal != '-') ...[
                                      Text(
                                        'Sebelumnya: $oldVal',
                                        textAlign: TextAlign.end,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF94A3B8),
                                          decoration:
                                              TextDecoration.lineThrough,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                    ],
                                    Text(
                                      newVal,
                                      textAlign: TextAlign.end,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: actionType == 'delete'
                                            ? const Color(0xFFEF4444)
                                            : const Color(0xFF0F2646),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF45A5C7),
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Tutup',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
