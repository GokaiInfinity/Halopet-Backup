import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/database_helper.dart';
import '../models/models.dart';

class AuthProvider extends ChangeNotifier {
  AppUser? user;
  bool loading = false;
  String? error;

  void clearError() {
    if (error != null) {
      error = null;
      notifyListeners();
    }
  }

  void setLoading(bool value) {
    if (loading != value) {
      loading = value;
      notifyListeners();
    }
  }

  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getInt('user_id');
    if (id == null) return;
    user = AppUser(
        id: id,
        name: prefs.getString('name') ?? '',
        email: prefs.getString('email') ?? '',
        phone: prefs.getString('phone') ?? '',
        role: prefs.getString('role') ?? 'owner',
        photo: prefs.getString('photo') ?? '',
        bankName: prefs.getString('bank_name') ?? '',
        bankAccount: prefs.getString('bank_account') ?? '',
        bankAccountName: prefs.getString('bank_account_name') ?? '');
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final cleanEmail = email.trim().toLowerCase();
      final db = await DatabaseHelper.instance.database;

      // 1. Cek kecocokan langsung dengan tabel public.users (password_hash SHA-256)
      Map<String, Object?>? matchedRow =
          await DatabaseHelper.instance.login(cleanEmail, password);

      // 2. Sinkronisasi sesi Supabase Auth (jika tersedia)
      final supabaseEmail = (matchedRow?['email']?.toString().trim().toLowerCase().isNotEmpty == true)
          ? matchedRow!['email'].toString().trim().toLowerCase()
          : cleanEmail;
      AuthException? supabaseAuthError;
      try {
        final AuthResponse res = await Supabase.instance.client.auth.signInWithPassword(
          email: supabaseEmail,
          password: password,
        );
        if (matchedRow == null && res.user != null) {
          final rows = await db.query('users', where: 'LOWER(email) = ?', whereArgs: [supabaseEmail]);
          if (rows.isNotEmpty) {
            matchedRow = rows.first;
          }
        }
      } on AuthException catch (e) {
        supabaseAuthError = e;
      } catch (_) {
        // Lanjutkan jika sudah cocok di tabel public.users
      }

      if (matchedRow == null) {
        if (supabaseAuthError != null) {
          if (supabaseAuthError.message.toLowerCase().contains('invalid login credentials')) {
            error = 'Email atau kata sandi yang Anda masukkan salah.';
          } else {
            error = supabaseAuthError.message;
          }
        } else {
          error = 'Email atau kata sandi yang Anda masukkan salah.';
        }
        return false;
      }

      final rows = [matchedRow];
      user = AppUser.fromMap(rows.first);

      // Verifikasi status akun admin oleh admin lain
      if (user!.role == 'admin') {
        final verifiedVal = rows.first['verified'];
        final isRejected = (verifiedVal == -1 || verifiedVal == '-1');
        final isVerified = (verifiedVal == null || verifiedVal == 1 || verifiedVal == true);
        if (isRejected) {
          error = 'Pendaftaran akun Admin Anda telah ditolak oleh Administrator. Silakan periksa email Anda atau hubungi Admin utama.';
          user = null;
          try {
            await Supabase.instance.client.auth.signOut();
          } catch (_) {}
          return false;
        }
        if (!isVerified) {
          error = 'Akun Admin Anda belum diverifikasi oleh Admin lain. Mohon menunggu persetujuan verifikasi sebelum dapat masuk ke sistem.';
          user = null;
          try {
            await Supabase.instance.client.auth.signOut();
          } catch (_) {}
          return false;
        }
      }

