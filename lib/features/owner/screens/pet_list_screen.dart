import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../app/routes.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/role_scaffolds.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/pet_provider.dart';

class PetListScreen extends StatefulWidget {
  const PetListScreen({super.key});
  @override
  State<PetListScreen> createState() => _PetListScreenState();
}

class _PetListScreenState extends State<PetListScreen> {
  String _formatAge(Map<String, Object?> p) {
    final tgl = p['tanggal_lahir']?.toString() ?? '';
    if (tgl.isNotEmpty) {
      try {
        final parts = tgl.split('-');
        if (parts.length == 3) {
          final birthDateTime = DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
          final now = DateTime.now();
          if (birthDateTime.isAfter(now)) return '0 tahun 0 bulan 0 hari';

          int years = now.year - birthDateTime.year;
          int months = now.month - birthDateTime.month;
          int days = now.day - birthDateTime.day;

          if (days < 0) {
            final prevMonthLastDay = DateTime(now.year, now.month, 0).day;
            days += prevMonthLastDay;
            months--;
          }
          if (months < 0) {
            months += 12;
            years--;
          }

          return '$years tahun $months bulan $days hari';
        }
      } catch (e) {
        // fallback
      }
    }
    final rawAge = p['age']?.toString() ?? '0';
    return '$rawAge tahun 0 bulan 0 hari';
  }
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context
        .read<PetProvider>()
        .load(context.read<AuthProvider>().user!.id));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PetProvider>();
    final ownerId = context.read<AuthProvider>().user!.id;
    return OwnerScaffold(
      title: 'Daftar Anabul',
      index: 1,
      actions: [
        IconButton(
          onPressed: () => Navigator.pushNamed(context, AppRoutes.ownerNotifications),
          icon: const Icon(Icons.notifications_outlined,
              color: Color(0xFF0F2646)),
        ),
      ],
      body: p.loading
          ? const Center(child: CircularProgressIndicator())
          : p.error != null
              ? ErrorState(message: p.error!, onRetry: () => p.load(ownerId))
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (p.pets.isEmpty)
                      const EmptyState(
                          title: 'Belum ada anabul',
                          message:
                              'Tambahkan data anabul agar dapat membuat konsultasi.',
                          icon: Icons.pets)
                    else
                      ...p.pets.map((pet) => _buildPetCard(context, pet)),
                    const SizedBox(height: 16),
                    _buildAddButton(ownerId),
                    const SizedBox(height: 24),
                    _buildBannerCard(),
                  ],
                ),
    );
  }

  Widget _buildPetCard(BuildContext context, Map<String, Object?> pet) {
    final isMale = ('${pet['gender']}'.toLowerCase() != 'betina' && '${pet['gender']}'.toLowerCase() != 'cantik');
    final petPhoto = pet['photo']?.toString() ?? '';
    return GestureDetector(
      onTap: () =>
          Navigator.pushNamed(context, AppRoutes.petInfo, arguments: {'pet': pet, 'tabIndex': 0}),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE0E5EC)),
        ),
        child: Row(
          children: [
            petPhoto.isNotEmpty && (petPhoto.startsWith('http') || File(petPhoto).existsSync())
                ? CircleAvatar(
                    radius: 28,
                    backgroundImage: petPhoto.startsWith('http')
                        ? NetworkImage(petPhoto) as ImageProvider
                        : FileImage(File(petPhoto)),
                    onBackgroundImageError: (e, s) {},
                  )
                : CircleAvatar(
                    radius: 28,
                    backgroundColor: const Color(0xFFE8E2D6),
                    child: Icon(
                        pet['species'] == 'Anjing'
                            ? Icons.pets
                            : Icons.catching_pokemon,
                        color: Colors.white,
                        size: 32),
                  ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${pet['name']}',
                      style: GoogleFonts.chewy(
                          fontSize: 20,
                          letterSpacing: 0.5,
                          color: const Color(0xFF0F2646))),
                  Text('${pet['breed']}',
                      style: const TextStyle(
                          color: Color(0xFF7A93AA), fontSize: 12)),
                  Text(_formatAge(pet),
                      style: const TextStyle(
                          color: Color(0xFF7A93AA), fontSize: 12)),
                ],
              ),
            ),
            Icon(
              isMale ? Icons.male : Icons.female,
              color: isMale ? const Color(0xFF45A5C7) : const Color(0xFFE57373),
              size: 24,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: () => _showDeleteDialog(pet),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddButton(int ownerId) {
    return GestureDetector(
      onTap: () async {
        await Navigator.pushNamed(context, AppRoutes.petAdd);
        if (mounted) context.read<PetProvider>().load(ownerId);
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: const Color(0xFF45A5C7),
              width: 1.5,
              style: BorderStyle.none),
        ),
        // Since Flutter doesn't have dashed border natively in basic container, we'll use a dotted look or just regular outline
        // To approximate dashed, we can use an outline border but let's just keep it simple outlined
        child: CustomPaint(
          painter: _DashedBorderPainter(),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.add, color: Color(0xFF45A5C7)),
                const SizedBox(width: 8),
                Text('Tambah Anabul',
                    style: GoogleFonts.chewy(
                        color: const Color(0xFF45A5C7),
                        fontSize: 16,
                        letterSpacing: 0.5)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBannerCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F9FA),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                    color: Colors.white, shape: BoxShape.circle),
                child: const Icon(Icons.pets, color: Color(0xFF45A5C7)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Kelola semua anabul',
                        style: GoogleFonts.chewy(
                            fontSize: 16,
                            letterSpacing: 0.5,
                            color: const Color(0xFF0F2646))),
                    const SizedBox(height: 8),
                    const Text(
                        'Tambah profil, lengkapi rekam medis, dan pantau kesehatan setiap anabul.',
                        style:
                            TextStyle(color: Color(0xFF7A93AA), fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Data tersimpan aman di akunmu.',
              style: TextStyle(
                  color: Color(0xFF45A5C7),
                  fontSize: 10,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
  void _showDeleteDialog(Map<String, dynamic> pet) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus Anabul',
            style: GoogleFonts.chewy(
                fontSize: 18, color: const Color(0xFF0F2646))),
        content: Text('Apakah Anda yakin ingin menghapus ${pet['name']}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                final ownerId = context.read<AuthProvider>().user!.id;
                await context.read<PetProvider>().remove(pet['id'] as int, ownerId);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Data anabul berhasil dihapus'),
                    backgroundColor: Color(0xFF2E7D32),
                  ),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Gagal menghapus anabul: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF45A5C7)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    const dashWidth = 8.0;
    const dashSpace = 4.0;

    // Top
    double startX = 0;
    while (startX < size.width) {
      canvas.drawLine(Offset(startX, 0), Offset(startX + dashWidth, 0), paint);
      startX += dashWidth + dashSpace;
    }
    // Bottom
    startX = 0;
    while (startX < size.width) {
      canvas.drawLine(Offset(startX, size.height),
          Offset(startX + dashWidth, size.height), paint);
      startX += dashWidth + dashSpace;
    }
    // Left
    double startY = 0;
    while (startY < size.height) {
      canvas.drawLine(Offset(0, startY), Offset(0, startY + dashWidth), paint);
      startY += dashWidth + dashSpace;
    }
    // Right
    startY = 0;
    while (startY < size.height) {
      canvas.drawLine(Offset(size.width, startY),
          Offset(size.width, startY + dashWidth), paint);
      startY += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
