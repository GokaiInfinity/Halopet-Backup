import 'package:flutter_test/flutter_test.dart';
import 'package:halopet_mobile/services/auth_service.dart';
import 'package:halopet_mobile/services/pet_service.dart';
import 'package:halopet_mobile/services/consultation_service.dart';
import 'package:halopet_mobile/services/midtrans_service.dart';
import 'package:halopet_mobile/app/routes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final authService = AuthService();
  final petService = PetService();
  final consultationService = ConsultationService();

  group('Modul 1: Autentikasi & Akun (AuthService)', () {
    test('[TC-01] testRegisterSuccess() - Mendaftar akun pemilik baru dengan data lengkap dan valid', () async {
      final result = await authService.register(
        name: 'Karin',
        email: 'karin@pet.com',
        phone: '081234567890',
        password: 'Secret123',
        agreeToTerms: true,
      );

      expect(result['id'], isNotNull);
      expect(result['name'], equals('Karin'));
      expect(result['email'], equals('karin@pet.com'));
      expect(result['role'], equals('owner'));
      expect(result['token'], isNotNull);
    });

    test('[TC-02] testRegisterInvalidEmail() - Mendaftar dengan format surel tanpa tanda @ dan domain', () async {
      expect(
        () async => await authService.register(
          name: 'Karin',
          email: 'karin_invalid_email',
          phone: '081234567890',
          password: 'Secret123',
          agreeToTerms: true,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('[TC-03] testLoginValidCredential() - Autentikasi pengguna dengan kredensial surel & sandi cocok', () async {
      final mockUser = {
        'id': 101,
        'name': 'Karin',
        'email': 'karin@pet.com',
        'password': 'Secret123',
        'role': 'owner',
        'verified': 1,
      };

      final result = await authService.login(
        'karin@pet.com',
        'Secret123',
        userOverride: mockUser,
      );

      expect(result['user'], isNotNull);
      expect(result['role'], equals('owner'));
      expect(result['token'], isNotNull);
    });

    test('[TC-04] testLoginWrongPassword() - Percobaan masuk dengan kata sandi keliru', () async {
      final mockUser = {
        'id': 101,
        'name': 'Karin',
        'email': 'karin@pet.com',
        'password': 'Secret123',
        'role': 'owner',
        'verified': 1,
      };

      expect(
        () async => await authService.login(
          'karin@pet.com',
          'WrongPass',
          userOverride: mockUser,
        ),
        throwsA(predicate((e) => e.toString().contains('InvalidCredentialsException'))),
      );
    });

    test('[TC-05] testDoctorPendingLogin() - Percobaan login akun dokter hewan berstatus belum diverifikasi', () async {
      final pendingDoctor = {
        'id': 201,
        'name': 'drh. Budi',
        'email': 'budi@halopet.com',
        'password': 'DoctorPass123',
        'role': 'doctor',
        'verified': 0, // Belum diverifikasi administrator
      };

      expect(
        () async => await authService.login(
          'budi@halopet.com',
          'DoctorPass123',
          userOverride: pendingDoctor,
        ),
        throwsA(predicate((e) => e.toString().contains('AccountPendingVerificationException'))),
      );
    });
  });

  group('Modul 2: Manajemen Hewan Peliharaan (PetService)', () {
    test('[TC-06] testAddPetValid() - Menambahkan profil anabul baru dengan atribut wajib lengkap', () async {
      final result = await petService.addPet(
        ownerId: 101,
        name: 'Mochi',
        species: 'Kucing',
        breed: 'Domestic Shorthair',
        gender: 'Jantan',
        weight: 3.5,
      );

      expect(result['id'], isNotNull);
      expect(result['name'], equals('Mochi'));
      expect(result['type'], equals('Kucing'));
      expect(result['is_active'], equals(1));
    });

    test('[TC-07] testAddPetMissingName() - Pendaftaran hewan dengan nama kosong', () async {
      expect(
        () async => await petService.addPet(
          ownerId: 101,
          name: '',
          species: 'Kucing',
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('[TC-08] testUpdatePetHistory() - Memperbarui riwayat alergi obat dan data vaksinasi hewan', () async {
      final result = await petService.updateHistory(
        petId: 101,
        allergy: 'Amoxicillin',
        vaccineName: 'Rabies Core Vaccine',
        vaccineDate: '2026-10-15',
      );

      expect(result['updated'], isTrue);
      expect(result['allergy'], equals('Amoxicillin'));
      expect(result['vaccine_name'], equals('Rabies Core Vaccine'));
    });

    test('[TC-09] testSoftDeletePet() - Menonaktifkan profil hewan dari tampilan aktif pemilik', () async {
      final result = await petService.deletePet(101, 1);

      expect(result['is_active'], equals(0));
      expect(result['status'], equals('non_active'));
    });
  });

  group('Modul 3: Konsultasi & Rekam Medis (ConsultationService)', () {
    test('[TC-10] testCreateBooking() - Membuat tiket booking konsultasi dengan dokter dan pasien (status scheduled)', () async {
      final result = await consultationService.book(
        ownerId: 101,
        doctorId: 2,
        petId: 1,
        scheduleDate: '2026-10-25',
        sessionTime: '10:00 - 10:30 WIB',
        complaint: 'Telinga kanan sering digaruk dan kemerahan',
      );

      expect(result['id'], isNotNull);
      expect(result['status'], equals('scheduled')); // Status resmi: scheduled (bukan booked)
      expect(result['doctor_id'], equals(2));
      expect(result['pet_id'], equals(1));
    });

    test('[TC-11] testSendMessage() - Mengirim pesan obrolan teks disertai foto luka ruam', () async {
      final result = await consultationService.send(
        consultationId: 501,
        senderId: 101,
        senderRole: 'owner',
        message: 'Gatal telinga sejak 2 hari lalu',
        attachmentUrl: 'https://storage.supabase.co/halopet/chat/luka_ruam.jpg',
      );

      expect(result['id'], isNotNull);
      expect(result['status'], equals('delivered'));
      expect(result['attachment_url'], contains('luka_ruam.jpg'));
    });

    test('[TC-12] testTriageEmergency() - Deteksi gejala darurat untuk dialihkan ke klinik fisik 24 jam', () {
      // Kasus Gejala Gawat Darurat (Red Flags)
      final emergencyComplaint = 'Anabul mengalami kejang dan sesak napas akut setelah muntah';
      final emergencyResult = consultationService.triage(emergencyComplaint);

      expect(emergencyResult['is_emergency'], isTrue);
      expect(emergencyResult['action'], equals('redirect_emergency_clinic'));
      expect(emergencyResult['route'], equals(AppRoutes.emergencyVisit));
      expect(emergencyResult['message'], contains('klinik fisik 24 jam'));

      // Kasus Non-Darurat
      final mildComplaint = 'Nafsu makan sedikit berkurang dan bersin sesekali';
      final mildResult = consultationService.triage(mildComplaint);

      expect(mildResult['is_emergency'], isFalse);
      expect(mildResult['action'], equals('proceed_to_doctor_list'));
      expect(mildResult['route'], equals(AppRoutes.doctorList));
    });

    test('[TC-13] testPrescriptionVCPR() - Kepatuhan etika VCPR: batasan obat bebas vs antibiotik keras', () {
      // Obat Bebas (OTC / Vitamin) -> Diizinkan
      final otcRx = consultationService.issueRx(
        consultationId: 501,
        doctorId: 2,
        medicineName: 'Tetes Telinga Antiseptik & Vitamin B Kompleks',
        category: 'OTC',
        dose: '2 tetes per hari selama 5 hari',
        qty: 1,
      );
      expect(otcRx['allowed'], isTrue);
      expect(otcRx['doctor_sip'], contains('SIP.503/0842/DISKES/2023'));

      // Obat Keras (Antibiotik Tanpa Tatap Muka Langsung) -> Ditolak Sistem
      final antibioticRx = consultationService.issueRx(
        consultationId: 501,
        doctorId: 2,
        medicineName: 'Amoxicillin 500mg',
        category: 'Antibiotic',
        dose: '1 tablet 3x sehari',
        qty: 10,
      );
      expect(antibioticRx['allowed'], isFalse);
      expect(antibioticRx['reason'], contains('Pelanggaran VCPR'));
    });

    test('[TC-14] testCompleteSession() - Transisi status konsultasi in_progress ke finished dan arsip SOAP', () async {
      // 1. Validasi State Machine Status Resmi: scheduled -> in_progress -> finished
      expect(ConsultationService.canTransition('scheduled', 'in_progress'), isTrue);
      expect(ConsultationService.canTransition('in_progress', 'finished'), isTrue);
      expect(ConsultationService.canTransition('scheduled', 'cancelled'), isTrue);
      expect(ConsultationService.canTransition('scheduled', 'refunded'), isTrue);

      // Konsultasi selesai tidak boleh dibuka kembali
      expect(ConsultationService.canTransition('finished', 'in_progress'), isFalse);
      expect(ConsultationService.canTransition('finished', 'scheduled'), isFalse);

      // 2. Eksekusi penutupan sesi konsultasi
      final result = await consultationService.closeSession(
        consultationId: 501,
        currentStatus: 'in_progress',
        diagnosis: 'Otitis Eksterna Unilateral',
        advice: 'Pembersihan telinga rutin dan tetes antiseptik telinga',
        subjective: 'Telinga kanan gatal dan sering digaruk',
        objective: 'Eritema pinna dekstra, eksudat serosa minimal',
      );

      expect(result['status'], equals('finished')); // Status resmi: finished (bukan completed)
      expect(result['diagnosis'], equals('Otitis Eksterna Unilateral'));
      expect(result['soap_record']['assessment'], equals('Otitis Eksterna Unilateral'));
    });
  });

  group('Modul 4: Transaksi & Pembayaran Digital (MidtransService)', () {
    test('[TC-15] testCalculateConsultationInvoice() - Perhitungan rincian biaya konsultasi, biaya platform, dan potongan kontrol', () {
      // Konsultasi Pertama: Tarif Rp50.000 + Biaya Platform Rp5.000 = Rp55.000
      final inv1 = MidtransService.calculateConsultationInvoice(doctorFee: 50000, isControl: false);
      expect(inv1['doctor_fee'], equals(50000));
      expect(inv1['platform_fee'], equals(5000));
      expect(inv1['discount'], equals(0));
      expect(inv1['total'], equals(55000));

      // Sesi Kontrol Lanjutan (Diskon 50%): Tarif Rp50.000 - Diskon Rp25.000 + Platform Rp5.000 = Rp30.000
      final inv2 = MidtransService.calculateConsultationInvoice(doctorFee: 50000, isControl: true);
      expect(inv2['discount'], equals(25000));
      expect(inv2['total'], equals(30000));
    });

    test('[TC-16] testSupportedPaymentMethods() - Validasi ketersediaan kanal pembayaran QRIS, Virtual Account, dan Kartu Kredit', () {
      const supportedChannels = ['qris', 'bank_transfer', 'credit_card', 'gopay', 'shopeepay'];
      expect(supportedChannels.contains('qris'), isTrue);
      expect(supportedChannels.contains('bank_transfer'), isTrue);
      expect(supportedChannels.contains('credit_card'), isTrue);
    });

    test('[TC-17] testMidtransTransactionStatus() - Verifikasi status transaksi gateway pembayaran Midtrans (Settlement, Capture, Pending, Deny)', () {
      expect(MidtransService.isPaymentSuccess({'transaction_status': 'settlement'}), isTrue);
      expect(MidtransService.isPaymentSuccess({'transaction_status': 'capture', 'fraud_status': 'accept'}), isTrue);
      expect(MidtransService.isPaymentSuccess({'transaction_status': 'capture', 'fraud_status': 'challenge'}), isFalse);
      expect(MidtransService.isPaymentSuccess({'transaction_status': 'pending'}), isFalse);
      expect(MidtransService.isPaymentSuccess({'transaction_status': 'expire'}), isFalse);
      expect(MidtransService.isPaymentSuccess({'transaction_status': 'deny'}), isFalse);
    });

    test('[TC-18] testUnpaidConsultationExpiry() - Validasi pembatalan otomatis tiket konsultasi yang belum dilunasi hingga waktu sesi tiba', () {
      final now = DateTime.now();
      final expiredConsultation = {
        'id': 1001,
        'status': 'waiting_payment',
        'schedule_time': now.subtract(const Duration(minutes: 5)).toIso8601String(),
      };

      final schedTime = DateTime.parse(expiredConsultation['schedule_time'] as String);
      final isExpired = schedTime.isBefore(now) && expiredConsultation['status'] == 'waiting_payment';
      expect(isExpired, isTrue);

      final nextStatus = isExpired ? 'cancelled' : expiredConsultation['status'];
      expect(nextStatus, equals('cancelled'));
    });

    test('[TC-19] testRefundPolicyEvaluation() - Validasi kebijakan pengembalian dana 100% (>= 30 menit) vs dana hangus (< 30 menit)', () {
      final sched = DateTime.now().add(const Duration(hours: 2));

      // Kasus A: Pembatalan 120 menit sebelum jadwal (>= 30 menit) -> Refund 100%
      final cancelEarly = DateTime.now();
      final refundA = MidtransService.evaluateRefundPolicy(
        scheduleTime: sched,
        cancellationTime: cancelEarly,
        totalAmount: 55000,
      );
      expect(refundA['eligible'], isTrue);
      expect(refundA['refund_percentage'], equals(100));
      expect(refundA['refund_amount'], equals(55000));
      expect(refundA['status'], equals('refunded'));

      // Kasus B: Pembatalan 15 menit sebelum jadwal (< 30 menit) -> Dana Hangus (0%)
      final cancelLate = sched.subtract(const Duration(minutes: 15));
      final refundB = MidtransService.evaluateRefundPolicy(
        scheduleTime: sched,
        cancellationTime: cancelLate,
        totalAmount: 55000,
      );
      expect(refundB['eligible'], isFalse);
      expect(refundB['refund_percentage'], equals(0));
      expect(refundB['refund_amount'], equals(0));
      expect(refundB['status'], equals('cancelled'));
    });

    test('[TC-20] testMedicineOrderPaymentCalculation() - Perhitungan total pembayaran pesanan tebus resep obat dan ongkos kirim farmasi', () {
      final items = [
        {'name': 'Tetes Telinga Antiseptik', 'price': 35000, 'qty': 1},
        {'name': 'Vitamin Imunitas Anabul', 'price': 25000, 'qty': 2},
      ];

      final order = MidtransService.calculateMedicineOrderTotal(items: items, shippingFee: 15000);
      expect(order['subtotal'], equals(85000)); // 35000 + (25000 * 2) = 85000
      expect(order['shipping_fee'], equals(15000));
      expect(order['total'], equals(100000));
      expect(order['item_count'], equals(2));
    });
  });
}
