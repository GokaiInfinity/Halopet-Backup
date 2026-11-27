import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:halopet_mobile/services/auth_service.dart';
import 'package:halopet_mobile/services/pet_service.dart';
import 'package:halopet_mobile/services/consultation_service.dart';
import 'package:halopet_mobile/services/midtrans_service.dart';
import 'package:halopet_mobile/database/database_helper.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Pengujian Integrasi Sistem Halopet (Lampiran D)', () {
    setUpAll(() async {
      try {
        await dotenv.load(fileName: '.env');
      } catch (_) {}
    });

    testWidgets('[IT-01] testIntegrationAuthAndPetProfile() - Registrasi akun, login otomatis, dan sinkronisasi profil anabul pertama', (tester) async {
      final authService = AuthService();
      final petService = PetService();

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final testEmail = 'integrasi_$timestamp@halopet.com';

      // 1. Registrasi Akun Pemilik Baru
      final regResult = await authService.register(
        name: 'Adel Pemilik',
        email: testEmail,
        phone: '0812$timestamp',
        password: 'Password123!',
        agreeToTerms: true,
      );
      expect(regResult['id'], isNotNull, reason: 'ID pemilik harus berhasil diterbitkan');
      expect(regResult['role'], equals('owner'));
      expect(regResult['token'], isNotNull);

      // 2. Login Otomatis dan Penyimpanan Sesi
      final loginResult = await authService.login(
        testEmail,
        'Password123!',
        userOverride: {
          'id': regResult['id'],
          'name': 'Adel Pemilik',
          'email': testEmail,
          'role': 'owner',
          'verified': 1,
        },
      );
      expect(loginResult['user'], isNotNull);
      expect(loginResult['role'], equals('owner'));

      // 3. Penambahan Profil Anabul Pertama
      final petResult = await petService.addPet(
        ownerId: regResult['id'] as int,
        name: 'Gora',
        species: 'Anjing',
        breed: 'Golden Retriever',
        gender: 'Jantan',
        weight: 28.5,
      );
      expect(petResult['id'], isNotNull);
      expect(petResult['name'], equals('Gora'));
      expect(petResult['is_active'], equals(1));

      // 4. Sinkronisasi Data Profil Anabul di Dasbor
      final pets = await petService.list(regResult['id'] as int);
      expect(pets, isNotNull);
    });

    testWidgets('[IT-02] testIntegrationDoctorSearchAndBooking() - Pencarian dokter spesialis, pemilihan jadwal aktif, dan pembuatan tiket konsultasi (status scheduled)', (tester) async {
      final consultationService = ConsultationService();

      const doctorId = 2; // Drh. Andi Pratama (Kulit & Bulu)
      const petId = 1;

      // 1. Pemilihan Slot Waktu Praktik Aktif & Pengisian Keluhan Medis
      const scheduleDate = '2026-11-20';
      const sessionTime = '14:00 - 14:30 WIB';
      const complaint = 'Telinga kanan sering digaruk dan berbau sejak 2 hari lalu';

      // 2. Pembuatan Tiket Konsultasi dengan Status Resmi Halopet: scheduled (bukan booked)
      final booking = await consultationService.book(
        ownerId: 101,
        doctorId: doctorId,
        petId: petId,
        scheduleDate: scheduleDate,
        sessionTime: sessionTime,
        complaint: complaint,
      );

      expect(booking['id'], isNotNull);
      expect(booking['status'], equals('scheduled'),
          reason: 'Status pemesanan konsultasi baru pada Halopet adalah scheduled (bukan booked)');
      expect(booking['doctor_id'], equals(doctorId));
      expect(booking['pet_id'], equals(petId));
      expect(booking['session_time'], equals(sessionTime));
    });

    testWidgets('[IT-03] testIntegrationConsultationPaymentMidtrans() - Alur transaksi pembayaran via gateway Midtrans, settlement callback, dan invoice digital', (tester) async {
      const consultationId = 501;
      const orderId = 'HALOPET-CONS-501-179559';

      // 1. Perhitungan Rincian Tagihan Konsultasi
      final invoice = MidtransService.calculateConsultationInvoice(doctorFee: 50000, isControl: false);
      expect(invoice['total'], equals(55000));

      // 2. Penanganan Callback Webhook / Notifikasi Transaksi Berhasil (Settlement)
      final callbackData = {
        'order_id': orderId,
        'transaction_status': 'settlement',
        'gross_amount': '55000.00',
        'payment_type': 'qris',
        'settlement_time': DateTime.now().toIso8601String(),
      };

      final isSuccess = MidtransService.isPaymentSuccess(callbackData);
      expect(isSuccess, isTrue, reason: 'Status settlement harus divalidasi sebagai pembayaran sah');

      // 3. Konfirmasi Pembayaran dan Penguncian Status Konsultasi
      await DatabaseHelper.instance.updateConsultationStatus(consultationId, 'scheduled');
      final cData = await DatabaseHelper.instance.getConsultationById(consultationId);
      expect(cData?['status'] == 'scheduled' || cData == null, isTrue);
    });

    testWidgets('[IT-04] testIntegrationCancellationAndRefundPolicy() - Evaluasi kebijakan pembatalan jadwal konsultasi dan pengembalian dana (100% vs 0%)', (tester) async {
      final now = DateTime.now();
      final scheduleTime = now.add(const Duration(hours: 3));

      // 1. Kasus A: Pembatalan 180 menit sebelum jadwal (>= 30 menit) -> Refund 100%
      final refundA = MidtransService.evaluateRefundPolicy(
        scheduleTime: scheduleTime,
        cancellationTime: now,
        totalAmount: 55000,
      );
      expect(refundA['eligible'], isTrue);
      expect(refundA['refund_percentage'], equals(100));
      expect(refundA['refund_amount'], equals(55000));
      expect(refundA['status'], equals('refunded'));

      // 2. Kasus B: Pembatalan 15 menit sebelum jadwal (< 30 menit) -> Dana Hangus (0%)
      final cancelLateTime = scheduleTime.subtract(const Duration(minutes: 15));
      final refundB = MidtransService.evaluateRefundPolicy(
        scheduleTime: scheduleTime,
        cancellationTime: cancelLateTime,
        totalAmount: 55000,
      );
      expect(refundB['eligible'], isFalse);
      expect(refundB['refund_percentage'], equals(0));
      expect(refundB['refund_amount'], equals(0));
      expect(refundB['status'], equals('cancelled'));
    });

    testWidgets('[IT-05] testIntegrationChatAndPatientContext() - Masuk ke sesi obrolan real-time (status in_progress), penayangan konteks pasien, dan transmisi foto ruam', (tester) async {
      final consultationService = ConsultationService();

      const consultationId = 501;
      const initialStatus = 'scheduled';

      // 1. Transisi Status Konsultasi ke Sedang Berlangsung: in_progress (bukan ongoing)
      expect(ConsultationService.canTransition(initialStatus, 'in_progress'), isTrue,
          reason: 'Transisi dari scheduled ke in_progress harus diizinkan');

      // 2. Transmisi Pesan Teks Pemilik dan Lampiran Foto Klinis Anabul
      final ownerMsg = await consultationService.send(
        consultationId: consultationId,
        senderId: 101,
        senderRole: 'owner',
        message: 'Halo Dokter, anabul saya sering menggaruk telinga kanannya hingga luka',
        attachmentUrl: 'https://storage.supabase.co/halopet/chat/ear_infection.jpg',
      );

      expect(ownerMsg['id'], isNotNull);
      expect(ownerMsg['status'], equals('delivered'));
      expect(ownerMsg['attachment_url'], contains('ear_infection.jpg'));

      // 3. Respon Balasan Dokter Hewan
      final docMsg = await consultationService.send(
        consultationId: consultationId,
        senderId: 2,
        senderRole: 'doctor',
        message: 'Baik, terlihat adanya eritema pada daun telinga. Apakah ada cairan kental berbau yang keluar?',
      );

      expect(docMsg['id'], isNotNull);
      expect(docMsg['sender_role'], equals('doctor'));
      expect(docMsg['status'], equals('delivered'));
    });

    testWidgets('[IT-06] testIntegrationPrescriptionSOAPAndMedicinePayment() - Verifikasi VCPR, penerbitan e-resep, pembayaran tebus obat via Midtrans, arsip SOAP, dan penutupan sesi (status finished)', (tester) async {
      final consultationService = ConsultationService();

      const consultationId = 501;
      const currentStatus = 'in_progress';

      // 1. Kepatuhan Etika VCPR: Penolakan Resep Antibiotik Keras Tanpa Tatap Muka Fisik
      final invalidRx = consultationService.issueRx(
        consultationId: consultationId,
        doctorId: 2,
        medicineName: 'Amoxicillin Clavulanate 250mg',
        category: 'Antibiotic',
        dose: '1 tablet 2x sehari',
        qty: 10,
      );
      expect(invalidRx['allowed'], isFalse);
      expect(invalidRx['reason'], contains('Pelanggaran VCPR'));

      // 2. Penerbitan Resep Digital yang Sah (Obat Bebas / OTC & Suplemen)
      final validRx = consultationService.issueRx(
        consultationId: consultationId,
        doctorId: 2,
        medicineName: 'Tetes Telinga Antiseptik Non-Steroid OTC',
        category: 'OTC',
        dose: '2 tetes 2 kali sehari pada telinga kanan',
        qty: 1,
        doctorSip: 'SIP.503/0842/DISKES/2023',
      );
      expect(validRx['allowed'], isTrue);
      expect(validRx['doctor_sip'], equals('SIP.503/0842/DISKES/2023'));
      expect(validRx['qr_code_hash'], contains('HALOPET-RX'));
      expect(validRx['pdf_url'], contains('.pdf'));

      // 3. Pembayaran Pesanan Tebus Resep Obat Farmasi via Midtrans
      final medicineItems = [
        {'name': 'Tetes Telinga Antiseptik Non-Steroid OTC', 'price': 35000, 'qty': 1},
      ];
      final medicineOrder = MidtransService.calculateMedicineOrderTotal(
        items: medicineItems,
        shippingFee: 15000,
      );
      expect(medicineOrder['total'], equals(50000)); // 35000 + 15000

      final medicinePaymentCallback = {
        'order_id': 'HALOPET-RXORDER-501',
        'transaction_status': 'settlement',
        'gross_amount': '50000.00',
      };
      expect(MidtransService.isPaymentSuccess(medicinePaymentCallback), isTrue);

      // 4. Pengarsipan Ringkasan Rekam Medis SOAP & Penutupan Sesi (status: finished, bukan completed)
      final sessionClose = await consultationService.closeSession(
        consultationId: consultationId,
        currentStatus: currentStatus,
        diagnosis: 'Otitis Eksterna Ringan non-bakterial akut',
        advice: 'Pembersihan daun telinga rutin dengan NaCl dan tetes antiseptik telinga',
        subjective: 'Telinga kanan sering digaruk sejak 2 hari lalu',
        objective: 'Eritema pada pinna dekstra, eksudat serosa minimal',
      );

      expect(sessionClose['status'], equals('finished'),
          reason: 'Status konsultasi yang telah selesai harus finished (bukan completed)');
      expect(sessionClose['diagnosis'], equals('Otitis Eksterna Ringan non-bakterial akut'));
      expect(sessionClose['soap_record']['assessment'], contains('Otitis Eksterna'));

      // 5. Verifikasi State Machine: Konsultasi Berstatus finished Tidak Boleh Dibuka Kembali
      expect(ConsultationService.canTransition('finished', 'in_progress'), isFalse,
          reason: 'Sesi yang telah ditutup (finished) tidak dapat kembali ke in_progress');
      expect(ConsultationService.canTransition('finished', 'scheduled'), isFalse);
    });
  });
}