      // Verifikasi status akun dokter oleh admin
      if (user!.role == 'doctor') {
        final docRows = await db.query('doctors', where: 'user_id = ?', whereArgs: [user!.id]);
        bool isDocVerified = false;
        bool isDocRejected = false;
        if (docRows.isNotEmpty) {
          final docVerified = docRows.first['verified'];
          isDocVerified = (docVerified == 1 || docVerified == true);
          isDocRejected = (docVerified == -1 || docVerified == '-1');
        } else {
          final userVerified = rows.first['verified'];
          isDocVerified = (userVerified == 1 || userVerified == true);
          isDocRejected = (userVerified == -1 || userVerified == '-1');
        }

        if (isDocRejected) {
          error = 'Pendaftaran akun Dokter Anda telah ditolak oleh Admin. Silakan periksa email Anda untuk informasi lebih lanjut.';
          user = null;
          try {
            await Supabase.instance.client.auth.signOut();
          } catch (_) {}
          return false;
        }

        if (!isDocVerified) {
          error = 'Akun Dokter Anda belum diverifikasi oleh Admin. Mohon menunggu persetujuan verifikasi dokumen sebelum dapat masuk ke sistem.';
          user = null;
          try {
            await Supabase.instance.client.auth.signOut();
          } catch (_) {}
          return false;
        }
      }

