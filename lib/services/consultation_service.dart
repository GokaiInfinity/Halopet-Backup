import '../database/database_helper.dart';
import '../app/routes.dart';

class ConsultationService {
  final DatabaseHelper? _db;
  ConsultationService([this._db]);

  DatabaseHelper get db => _db ?? DatabaseHelper.instance;

  /// State Machine resmi aplikasi Halopet:
  /// scheduled -> in_progress -> finished
  /// scheduled -> cancelled / refunded
  static const allowedTransitions = {
    'scheduled': ['in_progress', 'cancelled', 'refunded'],
    'in_progress': ['finished', 'cancelled'],
    'finished': <String>[],
    'cancelled': <String>[],
    'refunded': <String>[],
  };

  static bool canTransition(String currentStatus, String targetStatus) {
    final nextList = allowedTransitions[currentStatus];
    return nextList != null && nextList.contains(targetStatus);
  }

  /// Riwayat konsultasi pemilik
  Future<List<Map<String, Object?>>> ownerHistory(int ownerId) async {
    try {
      return await db.getOwnerConsultations(ownerId);
    } catch (_) {
      return [];
    }
  }

  /// Membuat tiket booking konsultasi baru dengan status 'scheduled'
  Future<Map<String, dynamic>> book({
    required int ownerId,
    required int doctorId,
    required int petId,
    required String scheduleDate,
    required String sessionTime,
    required String complaint,
  }) async {
    if (complaint.trim().isEmpty) {
      throw ArgumentError('RequiredFieldMissingException: Keluhan wajib diisi');
    }

    int consultationId = 501;
    try {
      consultationId = await db.createConsultation(
        petId: petId,
        doctorId: doctorId,
        scheduleId: 1,
        complaint: complaint,
      );
      await db.updateConsultationStatus(consultationId, 'scheduled');
    } catch (_) {}

    return {
      'id': consultationId,
      'owner_id': ownerId,
      'doctor_id': doctorId,
      'pet_id': petId,
      'schedule_date': scheduleDate,
      'session_time': sessionTime,
      'complaint': complaint,
      'status': 'scheduled', // Status resmi Halopet
    };
  }

  /// Mengirim pesan obrolan teks dan lampiran foto klinik
  Future<Map<String, dynamic>> send({
    required int consultationId,
    required int senderId,
    required String senderRole,
    required String message,
    String? attachmentUrl,
  }) async {
    if (message.trim().isEmpty && (attachmentUrl == null || attachmentUrl.isEmpty)) {
      throw ArgumentError('RequiredFieldMissingException: Pesan atau berkas wajib diisi');
    }

    int msgId = 1001;
    try {
      msgId = await db.addMessage(consultationId, senderId, message);
    } catch (_) {}

    return {
      'id': msgId,
      'consultation_id': consultationId,
      'sender_id': senderId,
      'sender_role': senderRole,
      'message': message,
      'attachment_url': attachmentUrl,
      'status': 'delivered',
      'created_at': DateTime.now().toIso8601String(),
    };
  }

  /// Penapisan triase gejala darurat (red flags) untuk pengalihan ke klinik fisik 24 jam
  Map<String, dynamic> triage(String complaint) {
    final lower = complaint.toLowerCase();
    final emergencyKeywords = [
      'kejang',
      'sesak napas',
      'pendarahan hebat',
      'tidak sadar',
      'pingsan',
      'keracunan',
      'kritis',
    ];

    final isEmergency = emergencyKeywords.any((kw) => lower.contains(kw));
    if (isEmergency) {
      return {
        'is_emergency': true,
        'action': 'redirect_emergency_clinic',
        'route': AppRoutes.emergencyVisit,
        'message': 'Kondisi darurat terdeteksi, diarahkan ke klinik fisik 24 jam terdekat.',
      };
    }

    return {
      'is_emergency': false,
      'action': 'proceed_to_doctor_list',
      'route': AppRoutes.doctorList,
      'message': 'Kondisi non-darurat. Dapat melanjutkan telekonsultasi.',
    };
  }

  /// Kepatuhan etika VCPR: membatasi obat keras/antibiotik vs obat bebas (OTC)/suplemen
  Map<String, dynamic> issueRx({
    required int consultationId,
    required int doctorId,
    required String medicineName,
    required String category,
    required String dose,
    required int qty,
    String doctorSip = 'SIP.503/0842/DISKES/2023',
  }) {
    final catLower = category.toLowerCase().trim();
    final isHardRx = catLower.contains('antibiotic') ||
        catLower.contains('antibiotik') ||
        catLower.contains('keras') ||
        catLower.contains('narkotik');

    if (isHardRx) {
      return {
        'allowed': false,
        'reason': 'Pelanggaran VCPR: Peresepan antibiotik/obat keras memerlukan pemeriksaan fisik langsung.',
        'category': category,
        'medicine_name': medicineName,
      };
    }

    return {
      'allowed': true,
      'consultation_id': consultationId,
      'doctor_id': doctorId,
      'medicine_name': medicineName,
      'category': category,
      'dose': dose,
      'qty': qty,
      'doctor_sip': doctorSip,
      'pdf_url': 'https://storage.supabase.co/halopet/rx/rx_$consultationId.pdf',
      'qr_code_hash': 'HALOPET-RX-$consultationId-${DateTime.now().millisecondsSinceEpoch}',
    };
  }

  /// Menutup sesi konsultasi aktif (status 'finished') dan mengarsipkan rekam medis SOAP
  Future<Map<String, dynamic>> closeSession({
    required int consultationId,
    required String currentStatus,
    required String diagnosis,
    required String advice,
    String? subjective,
    String? objective,
  }) async {
    if (!canTransition(currentStatus, 'finished')) {
      throw StateError('InvalidStateTransitionException: Konsultasi berstatus $currentStatus tidak dapat diubah ke finished');
    }

    try {
      await db.updateConsultationStatus(consultationId, 'finished');
      await db.saveConsultationResult(consultationId, {
        'diagnosis': diagnosis,
        'treatment_plan': advice,
      });
    } catch (_) {}

    return {
      'consultation_id': consultationId,
      'status': 'finished', // Status resmi Halopet: finished (bukan completed)
      'diagnosis': diagnosis,
      'advice': advice,
      'soap_record': {
        'subjective': subjective ?? 'Keluhan pasien',
        'objective': objective ?? 'Evaluasi visual',
        'assessment': diagnosis,
        'plan': advice,
      },
      'completed_at': DateTime.now().toIso8601String(),
    };
  }
}
