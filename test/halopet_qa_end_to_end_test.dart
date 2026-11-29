import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:halopet_mobile/app/app.dart';
import 'package:halopet_mobile/app/routes.dart';
import 'package:halopet_mobile/database/database_helper.dart';
import 'package:halopet_mobile/features/admin/admin_inventory_screens.dart';
import 'package:halopet_mobile/features/auth/screens/reset_password_screen.dart';
import 'package:halopet_mobile/features/doctor/doctor_add_schedule_screen.dart';
import 'package:halopet_mobile/features/owner/consultation_wizard_screen.dart';
import 'package:halopet_mobile/features/owner/monitoring_log_screen.dart';
import 'package:halopet_mobile/features/owner/telemedicine_result_screens.dart';
import 'package:halopet_mobile/providers/admin_provider.dart';
import 'package:halopet_mobile/providers/auth_provider.dart';
import 'package:halopet_mobile/providers/consultation_provider.dart';
import 'package:halopet_mobile/providers/doctor_provider.dart';
import 'package:halopet_mobile/providers/pet_provider.dart';
import 'package:halopet_mobile/services/auth_service.dart';
import 'package:halopet_mobile/services/consultation_service.dart';
import 'package:halopet_mobile/services/midtrans_service.dart';

/// Fake DatabaseHelper untuk menguji skenario duplikasi akun pada AuthService
class _DuplicateUserDbHelper implements DatabaseHelper {
  @override
  Future<String?> checkUserExisting({required String email, required String phone}) async {
    return 'Email $email sudah terdaftar.';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Fake ConsultationProvider untuk menguji widget UI tanpa koneksi DB langsung
class _FakeConsultationProvider extends ConsultationProvider {
  List<Map<String, Object?>> fakeLogs;
  Map<String, dynamic>? fakePrescription;
  int createMedicineOrderCalls = 0;

  _FakeConsultationProvider({
    this.fakeLogs = const [],
    this.fakePrescription,
  });

  @override
  Future<List<Map<String, Object?>>> getMonitoringLogs(int consultationId) async {
    return fakeLogs;
  }

  @override
  Future<Map<String, dynamic>?> getPrescription(int consultationId) async {
    return fakePrescription;
  }

  @override
  Future<int> createMedicineOrder(
    int consultationId,
    String address,
    double medPrice,
    double delFee,
  ) async {
    createMedicineOrderCalls++;
    return 99;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QA Flow 1: Autentikasi, Verifikasi Role & Reset Password', () {
    test('[QA-01] AuthService.register harus melempar UserAlreadyExistsException saat email/telepon sudah terdaftar', () async {
      final service = AuthService(_DuplicateUserDbHelper());

      await expectLater(
        () => service.register(
          name: 'Budi',
          email: 'budi@halopet.com',
          phone: '081234567890',
          password: 'Password123',
          agreeToTerms: true,
        ),
        throwsA(predicate((e) => e.toString().contains('UserAlreadyExistsException'))),
      );
    });

    test('[QA-02] AuthService.login harus menolak dokter berstatus ditolak (verified == -1)', () async {
      final service = AuthService();
      final rejectedDoctor = {
        'id': 202,
        'name': 'Drh. Ditolak',
        'email': 'rejected@halopet.com',
        'password': 'Password123',
        'role': 'doctor',
        'verified': -1,
      };

      await expectLater(
        () => service.login('rejected@halopet.com', 'Password123', userOverride: rejectedDoctor),
        throwsA(predicate((e) => e.toString().contains('AccountRejectedException'))),
      );
    });

    test('[QA-03] AuthService.login harus menolak admin belum diverifikasi (verified == 0) dan ditolak (verified == -1)', () async {
      final service = AuthService();
      final pendingAdmin = {
        'id': 301,
        'name': 'Admin Baru',
        'email': 'pendingadmin@halopet.com',
        'password': 'Password123',
        'role': 'admin',
        'verified': 0,
      };
      final rejectedAdmin = {
        'id': 302,
        'name': 'Admin Ditolak',
        'email': 'rejectedadmin@halopet.com',
        'password': 'Password123',
        'role': 'admin',
        'verified': -1,
      };

      await expectLater(
        () => service.login('pendingadmin@halopet.com', 'Password123', userOverride: pendingAdmin),
        throwsA(predicate((e) => e.toString().contains('AccountPendingVerificationException'))),
      );
      await expectLater(
        () => service.login('rejectedadmin@halopet.com', 'Password123', userOverride: rejectedAdmin),
        throwsA(predicate((e) => e.toString().contains('AccountRejectedException'))),
      );
    });

    testWidgets('[QA-04] ResetPasswordScreen harus menolak kata sandi lemah tanpa huruf besar/kecil atau angka', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => AuthProvider()),
          ],
          child: const MaterialApp(
            home: ResetPasswordScreen(email: 'user@halopet.com', userId: 1),
          ),
        ),
      );

      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(2));

      // Masukkan password 8 karakter tapi hanya huruf kecil tanpa huruf besar & angka
      await tester.enterText(fields.at(0), 'abcdefgh');
      await tester.enterText(fields.at(1), 'abcdefgh');
      await tester.pump();

      await tester.ensureVisible(find.text('Simpan kata sandi'));
      await tester.tap(find.text('Simpan kata sandi'));
      await tester.pump();

      expect(
        find.textContaining('huruf besar'),
        findsOneWidget,
        reason: 'ResetPasswordScreen harus memblokir password yang tidak memenuhi syarat huruf besar, kecil, dan angka',
      );
    });
  });

  group('QA Flow 2: Triase Darurat & Konsultasi Telemedisin', () {
    test('[QA-05] Skrining darurat harus mendeteksi gejala gawat darurat dari formAnswers kuesioner', () {
      // Skenario 1: Jawaban teks mengandung kata kunci darurat
      expect(
        ConsultationWizardScreen.evaluateEmergencyAnswers({
          'keluhan_utama': 'Anabul mengalami kejang sejak 10 menit lalu',
        }),
        isTrue,
      );

      // Skenario 2: Kemungkinan keracunan = true
      expect(
        ConsultationWizardScreen.evaluateEmergencyAnswers({
          'kemungkinan_keracunan': true,
        }),
        isTrue,
      );

      // Skenario 3: Feses berdarah / lendir = true
      expect(
        ConsultationWizardScreen.evaluateEmergencyAnswers({
          'darah_lendir_feses': true,
        }),
        isTrue,
      );

      // Skenario 4: Checkbox gejala mengandung sesak napas
      expect(
        ConsultationWizardScreen.evaluateEmergencyAnswers({
          'gejala_dialami': ['Batuk, bersin, atau sesak napas'],
        }),
        isTrue,
      );

      // Skenario 5: Keluhan ringan non-darurat
      expect(
        ConsultationWizardScreen.evaluateEmergencyAnswers({
          'keluhan_utama': 'Bulu sedikit rontok dan sering menggaruk telinga',
          'kemungkinan_keracunan': false,
          'gejala_dialami': ['Tidak ada gejala di atas'],
        }),
        isFalse,
      );
    });

    test('[QA-06] ConsultationService.triage dan VCPR edge cases', () {
      final svc = ConsultationService();

      expect(svc.triage('Anjing pingsan dan tidak sadar')['is_emergency'], isTrue);
      expect(svc.triage('Pendarahan hebat di kaki')['route'], equals(AppRoutes.emergencyVisit));
      expect(svc.triage('Gatal ringan di punggung')['is_emergency'], isFalse);

      // VCPR menolak antibiotik dari nama obat meskipun kategori tidak eksplisit
      final rx = svc.issueRx(
        consultationId: 10,
        doctorId: 2,
        medicineName: 'Amoxicillin 500mg',
        category: 'Antibiotik',
        dose: '2x1',
        qty: 6,
      );
      expect(rx['allowed'], isFalse);
    });
  });

  group('QA Flow 3: Pembayaran & Checkout Obat', () {
    test('[QA-07] MidtransService validasi boundary refund 30 menit dan kalkulasi obat kosong', () {
      final schedule = DateTime(2026, 12, 1, 10, 0);

      // Tepat 30 menit sebelum jadwal -> 100% refund
      final exact30 = MidtransService.evaluateRefundPolicy(
        scheduleTime: schedule,
        cancellationTime: schedule.subtract(const Duration(minutes: 30)),
        totalAmount: 55000,
      );
      expect(exact30['eligible'], isTrue);
      expect(exact30['refund_percentage'], equals(100));

      // 29 menit sebelum jadwal -> 0% refund
      final at29 = MidtransService.evaluateRefundPolicy(
        scheduleTime: schedule,
        cancellationTime: schedule.subtract(const Duration(minutes: 29)),
        totalAmount: 55000,
      );
      expect(at29['eligible'], isFalse);
      expect(at29['refund_percentage'], equals(0));
    });

    testWidgets('[QA-08] MedicineCheckoutScreen harus memblokir checkout jika daftar item resep kosong', (tester) async {
      final fakeProvider = _FakeConsultationProvider(
        fakePrescription: {'notes': 'Tanpa obat', 'items': []},
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ConsultationProvider>.value(value: fakeProvider),
            ChangeNotifierProvider(create: (_) => AuthProvider()),
          ],
          child: const MaterialApp(
            home: MedicineCheckoutScreen(args: {
              'id': 501,
              'pharmacy': {'name': 'Apotek Sehat', 'dist': '1.2 km'},
            }),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Jl. Melati No. 10');
      await tester.ensureVisible(find.text('Pilih Metode Pembayaran'));
      await tester.tap(find.text('Pilih Metode Pembayaran'));
      await tester.pump();

      expect(
        fakeProvider.createMedicineOrderCalls,
        equals(0),
        reason: 'Tidak boleh membuat pesanan obat ketika daftar item resep kosong',
      );
      expect(find.textContaining('Tidak ada obat'), findsOneWidget);
    });
  });

  group('QA Flow 4: Operasional Dokter (Jadwal Praktik)', () {
    test('[QA-09] Validasi waktu jadwal praktik menolak jam lampau pada hari ini', () {
      final now = DateTime(2026, 11, 29, 14, 30);
      // Hari ini, jam 10:00 (sudah lewat dari 14:30)
      expect(
        DoctorAddScheduleScreen.isStartTimeInPastForDate(
          DateTime(2026, 11, 29),
          const TimeOfDay(hour: 10, minute: 0),
          now: now,
        ),
        isTrue,
      );
      // Hari ini, jam 15:00 (belum lewat)
      expect(
        DoctorAddScheduleScreen.isStartTimeInPastForDate(
          DateTime(2026, 11, 29),
          const TimeOfDay(hour: 15, minute: 0),
          now: now,
        ),
        isFalse,
      );
      // Besok, jam 09:00 (belum lewat)
      expect(
        DoctorAddScheduleScreen.isStartTimeInPastForDate(
          DateTime(2026, 11, 30),
          const TimeOfDay(hour: 9, minute: 0),
          now: now,
        ),
        isFalse,
      );
    });
  });

  group('QA Flow 5: Admin Inventaris Obat & Stabilitas Routing/Null-Safety', () {
    testWidgets('[QA-10] AdminAddMedicineScreen memiliki dropdown kategori aktif dan validasi form sebelum simpan', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: AdminAddMedicineScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Pastikan dropdown kategori memiliki item pilihan (tidak kosong)
      final dropdown = tester.widget<DropdownButton<String>>(find.byType(DropdownButton<String>));
      expect(dropdown.items, isNotNull);
      expect(dropdown.items!.isNotEmpty, isTrue, reason: 'Dropdown kategori obat tidak boleh kosong');

      // Tekan Simpan Obat saat form kosong -> harus muncul validasi error (tidak langsung pop)
      await tester.ensureVisible(find.text('Simpan Obat'));
      await tester.tap(find.text('Simpan Obat'));
      await tester.pump();

      expect(find.textContaining('wajib diisi'), findsWidgets);
    });

    testWidgets('[QA-11] MonitoringLogScreen tidak crash saat kolom log di DB bernilai null', (tester) async {
      final fakeProvider = _FakeConsultationProvider(
        fakeLogs: [
          {
            'date': '2026-11-29',
            'condition': null,
            'appetite': 'Membaik',
            'activity': null,
            'symptoms': null,
          }
        ],
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<ConsultationProvider>.value(
          value: fakeProvider,
          child: const MaterialApp(
            home: MonitoringLogScreen(args: {'id': 12}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Membaik'), findsOneWidget);
    });

    testWidgets('[QA-12] Routing onGenerateRoute tidak crash dengan TypeError saat arguments null', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => AuthProvider()),
            ChangeNotifierProvider(create: (_) => PetProvider()),
            ChangeNotifierProvider(create: (_) => DoctorProvider()),
            ChangeNotifierProvider(create: (_) => ConsultationProvider()),
            ChangeNotifierProvider(create: (_) => AdminProvider()),
          ],
          child: const HaloPetApp(),
        ),
      );

      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      // Uji rute yang sebelumnya melakukan force-cast `args as Map<...>` tanpa null check
      for (final route in [
        AppRoutes.reviewForm,
        AppRoutes.medicineTracker,
        AppRoutes.emergencyVisit,
      ]) {
        nav.pushNamed(route);
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'Route $route tidak boleh crash jika arguments null');
        nav.pop();
        await tester.pump();
      }
      // Selesaikan timer SplashScreen (1200ms) agar tidak meninggalkan pending timer di akhir test
      await tester.pump(const Duration(milliseconds: 1300));
    });
  });
}
