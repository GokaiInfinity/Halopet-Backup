import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/routes.dart';
import '../../../providers/auth_provider.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmPassword = TextEditingController();
  final address = TextEditingController();
  bool obscure = true;
  bool obscureConfirm = true;
  bool agreeToTerms = false;

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    email.dispose();
    password.dispose();
    confirmPassword.dispose();
    address.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AuthProvider>().clearError();
      }
    });
  }

  void _showMissingFieldsAlert(List<String> missingFields) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.warning_amber_rounded, color: Colors.red.shade700, size: 22),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Form Belum Lengkap',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F2646),
                ),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 360),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Mohon lengkapi atau perbaiki data pada form berikut sebelum melanjutkan pendaftaran:',
                  style: TextStyle(fontSize: 13, color: Color(0xFF475569), height: 1.4),
                ),
                const SizedBox(height: 12),
                ...missingFields.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.error_outline_rounded, size: 16, color: Colors.red.shade600),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0F2646),
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF45A5C7),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
            child: const Text(
              'Mengerti, Lengkapi Form',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> submit() async {
    final isValid = form.currentState?.validate() ?? false;

    final List<String> missingFields = [];
    if (name.text.trim().isEmpty) {
      missingFields.add('Nama lengkap');
    }
    if (address.text.trim().isEmpty) {
      missingFields.add('Alamat domisili');
    }
    if (phone.text.trim().isEmpty) {
      missingFields.add('Nomor telepon');
    }
    if (email.text.trim().isEmpty) {
      missingFields.add('Email');
    } else if (!email.text.contains('@') || !email.text.contains('.')) {
      missingFields.add('Format Email tidak valid');
    }
    if (password.text.isEmpty) {
      missingFields.add('Kata sandi');
    } else if (password.text.length < 8) {
      missingFields.add('Kata sandi (minimal 8 karakter)');
    }
    if (confirmPassword.text.isEmpty) {
      missingFields.add('Konfirmasi kata sandi');
    } else if (confirmPassword.text != password.text) {
      missingFields.add('Konfirmasi kata sandi (tidak cocok)');
    }
    if (!agreeToTerms) {
      missingFields.add('Persetujuan Syarat & Ketentuan serta Kebijakan Privasi');
    }

    if (missingFields.isNotEmpty || !isValid) {
      if (missingFields.isNotEmpty) {
        _showMissingFieldsAlert(missingFields);
      }
      return;
    }
    
    // Tampilkan loading
    final auth = context.read<AuthProvider>();
    
    final cleanEmail = email.text.trim().toLowerCase();
    bool success = await auth.register(
      name: name.text.trim(),
      email: cleanEmail,
      password: password.text,
      phone: phone.text.trim(),
    );
    
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kode OTP telah dikirim ke Email Anda.')),
      );
      Navigator.pushNamed(
        context, 
        AppRoutes.otp, 
        arguments: {
          'email': cleanEmail,
          'name': name.text.trim(),
          'password': password.text,
          'phone': phone.text.trim(),
        }
      );
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(auth.error ?? 'Gagal mendaftar.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Color(0xFF0F2646), size: 20),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Navigator.pushReplacementNamed(context, AppRoutes.login);
            }
          },
        ),
        title: const Text('Daftar akun',
            style: TextStyle(
                color: Color(0xFF0F2646),
                fontSize: 16,
                fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: Form(
        key: form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Buat akun HaloPet',
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF0F2646))),
              const SizedBox(height: 8),
              const Text('Lengkapi data berikut untuk memulai.',
                  style: TextStyle(color: Color(0xFF7A93AA), fontSize: 14)),
              const SizedBox(height: 32),
              _buildFieldGroup('Nama lengkap', 'Contoh: Adel Pratama',
                  Icons.person_outline, name),
              _buildFieldGroup('Alamat domisili', 'Kota / kabupaten',
                  Icons.home_outlined, address),
              _buildFieldGroup(
                  'Nomor telepon', '08xxxxxxxxxx', Icons.phone_outlined, phone,
                  keyboardType: TextInputType.phone),
              _buildFieldGroup(
                  'Email', 'nama@email.com', Icons.email_outlined, email,
                  keyboardType: TextInputType.emailAddress),
              _buildPasswordField(),
              _buildConfirmPasswordField(),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: agreeToTerms,
                      onChanged: (v) =>
                          setState(() => agreeToTerms = v ?? false),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4)),
                      side: const BorderSide(color: Color(0xFFE0E5EC)),
                      activeColor: const Color(0xFF45A5C7),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Saya menyetujui Syarat & Ketentuan serta Kebijakan Privasi HaloPet.',
                      style: TextStyle(
                          color: Color(0xFF7A93AA), fontSize: 12, height: 1.5),
                    ),
                  ),
                ],
              ),
              if (auth.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(auth.error!,
                      style: const TextStyle(color: Colors.red)),
                ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: auth.loading ? null : submit,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  backgroundColor: const Color(0xFF45A5C7),
                  disabledBackgroundColor:
                      const Color(0xFF45A5C7).withOpacity(0.5),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: auth.loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Text('Daftar',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16)),
              ),
              const SizedBox(height: 32),
              Center(
                child: Column(
                  children: [
                    const Text('Sudah punya akun?',
                        style:
                            TextStyle(color: Color(0xFF7A93AA), fontSize: 14)),
                    TextButton(
                      onPressed: () => Navigator.pushNamed(
                          context, AppRoutes.login),
                      child: const Text('Masuk di sini',
                          style: TextStyle(
                              color: Color(0xFF45A5C7),
                              fontWeight: FontWeight.bold,
                              fontSize: 14)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFieldGroup(String label, String hint, IconData icon,
      TextEditingController controller,
      {TextInputType? keyboardType}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F2646))),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Color(0xFFB0C4D9)),
              prefixIcon: Icon(icon, color: const Color(0xFF7A93AA)),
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
            validator: (v) => v == null || v.isEmpty ? 'Wajib diisi' : null,
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Kata sandi',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F2646))),
          const SizedBox(height: 8),
          TextFormField(
            controller: password,
            obscureText: obscure,
            decoration: InputDecoration(
              hintText: 'Minimal 8 karakter',
              hintStyle: const TextStyle(color: Color(0xFFB0C4D9)),
              prefixIcon:
                  const Icon(Icons.lock_outline, color: Color(0xFF7A93AA)),
              suffixIcon: IconButton(
                onPressed: () => setState(() => obscure = !obscure),
                icon: Icon(
                    obscure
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
            validator: (v) {
              if (v == null || v.isEmpty) return 'Wajib diisi';
              if (v.length < 8) return 'Kata sandi minimal 8 karakter';
              return null;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmPasswordField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Konfirmasi kata sandi',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F2646))),
          const SizedBox(height: 8),
          TextFormField(
            controller: confirmPassword,
            obscureText: obscureConfirm,
            decoration: InputDecoration(
              hintText: 'Ulangi kata sandi',
              hintStyle: const TextStyle(color: Color(0xFFB0C4D9)),
              prefixIcon:
                  const Icon(Icons.lock_outline, color: Color(0xFF7A93AA)),
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => obscureConfirm = !obscureConfirm),
                icon: Icon(
                    obscureConfirm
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
            validator: (v) {
              if (v == null || v.isEmpty) return 'Wajib diisi';
              if (v != password.text) return 'Konfirmasi kata sandi tidak cocok';
              return null;
            },
          ),
        ],
      ),
    );
  }
}
