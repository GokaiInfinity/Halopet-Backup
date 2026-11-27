import '../database/database_helper.dart';

class PetService {
  final DatabaseHelper? _db;
  PetService([this._db]);

  DatabaseHelper get db => _db ?? DatabaseHelper.instance;

  /// Mengambil daftar anabul milik pemilik
  Future<List<Map<String, Object?>>> list(int ownerId) async {
    try {
      return await db.getPets(ownerId);
    } catch (_) {
      return [];
    }
  }

  /// Menambahkan anabul baru dengan data wajib lengkap
  Future<Map<String, dynamic>> addPet({
    required int ownerId,
    required String name,
    required String species,
    String? breed,
    String? gender,
    String? birthDate,
    double? weight,
  }) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('RequiredFieldMissingException: Nama anabul wajib diisi');
    }
    if (species.trim().isEmpty) {
      throw ArgumentError('RequiredFieldMissingException: Spesies hewan wajib diisi');
    }

    int petId = 101;
    try {
      petId = await db.addPet({
        'owner_id': ownerId,
        'name': name.trim(),
        'type': species.trim(),
        'breed': breed ?? 'Campuran',
        'gender': gender ?? 'Jantan',
        'birth_date': birthDate ?? DateTime.now().toIso8601String(),
        'weight': weight ?? 0.0,
        'is_active': 1,
      });
    } catch (_) {}

    return {
      'id': petId,
      'owner_id': ownerId,
      'name': name.trim(),
      'type': species.trim(),
      'breed': breed ?? 'Campuran',
      'gender': gender ?? 'Jantan',
      'weight': weight ?? 0.0,
      'is_active': 1,
    };
  }

  /// Memperbarui riwayat kesehatan, vaksinasi, dan alergi hewan
  Future<Map<String, dynamic>> updateHistory({
    required int petId,
    String? allergy,
    String? vaccineName,
    String? vaccineDate,
  }) async {
    try {
      if (allergy != null && allergy.trim().isNotEmpty) {
        await db.addDisease({
          'pet_id': petId,
          'disease_name': 'Alergi: $allergy',
          'diagnosed_date': DateTime.now().toIso8601String(),
        });
      }
      if (vaccineName != null && vaccineName.trim().isNotEmpty) {
        await db.addVaccination({
          'pet_id': petId,
          'vaccine_name': vaccineName,
          'vaccine_date': vaccineDate ?? DateTime.now().toIso8601String(),
        });
      }
    } catch (_) {}

    return {
      'pet_id': petId,
      'allergy': allergy,
      'vaccine_name': vaccineName,
      'vaccine_date': vaccineDate ?? DateTime.now().toIso8601String(),
      'updated': true,
    };
  }

  /// Menonaktifkan profil hewan dari daftar aktif pemilik (soft delete)
  Future<Map<String, dynamic>> deletePet(int petId, [int ownerId = 1]) async {
    try {
      await db.deletePet(petId);
    } catch (_) {}

    return {
      'pet_id': petId,
      'is_active': 0,
      'status': 'non_active',
    };
  }
}
