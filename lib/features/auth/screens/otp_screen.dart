import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/routes.dart';
import '../../../database/database_helper.dart';
import '../../../providers/auth_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../services/email_service.dart';

class OtpScreen extends StatefulWidget {
  final String email;
  final String phone;
  final String sentOtp;
  final String name;
  final String password;
  final String role;
  final int? userId;
  final Map<String, dynamic>? doctorData;
  final Map<String, dynamic>? adminData;

  const OtpScreen({
    super.key, 
    required this.email,
    this.phone = '',
    this.sentOtp = '',
    this.name = '',
    this.password = '',
    this.role = 'owner',
    this.userId,
    this.doctorData,
    this.adminData,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final List<TextEditingController> _controllers = List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());
  Timer? _timer;
  int _secondsRemaining = 60;
  bool _isResending = false;
  bool _isVerifying = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer([int seconds = 60]) {
    setState(() => _secondsRemaining = seconds);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        timer.cancel();
      }
    });
  }

  Future<void> _resendOtp() async {
    if (_isResending) return;
    setState(() => _isResending = true);
    
    try {
      final cleanEmail = widget.email.trim().toLowerCase();
      try {
        final db = await DatabaseHelper.instance.database;
        await db.execute(
          'UPDATE auth.users SET email_confirmed_at = NULL, confirmation_sent_at = NULL WHERE LOWER(email) = ?',
          [cleanEmail],
        );
      } catch (_) {}
      await Supabase.instance.client.auth.resend(
        type: OtpType.signup,
        email: cleanEmail,
      );
      _startTimer(60);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Kode OTP berhasil dikirim ulang ke $cleanEmail.\nSilakan periksa Kotak Masuk atau folder Spam.'),
            backgroundColor: const Color(0xFF2E7D32),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        String err = e.toString();
        if (err.contains('rate limit')) {
          err = 'Harap tunggu beberapa saat sebelum mengirim ulang OTP.';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengirim ulang OTP: $err'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (var controller in _controllers) {
      controller.dispose();
    }
    for (var node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _onChanged(String value, int index) {
    if (value.isNotEmpty) {
      if (index < 5) {
        _focusNodes[index + 1].requestFocus();
      } else {
        _focusNodes[index].unfocus();
      }
    } else {
      if (index > 0) {
        _focusNodes[index - 1].requestFocus();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    while (_controllers.length > 6) {
      _controllers.removeLast().dispose();
    }
    while (_focusNodes.length > 6) {
      _focusNodes.removeLast().dispose();
    }
    return Stack(
      children: [
        Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Color(0xFF0F2646), size: 20),
          onPressed: _isVerifying
              ? null
              : () {
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  } else {
                    Navigator.pushReplacementNamed(context, AppRoutes.register);
                  }
                },
        ),
        title: const Text('Verifikasi OTP',
            style: TextStyle(
                color: Color(0xFF0F2646),
                fontSize: 16,
                fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                  shape: BoxShape.circle, color: Color(0xFFD3EBF8)),
              child: const Icon(Icons.email_outlined,
                  color: Color(0xFF45A5C7), size: 40),
            ),
            const SizedBox(height: 32),
            const Text('Masukkan kode verifikasi',
                style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F2646))),
            const SizedBox(height: 8),
            Text(
              'Kode OTP verifikasi telah dikirim ke Email Anda:\n${widget.email}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Color(0xFF7A93AA), fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(
                6,
                (index) => Container(
                  width: 48,
                  height: 54,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(
                        color: _focusNodes[index].hasFocus || _controllers[index].text.isNotEmpty
                            ? const Color(0xFF45A5C7)
                            : const Color(0xFFE0E5EC),
                        width: _focusNodes[index].hasFocus || _controllers[index].text.isNotEmpty ? 2 : 1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: TextField(
                    controller: _controllers[index],
                    focusNode: _focusNodes[index],
                    enabled: !_isVerifying,
                    onChanged: (value) {
                      setState(() {});
                      _onChanged(value, index);
                    },
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 1,
                    style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F2646)),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      counterText: '',
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            // Tombol Kirim Ulang OTP
            Center(
              child: OutlinedButton.icon(
                onPressed: (_isResending || _isVerifying || _secondsRemaining > 0) ? null : _resendOtp,
                icon: _isResending
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF45A5C7)),
                      )
                    : const Icon(Icons.refresh, size: 18),
                label: Text(
                  _isResending
                      ? 'Sedang mengirim ulang...'
                      : (_secondsRemaining > 0
                          ? 'Kirim ulang OTP (00:${_secondsRemaining.toString().padLeft(2, '0')})'
                          : 'Kirim Ulang Kode OTP'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF45A5C7),
                  disabledForegroundColor: const Color(0xFF7A93AA),
                  side: BorderSide(
                    color: (_isResending || _isVerifying || _secondsRemaining > 0)
                        ? const Color(0xFFE0E5EC)
                        : const Color(0xFF45A5C7),
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _isVerifying
                  ? null
                  : () async {
                      // Kumpulkan digit input
                      String inputOtp = _controllers.map((c) => c.text.trim()).join();

                      if (inputOtp.length < 6) {
                        showDialog<void>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            title: Row(
                              children: [
                                Icon(Icons.warning_amber_rounded, color: Colors.red.shade700),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'Kode OTP Belum Lengkap',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFF0F2646)),
                                  ),
                                ),
                              ],
                            ),
                            content: const Text(
                              'Silakan isi seluruh kolom kode OTP verifikasi yang telah dikirimkan ke email Anda sebelum menekan tombol Verifikasi.',
                              style: TextStyle(color: Color(0xFF475569), fontSize: 13.5, height: 1.4),
                            ),
                            actions: [
                              ElevatedButton(
                                onPressed: () => Navigator.pop(ctx),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF45A5C7),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                child: const Text('Mengerti', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        );
                        return;
                      }

                      setState(() => _isVerifying = true);

                      try {
                        // Verifikasi OTP via Supabase
                        final res = await Supabase.instance.client.auth.verifyOTP(
                          email: widget.email.trim(),
                          token: inputOtp,
                          type: OtpType.signup,
                        );

                        if (res.user != null || res.session != null) {
                          final auth = context.read<AuthProvider>();

                          if (widget.role == 'reset_password') {
                            if (mounted) setState(() => _isVerifying = false);
                            if (mounted) {
                              Navigator.pushReplacementNamed(
                                context,
                                AppRoutes.resetPassword,
                                arguments: {
                                  'email': widget.email.trim().toLowerCase(),
                                  'userId': widget.userId,
                                },
                              );
                            }
                            return;
                          }

                          // Periksa apakah registrasi untuk Dokter atau Pemilik Hewan
                          if (widget.role == 'doctor' && widget.doctorData != null) {
                            final doc = widget.doctorData!;
                            final success = await auth.insertDoctorAfterOTP(
                              name: widget.name,
                              email: widget.email,
                              password: widget.password,
                              phone: widget.phone,
                              photo: doc['photo'] as String? ?? '',
                              gender: doc['gender'] as String? ?? 'Laki-laki',
                              specialist: doc['specialist'] as String? ?? 'Klinik Umum',
                              license: doc['license'] as String? ?? '',
                              experience: doc['experience'] as int? ?? 0,
                              consultationFee: (doc['consultationFee'] as num?)?.toDouble() ?? 25000.0,
                              bio: doc['bio'] as String? ?? '',
                              clinicAddress: doc['clinicAddress'] as String? ?? doc['clinic_address'] as String? ?? '',
                              birthDate: doc['birthDate'] as String? ?? doc['birth_date'] as String? ?? '',
                              alumnus: doc['alumnus'] as String? ?? '',
                              suratIjin: doc['suratIjin'] as String? ?? doc['surat_ijin'] as String? ?? '',
                              nik: doc['nik'] as String? ?? '',
                              strvNumber: doc['strvNumber'] as String? ?? doc['strv_number'] as String? ?? '',
                              ktaPdhi: doc['ktaPdhi'] as String? ?? doc['kta_pdhi'] as String? ?? '',
                              sipExpiry: doc['sipExpiry'] as String? ?? doc['sip_expiry'] as String? ?? '',
                              clinicName: doc['clinicName'] as String? ?? doc['clinic_name'] as String? ?? '',
                              clinicCity: doc['clinicCity'] as String? ?? doc['clinic_city'] as String? ?? '',
                              ktpPhoto: doc['ktpPhoto'] as String? ?? doc['ktp_photo'] as String? ?? '',
                              strvPhoto: doc['strvPhoto'] as String? ?? doc['strv_photo'] as String? ?? '',
                              workSchedule: doc['workSchedule'] as String? ?? doc['work_schedule'] as String? ?? '',
                            );

                            if (mounted) setState(() => _isVerifying = false);

                            if (success && mounted) {
                              EmailService.sendPendingVerificationEmail(
                                toEmail: widget.email,
                                name: widget.name,
                                role: 'doctor',
                              );
                              showDialog(
                                context: context,
                                barrierDismissible: false,
                                builder: (ctx) => AlertDialog(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  content: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 72,
                                        height: 72,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFE8F5E9),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.check_circle_outline, color: Colors.green, size: 48),
                                      ),
                                      const SizedBox(height: 20),
                                      const Text(
                                        'Pendaftaran Berhasil! 🩺🎉',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0F2646),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      const Text(
                                        'Akun dokter Anda berhasil didaftarkan. Status akun saat ini Belum Aktif dan sedang menunggu proses verifikasi dokumen oleh Admin HaloPet sebelum Anda dapat mulai melayani konsultasi.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Color(0xFF7A93AA),
                                          fontSize: 14,
                                          height: 1.5,
                                        ),
                                      ),
                                      const SizedBox(height: 24),
                                      ElevatedButton(
                                        onPressed: () {
                                          Navigator.pop(ctx);
                                          Navigator.pushNamedAndRemoveUntil(
                                            context,
                                            AppRoutes.login,
                                            (route) => false,
                                          );
                                        },
                                        style: ElevatedButton.styleFrom(
                                          minimumSize: const Size(double.infinity, 48),
                                          backgroundColor: const Color(0xFF45A5C7),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                          elevation: 0,
                                        ),
                                        child: const Text(
                                          'Masuk Sekarang',
                                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 16),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            } else if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(auth.error ?? 'Gagal menyimpan data dokter')),
                              );
                            }
                          } else if (widget.role == 'admin') {
                            final adm = widget.adminData ?? {};
                            final success = await auth.insertAdminAfterOTP(
                              name: widget.name,
                              email: widget.email,
                              password: widget.password,
                              phone: widget.phone,
                              nip: adm['nip'] as String? ?? '',
                              department: adm['department'] as String? ?? 'Operasional',
                              suratTugas: adm['suratTugas'] as String? ?? adm['surat_tugas'] as String? ?? '',
                            );

                            if (mounted) setState(() => _isVerifying = false);

                            if (success && mounted) {
                              EmailService.sendPendingVerificationEmail(
                                toEmail: widget.email,
                                name: widget.name,
                                role: 'admin',
                              );
                              showDialog(
                                context: context,
                                barrierDismissible: false,
                                builder: (ctx) => AlertDialog(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  content: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 72,
                                        height: 72,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFE8F5E9),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.shield_outlined, color: Colors.green, size: 48),
                                      ),
                                      const SizedBox(height: 20),
                                      const Text(
                                        'Pendaftaran Admin Berhasil! 🛡️',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0F2646),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      const Text(
                                        'Akun Administrator Anda berhasil didaftarkan. Untuk menjaga integritas sistem, akun Anda sedang menunggu proses verifikasi dan aktivasi oleh Admin lain sebelum dapat digunakan untuk masuk ke dashboard.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Color(0xFF7A93AA),
                                          fontSize: 14,
                                          height: 1.5,
                                        ),
                                      ),
                                      const SizedBox(height: 24),
                                      ElevatedButton(
                                        onPressed: () {
                                          Navigator.pop(ctx);
                                          Navigator.pushNamedAndRemoveUntil(
                                            context,
                                            AppRoutes.login,
                                            (route) => false,
                                          );
                                        },
                                        style: ElevatedButton.styleFrom(
                                          minimumSize: const Size(double.infinity, 48),
                                          backgroundColor: const Color(0xFF45A5C7),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                          elevation: 0,
                                        ),
                                        child: const Text(
                                          'Kembali ke Halaman Masuk',
                                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 16),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            } else if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(auth.error ?? 'Gagal menyimpan data admin')),
                              );
                            }
                          } else {
                            // Registrasi Owner biasa
                            await auth.insertUserAfterOTP(
                              name: widget.name,
                              email: widget.email,
                              password: widget.password,
                              phone: widget.phone,
                            );
                            final success = await auth.fetchProfileAfterOTP(widget.email);

                            if (mounted) setState(() => _isVerifying = false);

                            if (success && mounted) {
                              Navigator.pushReplacementNamed(context, AppRoutes.authSuccess);
                            } else if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Gagal memuat profil pengguna')),
                              );
                            }
                          }
                        } else {
                          if (mounted) {
                            setState(() => _isVerifying = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Kode OTP tidak valid atau kedaluwarsa')),
                            );
                          }
                        }
                      } catch (e) {
                        if (mounted) {
                          setState(() => _isVerifying = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Kode OTP salah atau error: $e')),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                backgroundColor: const Color(0xFF45A5C7),
                disabledBackgroundColor: const Color(0xFF45A5C7).withOpacity(0.6),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: _isVerifying
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'Memverifikasi...',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    )
                  : const Text('Verifikasi',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16)),
            ),
            const SizedBox(height: 24),
            Column(
              children: [
                const Text('Email salah?',
                    style: TextStyle(color: Color(0xFF7A93AA), fontSize: 14)),
                TextButton(
                  onPressed: _isVerifying ? null : () => Navigator.pop(context),
                  child: const Text('Ubah email',
                      style: TextStyle(
                          color: Color(0xFF45A5C7),
                          fontWeight: FontWeight.bold,
                          fontSize: 14)),
                ),
              ],
            ),
            const Spacer(),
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
                      'Jangan bagikan kode OTP kepada siapa pun, termasuk pihak yang mengaku dari HaloPet.',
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
    ),
        if (_isVerifying)
          Positioned.fill(
            child: Material(
              color: Colors.black.withOpacity(0.45),
              child: Center(
                child: Container(
                  width: 320,
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 28),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.15),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: CircularProgressIndicator(
                          strokeWidth: 3.5,
                          color: Color(0xFF45A5C7),
                        ),
                      ),
                      SizedBox(height: 20),
                      Text(
                        'Memverifikasi Kode OTP...',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F2646),
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Mohon tunggu sebentar, sistem sedang memverifikasi kode dan menyiapkan akun Anda.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF7A93AA),
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
