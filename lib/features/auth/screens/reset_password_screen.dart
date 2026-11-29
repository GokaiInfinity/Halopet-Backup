import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/routes.dart';
import '../../../database/database_helper.dart';
import '../../../providers/auth_provider.dart';

class ResetPasswordScreen extends StatefulWidget {
  final String email;
  final int? userId;

  const ResetPasswordScreen({
    super.key,
    this.email = '',
    this.userId,
  });

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final pass1 = TextEditingController();
  final pass2 = TextEditingController();
  bool obscure1 = true;
  bool obscure2 = true;
  bool _isSaving = false;

  bool get _hasMinLength => pass1.text.length >= 8;
  bool get _hasUpperAndLower =>
      pass1.text.contains(RegExp(r'[A-Z]')) &&
      pass1.text.contains(RegExp(r'[a-z]'));
  bool get _hasDigit => pass1.text.contains(RegExp(r'[0-9]'));

  @override
  void initState() {
    super.initState();
    pass1.addListener(() => setState(() {}));
    pass2.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    pass1.dispose();
    pass2.dispose();
    super.dispose();
  }

  Future<void> _saveNewPassword() async {
    final newPass = pass1.text;
    final confirmPass = pass2.text;

    if (newPass.isEmpty || !_hasMinLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kata sandi baru minimal 8 karakter.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (!_hasUpperAndLower || !_hasDigit) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Kata sandi harus mengandung huruf besar, huruf kecil, dan minimal 1 angka.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (newPass != confirmPass) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Konfirmasi kata sandi tidak cocok.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      int? targetUserId = widget.userId;
      if (targetUserId == null && widget.email.isNotEmpty) {
        final db = await DatabaseHelper.instance.database;
        final rows = await db.query(
          'users',
          columns: ['id'],
          where: 'LOWER(email) = ?',
          whereArgs: [widget.email.trim().toLowerCase()],
          limit: 1,
        );
        if (rows.isNotEmpty) {
          targetUserId = (rows.first['id'] as num).toInt();
        }
      }

      if (targetUserId == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Akun pengguna tidak ditemukan.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final success = await context.read<AuthProvider>().changePassword(
            userId: targetUserId,
            newPassword: newPass,
          );

      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Kata sandi berhasil diperbarui. Silakan masuk dengan kata sandi baru Anda.'),
              backgroundColor: Color(0xFF2E7D32),
            ),
          );
          Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Gagal memperbarui kata sandi.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
        title: const Text('Kata sandi baru',
            style: TextStyle(
                color: Color(0xFF0F2646),
                fontSize: 16,
                fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Buat kata sandi baru',
                style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F2646))),
            const SizedBox(height: 8),
            const Text(
                'Gunakan kata sandi yang kuat dan belum\npernah dipakai sebelumnya.',
                style: TextStyle(
                    color: Color(0xFF7A93AA), fontSize: 14, height: 1.5)),
            const SizedBox(height: 32),
            const Text('Kata sandi baru',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F2646))),
            const SizedBox(height: 8),
            TextField(
              controller: pass1,
              obscureText: obscure1,
              decoration: InputDecoration(
                hintText: 'Minimal 8 karakter',
                hintStyle: const TextStyle(color: Color(0xFFB0C4D9)),
                prefixIcon:
                    const Icon(Icons.lock_outline, color: Color(0xFF7A93AA)),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => obscure1 = !obscure1),
                  icon: Icon(
                      obscure1
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: const Color(0xFF7A93AA)),
                ),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF45A5C7))),
              ),
            ),
            const SizedBox(height: 20),
            const Text('Konfirmasi kata sandi',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F2646))),
            const SizedBox(height: 8),
            TextField(
              controller: pass2,
              obscureText: obscure2,
              decoration: InputDecoration(
                hintText: 'Ulangi kata sandi',
                hintStyle: const TextStyle(color: Color(0xFFB0C4D9)),
                prefixIcon:
                    const Icon(Icons.lock_outline, color: Color(0xFF7A93AA)),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => obscure2 = !obscure2),
                  icon: Icon(
                      obscure2
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: const Color(0xFF7A93AA)),
                ),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE0E5EC))),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF45A5C7))),
              ),
            ),
            const SizedBox(height: 24),
            const Text('Kata sandi harus memiliki:',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F2646))),
            const SizedBox(height: 12),
            _buildCheckItem('Minimal 8 karakter', _hasMinLength),
            const SizedBox(height: 8),
            _buildCheckItem('Huruf besar dan huruf kecil', _hasUpperAndLower),
            const SizedBox(height: 8),
            _buildCheckItem('Minimal 1 angka', _hasDigit),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _isSaving ? null : _saveNewPassword,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                backgroundColor: const Color(0xFF45A5C7),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Simpan kata sandi',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16)),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F7FC),
                border: Border.all(color: const Color(0xFFC0E0F6)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: Color(0xFF45A5C7)),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Hindari memakai nama anabul, tanggal lahir, atau kata sandi yang mudah ditebak.',
                      style: TextStyle(
                          color: Color(0xFF0F2646), fontSize: 12, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCheckItem(String label, bool checked) {
    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: checked ? Colors.green : Colors.transparent,
            border: Border.all(
                color: checked ? Colors.green : const Color(0xFFE0E5EC)),
          ),
          child: checked
              ? const Icon(Icons.check, size: 10, color: Colors.white)
              : null,
        ),
        const SizedBox(width: 8),
        Text(label,
            style: TextStyle(
                fontSize: 12,
                color: checked
                    ? const Color(0xFF0F2646)
                    : const Color(0xFF7A93AA))),
      ],
    );
  }
}
