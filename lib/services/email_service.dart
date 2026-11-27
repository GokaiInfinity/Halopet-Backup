import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';
import 'package:shared_preferences/shared_preferences.dart';

class EmailService {
  static const String _prefSmtpUser = 'halopet_smtp_user';
  static const String _prefSmtpPass = 'halopet_smtp_pass';
  static const String _prefSmtpSender = 'halopet_smtp_sender_name';

  static Future<Map<String, String>> getSmtpConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUser = prefs.getString(_prefSmtpUser)?.trim() ?? '';
    final savedPass = prefs.getString(_prefSmtpPass)?.trim() ?? '';
    final savedSender = prefs.getString(_prefSmtpSender)?.trim() ?? '';

    final envUser = dotenv.env['SMTP_USER']?.trim() ?? '';
    final envPass = dotenv.env['SMTP_PASS']?.trim() ?? '';
    final envSender = dotenv.env['SMTP_SENDER_NAME']?.trim() ?? '';

    final user = savedUser.isNotEmpty ? savedUser : envUser;
    final pass = savedPass.isNotEmpty ? savedPass : envPass;
    final senderName = savedSender.isNotEmpty
        ? savedSender
        : (envSender.isNotEmpty ? envSender : 'HaloPet Indonesia');

    return {
      'user': user,
      'pass': pass.replaceAll(' ', ''),
      'senderName': senderName,
      'host': dotenv.env['SMTP_HOST']?.trim() ?? 'smtp.gmail.com',
      'port': dotenv.env['SMTP_PORT']?.trim() ?? '587',
    };
  }

  static Future<void> saveSmtpConfig({
    required String user,
    required String pass,
    String? senderName,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefSmtpUser, user.trim());
    await prefs.setString(_prefSmtpPass, pass.replaceAll(' ', '').trim());
    if (senderName != null && senderName.trim().isNotEmpty) {
      await prefs.setString(_prefSmtpSender, senderName.trim());
    }
  }

  static Future<bool> isSmtpConfigured() async {
    final cfg = await getSmtpConfig();
    return cfg['user']!.isNotEmpty && cfg['pass']!.isNotEmpty;
  }

  /// Menampilkan dialog konfigurasi SMTP Gmail jika kredensial SMTP belum diatur di .env maupun SharedPreferences.
  static Future<bool> ensureSmtpConfigured(BuildContext context) async {
    if (await isSmtpConfigured()) return true;
    if (!context.mounted) return false;

    final cfg = await getSmtpConfig();
    final emailCtrl = TextEditingController(text: cfg['user']);
    final passCtrl = TextEditingController(text: cfg['pass']);
    bool obscure = true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.mark_email_read_outlined, color: Color(0xFF45A5C7)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Konfigurasi Email Pengirim (SMTP)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F2646)),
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
                  'Agar email penerimaan/penolakan registrasi dapat terkirim ke kotak masuk pendaftar, masukkan akun Gmail Pengirim dan 16-digit Sandi Aplikasi (App Password) Google Anda.\n\nPengaturan ini cukup diisi sekali dan akan tersimpan otomatis.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF7A93AA), height: 1.4),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Email Gmail Pengirim',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    hintText: 'contoh: halopet.id@gmail.com',
                    hintStyle: const TextStyle(fontSize: 12, color: Colors.grey),
                    prefixIcon: const Icon(Icons.email_outlined, size: 18, color: Color(0xFF45A5C7)),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'App Password Gmail (16 Digit)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: passCtrl,
                  obscureText: obscure,
                  decoration: InputDecoration(
                    hintText: '16 digit sandi aplikasi Google',
                    hintStyle: const TextStyle(fontSize: 12, color: Colors.grey),
                    prefixIcon: const Icon(Icons.key_outlined, size: 18, color: Color(0xFF45A5C7)),
                    suffixIcon: IconButton(
                      icon: Icon(obscure ? Icons.visibility_off : Icons.visibility, size: 18),
                      onPressed: () => setDialogState(() => obscure = !obscure),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Lewati', style: TextStyle(color: Color(0xFF7A93AA))),
            ),
            ElevatedButton(
              onPressed: () async {
                final u = emailCtrl.text.trim();
                final p = passCtrl.text.replaceAll(' ', '').trim();
                if (u.isEmpty || p.isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      content: Text('Harap isi Email Gmail dan App Password.'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }
                await saveSmtpConfig(user: u, pass: p);
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF45A5C7),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text(
                'Simpan & Kirim Email',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );

    return saved == true;
  }

  /// Mengirim email pemberitahuan bahwa registrasi berhasil dan sedang menunggu verifikasi admin.
  static Future<bool> sendPendingVerificationEmail({
    required String toEmail,
    required String name,
    required String role, // 'doctor' or 'admin'
  }) async {
    final isDoctor = role.toLowerCase() == 'doctor';
    final roleName = isDoctor ? 'Dokter Hewan' : 'Administrator';
    final roleSalutation = isDoctor ? 'Drh. $name' : name;

    final subject = '[HaloPet] Pendaftaran Akun $roleName Berhasil - Menunggu Verifikasi';

    final htmlContent = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #F8FAFC; margin: 0; padding: 24px; color: #1E293B; }
    .card { max-width: 580px; margin: 0 auto; background: #ffffff; border-radius: 16px; border: 1px solid #E2E8F0; overflow: hidden; box-shadow: 0 4px 6px -1px rgba(0,0,0,0.05); }
    .header { background: linear-gradient(135deg, #45A5C7 0%, #2B7A9B 100%); padding: 32px 24px; text-align: center; color: white; }
    .header h1 { margin: 0; font-size: 24px; font-weight: 700; }
    .header p { margin: 8px 0 0 0; opacity: 0.9; font-size: 14px; }
    .content { padding: 32px 24px; line-height: 1.6; }
    .status-badge { display: inline-block; background-color: #FEF3C7; color: #92400E; font-weight: 600; padding: 6px 14px; border-radius: 20px; font-size: 13px; margin-bottom: 20px; }
    .info-box { background: #F1F5F9; border-radius: 12px; padding: 16px; margin: 20px 0; font-size: 14px; }
    .info-row { display: flex; justify-content: space-between; margin-bottom: 8px; }
    .info-row:last-child { margin-bottom: 0; }
    .info-label { color: #64748B; font-weight: 500; }
    .info-value { color: #0F172A; font-weight: 600; text-align: right; }
    .notice { background: #EFF6FF; border-left: 4px solid #3B82F6; padding: 12px 16px; border-radius: 4px; font-size: 13px; color: #1E40AF; margin: 20px 0; }
    .footer { text-align: center; padding: 24px; font-size: 12px; color: #94A3B8; background: #F8FAFC; border-top: 1px solid #E2E8F0; }
  </style>
</head>
<body>
  <div class="card">
    <div class="header">
      <h1>HaloPet</h1>
      <p>Layanan Telemedisin & Kesehatan Hewan Peliharaan</p>
    </div>
    <div class="content">
      <span class="status-badge">⏳ Menunggu Verifikasi Admin</span>
      <h2 style="margin-top: 0; color: #0F172A; font-size: 20px;">Halo, $roleSalutation!</h2>
      <p>Terima kasih telah mendaftarkan diri sebagai <strong>$roleName</strong> di platform HaloPet.</p>
      <p>Pendaftaran akun Anda telah berhasil kami terima. Untuk menjaga standar keamanan dan kualitas layanan kami, data dan dokumen pendaftaran Anda saat ini sedang dalam proses verifikasi oleh <strong>Pemilik / Tim Administrator HaloPet</strong>.</p>
      
      <div class="info-box">
        <div class="info-row">
          <span class="info-label">Nama Terdaftar:</span>
          <span class="info-value">$name</span>
        </div>
        <div class="info-row">
          <span class="info-label">Email Akun:</span>
          <span class="info-value">$toEmail</span>
        </div>
        <div class="info-row">
          <span class="info-label">Peran (Role):</span>
          <span class="info-value">$roleName</span>
        </div>
        <div class="info-row">
          <span class="info-label">Status Akun:</span>
          <span class="info-value" style="color: #D97706;">Belum Diverifikasi</span>
        </div>
      </div>

      <div class="notice">
        <strong>Catatan Penting:</strong> Anda belum dapat masuk atau menggunakan fitur layanan sampai akun Anda disetujui. Kami akan segera mengirimkan email pemberitahuan begitu proses verifikasi selesai.
      </div>

      <p style="margin-bottom: 0;">Salam hangat,<br><strong>Tim HaloPet Indonesia</strong></p>
    </div>
    <div class="footer">
      Email ini dibuat secara otomatis oleh sistem HaloPet. Harap jangan membalas email ini secara langsung.
    </div>
  </div>
</body>
</html>
''';

    return _sendMail(
      toEmail: toEmail,
      subject: subject,
      htmlContent: htmlContent,
      description: 'Pending Verification Email to $toEmail ($role)',
    );
  }

  /// Mengirim email notifikasi ketika registrasi diterima/diaktifkan (isApproved = true)
  /// atau ditolak/dinonaktifkan (isApproved = false).
  static Future<bool> sendVerificationResultEmail({
    required String toEmail,
    required String name,
    required String role, // 'doctor' or 'admin'
    required bool isApproved,
    bool isRejection = false,
    String? reason,
  }) async {
    final isDoctor = role.toLowerCase() == 'doctor';
    final roleName = isDoctor ? 'Dokter Hewan' : 'Administrator';
    final roleSalutation = isDoctor ? 'Drh. $name' : name;

    final subject = isApproved
        ? '[HaloPet] Selamat! Registrasi Akun $roleName Anda Diterima & Aktif 🎉'
        : (isRejection
            ? '[HaloPet] Pemberitahuan Penolakan Registrasi Akun $roleName HaloPet'
            : '[HaloPet] Pemberitahuan Status Akun $roleName HaloPet');

    final badgeColor = isApproved ? '#DCFCE7' : '#FEE2E2';
    final badgeTextColor = isApproved ? '#166534' : '#991B1B';
    final badgeText = isApproved
        ? '✅ Registrasi Diterima & Akun Aktif'
        : (isRejection
            ? '❌ Registrasi Akun Ditolak'
            : '⚠️ Akun Dinonaktifkan Sementara');

    final statusValueText = isApproved
        ? 'Aktif (Terverifikasi)'
        : (isRejection ? 'Ditolak' : 'Non-Aktif');
    final statusValueColor = isApproved ? '#166534' : '#DC2626';

    final messageBody = isApproved
        ? (isDoctor
            ? '<p>Kabar gembira! Pengajuan registrasi akun <strong>Dokter Hewan</strong> Anda telah <strong>DITERIMA, DIVERIFIKASI, dan DIAKTIFKAN</strong> oleh Tim Administrator HaloPet. Anda sekarang sudah dapat masuk (login) ke aplikasi HaloPet, mengatur jadwal praktik, dan mulai melayani konsultasi pasien.</p>'
            : '<p>Kabar gembira! Pengajuan registrasi akun <strong>Administrator</strong> Anda telah <strong>DITERIMA, DIVERIFIKASI, dan DIAKTIFKAN</strong>. Anda sekarang sudah dapat masuk (login) ke aplikasi dan mengakses dashboard manajemen HaloPet.</p>')
        : (isRejection
            ? '<p>Mohon maaf, setelah melakukan pemeriksaan terhadap data dan dokumen persyaratan yang dilampirkan, pengajuan registrasi akun <strong>$roleName</strong> Anda di platform HaloPet saat ini <strong>DITOLAK / BELUM DAPAT DISETUJUI</strong> oleh Tim Administrator HaloPet.</p>'
            : '<p>Mohon maaf, status akun <strong>$roleName</strong> Anda saat ini telah <strong>dinonaktifkan sementara</strong> oleh Administrator HaloPet.</p>');

    final infoBox = '''
      <div style="background: #F1F5F9; border-radius: 12px; padding: 16px; margin: 20px 0; font-size: 14px;">
        <div style="margin-bottom: 8px;">
          <span style="color: #64748B; font-weight: 500;">Nama Terdaftar: </span>
          <strong style="color: #0F172A;">$name</strong>
        </div>
        <div style="margin-bottom: 8px;">
          <span style="color: #64748B; font-weight: 500;">Email Akun: </span>
          <strong style="color: #0F172A;">$toEmail</strong>
        </div>
        <div style="margin-bottom: 8px;">
          <span style="color: #64748B; font-weight: 500;">Peran (Role): </span>
          <strong style="color: #0F172A;">$roleName</strong>
        </div>
        <div>
          <span style="color: #64748B; font-weight: 500;">Status Keputusan: </span>
          <strong style="color: $statusValueColor;">$statusValueText</strong>
        </div>
      </div>
    ''';

    final reasonBlock = (reason != null && reason.trim().isNotEmpty)
        ? (isApproved
            ? '''
        <div style="background: #F0FDF4; border-left: 4px solid #22C55E; padding: 12px 16px; border-radius: 4px; font-size: 13px; color: #14532D; margin: 16px 0;">
          <strong>💬 Komentar / Catatan Penerimaan Admin:</strong><br>${reason.trim()}
        </div>
        '''
            : '''
        <div style="background: #FFF1F2; border-left: 4px solid #F43F5E; padding: 12px 16px; border-radius: 4px; font-size: 13px; color: #881337; margin: 16px 0;">
          <strong>💬 Alasan Penolakan / Catatan Admin:</strong><br>${reason.trim()}
        </div>
        ''')
        : '';

    final ctaBlock = isApproved
        ? '''
        <div style="text-align: center; margin: 28px 0;">
          <a href="#" style="background: #45A5C7; color: white; padding: 12px 28px; border-radius: 8px; text-decoration: none; font-weight: bold; display: inline-block;">Masuk ke Aplikasi HaloPet</a>
        </div>
        '''
        : '''
        <p style="font-size: 13px; color: #64748B;">Jika Anda ingin mengajukan ulang pendaftaran dengan dokumen yang telah diperbaiki atau membutuhkan informasi lebih lanjut, silakan hubungi tim dukungan HaloPet.</p>
        ''';

    final htmlContent = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #F8FAFC; margin: 0; padding: 24px; color: #1E293B; }
    .card { max-width: 580px; margin: 0 auto; background: #ffffff; border-radius: 16px; border: 1px solid #E2E8F0; overflow: hidden; box-shadow: 0 4px 6px -1px rgba(0,0,0,0.05); }
    .header { background: linear-gradient(135deg, #45A5C7 0%, #2B7A9B 100%); padding: 32px 24px; text-align: center; color: white; }
    .header h1 { margin: 0; font-size: 24px; font-weight: 700; }
    .content { padding: 32px 24px; line-height: 1.6; }
    .status-badge { display: inline-block; background-color: $badgeColor; color: $badgeTextColor; font-weight: 600; padding: 6px 14px; border-radius: 20px; font-size: 13px; margin-bottom: 20px; }
    .footer { text-align: center; padding: 24px; font-size: 12px; color: #94A3B8; background: #F8FAFC; border-top: 1px solid #E2E8F0; }
  </style>
</head>
<body>
  <div class="card">
    <div class="header">
      <h1>HaloPet</h1>
      <p>Layanan Telemedisin & Kesehatan Hewan Peliharaan</p>
    </div>
    <div class="content">
      <span class="status-badge">$badgeText</span>
      <h2 style="margin-top: 0; color: #0F172A; font-size: 20px;">Halo, $roleSalutation!</h2>
      $messageBody
      $infoBox
      $reasonBlock
      $ctaBlock
      <p style="margin-bottom: 0;">Salam hangat,<br><strong>Tim HaloPet Indonesia</strong></p>
    </div>
    <div class="footer">
      Email ini dibuat secara otomatis oleh sistem HaloPet. Harap jangan membalas email ini secara langsung.
    </div>
  </div>
</body>
</html>
''';

    return _sendMail(
      toEmail: toEmail,
      subject: subject,
      htmlContent: htmlContent,
      description: 'Verification Result (approved=$isApproved, rejection=$isRejection) to $toEmail ($role)',
    );
  }

  /// Mengirim email kode verifikasi OTP (misal untuk Ubah Kata Sandi atau Verifikasi Akun).
  static Future<bool> sendOtpEmail({
    required String toEmail,
    required String name,
    required String otpCode,
    String purpose = 'Ubah Kata Sandi',
  }) async {
    final subject = '[HaloPet] Kode OTP Verifikasi $purpose: $otpCode';
    final htmlContent = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #F8FAFC; margin: 0; padding: 24px; color: #1E293B; }
    .card { max-width: 520px; margin: 0 auto; background: #ffffff; border-radius: 16px; border: 1px solid #E2E8F0; overflow: hidden; box-shadow: 0 4px 6px -1px rgba(0,0,0,0.05); }
    .header { background: linear-gradient(135deg, #45A5C7 0%, #2B7A9B 100%); padding: 28px 24px; text-align: center; color: white; }
    .header h1 { margin: 0; font-size: 22px; font-weight: 700; }
    .header p { margin: 6px 0 0 0; opacity: 0.9; font-size: 13px; }
    .content { padding: 28px 24px; line-height: 1.6; }
    .otp-box { background: #F0F7FC; border: 2px dashed #45A5C7; border-radius: 12px; padding: 20px; text-align: center; margin: 24px 0; }
    .otp-code { font-size: 32px; font-weight: 800; letter-spacing: 8px; color: #0F2646; font-family: monospace; }
    .notice { background: #FFFBEB; border-left: 4px solid #F59E0B; padding: 12px 16px; border-radius: 4px; font-size: 13px; color: #92400E; margin: 20px 0; }
    .footer { text-align: center; padding: 20px; font-size: 12px; color: #94A3B8; background: #F8FAFC; border-top: 1px solid #E2E8F0; }
  </style>
</head>
<body>
  <div class="card">
    <div class="header">
      <h1>HaloPet</h1>
      <p>Layanan Telemedisin & Kesehatan Hewan Peliharaan</p>
    </div>
    <div class="content">
      <h2 style="margin-top: 0; color: #0F172A; font-size: 18px;">Halo, $name!</h2>
      <p>Kami menerima permintaan untuk <strong>$purpose</strong> pada akun HaloPet Anda. Gunakan kode OTP di bawah ini untuk melanjutkan:</p>
      
      <div class="otp-box">
        <div style="font-size: 12px; color: #7A93AA; font-weight: 600; margin-bottom: 8px; text-transform: uppercase;">Kode Verifikasi OTP</div>
        <div class="otp-code">$otpCode</div>
        <div style="font-size: 12px; color: #7A93AA; margin-top: 8px;">Berlaku selama 5 menit</div>
      </div>

      <div class="notice">
        <strong>⚠️ Peringatan Keamanan:</strong> Jangan berikan kode OTP ini kepada siapa pun, termasuk pihak yang mengatasnamakan HaloPet. Petugas kami tidak pernah meminta kode OTP Anda.
      </div>

      <p style="font-size: 13px; color: #64748B;">Jika Anda tidak merasa melakukan permintaan ini, segera periksa keamanan akun Anda.</p>
      <p style="margin-bottom: 0;">Salam hangat,<br><strong>Tim Keamanan HaloPet</strong></p>
    </div>
    <div class="footer">
      Email ini dikirimkan secara otomatis. Harap jangan membalas email ini.
    </div>
  </div>
</body>
</html>
''';

    return _sendMail(
      toEmail: toEmail,
      subject: subject,
      htmlContent: htmlContent,
      description: 'OTP Email ($purpose) to $toEmail',
    );
  }

  static Future<bool> _sendMail({
    required String toEmail,
    required String subject,
    required String htmlContent,
    required String description,
  }) async {
    final cfg = await getSmtpConfig();
    final user = cfg['user'] ?? '';
    final pass = cfg['pass'] ?? '';
    final host = cfg['host'] ?? 'smtp.gmail.com';
    final port = int.tryParse(cfg['port'] ?? '587') ?? 587;
    final senderName = cfg['senderName'] ?? 'HaloPet Indonesia';

    if (user.isEmpty || pass.isEmpty) {
      debugPrint('[EmailService] SMTP credentials not configured. Skipping real send.');
      debugPrint('[EmailService Mock Delivery] To: $toEmail | Subject: $subject');
      return false;
    }

    final SmtpServer smtpServer = host.toLowerCase().contains('gmail')
        ? gmail(user, pass)
        : SmtpServer(
            host,
            port: port,
            ssl: port == 465,
            allowInsecure: true,
            username: user,
            password: pass,
          );

    try {
      final message = Message()
        ..from = Address(user, senderName)
        ..recipients.add(toEmail.trim())
        ..subject = subject
        ..html = htmlContent;

      final sendReport = await send(message, smtpServer);
      debugPrint('[EmailService] Successfully sent "$description": $sendReport');
      return true;
    } catch (e) {
      debugPrint('[EmailService] Error sending email "$description": $e');
      return false;
    }
  }
}