      await _saveSession(user!);
      return true;
    } on AuthException catch (e) {
      if (e.message.toLowerCase().contains('invalid login credentials')) {
        error = 'Email atau kata sandi yang Anda masukkan salah.';
      } else {
        error = e.message;
      }
      return false;
    } catch (e) {
      String msg = e.toString();
      if (msg.contains('SocketException') || msg.contains('timeout') || msg.contains('semaphore') || msg.contains('AuthRetryableFetchException')) {
        error = 'Koneksi ke server terputus / timeout. Periksa koneksi internet Anda.';
      } else {
        error = 'Login gagal: $msg';
      }
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> fetchProfileAfterOTP(String email) async {
    try {
      final db = await DatabaseHelper.instance.database;
      final rows = await db.query('users', where: 'LOWER(email) = ?', whereArgs: [email.toLowerCase().trim()]);
      if (rows.isNotEmpty) {
        user = AppUser.fromMap(rows.first);
        await _saveSession(user!);
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      error = 'Gagal memuat profil: $e';
      return false;
    }
  }

  Future<bool> insertUserAfterOTP(
      {required String name,
      required String email,
      required String password,
      required String phone}) async {
    try {
      await DatabaseHelper.instance.registerOwner(
          name: name, email: email, password: password, phone: phone);
      return true;
    } catch (e) {
      error = 'Gagal menyimpan data pengguna: $e';
      return false;
    }
  }

  Future<bool> insertDoctorAfterOTP({
    required String name,
    required String email,
    required String password,
    required String phone,
    String photo = '',
    String gender = 'Laki-laki',
    required String specialist,
    required String license,
    int experience = 0,
    double consultationFee = 25000,
    String bio = '',
    String clinicAddress = '',
    String birthDate = '',
    String alumnus = '',
    String suratIjin = '',
    String nik = '',
    String strvNumber = '',
    String ktaPdhi = '',
    String sipExpiry = '',
    String clinicName = '',
    String clinicCity = '',
    String ktpPhoto = '',
    String strvPhoto = '',
    String workSchedule = '',
  }) async {
    try {
      await DatabaseHelper.instance.registerDoctor(
        name: name,
        email: email,
        password: password,
        phone: phone,
        photo: photo,
        gender: gender,
        specialist: specialist,
        license: license,
        experience: experience,
        bio: bio,
        clinicAddress: clinicAddress,
        birthDate: birthDate,
        alumnus: alumnus,
        suratIjin: suratIjin,
        nik: nik,
        strvNumber: strvNumber,
        ktaPdhi: ktaPdhi,
        sipExpiry: sipExpiry,
        clinicName: clinicName,
        clinicCity: clinicCity,
        ktpPhoto: ktpPhoto,
        strvPhoto: strvPhoto,
        workSchedule: workSchedule,
        consultationFee: consultationFee,
        verified: 0,
      );
      return true;
    } catch (e) {
      error = 'Gagal menyimpan data dokter: $e';
      return false;
    }
  }

  Future<bool> insertAdminAfterOTP({
    required String name,
    required String email,
    required String password,
    required String phone,
    String nip = '',
    String department = 'Operasional',
    String suratTugas = '',
  }) async {
    try {
      await DatabaseHelper.instance.registerAdmin(
        name: name,
        email: email,
        password: password,
        phone: phone,
        nip: nip,
        department: department,
        suratTugas: suratTugas,
      );
      return true;
    } catch (e) {
      error = 'Gagal menyimpan data admin: $e';
      return false;
    }
  }

  Future<bool> register(
      {required String name,
      required String email,
      required String password,
      required String phone}) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final cleanEmail = email.toLowerCase().trim();
      final existingUser = await DatabaseHelper.instance.checkUserExisting(
        email: cleanEmail,
        phone: phone.trim(),
      );
      if (existingUser != null) {
        error = existingUser;
        return false;
      }

      // 1. Register to Supabase Auth
      await Supabase.instance.client.auth.signUp(
        email: cleanEmail,
        password: password,
      );

      return true;
    } on AuthException catch (e) {
      error = e.message;
      return false;
    } catch (e) {
      String msg = e.toString();
      if (msg.contains('SocketException') || msg.contains('timeout') || msg.contains('semaphore') || msg.contains('AuthRetryableFetchException')) {
        error = 'Koneksi ke server terputus / timeout. Periksa koneksi internet Anda.';
      } else if (msg.contains('Exception: ')) {
        error = msg.split('Exception: ').last;
      } else if (msg.contains('UNIQUE')) {
        error = 'Email sudah terdaftar.';
      } else {
        error = 'Registrasi gagal: $msg';
      }
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> sendAdminOtp({
    required String email,
    required String password,
    required String phone,
  }) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final existingUser = await DatabaseHelper.instance.checkUserExisting(
        email: email,
        phone: phone,
      );
      if (existingUser != null) {
        error = existingUser;
        return false;
      }

      try {
        await Supabase.instance.client.auth.signUp(
          email: email.toLowerCase().trim(),
          password: password,
        );
      } catch (_) {}

      return true;
    } catch (e) {
      error = 'Gagal mengirim OTP pendaftaran admin: $e';
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> sendDoctorOtp({
    required String email,
    required String password,
    required String phone,
    required String license,
  }) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      // 1. Cek duplikasi email & nomor telepon
      final existingUser = await DatabaseHelper.instance.checkUserExisting(
        email: email,
        phone: phone,
      );
      if (existingUser != null) {
        error = existingUser;
        return false;
      }

      // 2. Cek duplikasi nomor SIP
      final isLicenseExist = await DatabaseHelper.instance.checkDoctorLicenseExisting(license);
      if (isLicenseExist) {
        error = 'Nomor SIP sudah terdaftar pada sistem.';
        return false;
      }

      // 3. Request OTP via Supabase Auth SignUp
      await Supabase.instance.client.auth.signUp(
        email: email.toLowerCase().trim(),
        password: password,
      );

      return true;
    } on AuthException catch (e) {
      error = e.message;
      return false;
    } catch (e) {
      String msg = e.toString();
      if (msg.contains('SocketException') || msg.contains('timeout') || msg.contains('semaphore') || msg.contains('AuthRetryableFetchException')) {
        error = 'Koneksi ke server terputus / timeout. Periksa koneksi internet Anda.';
      } else {
        error = msg.replaceAll('Exception: ', '');
      }
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> registerDoctor({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String specialist,
    required String license,
    String gender = 'Laki-laki',
    String photo = '',
    int experience = 0,
    String bio = '',
    String clinicAddress = '',
    double consultationFee = 75000,
  }) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      // 1. Coba registrasi ke Supabase Auth jika ada koneksi
      try {
        await Supabase.instance.client.auth.signUp(
          email: email.toLowerCase().trim(),
          password: password,
        );
      } catch (_) {
        // Lanjutkan untuk lokal DB fallback
      }

      // 2. Simpan ke database users & doctors
      await DatabaseHelper.instance.registerDoctor(
        name: name,
        email: email,
        password: password,
        phone: phone,
        photo: photo,
        gender: gender,
        specialist: specialist,
        license: license,
        experience: experience,
        bio: bio,
        clinicAddress: clinicAddress,
        consultationFee: consultationFee,
        verified: 0,
      );

      return true;
    } on AuthException catch (e) {
      error = e.message;
      return false;
    } catch (e) {
      String msg = e.toString();
      if (msg.contains('Exception: ')) {
        error = msg.split('Exception: ').last;
      } else if (msg.contains('UNIQUE') || msg.contains('sudah terdaftar')) {
        error = 'Email atau nomor telepon sudah terdaftar.';
      } else {
        error = 'Registrasi dokter gagal: $msg';
      }
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    user = null;
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (e) {
      // Ignore network timeout or connection errors during signout
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _saveSession(AppUser value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('user_id', value.id);
    await prefs.setString('name', value.name);
    await prefs.setString('email', value.email);
    await prefs.setString('phone', value.phone);
    await prefs.setString('role', value.role);
    await prefs.setString('photo', value.photo);
    await prefs.setString('bank_name', value.bankName);
    await prefs.setString('bank_account', value.bankAccount);
    await prefs.setString('bank_account_name', value.bankAccountName);
  }

  Future<bool> updateProfile(
    String name,
    String phone,
    String photo, {
    String? bankName,
    String? bankAccount,
    String? bankAccountName,
  }) async {
    if (user == null) return false;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final bName = bankName ?? user!.bankName;
      final bAccount = bankAccount ?? user!.bankAccount;
      final bAccountName = bankAccountName ?? user!.bankAccountName;

      await DatabaseHelper.instance.updateUserProfile(
        user!.id,
        name,
        phone,
        photo,
        bankName: bName,
        bankAccount: bAccount,
        bankAccountName: bAccountName,
      );
      user = AppUser(
        id: user!.id,
        name: name,
        email: user!.email,
        phone: phone,
        role: user!.role,
        photo: photo,
        verified: user!.verified,
        nip: user!.nip,
        department: user!.department,
        suratTugas: user!.suratTugas,
        bankName: bName,
        bankAccount: bAccount,
        bankAccountName: bAccountName,
      );
      await _saveSession(user!);
      return true;
    } catch (e) {
      error = 'Gagal memperbarui profil: $e';
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> updateBankAccount({
    required String bankName,
    required String bankAccount,
    required String bankAccountName,
  }) async {
    if (user == null) return false;
    loading = true;
    error = null;
    notifyListeners();
    try {
      await DatabaseHelper.instance.updateUserBankAccount(
        user!.id,
        bankName: bankName,
        bankAccount: bankAccount,
        bankAccountName: bankAccountName,
      );
      user = AppUser(
        id: user!.id,
        name: user!.name,
        email: user!.email,
        phone: user!.phone,
        role: user!.role,
        photo: user!.photo,
        verified: user!.verified,
        nip: user!.nip,
        department: user!.department,
        suratTugas: user!.suratTugas,
        bankName: bankName,
        bankAccount: bankAccount,
        bankAccountName: bankAccountName,
      );
      await _saveSession(user!);
      return true;
    } catch (e) {
      error = 'Gagal menyimpan rekening: $e';
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> changePassword({
    required int userId,
    required String newPassword,
  }) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final success = await DatabaseHelper.instance.updateUserPassword(
        userId: userId,
        newPassword: newPassword,
      );
      if (!success) {
        error = 'Gagal memperbarui kata sandi di basis data.';
        return false;
      }
      try {
        await Supabase.instance.client.auth.updateUser(
          UserAttributes(password: newPassword),
        );
      } catch (e) {
        debugPrint('Supabase updateUser password error: ');
      }
      return true;
    } catch (e) {
      error = 'Terjadi kesalahan saat mengubah kata sandi: ';
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
