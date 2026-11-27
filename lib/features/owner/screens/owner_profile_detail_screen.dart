import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/routes.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/consultation_provider.dart';
import '../../../providers/pet_provider.dart';

class OwnerProfileDetailScreen extends StatelessWidget {
  const OwnerProfileDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final pets = context.watch<PetProvider>().pets;
    final consults = context.watch<ConsultationProvider>().items;

    if (user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Color(0xFF0F2646), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Profil Pemilik',
          style: TextStyle(
            color: Color(0xFF0F2646),
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                children: [
                  // AVATAR & NAMA
                  Center(
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 50,
                          backgroundColor: const Color(0xFFC0E0F6),
                          backgroundImage: user.photo.isNotEmpty &&
                                  (user.photo.startsWith('http') ||
                                      File(user.photo).existsSync())
                              ? (user.photo.startsWith('http')
                                  ? NetworkImage(user.photo) as ImageProvider
                                  : FileImage(File(user.photo)))
                              : null,
                          onBackgroundImageError: user.photo.isNotEmpty
                              ? (e, s) {}
                              : null,
                          child: user.photo.isEmpty ||
                                  (!user.photo.startsWith('http') &&
                                      !File(user.photo).existsSync())
                              ? const Icon(Icons.person,
                                  size: 54, color: Colors.white)
                              : null,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          user.name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF0F2646),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.pets, color: Colors.green, size: 14),
                              SizedBox(width: 6),
                              Text(
                                'Pemilik Anabul',
                                style: TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),

                  // KARTU STATISTIK SINGKAT
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F9FA),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFEAEFF5)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatCard(
                          icon: Icons.pets,
                          value: '${pets.length}',
                          label: 'Anabul',
                        ),
                        Container(
                          height: 36,
                          width: 1,
                          color: const Color(0xFFD6DFE9),
                        ),
                        _buildStatCard(
                          icon: Icons.chat_bubble_outline,
                          value: '${consults.length}',
                          label: 'Konsultasi',
                        ),
                        Container(
                          height: 36,
                          width: 1,
                          color: const Color(0xFFD6DFE9),
                        ),
                        _buildStatCard(
                          icon: Icons.verified_user_outlined,
                          value: 'Aktif',
                          label: 'Status Akun',
                          isTextValue: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // INFORMASI PRIBADI
                  const Text(
                    'Informasi Akun',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: Color(0xFF0F2646),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFEAEFF5)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.02),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        _buildInfoRow(Icons.person_outline, 'Nama Lengkap', user.name),
                        const Divider(height: 24, color: Color(0xFFF0F4F8)),
                        _buildInfoRow(Icons.email_outlined, 'Alamat Email', user.email),
                        const Divider(height: 24, color: Color(0xFFF0F4F8)),
                        _buildInfoRow(
                          Icons.phone_outlined,
                          'Nomor Telepon',
                          user.phone.isNotEmpty ? user.phone : 'Belum ditambahkan',
                        ),
                        const Divider(height: 24, color: Color(0xFFF0F4F8)),
                        _buildInfoRow(
                          Icons.badge_outlined,
                          'Peran Akun',
                          'Pemilik Anabul (Owner)',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // INFORMASI REKENING BANK (REFUND)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Rekening Bank (Refund)',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: Color(0xFF0F2646),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Opsional',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFEAEFF5)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.02),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        _buildInfoRow(
                          Icons.account_balance_outlined,
                          'Nama Bank',
                          user.bankName.isNotEmpty ? user.bankName : 'Belum ditambahkan (Opsional)',
                        ),
                        const Divider(height: 24, color: Color(0xFFF0F4F8)),
                        _buildInfoRow(
                          Icons.credit_card_outlined,
                          'Nomor Rekening',
                          user.bankAccount.isNotEmpty ? user.bankAccount : 'Belum ditambahkan (Opsional)',
                        ),
                        const Divider(height: 24, color: Color(0xFFF0F4F8)),
                        _buildInfoRow(
                          Icons.badge_outlined,
                          'Atas Nama (Pemilik)',
                          user.bankAccountName.isNotEmpty ? user.bankAccountName : 'Belum ditambahkan (Opsional)',
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFDCFCE7)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.shield_outlined, color: Color(0xFF16A34A), size: 16),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Digunakan untuk transfer refund 100% jika pembatalan diajukan minimal 30 menit sebelum jadwal konsultasi.',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF15803D),
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),

            // TOMBOL EDIT DATA PEMILIK
            Padding(
              padding: const EdgeInsets.all(24),
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pushNamed(context, AppRoutes.editProfile);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF45A5C7),
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                icon: const Icon(Icons.edit_outlined, color: Colors.white, size: 20),
                label: const Text(
                  'Edit Data Pemilik',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String value,
    required String label,
    bool isTextValue = false,
  }) {
    return Column(
      children: [
        Icon(icon, color: const Color(0xFF45A5C7), size: 22),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            fontSize: isTextValue ? 14 : 16,
            fontWeight: FontWeight.w900,
            color: const Color(0xFF0F2646),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF7A93AA),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: const BoxDecoration(
            color: Color(0xFFF0F4F8),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: const Color(0xFF45A5C7), size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF7A93AA),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F2646),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
