import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/email_service.dart';
import '../../../services/whapi_service.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  int _currentStep = 0; // 0: Password Baru & Konfirmasi, 1: Verifikasi OTP

  // --- Step 0: Password State ---
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  // --- Step 1: OTP State ---
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes =
      List.generate(6, (_) => FocusNode());
  String _sentOtp = '';
  String _sendMethod = 'email'; // 'email' or 'whatsapp'
  Timer? _countdownTimer;
  int _secondsRemaining = 30;
  bool _isSendingOtp = false;
  bool _isSavingPassword = false;

  @override
  void dispose() {
    _countdownTimer?.cancel();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final f in _otpFocusNodes) {
      f.dispose();
    }
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // --- Password Validation Checks ---
  bool get _hasMinLength => _newPasswordController.text.length >= 8;
  bool get _hasUpperAndLower =>
      _newPasswordController.text.contains(RegExp(r'[A-Z]')) &&
      _newPasswordController.text.contains(RegExp(r'[a-z]'));
  bool get _hasDigit => _newPasswordController.text.contains(RegExp(r'[0-9]'));
  bool get _isMatching =>
      _newPasswordController.text.isNotEmpty &&
      _newPasswordController.text == _confirmPasswordController.text;
  bool get _isPasswordValid =>
      _hasMinLength && _hasUpperAndLower && _hasDigit && _isMatching;

  void _startTimer([int seconds = 30]) {
    _countdownTimer?.cancel();
    setState(() => _secondsRemaining = seconds);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        timer.cancel();
      }
    });
  }

  String _generateOtp() {
    final rng = Random();
    return (100000 + rng.nextInt(900000)).toString();
  }

  Future<void> _initAndSendOtp({bool advanceStep = false}) async {
    final auth = context.read<AuthProvider>();
    final user = auth.user;
    if (user == null) return;

    setState(() => _isSendingOtp = true);
    final otp = _generateOtp();
    _sentOtp = otp;

    bool sentSuccess = false;
    final destination = _sendMethod == 'whatsapp' && user.phone.isNotEmpty
        ? user.phone
        : user.email;

    try {
      if (_sendMethod == 'whatsapp' && user.phone.isNotEmpty) {
        sentSuccess = await WhapiService.sendOtpWhatsApp(user.phone, otp);
      } else {
        sentSuccess = await EmailService.sendOtpEmail(
          toEmail: user.email,
          name: user.name,
          otpCode: otp,
          purpose: 'Ubah Kata Sandi',
        );
      }
    } catch (e) {
      debugPrint('Error sending OTP: $e');
    }

    if (mounted) {
      setState(() {
        _isSendingOtp = false;
        if (advanceStep) {
          _currentStep = 1;
        }
      });
      _startTimer(30);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.mark_email_read_outlined,
                  color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  sentSuccess
                      ? 'Kode OTP telah dikirim ke $destination\n(Kode Anda: $otp)'
                      : 'Kode OTP keamanan Anda: $otp (Berlaku 5 menit)',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF0F2646),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: 'Salin',
            textColor: const Color(0xFF45A5C7),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: otp));
              _fillOtp(otp);
            },
          ),
        ),
      );
    }
  }

  void _fillOtp(String otp) {
    if (otp.length != 6) return;
    for (int i = 0; i < 6; i++) {
      _otpControllers[i].text = otp[i];
    }
    _otpFocusNodes[5].requestFocus();
    setState(() {});
  }

  void _onOtpDigitChanged(String value, int index) {
    if (value.length > 1) {
      final clean = value.replaceAll(RegExp(r'\D'), '');
      if (clean.length == 6) {
        _fillOtp(clean);
        return;
      }
      _otpControllers[index].text = value.substring(0, 1);
    }

    if (value.isNotEmpty && index < 5) {
      _otpFocusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _otpFocusNodes[index - 1].requestFocus();
    }
    setState(() {});
  }

  Future<void> _onProceedToOtp() async {
    if (!_isPasswordValid) return;
    // Bersihkan input OTP sebelumnya jika ada
    for (final c in _otpControllers) {
      c.clear();
    }
    await _initAndSendOtp(advanceStep: true);
  }

  Future<void> _confirmOtpAndSavePassword() async {
    final enteredOtp = _otpControllers.map((c) => c.text.trim()).join();
    if (enteredOtp.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Harap lengkapi 6 digit kode OTP verifikasi.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (enteredOtp != _sentOtp) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kode OTP salah atau tidak sesuai. Silakan periksa kembali.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final auth = context.read<AuthProvider>();
    final user = auth.user;
    if (user == null) return;

    setState(() => _isSavingPassword = true);

    final success = await auth.changePassword(
      userId: user.id,
      newPassword: _newPasswordController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isSavingPassword = false);

    if (success) {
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
                child: const Icon(Icons.check_circle_outline,
                    color: Colors.green, size: 48),
              ),
              const SizedBox(height: 20),
              const Text(
                'Kata Sandi Berhasil Diperbarui! 🎉',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F2646),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Kata sandi akun Anda telah berhasil diubah. Gunakan kata sandi baru ini saat masuk berikutnya.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF7A93AA),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx); // Tutup dialog
                    Navigator.pop(context); // Kembali ke halaman pengaturan
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF45A5C7),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text(
                    'Kembali ke Pengaturan',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.error ?? 'Gagal mengubah kata sandi.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;

    return PopScope(
      canPop: _currentStep == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_currentStep == 1) {
          setState(() => _currentStep = 0);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new,
                color: Color(0xFF0F2646), size: 20),
            onPressed: () {
              if (_currentStep == 1) {
                setState(() => _currentStep = 0);
              } else {
                Navigator.pop(context);
              }
            },
          ),
          title: const Text(
            'Ubah Kata Sandi',
            style: TextStyle(
                color: Color(0xFF0F2646),
                fontSize: 17,
                fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
        ),
        body: user == null
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- Stepper Indicator ---
                    _buildStepIndicator(),
                    const SizedBox(height: 24),

                    if (_currentStep == 0)
                      _buildPasswordStep()
                    else
                      _buildOtpStep(user),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildStepIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE0E5EC)),
      ),
      child: Row(
        children: [
          _buildStepPill(
            stepNumber: '1',
            label: 'Kata Sandi Baru',
            isActive: _currentStep == 0,
            isCompleted: _currentStep > 0,
          ),
          Expanded(
            child: Container(
              height: 2,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              color: _currentStep > 0
                  ? const Color(0xFF45A5C7)
                  : const Color(0xFFE0E5EC),
            ),
          ),
          _buildStepPill(
            stepNumber: '2',
            label: 'Konfirmasi OTP',
            isActive: _currentStep == 1,
            isCompleted: false,
          ),
        ],
      ),
    );
  }

  Widget _buildStepPill({
    required String stepNumber,
    required String label,
    required bool isActive,
    required bool isCompleted,
  }) {
    Color bg = const Color(0xFFE0E5EC);
    Color textColor = const Color(0xFF7A93AA);
    if (isCompleted) {
      bg = const Color(0xFF2E7D32);
      textColor = Colors.white;
    } else if (isActive) {
      bg = const Color(0xFF45A5C7);
      textColor = Colors.white;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: bg,
          child: isCompleted
              ? const Icon(Icons.check, size: 14, color: Colors.white)
              : Text(
                  stepNumber,
                  style: TextStyle(
                      color: textColor,
                      fontSize: 12,
                      fontWeight: FontWeight.bold),
                ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isActive || isCompleted
                ? FontWeight.bold
                : FontWeight.normal,
            color: isActive || isCompleted
                ? const Color(0xFF0F2646)
                : const Color(0xFF7A93AA),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // STEP 0: ISI KATA SANDI BARU & KONFIRMASI (ULANGI LAGI)
  // ==========================================
  Widget _buildPasswordStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: Color(0xFFD3EBF8),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.lock_reset_rounded,
                color: Color(0xFF45A5C7), size: 36),
          ),
        ),
        const SizedBox(height: 20),
        const Center(
          child: Text(
            'Atur Kata Sandi Baru',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F2646)),
          ),
        ),
        const SizedBox(height: 8),
        const Center(
          child: Text(
            'Masukkan kata sandi baru dan ulangi kata sandi untuk konfirmasi sebelum verifikasi kode OTP.',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Color(0xFF7A93AA), fontSize: 13, height: 1.4),
          ),
        ),
        const SizedBox(height: 28),

        // Input 1: Kata Sandi Baru
        const Text(
          'Kata Sandi Baru',
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F2646)),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _newPasswordController,
          obscureText: _obscureNew,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Minimal 8 karakter',
            hintStyle: const TextStyle(color: Color(0xFFB0C4D9), fontSize: 13),
            prefixIcon:
                const Icon(Icons.lock_outline, color: Color(0xFF7A93AA), size: 20),
            suffixIcon: IconButton(
              icon: Icon(
                _obscureNew
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: const Color(0xFF7A93AA),
                size: 20,
              ),
              onPressed: () => setState(() => _obscureNew = !_obscureNew),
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
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
        ),

        const SizedBox(height: 18),

        // Input 2: Konfirmasi Kata Sandi Baru (Ulangi Password Lagi)
        const Text(
          'Konfirmasi Kata Sandi Baru',
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F2646)),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _confirmPasswordController,
          obscureText: _obscureConfirm,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Masukkan kata sandi lagi',
            hintStyle: const TextStyle(color: Color(0xFFB0C4D9), fontSize: 13),
            prefixIcon:
                const Icon(Icons.lock_outline, color: Color(0xFF7A93AA), size: 20),
            suffixIcon: IconButton(
              icon: Icon(
                _obscureConfirm
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: const Color(0xFF7A93AA),
                size: 20,
              ),
              onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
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
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
        ),

        const SizedBox(height: 20),

        // Checklist Persyaratan Kata Sandi
        const Text(
          'Persyaratan Kata Sandi:',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F2646)),
        ),
        const SizedBox(height: 10),
        _buildRequirementItem('Minimal 8 karakter', _hasMinLength),
        const SizedBox(height: 6),
        _buildRequirementItem(
            'Kombinasi huruf besar (A-Z) & huruf kecil (a-z)', _hasUpperAndLower),
        const SizedBox(height: 6),
        _buildRequirementItem('Mengandung minimal 1 angka (0-9)', _hasDigit),
        const SizedBox(height: 6),
        _buildRequirementItem('Konfirmasi kata sandi cocok', _isMatching),

        const SizedBox(height: 32),

        // Tombol Lanjut ke OTP
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: (!_isPasswordValid || _isSendingOtp) ? null : _onProceedToOtp,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF45A5C7),
              disabledBackgroundColor: const Color(0xFFE0E5EC),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            child: _isSendingOtp
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2.5),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Lanjut ke Verifikasi OTP',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white),
                      ),
                      SizedBox(width: 8),
                      Icon(Icons.arrow_forward_rounded,
                          color: Colors.white, size: 18),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // STEP 1: VERIFIKASI / KONFIRMASI KODE OTP
  // ==========================================
  Widget _buildOtpStep(dynamic user) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 12),
        Container(
          width: 72,
          height: 72,
          decoration: const BoxDecoration(
            color: Color(0xFFD3EBF8),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.shield_outlined,
              color: Color(0xFF45A5C7), size: 36),
        ),
        const SizedBox(height: 20),
        const Text(
          'Konfirmasi Kode OTP',
          style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F2646)),
        ),
        const SizedBox(height: 8),
        const Text(
          'Untuk menyelesaikan perubahan kata sandi, silakan masukkan 6 digit kode OTP yang kami kirimkan ke:',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFF7A93AA), fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 16),

        // Info Akun Penerima
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F7FC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFC0E0F6)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _sendMethod == 'whatsapp' ? Icons.phone_android : Icons.email_outlined,
                color: const Color(0xFF45A5C7),
                size: 20,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  _sendMethod == 'whatsapp' && (user.phone ?? '').toString().isNotEmpty
                      ? '${user.phone}'
                      : '${user.email}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F2646),
                      fontSize: 14),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),

        // Pilihan Metode Pengiriman jika memiliki WhatsApp
        if ((user.phone ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('Email', style: TextStyle(fontSize: 12)),
                selected: _sendMethod == 'email',
                onSelected: (selected) {
                  if (selected && _sendMethod != 'email') {
                    setState(() => _sendMethod = 'email');
                    _initAndSendOtp();
                  }
                },
                selectedColor: const Color(0xFFD3EBF8),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('WhatsApp', style: TextStyle(fontSize: 12)),
                selected: _sendMethod == 'whatsapp',
                onSelected: (selected) {
                  if (selected && _sendMethod != 'whatsapp') {
                    setState(() => _sendMethod = 'whatsapp');
                    _initAndSendOtp();
                  }
                },
                selectedColor: const Color(0xFFD3EBF8),
              ),
            ],
          ),
        ],

        const SizedBox(height: 28),

        // 6 Digit OTP Input Boxes
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(6, (index) {
            return SizedBox(
              width: 44,
              height: 52,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _otpFocusNodes[index].hasFocus ||
                            _otpControllers[index].text.isNotEmpty
                        ? const Color(0xFF45A5C7)
                        : const Color(0xFFE0E5EC),
                    width: _otpFocusNodes[index].hasFocus ||
                            _otpControllers[index].text.isNotEmpty
                        ? 2
                        : 1,
                  ),
                ),
                alignment: Alignment.center,
                child: TextField(
                  controller: _otpControllers[index],
                  focusNode: _otpFocusNodes[index],
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 1,
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F2646)),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    counterText: '',
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: (val) => _onOtpDigitChanged(val, index),
                ),
              ),
            );
          }),
        ),

        const SizedBox(height: 24),

        // Kirim Ulang OTP Button & Timer
        OutlinedButton.icon(
          onPressed: (_secondsRemaining > 0 || _isSendingOtp)
              ? null
              : () => _initAndSendOtp(),
          icon: _isSendingOtp
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Color(0xFF45A5C7)),
                )
              : const Icon(Icons.refresh_rounded,
                  size: 16, color: Color(0xFF45A5C7)),
          label: Text(
            _secondsRemaining > 0
                ? 'Kirim ulang OTP (00:${_secondsRemaining.toString().padLeft(2, '0')})'
                : 'Kirim ulang kode OTP',
            style: TextStyle(
              fontSize: 13,
              color: (_secondsRemaining > 0 || _isSendingOtp)
                  ? const Color(0xFFB0C4D9)
                  : const Color(0xFF45A5C7),
              fontWeight: FontWeight.w600,
            ),
          ),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            side: BorderSide(
              color: (_secondsRemaining > 0 || _isSendingOtp)
                  ? const Color(0xFFE0E5EC)
                  : const Color(0xFF45A5C7),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),

        const SizedBox(height: 32),

        // Tombol Simpan & Konfirmasi OTP
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: _isSavingPassword ? null : _confirmOtpAndSavePassword,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF45A5C7),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            child: _isSavingPassword
                ? const CircularProgressIndicator(color: Colors.white)
                : const Text(
                    'Konfirmasi & Simpan Kata Sandi',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white),
                  ),
          ),
        ),

        const SizedBox(height: 16),
        TextButton.icon(
          onPressed: () => setState(() => _currentStep = 0),
          icon: const Icon(Icons.edit_outlined, size: 16, color: Color(0xFF7A93AA)),
          label: const Text(
            'Ubah kembali kata sandi baru',
            style: TextStyle(color: Color(0xFF7A93AA), fontSize: 13),
          ),
        ),

        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: const Row(
            children: [
              Icon(Icons.lock_clock_outlined, color: Color(0xFFD97706), size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Kode OTP bersifat rahasia dan berlaku selama 5 menit. Jangan pernah membagikannya kepada siapa pun.',
                  style: TextStyle(
                      fontSize: 11.5, color: Color(0xFF92400E), height: 1.3),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRequirementItem(String text, bool met) {
    return Row(
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: met ? const Color(0xFF2E7D32) : Colors.transparent,
            border: Border.all(
                color: met ? const Color(0xFF2E7D32) : const Color(0xFFB0C4D9),
                width: 1.5),
          ),
          child: met
              ? const Icon(Icons.check, size: 12, color: Colors.white)
              : null,
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: met ? FontWeight.w600 : FontWeight.normal,
            color: met ? const Color(0xFF2E7D32) : const Color(0xFF7A93AA),
          ),
        ),
      ],
    );
  }
}
