import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:intl/intl.dart';
import 'package:postgres/postgres.dart';
import 'pg_wrapper.dart';

class DatabaseHelper {
  static String normalizeGender(String? g) {
    if (g == null) return 'Ganteng';
    final s = g.trim().toLowerCase();
    if (s == 'betina' || s == 'cantik' || s == 'female' || s == 'f') {
      return 'Cantik';
    }
    return 'Ganteng';
  }

  DatabaseHelper._();
  static final instance = DatabaseHelper._();
  PgDatabase? _database;
  static bool _schemaInitialized = false;

  Future<PgDatabase> get database async {
    if (_database != null && _database!.conn.isOpen) {
      return _database!;
    }
    _database = await _init();
    return _database!;
  }

  int? _firstIntValue(List<Map<String, dynamic>> list) {
    if (list.isNotEmpty && list.first.isNotEmpty) {
      final value = list.first.values.first;
      if (value is int) return value;
      if (value != null) return int.tryParse(value.toString());
    }
    return null;
  }

  double? _firstDoubleValue(List<Map<String, dynamic>> list) {
    if (list.isNotEmpty && list.first.isNotEmpty) {
      final value = list.first.values.first;
      if (value is num) return value.toDouble();
      if (value != null) return double.tryParse(value.toString());
    }
    return null;
  }

    Future<PgDatabase> _init() async {
      final host = dotenv.env['DB_HOST'] ?? 'localhost';
      final defaultPort = int.parse(dotenv.env['DB_PORT'] ?? '5432');
      final database = dotenv.env['DB_NAME'] ?? 'postgres';
      final username = dotenv.env['DB_USER'] ?? 'postgres';
      final password = dotenv.env['DB_PASSWORD'];

      Connection? conn;
      Object? lastError;

      // Retry mechanism to handle Supabase sleep/cold-start or network latency
      for (int attempt = 1; attempt <= 3; attempt++) {
        // Try configured port first, fallback to alternate Supabase pooler port if needed
        final portsToTry = defaultPort == 6543 ? [6543, 5432] : [defaultPort];

        for (final port in portsToTry) {
          try {
            conn = await Connection.open(
              Endpoint(
                host: host,
                port: port,
                database: database,
                username: username,
                password: password,
              ),
              settings: const ConnectionSettings(
                sslMode: SslMode.require,
                connectTimeout: Duration(seconds: 12),
                queryTimeout: Duration(seconds: 20),
                queryMode: QueryMode.simple,
              ),
            );
            break;
          } catch (e) {
            lastError = e;
          }
        }

        if (conn != null) break;
        if (attempt < 3) {
          await Future.delayed(Duration(seconds: attempt * 2));
        }
      }

      if (conn == null) {
        throw Exception('Gagal terhubung ke database Supabase ($host) setelah 3 percobaan: $lastError');
      }

      final pgDb = PgDatabase(
        conn,
        () async {
          try {
            await _database?.conn.close();
          } catch (_) {}
          _database = null;
          final freshDb = await _init();
          _database = freshDb;
          return freshDb.conn;
        },
      );

      if (!_schemaInitialized) {
    
      // Check database initialization state
      bool isDbInitialized = false;
      bool brokenState = false;
      try {
        final u = await pgDb.rawQuery("SELECT 1 FROM information_schema.tables WHERE table_name = 'users'");
        final d = await pgDb.rawQuery("SELECT 1 FROM information_schema.tables WHERE table_name = 'doctors'");
        if (u.isNotEmpty && d.isEmpty) {
          brokenState = true;
        } else if (u.isNotEmpty) {
          isDbInitialized = true;
        }
      } catch(_) {}

      if (brokenState) {
        // WIPE DB ONCE to fix broken state
        final tables = [
          'reviews', 'monitoring_logs', 'medicine_orders', 'prescription_items',
          'prescriptions', 'consultation_results', 'notifications', 'medical_records',
          'messages', 'screenings', 'complaints', 'consultations', 'schedules',
          'diseases', 'vaccinations', 'pets', 'doctors', 'help_tickets', 'users',
          'services', 'medicines'
        ];
        for (var t in tables) {
          try { await pgDb.execute('DROP TABLE IF EXISTS $t CASCADE'); } catch(_) {}
        }
        isDbInitialized = false;
      }

      try {
        if (!isDbInitialized) {
          await _onCreate(pgDb, 1);
          await _seed(pgDb);
        } else {
          // Fast lightweight column auto-migration in 2 single batch queries (sub-second)
          try {
            await pgDb.execute('''
              ALTER TABLE doctors 
                ADD COLUMN IF NOT EXISTS gender TEXT DEFAULT 'Laki-laki',
                ADD COLUMN IF NOT EXISTS clinic_address TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS birth_date TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS alumnus TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS surat_ijin TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS nik TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS strv_number TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS kta_pdhi TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS sip_expiry TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS clinic_name TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS clinic_city TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS ktp_photo TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS strv_photo TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS work_schedule TEXT DEFAULT ''
            ''');
            await pgDb.execute('''
              ALTER TABLE users 
                ADD COLUMN IF NOT EXISTS verified INTEGER DEFAULT 1,
                ADD COLUMN IF NOT EXISTS nip TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS department TEXT DEFAULT 'Operasional',
                ADD COLUMN IF NOT EXISTS surat_tugas TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS bank_name TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS bank_account TEXT DEFAULT '',
                ADD COLUMN IF NOT EXISTS bank_account_name TEXT DEFAULT ''
            ''');
            await pgDb.execute('''
              CREATE TABLE IF NOT EXISTS user_activity_logs(
                id SERIAL PRIMARY KEY,
                user_id INTEGER NOT NULL,
                category TEXT NOT NULL DEFAULT 'umum',
                action_type TEXT NOT NULL DEFAULT 'update',
                title TEXT NOT NULL,
                description TEXT NOT NULL DEFAULT '',
                changes_json TEXT DEFAULT '[]',
                created_at TEXT NOT NULL
              )
            ''');
            await pgDb.execute('''
              CREATE TABLE IF NOT EXISTS chat_presence(
                id SERIAL PRIMARY KEY,
                consultation_id INTEGER NOT NULL,
                user_id INTEGER NOT NULL,
                is_in_chat INTEGER DEFAULT 1,
                last_seen TEXT NOT NULL,
                UNIQUE(consultation_id, user_id)
              )
            ''');
            await pgDb.execute('''
              UPDATE users SET name = REPLACE(name, 'drh. ', 'Drh. ') WHERE name LIKE 'drh. %';
              UPDATE users SET name = REPLACE(name, 'drh.', 'Drh.') WHERE name LIKE 'drh.%';
              UPDATE users SET email = 'andipratama@halopet.com' WHERE email = 'doctor@halopet.com';
              UPDATE users SET email = 'budisantoso@halopet.com' WHERE email = 'doctor2@halopet.com';
              UPDATE users SET email = 'citralestari@halopet.com' WHERE email = 'doctor3@halopet.com';
            ''');
          } catch (_) {}
        }
      } catch (e) {
        print('Database init error: $e');
      }
    
        _schemaInitialized = true;
      }
    
      return pgDb;
  }

  Future<void> _onCreate(PgDatabase db, int version) async {
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS users(id SERIAL PRIMARY KEY, name TEXT NOT NULL, email TEXT NOT NULL UNIQUE, password_hash TEXT NOT NULL, phone TEXT DEFAULT '', photo TEXT DEFAULT '', role TEXT NOT NULL, created_at TEXT NOT NULL, verified INTEGER DEFAULT 1, nip TEXT DEFAULT '', department TEXT DEFAULT 'Operasional', surat_tugas TEXT DEFAULT '', bank_name TEXT DEFAULT '', bank_account TEXT DEFAULT '', bank_account_name TEXT DEFAULT '')''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS doctors(id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL UNIQUE, specialist TEXT NOT NULL, license TEXT NOT NULL, rating REAL DEFAULT 0, experience INTEGER DEFAULT 0, bio TEXT DEFAULT '', consultation_fee REAL DEFAULT 25000, verified INTEGER DEFAULT 0, gender TEXT DEFAULT 'Laki-laki', clinic_address TEXT DEFAULT '', birth_date TEXT DEFAULT '', alumnus TEXT DEFAULT '', surat_ijin TEXT DEFAULT '', nik TEXT DEFAULT '', strv_number TEXT DEFAULT '', kta_pdhi TEXT DEFAULT '', sip_expiry TEXT DEFAULT '', clinic_name TEXT DEFAULT '', clinic_city TEXT DEFAULT '', ktp_photo TEXT DEFAULT '', strv_photo TEXT DEFAULT '', work_schedule TEXT DEFAULT '', FOREIGN KEY(user_id) REFERENCES users(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS pets(id INTEGER PRIMARY KEY AUTOINCREMENT, owner_id INTEGER NOT NULL, name TEXT NOT NULL, species TEXT NOT NULL, breed TEXT DEFAULT '', gender TEXT DEFAULT '', age INTEGER DEFAULT 0, weight REAL DEFAULT 0, photo TEXT DEFAULT '', tanggal_lahir TEXT DEFAULT '', warna_ciri TEXT DEFAULT '', status_steril TEXT DEFAULT 'Belum Steril', alergi TEXT DEFAULT '', additional_photos TEXT DEFAULT '[]', microchip_id TEXT DEFAULT '', blood_type TEXT DEFAULT '', FOREIGN KEY(owner_id) REFERENCES users(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS vaccinations(id INTEGER PRIMARY KEY AUTOINCREMENT, pet_id INTEGER NOT NULL, name TEXT NOT NULL, date TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'Aktif', next_date TEXT DEFAULT '', brand TEXT DEFAULT '', batch_number TEXT DEFAULT '', FOREIGN KEY(pet_id) REFERENCES pets(id) ON DELETE CASCADE)''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS diseases(id INTEGER PRIMARY KEY AUTOINCREMENT, pet_id INTEGER NOT NULL, name TEXT NOT NULL, date TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'Sembuh', FOREIGN KEY(pet_id) REFERENCES pets(id) ON DELETE CASCADE)''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS schedules(id INTEGER PRIMARY KEY AUTOINCREMENT, doctor_id INTEGER NOT NULL, date TEXT NOT NULL, time TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'available', max_patients INTEGER NOT NULL DEFAULT 1, FOREIGN KEY(doctor_id) REFERENCES doctors(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS consultations(id INTEGER PRIMARY KEY AUTOINCREMENT, pet_id INTEGER NOT NULL, doctor_id INTEGER NOT NULL, schedule_id INTEGER, complaint TEXT NOT NULL, method TEXT DEFAULT 'Chat', status TEXT NOT NULL DEFAULT 'waiting', is_control INTEGER DEFAULT 0, parent_consultation_id INTEGER, created_at TEXT NOT NULL, FOREIGN KEY(pet_id) REFERENCES pets(id) ON DELETE CASCADE, FOREIGN KEY(doctor_id) REFERENCES doctors(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS complaints(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL, service_type TEXT DEFAULT '', main_complaints TEXT DEFAULT '', duration TEXT DEFAULT '', appetite TEXT DEFAULT '', activity TEXT DEFAULT '', urine TEXT DEFAULT '', feces TEXT DEFAULT '', vomit INTEGER DEFAULT 0, respiratory TEXT DEFAULT '', skin_coat TEXT DEFAULT '', medication TEXT DEFAULT '', photos_videos TEXT DEFAULT '', water_intake TEXT DEFAULT '', FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS screenings(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL, difficulty_breathing INTEGER DEFAULT 0, seizures INTEGER DEFAULT 0, unconscious INTEGER DEFAULT 0, heavy_bleeding INTEGER DEFAULT 0, severe_trauma INTEGER DEFAULT 0, cannot_stand INTEGER DEFAULT 0, poisoning INTEGER DEFAULT 0, cannot_urinate INTEGER DEFAULT 0, continuous_vomiting INTEGER DEFAULT 0, result_category TEXT DEFAULT 'Ringan', mucous_membrane TEXT DEFAULT '', crt TEXT DEFAULT '', FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS messages(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL, sender_id INTEGER NOT NULL, message TEXT NOT NULL, is_read INTEGER DEFAULT 0, created_at TEXT NOT NULL, FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS medical_records(id INTEGER PRIMARY KEY AUTOINCREMENT, pet_id INTEGER NOT NULL, doctor_id INTEGER NOT NULL, consultation_id INTEGER, diagnosis TEXT NOT NULL, treatment TEXT DEFAULT '', medicine TEXT DEFAULT '', notes TEXT DEFAULT '', date TEXT NOT NULL, temperature REAL DEFAULT 0, heart_rate INTEGER DEFAULT 0, respiratory_rate INTEGER DEFAULT 0, weight_at_visit REAL DEFAULT 0, FOREIGN KEY(pet_id) REFERENCES pets(id) ON DELETE CASCADE, FOREIGN KEY(doctor_id) REFERENCES doctors(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS notifications(id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL, title TEXT NOT NULL, message TEXT NOT NULL, is_read INTEGER DEFAULT 0, created_at TEXT NOT NULL)''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS consultation_results(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL, observation TEXT DEFAULT '', diagnosis TEXT DEFAULT '', advice TEXT DEFAULT '', forbidden TEXT DEFAULT '', warning_signs TEXT DEFAULT '', follow_up TEXT DEFAULT '', control_decision TEXT DEFAULT '', FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS prescriptions(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL, notes TEXT DEFAULT '', created_at TEXT NOT NULL, FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS prescription_items(id INTEGER PRIMARY KEY AUTOINCREMENT, prescription_id INTEGER NOT NULL, medicine_name TEXT NOT NULL, form TEXT DEFAULT '', dose TEXT DEFAULT '', frequency TEXT DEFAULT '', duration TEXT DEFAULT '', method TEXT DEFAULT '', qty TEXT DEFAULT '', FOREIGN KEY(prescription_id) REFERENCES prescriptions(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS medicine_orders(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL, delivery_address TEXT NOT NULL, medicine_price REAL DEFAULT 0, delivery_fee REAL DEFAULT 0, total_price REAL DEFAULT 0, status TEXT NOT NULL DEFAULT 'waiting_payment', created_at TEXT NOT NULL, FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS monitoring_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL, date TEXT NOT NULL, appetite TEXT DEFAULT '', activity TEXT DEFAULT '', condition TEXT DEFAULT '', symptoms TEXT DEFAULT '', medicine_effects TEXT DEFAULT '', photo TEXT DEFAULT '', FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS reviews(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL UNIQUE, rating_doctor REAL DEFAULT 0, rating_info REAL DEFAULT 0, rating_app REAL DEFAULT 0, rating_quality REAL DEFAULT 0, review_text TEXT DEFAULT '', created_at TEXT NOT NULL, FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS help_tickets(id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL, category TEXT NOT NULL, description TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'open', admin_reply TEXT DEFAULT '', created_at TEXT NOT NULL, FOREIGN KEY(user_id) REFERENCES users(id))''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS services(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, category TEXT NOT NULL, price REAL NOT NULL, status TEXT DEFAULT 'Aktif')''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS medicines(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, category TEXT NOT NULL, stock INTEGER NOT NULL, price REAL NOT NULL, status TEXT DEFAULT 'Tersedia')''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS user_activity_logs(id SERIAL PRIMARY KEY, user_id INTEGER NOT NULL, category TEXT NOT NULL DEFAULT 'umum', action_type TEXT NOT NULL DEFAULT 'update', title TEXT NOT NULL, description TEXT NOT NULL DEFAULT '', changes_json TEXT DEFAULT '[]', created_at TEXT NOT NULL)''');
    await db.execute(
        '''CREATE TABLE IF NOT EXISTS chat_presence(id SERIAL PRIMARY KEY, consultation_id INTEGER NOT NULL, user_id INTEGER NOT NULL, is_in_chat INTEGER DEFAULT 1, last_seen TEXT NOT NULL, UNIQUE(consultation_id, user_id))''');

    // Auto-migrate new doctor fields if table already existed
    final docNewCols = [
      'nik TEXT DEFAULT \'\'',
      'strv_number TEXT DEFAULT \'\'',
      'kta_pdhi TEXT DEFAULT \'\'',
      'sip_expiry TEXT DEFAULT \'\'',
      'clinic_name TEXT DEFAULT \'\'',
      'clinic_city TEXT DEFAULT \'\'',
      'ktp_photo TEXT DEFAULT \'\'',
      'strv_photo TEXT DEFAULT \'\'',
    ];
    for (final col in docNewCols) {
      try {
        await db.execute('ALTER TABLE doctors ADD COLUMN $col');
      } catch (_) {}
    }

    // Migrate gender 'Jantan' -> 'Ganteng', 'Betina' -> 'Cantik'
    try {
      await db.execute("UPDATE pets SET gender = 'Ganteng' WHERE LOWER(gender) = 'jantan'");
      await db.execute("UPDATE pets SET gender = 'Cantik' WHERE LOWER(gender) = 'betina'");
    } catch (_) {}

    // Migrate user_activity_logs 'Hewan' -> 'Anabul'
    try {
      await db.execute("UPDATE user_activity_logs SET title = REPLACE(title, 'Hewan', 'Anabul') WHERE title LIKE '%Hewan%'");
      await db.execute("UPDATE user_activity_logs SET description = REPLACE(description, 'hewan', 'anabul') WHERE description LIKE '%hewan%'");
      await db.execute("UPDATE user_activity_logs SET description = REPLACE(description, 'Hewan', 'Anabul') WHERE description LIKE '%Hewan%'");
      await db.execute("UPDATE user_activity_logs SET changes_json = REPLACE(changes_json, 'Nama Hewan', 'Nama Anabul') WHERE changes_json LIKE '%Nama Hewan%'");
      await db.execute("UPDATE user_activity_logs SET changes_json = REPLACE(changes_json, 'Foto Profil Hewan', 'Foto Profil Anabul') WHERE changes_json LIKE '%Foto Profil Hewan%'");
    } catch (_) {}

    // Auto-restore any pet allergy inadvertently erased to empty or '-'
    try {
      final logs = await db.query('user_activity_logs',
          where: "changes_json LIKE '%Riwayat Alergi%'");
      for (final l in logs) {
        final cJson = l['changes_json']?.toString() ?? '';
        final parsed = jsonDecode(cJson) as List<dynamic>? ?? [];
        for (final c in parsed) {
          if (c['field'] == 'Riwayat Alergi' &&
              (c['new'] == '-' || c['new'] == '')) {
            final oldVal = c['old']?.toString().trim();
            if (oldVal != null && oldVal.isNotEmpty && oldVal != '-') {
              final title = l['title']?.toString() ?? '';
              if (title.contains(':')) {
                final petName = title.split(':').last.trim();
                final petRows = await db.query('pets',
                    where:
                        "name = ? AND (alergi IS NULL OR alergi = '' OR alergi = '-')",
                    whereArgs: [petName]);
                for (final pr in petRows) {
                  await db.update('pets', {'alergi': oldVal},
                      where: 'id = ?', whereArgs: [pr['id']]);
                }
              }
            }
          }
        }
      }
    } catch (_) {}

    await _seed(db);
  }

  Future<void> _onUpgrade(PgDatabase db, int oldVersion, int newVersion) async {
    if (oldVersion < 11) {
      try {
        await db.execute('ALTER TABLE schedules ADD COLUMN max_patients INTEGER NOT NULL DEFAULT 1');
      } catch (e) {
        // column might exist
      }
    }
    if (oldVersion < 9) {
      try {
        await db.execute('ALTER TABLE messages ADD COLUMN is_read INTEGER DEFAULT 0');
      } catch (e) {
        // column might exist
      }
    }
    if (oldVersion < 2) {
      await db
          .execute('ALTER TABLE pets ADD COLUMN tanggal_lahir TEXT DEFAULT ""');
      await db
          .execute('ALTER TABLE pets ADD COLUMN warna_ciri TEXT DEFAULT ""');
      await db.execute(
          'ALTER TABLE pets ADD COLUMN status_steril TEXT DEFAULT "Belum Steril"');
      await db.execute('ALTER TABLE pets ADD COLUMN alergi TEXT DEFAULT ""');

      await db.execute(
          '''CREATE TABLE vaccinations(id INTEGER PRIMARY KEY AUTOINCREMENT, pet_id INTEGER NOT NULL, name TEXT NOT NULL, date TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'Aktif', next_date TEXT DEFAULT '', FOREIGN KEY(pet_id) REFERENCES pets(id))''');
      await db.execute(
          '''CREATE TABLE diseases(id INTEGER PRIMARY KEY AUTOINCREMENT, pet_id INTEGER NOT NULL, name TEXT NOT NULL, date TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'Sembuh', FOREIGN KEY(pet_id) REFERENCES pets(id))''');

      final rows =
          await db.query('pets', where: 'name = ?', whereArgs: ['Milo']);
      if (rows.isNotEmpty) {
        final petId = rows.first['id'];
        await db.update(
            'pets',
            {
              'tanggal_lahir': '12 Mei 2023',
              'warna_ciri': 'Bulu coklat keemasan'
            },
            where: 'id = ?',
            whereArgs: [petId]);
        await db.insert('vaccinations', {
          'pet_id': petId,
          'name': 'Vaksin Rabies',
          'date': '10 Jan 2025',
          'status': 'Aktif',
          'next_date': '10 Jan 2026'
        });
        await db.insert('vaccinations', {
          'pet_id': petId,
          'name': 'Vaksin DHPPI',
          'date': '10 Jan 2025',
          'status': 'Aktif',
          'next_date': ''
        });
        await db.insert('vaccinations', {
          'pet_id': petId,
          'name': 'Vaksin Leptospirosis',
          'date': '17 Feb 2025',
          'status': 'Aktif',
          'next_date': ''
        });
        await db.insert('diseases', {
          'pet_id': petId,
          'name': 'Dermatitis',
          'date': '5 Des 2024',
          'status': 'Sembuh'
        });
        await db.insert('diseases', {
          'pet_id': petId,
          'name': 'Infeksi Telinga',
          'date': '12 Nov 2024',
          'status': 'Sembuh'
        });
      }
    }
    if (oldVersion < 3) {
      await db.execute(
          'ALTER TABLE doctors ADD COLUMN consultation_fee REAL DEFAULT 50000');
      await db.execute(
          '''CREATE TABLE complaints(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL, service_type TEXT DEFAULT '', main_complaints TEXT DEFAULT '', duration TEXT DEFAULT '', appetite TEXT DEFAULT '', activity TEXT DEFAULT '', urine TEXT DEFAULT '', feces TEXT DEFAULT '', vomit INTEGER DEFAULT 0, respiratory TEXT DEFAULT '', skin_coat TEXT DEFAULT '', medication TEXT DEFAULT '', photos_videos TEXT DEFAULT '', FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');
      await db.execute(
          '''CREATE TABLE screenings(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL, difficulty_breathing INTEGER DEFAULT 0, seizures INTEGER DEFAULT 0, unconscious INTEGER DEFAULT 0, heavy_bleeding INTEGER DEFAULT 0, severe_trauma INTEGER DEFAULT 0, cannot_stand INTEGER DEFAULT 0, poisoning INTEGER DEFAULT 0, cannot_urinate INTEGER DEFAULT 0, continuous_vomiting INTEGER DEFAULT 0, result_category TEXT DEFAULT 'Ringan', FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');

      // Update dummy doctor fee
      await db.update('doctors', {'consultation_fee': 75000});
    }
    if (oldVersion < 4) {
      await db.execute(
          "ALTER TABLE consultations ADD COLUMN method TEXT DEFAULT 'Chat'");
    }
    if (oldVersion < 5) {
      await db.execute(
          '''CREATE TABLE consultation_results(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL, observation TEXT DEFAULT '', diagnosis TEXT DEFAULT '', advice TEXT DEFAULT '', forbidden TEXT DEFAULT '', warning_signs TEXT DEFAULT '', follow_up TEXT DEFAULT '', FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');
      await db.execute(
          '''CREATE TABLE prescriptions(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL, notes TEXT DEFAULT '', created_at TEXT NOT NULL, FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');
      await db.execute(
          '''CREATE TABLE prescription_items(id INTEGER PRIMARY KEY AUTOINCREMENT, prescription_id INTEGER NOT NULL, medicine_name TEXT NOT NULL, form TEXT DEFAULT '', dose TEXT DEFAULT '', frequency TEXT DEFAULT '', duration TEXT DEFAULT '', method TEXT DEFAULT '', qty TEXT DEFAULT '', FOREIGN KEY(prescription_id) REFERENCES prescriptions(id))''');
      await db.execute(
          '''CREATE TABLE medicine_orders(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL, delivery_address TEXT NOT NULL, medicine_price REAL DEFAULT 0, delivery_fee REAL DEFAULT 0, total_price REAL DEFAULT 0, status TEXT NOT NULL DEFAULT 'waiting_payment', created_at TEXT NOT NULL, FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');
      await db.execute(
          '''CREATE TABLE monitoring_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL, date TEXT NOT NULL, appetite TEXT DEFAULT '', activity TEXT DEFAULT '', condition TEXT DEFAULT '', symptoms TEXT DEFAULT '', medicine_effects TEXT DEFAULT '', photo TEXT DEFAULT '', FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');
    }
    if (oldVersion < 6) {
      await db.execute(
          "ALTER TABLE consultations ADD COLUMN is_control INTEGER DEFAULT 0");
      await db.execute(
          "ALTER TABLE consultations ADD COLUMN parent_consultation_id INTEGER");
      await db.execute(
          "ALTER TABLE consultation_results ADD COLUMN control_decision TEXT DEFAULT ''");
      await db.execute(
          '''CREATE TABLE reviews(id INTEGER PRIMARY KEY AUTOINCREMENT, consultation_id INTEGER NOT NULL UNIQUE, rating_doctor REAL DEFAULT 0, rating_info REAL DEFAULT 0, rating_app REAL DEFAULT 0, rating_quality REAL DEFAULT 0, review_text TEXT DEFAULT '', created_at TEXT NOT NULL, FOREIGN KEY(consultation_id) REFERENCES consultations(id))''');
      await db.execute(
          '''CREATE TABLE help_tickets(id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL, category TEXT NOT NULL, description TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'open', admin_reply TEXT DEFAULT '', created_at TEXT NOT NULL, FOREIGN KEY(user_id) REFERENCES users(id))''');
    }
    if (oldVersion < 7) {
      await db.execute("ALTER TABLE users ADD COLUMN photo TEXT DEFAULT ''");
    }
    if (oldVersion < 8) {
      await db.execute("ALTER TABLE pets ADD COLUMN additional_photos TEXT DEFAULT '[]'");
    }
    if (oldVersion < 10) {
      final now = DateTime.now().toIso8601String();
      final doc2Id = await db.insert('users', {
        'name': 'Drh. Budi Santoso',
        'email': 'budisantoso@halopet.com',
        'password_hash': hashPassword('123456'),
        'phone': '081234567893',
        'role': 'doctor',
        'created_at': now
      });
      await db.insert('doctors', {
        'user_id': doc2Id,
        'specialist': 'Hewan Besar',
        'license': 'SIP-HP-002',
        'rating': 4.9,
        'experience': 10,
        'bio': 'Spesialis hewan ternak dan hewan besar dengan pengalaman 10 tahun.',
        'consultation_fee': 100000,
        'verified': 1
      });
      final doc3Id = await db.insert('users', {
        'name': 'Drh. Citra Lestari',
        'email': 'citralestari@halopet.com',
        'password_hash': hashPassword('123456'),
        'phone': '081234567894',
        'role': 'doctor',
        'created_at': now
      });
      await db.insert('doctors', {
        'user_id': doc3Id,
        'specialist': 'Hewan Eksotik',
        'license': 'SIP-HP-003',
        'rating': 4.7,
        'experience': 5,
        'bio': 'Penyayang hewan eksotik, siap membantu reptil dan burung kesayangan Anda.',
        'consultation_fee': 150000,
        'verified': 1
      });
    }
    if (oldVersion < 12) {
      await db.execute(
          '''CREATE TABLE services(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, category TEXT NOT NULL, price REAL NOT NULL, status TEXT DEFAULT 'Aktif')''');
      await db.execute(
          '''CREATE TABLE medicines(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, category TEXT NOT NULL, stock INTEGER NOT NULL, price REAL NOT NULL, status TEXT DEFAULT 'Tersedia')''');
      // Tambah dummy services
      await db.insert('services', {'name': 'Vaksinasi Rabies', 'category': 'Vaksin', 'price': 150000});
      await db.insert('services', {'name': 'Sterilisasi Kucing', 'category': 'Operasi', 'price': 500000});
      await db.insert('services', {'name': 'Grooming Lengkap', 'category': 'Perawatan', 'price': 100000});
      // Tambah dummy medicines
      await db.insert('medicines', {'name': 'Amoxicillin 250mg', 'category': 'Antibiotik', 'stock': 120, 'price': 50000});
      await db.insert('medicines', {'name': 'Vaksin Feline Trio', 'category': 'Vaksin', 'stock': 35, 'price': 200000});
      await db.insert('medicines', {'name': 'Drontal Cat', 'category': 'Obat Cacing', 'stock': 0, 'price': 25000, 'status': 'Habis'});
    }
    if (oldVersion < 13) {
      await db.execute("ALTER TABLE pets ADD COLUMN microchip_id TEXT DEFAULT ''");
      await db.execute("ALTER TABLE pets ADD COLUMN blood_type TEXT DEFAULT ''");
      
      await db.execute("ALTER TABLE medical_records ADD COLUMN temperature REAL DEFAULT 0");
      await db.execute("ALTER TABLE medical_records ADD COLUMN heart_rate INTEGER DEFAULT 0");
      await db.execute("ALTER TABLE medical_records ADD COLUMN respiratory_rate INTEGER DEFAULT 0");
      await db.execute("ALTER TABLE medical_records ADD COLUMN weight_at_visit REAL DEFAULT 0");
      
      await db.execute("ALTER TABLE vaccinations ADD COLUMN brand TEXT DEFAULT ''");
      await db.execute("ALTER TABLE vaccinations ADD COLUMN batch_number TEXT DEFAULT ''");
      
      await db.execute("ALTER TABLE screenings ADD COLUMN mucous_membrane TEXT DEFAULT ''");
      await db.execute("ALTER TABLE screenings ADD COLUMN crt TEXT DEFAULT ''");
      
      await db.execute("ALTER TABLE complaints ADD COLUMN water_intake TEXT DEFAULT ''");
    }
  }

  String hashPassword(String password) =>
      sha256.convert(utf8.encode(password)).toString();

  Future<void> _seed(PgDatabase db) async {
    final count = _firstIntValue(
            await db.rawQuery("SELECT COUNT(*) FROM users WHERE email = 'owner@halopet.com'")) ??
        0;
    if (count > 0) return; // Only return if owner is already seeded

    final now = DateTime.now().toIso8601String();
    
    // Use raw queries with ON CONFLICT DO NOTHING to avoid crashing if partially seeded
    await db.execute('''
      INSERT INTO users (name, email, password_hash, phone, role, created_at) 
      VALUES ('Adel Pemilik', 'owner@halopet.com', '${hashPassword('123456')}', '081234567890', 'owner', '$now')
      ON CONFLICT (email) DO NOTHING
    ''');
    
    final ownerRows = await db.rawQuery("SELECT id FROM users WHERE email = 'owner@halopet.com'");
    if (ownerRows.isEmpty) return;
    final ownerId = ownerRows.first['id'] as int;
    final doctorUserId = await db.insert('users', {
      'name': 'Drh. Andi Pratama',
      'email': 'andipratama@halopet.com',
      'password_hash': hashPassword('123456'),
      'phone': '081234567891',
      'role': 'doctor',
      'created_at': now
    });
    await db.insert('users', {
      'name': 'Administrator HaloPet',
      'email': 'admin@halopet.com',
      'password_hash': hashPassword('123456'),
      'phone': '081234567892',
      'role': 'admin',
      'created_at': now
    });
    final doctorId = await db.insert('doctors', {
      'user_id': doctorUserId,
      'specialist': 'Hewan Kecil',
      'license': 'SIP-HP-001',
      'rating': 4.8,
      'experience': 7,
      'bio': 'Dokter hewan dengan fokus pada kesehatan kucing dan anjing.',
      'consultation_fee': 75000,
      'verified': 1
    });

    final doc2Id = await db.insert('users', {
      'name': 'Drh. Budi Santoso',
      'email': 'budisantoso@halopet.com',
      'password_hash': hashPassword('123456'),
      'phone': '081234567893',
      'role': 'doctor',
      'created_at': now
    });
    await db.insert('doctors', {
      'user_id': doc2Id,
      'specialist': 'Hewan Besar',
      'license': 'SIP-HP-002',
      'rating': 4.9,
      'experience': 10,
      'bio': 'Spesialis hewan ternak dan hewan besar dengan pengalaman 10 tahun.',
      'consultation_fee': 100000,
      'verified': 1
    });

    final doc3Id = await db.insert('users', {
      'name': 'Drh. Citra Lestari',
      'email': 'citralestari@halopet.com',
      'password_hash': hashPassword('123456'),
      'phone': '081234567894',
      'role': 'doctor',
      'created_at': now
    });
    await db.insert('doctors', {
      'user_id': doc3Id,
      'specialist': 'Hewan Eksotik',
      'license': 'SIP-HP-003',
      'rating': 4.7,
      'experience': 5,
      'bio': 'Penyayang hewan eksotik, siap membantu reptil dan burung kesayangan Anda.',
      'consultation_fee': 150000,
      'verified': 1
    });
    final petId = await db.insert('pets', {
      'owner_id': ownerId,
      'name': 'Milo',
      'species': 'Kucing',
      'breed': 'Persia',
      'gender': 'Ganteng',
      'age': 2,
      'weight': 4.2,
      'photo': '',
      'tanggal_lahir': '12 Mei 2023',
      'warna_ciri': 'Bulu coklat keemasan',
      'status_steril': 'Belum Steril',
      'alergi': ''
    });

    // Seed new tables
    await db.insert('vaccinations', {
      'pet_id': petId,
      'name': 'Vaksin Rabies',
      'date': '10 Jan 2025',
      'status': 'Aktif',
      'next_date': '10 Jan 2026'
    });
    await db.insert('vaccinations', {
      'pet_id': petId,
      'name': 'Vaksin DHPPI',
      'date': '10 Jan 2025',
      'status': 'Aktif',
      'next_date': ''
    });
    await db.insert('vaccinations', {
      'pet_id': petId,
      'name': 'Vaksin Leptospirosis',
      'date': '17 Feb 2025',
      'status': 'Aktif',
      'next_date': ''
    });
    await db.insert('diseases', {
      'pet_id': petId,
      'name': 'Dermatitis',
      'date': '5 Des 2024',
      'status': 'Sembuh'
    });
    await db.insert('diseases', {
      'pet_id': petId,
      'name': 'Infeksi Telinga',
      'date': '12 Nov 2024',
      'status': 'Sembuh'
    });

    final dates =
        List.generate(14, (i) => DateTime.now().add(Duration(days: i + 1)))
            .where((d) => d.weekday >= 1 && d.weekday <= 5)
            .toList();
    for (final date in dates) {
      final ds =
          '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      for (final time in ['09:00 - 09:30', '11:00 - 11:30', '14:00 - 14:30']) {
        await db.insert('schedules', {
          'doctor_id': doctorId,
          'date': ds,
          'time': time,
          'status': 'available'
        });
      }
    }
    await db.insert('medical_records', {
      'pet_id': petId,
      'doctor_id': doctorId,
      'consultation_id': null,
      'diagnosis': 'Pemeriksaan rutin',
      'treatment': 'Pemeriksaan fisik dan suhu tubuh',
      'medicine': 'Vitamin hewan',
      'notes': 'Kondisi sehat. Jaga pola makan dan hidrasi.',
      'date': now
    });

    // ── Seed dummy consultations (finished) for revenue chart ──────────────────
    // Inserts 1–4 completed consultations per day for the past 7 days so the
    // admin dashboard revenue chart shows meaningful data on first launch.
    final seedCounts    = [2, 3, 1, 4, 2, 3, 2];   // per day, oldest → today
    final seedDoctorIds = [doctorId, doctorId, doctorId, doctorId,
                           doctorId, doctorId, doctorId];
    for (int dayOffset = 6; dayOffset >= 0; dayOffset--) {
      final day = DateTime.now().subtract(Duration(days: dayOffset));
      final dayStr =
          '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
      final int count = seedCounts[6 - dayOffset];
      final int dId   = seedDoctorIds[6 - dayOffset];
      for (int k = 0; k < count; k++) {
        // Create a dummy schedule slot for this day
        final schedId = await db.insert('schedules', {
          'doctor_id': dId,
          'date': dayStr,
          'time': '${9 + k * 2}:00',
          'status': 'booked',
          'max_patients': 1,
        });
        // Create a finished consultation
        await db.insert('consultations', {
          'pet_id': petId,
          'doctor_id': dId,
          'schedule_id': schedId,
          'complaint': 'Pemeriksaan rutin harian (seed)',
          'method': 'Chat',
          'status': 'finished',
          'is_control': 0,
          'parent_consultation_id': null,
          'created_at': '${dayStr}T${(9 + k * 2).toString().padLeft(2, '0')}:00:00.000',
        });
      }
    }
  }

  Future<Map<String, Object?>?> login(String email, String password) async {
    final db = await database;
    final cleanInput = email.trim();
    final lowerInput = cleanInput.toLowerCase();
    final normalizedPhone = cleanInput.replaceAll(RegExp(r'[\s\-]'), '');
    final altPhone = normalizedPhone.startsWith('+62')
        ? '0${normalizedPhone.substring(3)}'
        : (normalizedPhone.startsWith('62')
            ? '0${normalizedPhone.substring(2)}'
            : (normalizedPhone.startsWith('0')
                ? '62${normalizedPhone.substring(1)}'
                : normalizedPhone));

    final rows = await db.query(
      'users',
      where:
          '(LOWER(email) = ? OR phone = ? OR phone = ?) AND password_hash = ?',
      whereArgs: [lowerInput, normalizedPhone, altPhone, hashPassword(password)],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<bool> updateUserPassword({
    required int userId,
    required String newPassword,
  }) async {
    final db = await database;
    final newHash = hashPassword(newPassword);
    final count = await db.update(
      'users',
      {'password_hash': newHash},
      where: 'id = ?',
      whereArgs: [userId],
    );
    if (count > 0) {
      await logUserActivity(
        userId: userId,
        category: 'keamanan',
        actionType: 'update',
        title: 'Ubah Kata Sandi',
        description: 'Kata sandi akun berhasil diperbarui melalui verifikasi OTP.',
      );
      return true;
    }
    return false;
  }

  Future<int> registerOwner(
      {required String name,
      required String email,
      required String password,
      required String phone}) async {
    final db = await database;

    final existing = await db.query('users',
        where: 'LOWER(email) = ? OR phone = ?',
        whereArgs: [email.toLowerCase().trim(), phone],
        limit: 1);
        
    if (existing.isNotEmpty) {
      final row = existing.first;
      if ((row['email'] as String).toLowerCase() == email.toLowerCase().trim()) {
        throw Exception('Email sudah terdaftar.');
      }
      if (row['phone'] == phone) {
        throw Exception('Nomor telepon sudah terdaftar.');
      }
    }

    return db.insert('users', {
      'name': name,
      'email': email.toLowerCase().trim(),
      'password_hash': hashPassword(password),
      'phone': phone,
      'role': 'owner',
      'created_at': DateTime.now().toIso8601String()
    });
  }

  Future<int> registerDoctor({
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
    double consultationFee = 25000,
    int verified = 0,
  }) async {
    final db = await database;

    final existing = await db.query('users',
        where: 'LOWER(email) = ? OR phone = ?',
        whereArgs: [email.toLowerCase().trim(), phone],
        limit: 1);

    if (existing.isNotEmpty) {
      final row = existing.first;
      if ((row['email'] as String).toLowerCase() == email.toLowerCase().trim()) {
        throw Exception('Email sudah terdaftar.');
      }
      if (row['phone'] == phone) {
        throw Exception('Nomor telepon sudah terdaftar.');
      }
    }

    final existingLicense = await db.query('doctors',
        where: 'license = ?',
        whereArgs: [license.trim()],
        limit: 1);
    if (existingLicense.isNotEmpty) {
      throw Exception('Nomor SIP sudah terdaftar.');
    }

    final doctorName = name.trim();

    final userId = await db.insert('users', {
      'name': doctorName,
      'email': email.toLowerCase().trim(),
      'password_hash': hashPassword(password),
      'phone': phone,
      'photo': photo,
      'role': 'doctor',
      'created_at': DateTime.now().toIso8601String()
    });

    try {
      final docId = await db.insert('doctors', {
        'user_id': userId,
        'specialist': specialist,
        'license': license,
        'gender': gender,
        'rating': 5.0,
        'experience': experience,
        'bio': bio.isNotEmpty
            ? bio
            : 'Dokter hewan spesialis $specialist siap melayani konsultasi.',
        'consultation_fee': consultationFee,
        'clinic_address': clinicAddress,
        'birth_date': birthDate,
        'alumnus': alumnus,
        'surat_ijin': suratIjin,
        'nik': nik,
        'strv_number': strvNumber,
        'kta_pdhi': ktaPdhi,
        'sip_expiry': sipExpiry,
        'clinic_name': clinicName,
        'clinic_city': clinicCity,
        'ktp_photo': ktpPhoto,
        'strv_photo': strvPhoto,
        'work_schedule': workSchedule,
        'verified': verified,
      });

      try {
        if (workSchedule.trim().isNotEmpty) {
          await applyDoctorRegisteredSchedules(
            docId,
            workScheduleJson: workSchedule,
          );
        } else {
          await ensureDoctorDefaultSchedules(docId);
        }
      } catch (_) {}
    } catch (e) {
      await db.delete('users', where: 'id = ?', whereArgs: [userId]);
      rethrow;
    }

    return userId;
  }

  Future<String?> checkUserExisting({required String email, required String phone}) async {
    final db = await database;
    final existing = await db.query('users',
        where: 'LOWER(email) = ? OR phone = ?',
        whereArgs: [email.toLowerCase().trim(), phone.trim()],
        limit: 1);

    if (existing.isNotEmpty) {
      final row = existing.first;
      if ((row['email'] as String).toLowerCase() == email.toLowerCase().trim()) {
        return 'Email sudah terdaftar. Silakan gunakan email lain.';
      }
      if (row['phone'] == phone.trim()) {
        return 'Nomor telepon sudah terdaftar.';
      }
    } else {
      // Bersihkan akun yatim di auth.users (mis. bekas gagal OTP atau akun yang sudah dihapus)
      // agar Supabase Auth tidak menganggap email sudah confirmed dan tetap mengirim email OTP baru.
      try {
        await db.execute(
          'DELETE FROM auth.users WHERE LOWER(email) = ?',
          [email.toLowerCase().trim()],
        );
      } catch (_) {}
    }
    return null;
  }

  /// Menyiapkan pengiriman OTP untuk pengguna yang sudah terdaftar (fitur Lupa Kata Sandi).
  /// Mengembalikan map berisi data user dari `public.users` beserta flag `in_auth`.
  Future<Map<String, dynamic>?> preparePasswordResetOtp(String emailOrPhone) async {
    final db = await database;
    final clean = emailOrPhone.trim().toLowerCase();
    final rows = await db.query(
      'users',
      where: 'LOWER(email) = ? OR phone = ?',
      whereArgs: [clean, emailOrPhone.trim()],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final userRow = Map<String, dynamic>.from(rows.first);
    final targetEmail = (userRow['email'] as String).trim().toLowerCase();

    bool inAuth = false;
    try {
      final authRows = await db.rawQuery(
        'SELECT id FROM auth.users WHERE LOWER(email) = ? LIMIT 1',
        [targetEmail],
      );
      inAuth = authRows.isNotEmpty;
      if (inAuth) {
        await db.execute(
          'UPDATE auth.users SET email_confirmed_at = NULL, confirmation_sent_at = NULL WHERE LOWER(email) = ?',
          [targetEmail],
        );
      }
    } catch (_) {}

    userRow['in_auth'] = inAuth;
    return userRow;
  }

  /// Mengambil konfigurasi Agora (token, channel, certificate) yang tersimpan
  /// di tabel `app_settings` Supabase agar tersinkronisasi otomatis antar 2 HP.
  Future<Map<String, String>> getAgoraSettings() async {
    final result = <String, String>{};
    try {
      final db = await database;
      await db.execute(
        'CREATE TABLE IF NOT EXISTS app_settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
      );
      final rows = await db.query('app_settings');
      for (final r in rows) {
        final k = r['key']?.toString() ?? '';
        final v = r['value']?.toString() ?? '';
        if (k.isNotEmpty) result[k] = v;
      }
    } catch (_) {}
    return result;
  }

  /// Menyimpan konfigurasi Agora ke tabel `app_settings` di Supabase
  /// sehingga kedua perangkat HP langsung mendapatkan token/certificate yang sama.
  Future<void> saveAgoraSettings({
    String? token,
    String? channel,
    String? certificate,
  }) async {
    try {
      final db = await database;
      await db.execute(
        'CREATE TABLE IF NOT EXISTS app_settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
      );
      Future<void> upsert(String k, String v) async {
        await db.execute(
          'INSERT INTO app_settings(key, value) VALUES (?, ?) ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value',
          [k, v.trim()],
        );
      }

      if (token != null) await upsert('agora_token', token);
      if (channel != null) await upsert('agora_channel', channel);
      if (certificate != null) await upsert('agora_certificate', certificate);
    } catch (_) {}
  }

  Future<bool> checkDoctorLicenseExisting(String license) async {
    final db = await database;
    final existing = await db.query('doctors',
        where: 'license = ?',
        whereArgs: [license.trim()],
        limit: 1);
    return existing.isNotEmpty;
  }

  Future<List<Map<String, Object?>>> getPets(int ownerId) async =>
      (await database).query('pets',
          where: 'owner_id = ?', whereArgs: [ownerId], orderBy: 'id DESC');

  Future<Map<String, Object?>?> getPet(int id) async {
    final rows = await (await database).query(
      'pets',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isNotEmpty ? rows.first : null;
  }

  Future<int> addPet(Map<String, Object?> data) async {
    final db = await database;
    final map = Map<String, Object?>.from(data);
    if (map.containsKey('gender')) {
      map['gender'] = normalizeGender(map['gender']?.toString());
    }
    final id = await db.insert('pets', map);
    final ownerId = data['owner_id'] as int?;
    if (ownerId != null) {
      final petName = data['name']?.toString() ?? 'Anabul';
      final species = data['species']?.toString() ?? '-';
      final breed = data['breed']?.toString() ?? '-';
      await logUserActivity(
        userId: ownerId,
        category: 'hewan',
        actionType: 'create',
        title: 'Menambahkan Anabul Baru: $petName',
        description: 'Menambahkan profil $species ($breed) ke daftar anabul kesayangan.',
        changes: [
          {'field': 'Nama Anabul', 'old': '-', 'new': petName},
          {'field': 'Spesies & Ras', 'old': '-', 'new': '$species • $breed'},
          if ((data['gender']?.toString() ?? '').isNotEmpty)
            {'field': 'Jenis Kelamin', 'old': '-', 'new': '${data['gender']}'},
          if ((data['weight']?.toString() ?? '').isNotEmpty)
            {'field': 'Berat Badan', 'old': '-', 'new': '${data['weight']} kg'},
          if ((data['tanggal_lahir']?.toString() ?? '').isNotEmpty)
            {'field': 'Tanggal Lahir', 'old': '-', 'new': '${data['tanggal_lahir']}'},
        ],
      );
    }
    return id;
  }

  Future<int> updatePet(int id, Map<String, Object?> data) async {
    final db = await database;
    final map = Map<String, Object?>.from(data);
    if (map.containsKey('gender')) {
      map['gender'] = normalizeGender(map['gender']?.toString());
    }

    Map<String, Object?>? oldPet;
    try {
      final rows = await db.query('pets', where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isNotEmpty) oldPet = rows.first;
    } catch (_) {}

    final result = await db.update('pets', map, where: 'id = ?', whereArgs: [id]);

    try {
      final ownerId = (data['owner_id'] as int?) ?? (oldPet?['owner_id'] as int?);
      if (ownerId != null && oldPet != null) {
        final changes = <Map<String, String>>[];
        final fieldLabels = <String, String>{
          'name': 'Nama Anabul',
          'species': 'Spesies',
          'breed': 'Ras',
          'gender': 'Jenis Kelamin',
          'age': 'Umur (Tahun)',
          'weight': 'Berat Badan (kg)',
          'tanggal_lahir': 'Tanggal Lahir',
          'warna_ciri': 'Warna & Ciri Fisik',
          'status_steril': 'Status Steril',
          'alergi': 'Riwayat Alergi',
          'microchip_id': 'ID Microchip',
          'blood_type': 'Golongan Darah',
        };

        for (final entry in fieldLabels.entries) {
          if (data.containsKey(entry.key)) {
            if (entry.key == 'gender') {
              final oldGender = normalizeGender(oldPet['gender']?.toString());
              final newGender = normalizeGender(data['gender']?.toString());
              if (oldGender != newGender) {
                changes.add({
                  'field': entry.value,
                  'old': oldGender,
                  'new': newGender,
                });
              }
              continue;
            }

            final oldVal = (oldPet[entry.key]?.toString() ?? '').trim();
            final newVal = (data[entry.key]?.toString() ?? '').trim();
            if (oldVal != newVal) {
              changes.add({
                'field': entry.value,
                'old': oldVal.isEmpty ? '-' : oldVal,
                'new': newVal.isEmpty ? '-' : newVal,
              });
            }
          }
        }

        if (data.containsKey('photo')) {
          final oldPhoto = (oldPet['photo']?.toString() ?? '').trim();
          final newPhoto = (data['photo']?.toString() ?? '').trim();
          if (oldPhoto != newPhoto) {
            changes.add({
              'field': 'Foto Profil Anabul',
              'old': oldPhoto.isEmpty ? 'Tidak ada foto' : 'Foto sebelumnya',
              'new': newPhoto.isEmpty ? 'Dihapus' : 'Foto baru diperbarui',
            });
          }
        }

        if (data.containsKey('additional_photos')) {
          final oldAdd = (oldPet['additional_photos']?.toString() ?? '[]').trim();
          final newAdd = (data['additional_photos']?.toString() ?? '[]').trim();
          if (oldAdd != newAdd) {
            changes.add({
              'field': 'Foto Fisik Tambahan',
              'old': 'Data sebelumnya',
              'new': 'Galeri foto fisik diperbarui',
            });
          }
        }

        final petName = (data['name']?.toString() ?? oldPet['name']?.toString() ?? 'Anabul').trim();
        await logUserActivity(
          userId: ownerId,
          category: 'hewan',
          actionType: 'update',
          title: 'Memperbarui Data Anabul: $petName',
          description: changes.isNotEmpty
              ? 'Mengubah ${changes.map((c) => c['field']).join(', ')} pada profil $petName.'
              : 'Menyimpan pembaruan pada profil anabul $petName.',
          changes: changes,
        );
      }
    } catch (_) {}

    return result;
  }

  Future<int> deletePet(int id) async {
    final db = await database;
    Map<String, Object?>? oldPet;
    try {
      final rows = await db.query('pets', where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isNotEmpty) oldPet = rows.first;
    } catch (_) {}
    try {
      // 1. Hapus catatan riwayat vaksinasi dan penyakit hewan
      try {
        await db.delete('vaccinations', where: 'pet_id = ?', whereArgs: [id]);
      } catch (_) {}
      try {
        await db.delete('diseases', where: 'pet_id = ?', whereArgs: [id]);
      } catch (_) {}

      // 2. Bersihkan seluruh konsultasi terkait hewan beserta data turunannya
      try {
        final consultations = await db.query('consultations', where: 'pet_id = ?', whereArgs: [id]);
        for (final cons in consultations) {
          final cId = cons['id'];
          if (cId != null) {
            try {
              final prescriptions = await db.query('prescriptions', where: 'consultation_id = ?', whereArgs: [cId]);
              for (final presc in prescriptions) {
                final pId = presc['id'];
                if (pId != null) {
                  await db.delete('prescription_items', where: 'prescription_id = ?', whereArgs: [pId]);
                }
              }
              await db.delete('prescriptions', where: 'consultation_id = ?', whereArgs: [cId]);
            } catch (_) {}
            try { await db.delete('complaints', where: 'consultation_id = ?', whereArgs: [cId]); } catch (_) {}
            try { await db.delete('screenings', where: 'consultation_id = ?', whereArgs: [cId]); } catch (_) {}
            try { await db.delete('messages', where: 'consultation_id = ?', whereArgs: [cId]); } catch (_) {}
            try { await db.delete('consultation_results', where: 'consultation_id = ?', whereArgs: [cId]); } catch (_) {}
            try { await db.delete('medicine_orders', where: 'consultation_id = ?', whereArgs: [cId]); } catch (_) {}
            try { await db.delete('monitoring_logs', where: 'consultation_id = ?', whereArgs: [cId]); } catch (_) {}
            try { await db.delete('reviews', where: 'consultation_id = ?', whereArgs: [cId]); } catch (_) {}
          }
        }
      } catch (_) {}

      // 3. Hapus rekam medis & data konsultasi yang merujuk pada hewan ini
      try {
        await db.delete('medical_records', where: 'pet_id = ?', whereArgs: [id]);
      } catch (_) {}
      try {
        await db.delete('consultations', where: 'pet_id = ?', whereArgs: [id]);
      } catch (_) {}

      // 4. Hapus data hewan utama
      final deleted = await db.delete('pets', where: 'id = ?', whereArgs: [id]);
      if (oldPet != null && oldPet['owner_id'] != null) {
        final petName = oldPet['name']?.toString() ?? 'Anabul';
        final species = oldPet['species']?.toString() ?? '-';
        final breed = oldPet['breed']?.toString() ?? '-';
        await logUserActivity(
          userId: oldPet['owner_id'] as int,
          category: 'hewan',
          actionType: 'delete',
          title: 'Menghapus Data Anabul: $petName',
          description: 'Menghapus profil anabul $petName ($species • $breed) dari akun.',
          changes: [
            {'field': 'Nama Anabul', 'old': petName, 'new': 'Dihapus'},
            {'field': 'Spesies & Ras', 'old': '$species • $breed', 'new': 'Dihapus'},
          ],
        );
      }
      return deleted;
    } catch (e) {
      print('Error deleting pet: $e');
      rethrow;
    }
  }

  Future<List<Map<String, Object?>>> getVaccinations(int petId) async =>
      (await database).query('vaccinations',
          where: 'pet_id = ?', whereArgs: [petId], orderBy: 'id DESC');
  Future<int> addVaccination(Map<String, Object?> data, {bool logActivity = true}) async {
    final db = await database;
    final id = await db.insert('vaccinations', data);
    if (logActivity) {
      try {
        final petId = data['pet_id'] as int?;
        if (petId != null) {
          final petRows = await db.query('pets', where: 'id = ?', whereArgs: [petId], limit: 1);
          if (petRows.isNotEmpty && petRows.first['owner_id'] != null) {
            final petName = petRows.first['name']?.toString() ?? 'Anabul';
            final vacName = data['name']?.toString() ?? 'Vaksin';
            final vacDate = data['date']?.toString() ?? '-';
            await logUserActivity(
              userId: petRows.first['owner_id'] as int,
              category: 'kesehatan',
              actionType: 'create',
              title: 'Menambah Riwayat Vaksinasi ($petName)',
              description: 'Menambahkan catatan vaksin "$vacName" pada tanggal $vacDate.',
              changes: [
                {'field': 'Nama Anabul', 'old': '-', 'new': petName},
                {'field': 'Nama Vaksin', 'old': '-', 'new': vacName},
                {'field': 'Tanggal Vaksin', 'old': '-', 'new': vacDate},
                if ((data['brand']?.toString() ?? '').isNotEmpty)
                  {'field': 'Merek Vaksin', 'old': '-', 'new': '${data['brand']}'},
                if ((data['batch_number']?.toString() ?? '').isNotEmpty)
                  {'field': 'Nomor Batch', 'old': '-', 'new': '${data['batch_number']}'},
              ],
            );
          }
        }
      } catch (_) {}
    }
    return id;
  }
  Future<int> deleteVaccination(int id) async {
    final db = await database;
    try {
      final rows = await db.query('vaccinations', where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isNotEmpty) {
        final vac = rows.first;
        final petId = vac['pet_id'] as int?;
        if (petId != null) {
          final petRows = await db.query('pets', where: 'id = ?', whereArgs: [petId], limit: 1);
          if (petRows.isNotEmpty && petRows.first['owner_id'] != null) {
            final petName = petRows.first['name']?.toString() ?? 'Anabul';
            await logUserActivity(
              userId: petRows.first['owner_id'] as int,
              category: 'kesehatan',
              actionType: 'delete',
              title: 'Menghapus Riwayat Vaksinasi ($petName)',
              description: 'Menghapus catatan vaksin "${vac['name']}" (${vac['date']}).',
              changes: [
                {'field': 'Nama Vaksin', 'old': '${vac['name']}', 'new': 'Dihapus'},
                {'field': 'Tanggal Vaksin', 'old': '${vac['date']}', 'new': 'Dihapus'},
              ],
            );
          }
        }
      }
    } catch (_) {}
    return await db.delete('vaccinations', where: 'id = ?', whereArgs: [id]);
  }
  Future<int> clearVaccinations(int petId) async =>
      (await database).delete('vaccinations', where: 'pet_id = ?', whereArgs: [petId]);

  Future<List<Map<String, Object?>>> getDiseases(int petId) async =>
      (await database).query('diseases',
          where: 'pet_id = ?', whereArgs: [petId], orderBy: 'id DESC');
  Future<int> addDisease(Map<String, Object?> data, {bool logActivity = true}) async {
    final db = await database;
    final id = await db.insert('diseases', data);
    if (logActivity) {
      try {
        final petId = data['pet_id'] as int?;
        if (petId != null) {
          final petRows = await db.query('pets', where: 'id = ?', whereArgs: [petId], limit: 1);
          if (petRows.isNotEmpty && petRows.first['owner_id'] != null) {
            final petName = petRows.first['name']?.toString() ?? 'Anabul';
            final disName = data['name']?.toString() ?? 'Penyakit';
            final disDate = data['date']?.toString() ?? '-';
            await logUserActivity(
              userId: petRows.first['owner_id'] as int,
              category: 'kesehatan',
              actionType: 'create',
              title: 'Menambah Riwayat Penyakit ($petName)',
              description: 'Menambahkan catatan riwayat penyakit "$disName" ($disDate).',
              changes: [
                {'field': 'Nama Anabul', 'old': '-', 'new': petName},
                {'field': 'Nama Penyakit', 'old': '-', 'new': disName},
                {'field': 'Tanggal', 'old': '-', 'new': disDate},
                {'field': 'Status', 'old': '-', 'new': '${data['status'] ?? 'Sembuh'}'},
              ],
            );
          }
        }
      } catch (_) {}
    }
    return id;
  }
  Future<int> deleteDisease(int id) async {
    final db = await database;
    try {
      final rows = await db.query('diseases', where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isNotEmpty) {
        final dis = rows.first;
        final petId = dis['pet_id'] as int?;
        if (petId != null) {
          final petRows = await db.query('pets', where: 'id = ?', whereArgs: [petId], limit: 1);
          if (petRows.isNotEmpty && petRows.first['owner_id'] != null) {
            final petName = petRows.first['name']?.toString() ?? 'Anabul';
            await logUserActivity(
              userId: petRows.first['owner_id'] as int,
              category: 'kesehatan',
              actionType: 'delete',
              title: 'Menghapus Riwayat Penyakit ($petName)',
              description: 'Menghapus catatan penyakit "${dis['name']}" (${dis['date']}).',
              changes: [
                {'field': 'Nama Penyakit', 'old': '${dis['name']}', 'new': 'Dihapus'},
                {'field': 'Tanggal', 'old': '${dis['date']}', 'new': 'Dihapus'},
              ],
            );
          }
        }
      }
    } catch (_) {}
    return await db.delete('diseases', where: 'id = ?', whereArgs: [id]);
  }
  Future<int> clearDiseases(int petId) async =>
      (await database).delete('diseases', where: 'pet_id = ?', whereArgs: [petId]);

  Future<List<Map<String, Object?>>> getDoctors() async {
    final now = DateTime.now();
    final todayStr =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final currentTimeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    return (await database).rawQuery('''
      SELECT 
        d.*, 
        u.name, 
        u.email, 
        u.phone,
        CASE 
          WHEN EXISTS (
            SELECT 1 FROM schedules s 
            WHERE s.doctor_id = d.id 
              AND s.date = '$todayStr' 
              AND s.status = 'available'
              AND SUBSTRING(s.time, 1, 5) > '$currentTimeStr'
          ) THEN 1 
          ELSE 0 
        END AS is_available_today,
        (
          SELECT COUNT(*) FROM schedules s 
          WHERE s.doctor_id = d.id 
            AND s.date = '$todayStr' 
            AND s.status = 'available'
            AND SUBSTRING(s.time, 1, 5) > '$currentTimeStr'
        ) AS available_slots_today,
        (
          SELECT COUNT(*) FROM schedules s 
          WHERE s.doctor_id = d.id 
            AND s.date = '$todayStr'
            AND SUBSTRING(s.time, 1, 5) > '$currentTimeStr'
        ) AS total_schedules_today
      FROM doctors d 
      JOIN users u ON u.id = d.user_id 
      WHERE d.verified = 1 
      ORDER BY is_available_today DESC, d.rating DESC
    ''');
  }

  /// Memeriksa apakah waktu jadwal sudah lewat dari waktu sekarang.
  /// Jika jadwal di hari kemarin/sebelumnya -> pasti kedaluwarsa.
  /// Jika jadwal di hari ini -> kedaluwarsa jika waktu sekarang >= waktu mulai jadwal.
  /// Jika jadwal di hari esok/mendatang -> belum kedaluwarsa.
  static bool isScheduleExpired(String dateStr, String timeStr) {
    if (dateStr.trim().isEmpty) return true;
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final sDate = DateTime.parse(dateStr.trim());
      final scheduleDateOnly = DateTime(sDate.year, sDate.month, sDate.day);

      if (scheduleDateOnly.isBefore(today)) return true;
      if (scheduleDateOnly.isAfter(today)) return false;

      // Jika tanggal adalah hari ini, bandingkan jam mulainya
      String startStr = timeStr.trim();
      if (startStr.contains('-')) {
        startStr = startStr.split('-').first.trim();
      }
      final parts = startStr.split(':');
      final hour = int.parse(parts[0].trim());
      final minute = parts.length > 1 ? int.parse(parts[1].trim()) : 0;

      final slotDateTime = DateTime(now.year, now.month, now.day, hour, minute);
      return !slotDateTime.isAfter(now);
    } catch (_) {
      return false;
    }
  }

  /// Format teks keluhan agar bersih dari JSON mentah dan menyajikan teks yang tepat untuk konsultasi reguler maupun kontrol.
  static String formatComplaintText({
    dynamic complaint,
    dynamic mainComplaints,
    bool isControl = false,
    dynamic parentComplaint,
    dynamic parentDiagnosis,
  }) {
    String text = '';

    // 1. Cek dari complaint jika bukan JSON
    final rawComplaint = complaint?.toString().trim() ?? '';
    if (rawComplaint.isNotEmpty &&
        !rawComplaint.startsWith('{') &&
        rawComplaint != '-' &&
        rawComplaint != 'null') {
      text = rawComplaint;
    }

    // 2. Jika text masih kosong atau berupa JSON mentah, coba ekstrak dari JSON
    if (text.isEmpty || text.startsWith('{')) {
      final rawMain = mainComplaints?.toString().trim() ?? '';
      final jsonCandidate = rawMain.startsWith('{')
          ? rawMain
          : (rawComplaint.startsWith('{') ? rawComplaint : '');

      if (jsonCandidate.isNotEmpty) {
        try {
          final parsed = jsonDecode(jsonCandidate);
          if (parsed is Map) {
            final ku = parsed['keluhan_utama']?.toString().trim() ?? '';
            final deskripsi = parsed['deskripsi']?.toString().trim() ?? '';
            final st = parsed['service_type']?.toString().trim() ?? '';
            if (ku.isNotEmpty && ku != '-' && ku != 'null') {
              text = ku;
            } else if (deskripsi.isNotEmpty) {
              text = deskripsi;
            } else if (st.isNotEmpty) {
              text = st;
            }
          }
        } catch (_) {}
      }

      if (text.isEmpty &&
          rawMain.isNotEmpty &&
          !rawMain.startsWith('{') &&
          rawMain != '-' &&
          rawMain != 'null') {
        text = rawMain;
      }
    }

    // 3. Fallback ke data konsultasi induk jika kontrol
    if (text.isEmpty && isControl) {
      final pDiag = parentDiagnosis?.toString().trim() ?? '';
      final pComp = parentComplaint?.toString().trim() ?? '';
      if (pDiag.isNotEmpty && pDiag != '-') {
        text = pDiag;
      } else if (pComp.isNotEmpty && !pComp.startsWith('{') && pComp != '-') {
        text = pComp;
      }
    }

    // 4. Fallback default jika masih kosong
    if (text.isEmpty || text == '-' || text == 'null') {
      text = isControl ? 'Pemeriksaan Ulang / Kontrol' : 'Pemeriksaan Kesehatan';
    }

    // 5. Khusus untuk sesi Kontrol, berikan keterangan kontrol yang rapi
    if (isControl) {
      final lower = text.toLowerCase();
      if (!lower.contains('kontrol') && !lower.contains('pemeriksaan ulang')) {
        return 'Kontrol Evaluasi ($text)';
      }
    }

    return text;
  }

  /// Memeriksa apakah waktu jadwal konsultasi sudah tiba (atau 5 menit sebelumnya).
  /// Mengembalikan true jika sudah masuk jadwalnya.
  /// Mengembalikan false jika belum pada jadwalnya.
  static bool canEnterConsultation(Map<String, dynamic> c) {
    final status = c['status']?.toString().toLowerCase() ?? '';
    // Status yang tidak valid untuk masuk chat
    if (status == 'waiting_payment' ||
        status == 'cancelled' ||
        status == 'finished' ||
        status == 'completed' ||
        status == 'selesai') {
      return false;
    }

    // Jika waktu sesi konsultasi telah selesai, ruang konsultasi sudah tidak dapat dimasuki lagi (dianggap selesai)
    final endDt = getConsultationEndDateTime(c);
    final now = DateTime.now();
    if (endDt != null && now.isAfter(endDt)) {
      return false;
    }

    final startDt = getConsultationStartDateTime(c);
    if (startDt == null) {
      return status == 'in_progress' || status == 'accepted' || status == 'scheduled';
    }

    // Beri toleransi masuk 5 menit sebelum jadwal mulai
    final allowableEntryTime = startDt.subtract(const Duration(minutes: 5));
    return !now.isBefore(allowableEntryTime);
  }

  /// Mengambil objek DateTime waktu mulai sesi konsultasi
  static DateTime? getConsultationStartDateTime(Map<String, dynamic> c) {
    final dateStr = (c['schedule_date'] ?? c['date'])?.toString().trim() ?? '';
    final timeStr = (c['schedule_time'] ?? c['time'])?.toString().trim() ?? '';
    if (dateStr.isEmpty || timeStr.isEmpty || timeStr == '-') return null;

    try {
      int year = 0, month = 0, day = 0;
      if (dateStr.contains('-')) {
        final parts = dateStr.split(' ')[0].split('-');
        if (parts.length == 3) {
          if (parts[0].length == 4) {
            year = int.parse(parts[0]);
            month = int.parse(parts[1]);
            day = int.parse(parts[2].split('T').first);
          } else {
            day = int.parse(parts[0]);
            month = int.parse(parts[1]);
            year = int.parse(parts[2].split('T').first);
          }
        }
      } else if (dateStr.contains('/')) {
        final parts = dateStr.split(' ')[0].split('/');
        if (parts.length == 3) {
          if (parts[0].length == 4) {
            year = int.parse(parts[0]);
            month = int.parse(parts[1]);
            day = int.parse(parts[2]);
          } else {
            day = int.parse(parts[0]);
            month = int.parse(parts[1]);
            year = int.parse(parts[2]);
          }
        }
      }

      if (year == 0 || month == 0 || day == 0) return null;

      final cleanTime = timeStr.replaceAll(RegExp(r'(WIB|WITA|WIT)', caseSensitive: false), '').trim();
      String startTime = cleanTime;
      if (startTime.contains('-')) {
        startTime = startTime.split('-').first.trim();
      }
      final timeParts = startTime.split(':');
      final hour = int.parse(timeParts[0].trim());
      final minute = timeParts.length > 1 ? int.parse(timeParts[1].trim()) : 0;

      return DateTime(year, month, day, hour, minute);
    } catch (_) {
      return null;
    }
  }

  /// Mengambil objek DateTime waktu berakhirnya sesi konsultasi.
  /// Mendukung format tanggal YYYY-MM-DD dan DD-MM-YYYY, serta jam tunggal maupun rentang (misal 10:20 - 10:40).
  static DateTime? getConsultationEndDateTime(Map<String, dynamic> c) {
    final dateStr = (c['schedule_date'] ?? c['date'])?.toString().trim() ?? '';
    final timeStr = (c['schedule_time'] ?? c['time'])?.toString().trim() ?? '';

    if (dateStr.isEmpty && timeStr.isEmpty) {
      final createdAtStr = c['created_at']?.toString().trim() ?? '';
      if (createdAtStr.isNotEmpty) {
        final dt = DateTime.tryParse(createdAtStr);
        if (dt != null) {
          // Fallback batas waktu jika jadwal tidak terdefinisi: 2 jam setelah konsultasi dibuat
          return dt.add(const Duration(hours: 2));
        }
      }
      return null;
    }

    try {
      int year = 0, month = 0, day = 0;
      if (dateStr.contains('-')) {
        final parts = dateStr.split(' ')[0].split('-');
        if (parts.length == 3) {
          if (parts[0].length == 4) {
            year = int.parse(parts[0]);
            month = int.parse(parts[1]);
            day = int.parse(parts[2].split('T').first);
          } else {
            day = int.parse(parts[0]);
            month = int.parse(parts[1]);
            year = int.parse(parts[2].split('T').first);
          }
        }
      } else if (dateStr.contains('/')) {
        final parts = dateStr.split(' ')[0].split('/');
        if (parts.length == 3) {
          if (parts[0].length == 4) {
            year = int.parse(parts[0]);
            month = int.parse(parts[1]);
            day = int.parse(parts[2]);
          } else {
            day = int.parse(parts[0]);
            month = int.parse(parts[1]);
            year = int.parse(parts[2]);
          }
        }
      }

      if (year == 0 || month == 0 || day == 0) return null;

      final cleanTime = timeStr.replaceAll(RegExp(r'(WIB|WITA|WIT)', caseSensitive: false), '').trim();
      String startTimeStr = cleanTime;
      String endTimeStr = cleanTime;

      if (cleanTime.contains('-')) {
        final tParts = cleanTime.split('-');
        startTimeStr = tParts[0].trim();
        endTimeStr = tParts[1].trim();
      }

      final startParts = startTimeStr.split(':');
      final startHour = int.parse(startParts[0].trim());
      final startMinute = startParts.length > 1 ? int.parse(startParts[1].trim()) : 0;
      final startDt = DateTime(year, month, day, startHour, startMinute);

      DateTime endDt;
      if (cleanTime.contains('-')) {
        final endParts = endTimeStr.split(':');
        final endHour = int.parse(endParts[0].trim());
        final endMinute = endParts.length > 1 ? int.parse(endParts[1].trim()) : 0;
        endDt = DateTime(year, month, day, endHour, endMinute);

        // Jika jam berakhir melewati tengah malam
        if (endDt.isBefore(startDt)) {
          endDt = endDt.add(const Duration(days: 1));
        }
      } else {
        // Durasi standar konsultasi adalah 20 menit
        endDt = startDt.add(const Duration(minutes: 20));
      }

      return endDt;
    } catch (_) {
      return null;
    }
  }

  /// Mengecek apakah konsultasi yang belum dibayar sudah melewati jam selesai sesi konsultasi.
  static bool isUnpaidConsultationExpired(Map<String, dynamic> c) {
    final status = c['status']?.toString().toLowerCase().trim() ?? '';
    if (status != 'waiting_payment' && status != 'waiting' && status != 'menunggu') {
      return false;
    }
    final endDt = getConsultationEndDateTime(c);
    if (endDt == null) return false;
    return DateTime.now().isAfter(endDt);
  }

  /// Mengecek apakah konsultasi yang sudah dibuka / dibayar sudah melewati jam selesai sesi konsultasi.
  static bool isPaidConsultationExpired(Map<String, dynamic> c) {
    final status = c['status']?.toString().toLowerCase().trim() ?? '';
    // Hanya berlaku untuk konsultasi yang sudah aktif / terjadwal setelah pembayaran
    if (status != 'scheduled' &&
        status != 'accepted' &&
        status != 'in_progress' &&
        status != 'ongoing' &&
        status != 'progress' &&
        status != 'active') {
      return false;
    }
    final endDt = getConsultationEndDateTime(c);
    if (endDt == null) return false;
    return DateTime.now().isAfter(endDt);
  }

  /// Otomatis membatalkan (cancelled) konsultasi belum bayar yang telah lewat jamnya,
  /// serta menyelesaikan (finished) konsultasi aktif/terbayar yang telah melewati jam jadwal.
  Future<void> autoUpdateExpiredConsultationStatuses() async {
    try {
      final db = await database;

      // 1. Batalkan konsultasi belum dibayar yang telah lewat jadwalnya
      final unpaidRows = await db.rawQuery('''
        SELECT c.id, c.status, c.schedule_id, s.date as schedule_date, s.time as schedule_time, c.created_at
        FROM consultations c
        LEFT JOIN schedules s ON s.id = c.schedule_id
        WHERE c.status IN ('waiting_payment', 'waiting', 'menunggu')
      ''');

      for (final r in unpaidRows) {
        final cId = (r['id'] as num?)?.toInt();
        if (cId == null) continue;

        if (isUnpaidConsultationExpired(r)) {
          await db.update(
            'consultations',
            {'status': 'cancelled'},
            where: 'id = ?',
            whereArgs: [cId],
          );

          final scheduleId = (r['schedule_id'] as num?)?.toInt();
          if (scheduleId != null) {
            await db.update(
              'schedules',
              {'status': 'available'},
              where: 'id = ?',
              whereArgs: [scheduleId],
            );
          }
        }
      }

      // Sinkronkan status jadwal: jadwal 'booked' yang tidak memiliki konsultasi terbayar dikembalikan ke 'available'
      await db.execute('''
        UPDATE schedules SET status = 'available' 
        WHERE status = 'booked' AND NOT EXISTS (
          SELECT 1 FROM consultations c 
          WHERE c.schedule_id = schedules.id 
          AND LOWER(c.status) IN ('scheduled', 'accepted', 'in_progress', 'ongoing', 'finished', 'selesai', 'completed')
        )
      ''');

      // 2. Selesaikan (finished) atau refund 100% (refunded) konsultasi terbayar yang telah melewati jam jadwalnya:
      // Jika dokter tidak memulai konsultasi (tidak menjawab chat) sesudah jam konsultasi selesai maka uang kembali 100%.
      final paidRows = await db.rawQuery('''
        SELECT c.id, c.status, c.schedule_id, c.doctor_id, p.owner_id, p.name as pet_name, u.name as doctor_name,
               s.date as schedule_date, s.time as schedule_time, c.created_at
        FROM consultations c
        LEFT JOIN pets p ON p.id = c.pet_id
        LEFT JOIN doctors d ON d.id = c.doctor_id
        LEFT JOIN users u ON u.id = d.user_id
        LEFT JOIN schedules s ON s.id = c.schedule_id
        WHERE c.status IN ('scheduled', 'accepted', 'in_progress', 'ongoing', 'progress', 'active', 'finished', 'selesai')
      ''');

      for (final r in paidRows) {
        final cId = (r['id'] as num?)?.toInt();
        if (cId == null) continue;

        if (isPaidConsultationExpired(r)) {
          final answered = await hasDoctorAnsweredConsultation(cId);
          if (answered) {
            if (r['status'] != 'finished') {
              await db.update(
                'consultations',
                {'status': 'finished'},
                where: 'id = ?',
                whereArgs: [cId],
              );
            }
          } else {
            // Dokter tidak menjawab chat / tidak memulai konsultasi sesudah jam selesai -> Refund 100%
            if (r['status'] != 'refunded') {
              await db.update(
                'consultations',
                {'status': 'refunded'},
                where: 'id = ?',
                whereArgs: [cId],
              );

              final scheduleId = (r['schedule_id'] as num?)?.toInt();
              if (scheduleId != null) {
                await db.update(
                  'schedules',
                  {'status': 'available'},
                  where: 'id = ?',
                  whereArgs: [scheduleId],
                );
              }

              final ownerId = (r['owner_id'] as num?)?.toInt();
              if (ownerId != null) {
                final petName = r['pet_name'] ?? 'hewan peliharaan';
                final docName = r['doctor_name'] ?? 'Dokter';
                final existingNotif = await db.query(
                  'notifications',
                  where: 'user_id = ? AND title = ? AND message LIKE ?',
                  whereArgs: [ownerId, 'Pengembalian Dana 100% (Refund Otomatis)', '%#$cId%'],
                );
                if (existingNotif.isEmpty) {
                  await createNotification(
                    userId: ownerId,
                    title: 'Pengembalian Dana 100% (Refund Otomatis)',
                    message: 'Sesi konsultasi #$cId untuk $petName bersama $docName telah berakhir tanpa respons dokter. Dana pembayaran Anda dikembalikan 100%.',
                  );
                }
              }
            }
          }
        }
      }
    } catch (_) {}
  }

  /// Mengecek apakah dokter telah memulai atau membalas chat pada konsultasi tertentu.
  /// Memeriksa pesan di tabel messages yang dikirim oleh dokter konsultasi tersebut,
  /// rekam medis di tabel consultation_results, atau resep di prescriptions.
  Future<bool> hasDoctorAnsweredConsultation(int consultationId) async {
    try {
      final db = await database;
      final res = await db.rawQuery('''
        SELECT 1 FROM messages m
        JOIN consultations c ON c.id = m.consultation_id
        JOIN doctors d ON d.id = c.doctor_id
        WHERE m.consultation_id = ? AND m.sender_id = d.user_id
        LIMIT 1
      ''', [consultationId]);
      if (res.isNotEmpty) return true;

      final resResults = await db.query(
        'consultation_results',
        where: 'consultation_id = ?',
        whereArgs: [consultationId],
        limit: 1,
      );
      if (resResults.isNotEmpty) return true;

      final resPresc = await db.query(
        'prescriptions',
        where: 'consultation_id = ?',
        whereArgs: [consultationId],
        limit: 1,
      );
      return resPresc.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Otomatis membatalkan (set status 'cancelled') konsultasi yang belum dibayar
  /// jika waktu/jam sesi konsultasi telah selesai.
  Future<int> autoCancelExpiredUnpaidConsultations() async {
    try {
      final db = await database;
      final rows = await db.rawQuery('''
        SELECT c.id, c.status, c.schedule_id, s.date as schedule_date, s.time as schedule_time, c.created_at
        FROM consultations c
        LEFT JOIN schedules s ON s.id = c.schedule_id
        WHERE c.status IN ('waiting_payment', 'waiting', 'menunggu')
      ''');

      int cancelledCount = 0;
      for (final r in rows) {
        final cId = (r['id'] as num?)?.toInt();
        if (cId == null) continue;

        if (isUnpaidConsultationExpired(r)) {
          await db.update(
            'consultations',
            {'status': 'cancelled'},
            where: 'id = ?',
            whereArgs: [cId],
          );

          final scheduleId = (r['schedule_id'] as num?)?.toInt();
          if (scheduleId != null) {
            await db.update(
              'schedules',
              {'status': 'available'},
              where: 'id = ?',
              whereArgs: [scheduleId],
            );
          }
          cancelledCount++;
        }
      }
      return cancelledCount;
    } catch (_) {
      return 0;
    }
  }

  /// Mengecek kelayakan refund pembatalan konsultasi:
  /// - Pembatalan maksimal 30 menit sebelum jadwal sesi: Refund 100%
  /// - Kurang dari 30 menit sebelum jadwal sesi: Uang tidak kembali (0%)
  static Map<String, dynamic> checkRefundEligibility(Map<String, dynamic> c) {
    final startDt = getConsultationStartDateTime(c);
    if (startDt == null) {
      return {
        'isEligible': true,
        'refundPercent': 100,
        'remainingMinutes': 9999,
        'title': 'Pengembalian Dana 100%',
        'message': 'Pembatalan sebelum jadwal konsultasi memenuhi syarat pengembalian dana penuh (100%).',
      };
    }

    final now = DateTime.now();
    final difference = startDt.difference(now);
    final remainingMinutes = difference.inMinutes;

    if (remainingMinutes >= 30) {
      final timeFormatted = remainingMinutes >= 60
          ? '${(remainingMinutes / 60).floor()} jam ${remainingMinutes % 60} menit'
          : '$remainingMinutes menit';
      return {
        'isEligible': true,
        'refundPercent': 100,
        'remainingMinutes': remainingMinutes,
        'title': 'Pengembalian Dana 100% (Refund Penuh)',
        'message': 'Sisa waktu menuju sesi: $timeFormatted. Karena dibatalkan minimal 30 menit sebelum jadwal dimulai, Anda berhak menerima pengembalian dana 100%.',
      };
    } else {
      final reason = remainingMinutes > 0
          ? 'Sisa waktu menuju jadwal hanya $remainingMinutes menit (< 30 menit).'
          : 'Jadwal konsultasi sudah tiba atau telah lewat.';
      return {
        'isEligible': false,
        'refundPercent': 0,
        'remainingMinutes': remainingMinutes,
        'title': 'Uang Tidak Dapat Dikembalikan (0%)',
        'message': '$reason Sesuai kebijakan refund, pembatalan kurang dari 30 menit sebelum sesi dimulai tidak mendapatkan pengembalian dana.',
      };
    }
  }

  Future<Map<String, Object?>?> getDoctorByUser(int userId) async {
    final rows = await (await database).rawQuery(
        '''SELECT d.*, u.name, u.email, u.phone FROM doctors d JOIN users u ON u.id=d.user_id WHERE d.user_id=? LIMIT 1''',
        [userId]);
    return rows.isEmpty ? null : rows.first;
  }

  /// Memastikan format waktu jadwal memiliki rentangan maksimal 20 menit (contoh: 09:00 - 09:20)
  static String formatToTimeRange(String rawTime, {int maxDurationMinutes = 20}) {
    if (rawTime.isEmpty) return rawTime;
    final trimmed = rawTime.trim();

    if (trimmed.contains('-')) {
      final parts = trimmed.split('-').map((s) => s.trim()).toList();
      if (parts.length == 2) {
        final start = parts[0];
        final end = parts[1];
        try {
          final sParts = start.split(':').map((s) => int.parse(s.trim())).toList();
          final eParts = end.split(':').map((s) => int.parse(s.trim())).toList();
          final sMinutes = sParts[0] * 60 + (sParts.length > 1 ? sParts[1] : 0);
          final eMinutes = eParts[0] * 60 + (eParts.length > 1 ? eParts[1] : 0);
          final diff = eMinutes - sMinutes;
          
          final startFormatted = '${sParts[0].toString().padLeft(2, '0')}:${(sParts.length > 1 ? sParts[1] : 0).toString().padLeft(2, '0')}';
          
          if (diff <= 0 || diff > maxDurationMinutes) {
            final cappedEnd = (sMinutes + maxDurationMinutes) % (24 * 60);
            final eh = (cappedEnd ~/ 60).toString().padLeft(2, '0');
            final em = (cappedEnd % 60).toString().padLeft(2, '0');
            return '$startFormatted - $eh:$em';
          }
          final endFormatted = '${eParts[0].toString().padLeft(2, '0')}:${(eParts.length > 1 ? eParts[1] : 0).toString().padLeft(2, '0')}';
          return '$startFormatted - $endFormatted';
        } catch (_) {
          return rawTime;
        }
      }
      return rawTime;
    }

    // Format single time seperti '09:00' menjadi '09:00 - 09:30'
    try {
      final parts = trimmed.split(':').map((s) => int.parse(s.trim())).toList();
      final h = parts[0];
      final m = parts.length > 1 ? parts[1] : 0;
      final startStr = '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
      final endMinutes = (h * 60 + m + maxDurationMinutes) % (24 * 60);
      final eh = (endMinutes ~/ 60).toString().padLeft(2, '0');
      final em = (endMinutes % 60).toString().padLeft(2, '0');
      return '$startStr - $eh:$em';
    } catch (_) {
      return rawTime;
    }
  }

  /// Migrasi otomatis jadwal lama yang hanya satu titik waktu ke rentang 30 menit
  Future<void> migrateSchedulesToTimeRange() async {
    try {
      final db = await database;
      final rows = await db.rawQuery("SELECT id, time FROM schedules WHERE time NOT LIKE '%-%'");
      for (final r in rows) {
        final id = r['id'];
        final oldTime = r['time']?.toString() ?? '';
        if (oldTime.isNotEmpty) {
          final newTime = formatToTimeRange(oldTime);
          await db.update('schedules', {'time': newTime}, where: 'id = ?', whereArgs: [id]);
        }
      }
    } catch (_) {}
  }

  Future<List<Map<String, Object?>>> getSchedules(int doctorId) async {
    await migrateSchedulesToTimeRange();
    final rows = await (await database).query('schedules',
        where: 'doctor_id=?', whereArgs: [doctorId], orderBy: 'date, time');
    return rows.map((r) {
      final m = Map<String, Object?>.from(r);
      if (m['time'] != null) {
        m['time'] = formatToTimeRange(m['time'].toString());
      }
      return m;
    }).toList();
  }

  Future<int> insertSchedule(Map<String, dynamic> schedule) async {
    final copy = Map<String, dynamic>.from(schedule);
    if (copy['time'] != null) {
      copy['time'] = formatToTimeRange(copy['time'].toString());
    }
    return (await database).insert('schedules', copy);
  }

  Future<void> applyDoctorRegisteredSchedules(
    int doctorId, {
    String? workScheduleJson,
    int daysAhead = 14,
  }) async {
    final db = await database;
    String rawSchedule = workScheduleJson ?? '';
    if (rawSchedule.trim().isEmpty) {
      final docRows = await db.query(
        'doctors',
        columns: ['work_schedule'],
        where: 'id = ?',
        whereArgs: [doctorId],
        limit: 1,
      );
      if (docRows.isNotEmpty) {
        rawSchedule = docRows.first['work_schedule']?.toString() ?? '';
      }
    }

    if (rawSchedule.trim().isEmpty) return;

    List<dynamic> parsed;
    try {
      final decoded = jsonDecode(rawSchedule);
      if (decoded is List) {
        parsed = decoded;
      } else {
        return;
      }
    } catch (_) {
      return;
    }

    // Map weekday (1 = Senin .. 7 = Minggu) -> List<String> slots
    final Map<int, List<String>> slotsByWeekday = {};
    for (final item in parsed) {
      if (item is Map) {
        final weekday = int.tryParse(item['weekday']?.toString() ?? '');
        final active = item['active'] != false;
        if (weekday != null && active) {
          final rawSlots = item['slots'];
          if (rawSlots is List) {
            final cleanSlots = rawSlots
                .map((s) => s.toString().trim())
                .where((s) => s.isNotEmpty)
                .toList();
            if (cleanSlots.isNotEmpty) {
              slotsByWeekday[weekday] = cleanSlots;
            }
          }
        }
      }
    }

    if (slotsByWeekday.isEmpty) return;

    final now = DateTime.now();
    for (int i = 0; i < daysAhead; i++) {
      final d = now.add(Duration(days: i));
      final daySlots = slotsByWeekday[d.weekday];
      if (daySlots == null || daySlots.isEmpty) continue;

      final dateStr =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

      final existingRows = await db.query(
        'schedules',
        columns: ['time'],
        where: 'doctor_id = ? AND date = ?',
        whereArgs: [doctorId, dateStr],
      );
      final existingTimes =
          existingRows.map((r) => r['time']?.toString().trim() ?? '').toSet();

      for (final slot in daySlots) {
        final formattedSlot = formatToTimeRange(slot, maxDurationMinutes: 20);
        if (!existingTimes.contains(formattedSlot)) {
          await db.insert('schedules', {
            'doctor_id': doctorId,
            'date': dateStr,
            'time': formattedSlot,
            'status': 'available',
            'max_patients': 1,
          });
          existingTimes.add(formattedSlot);
        }
      }
    }
  }

  Future<void> ensureDoctorDefaultSchedules(int doctorId) async {
    final db = await database;
    final now = DateTime.now();

    // Migrasi data jadwal yang belum berformat rentang
    await migrateSchedulesToTimeRange();

    final existing = await db.rawQuery(
        'SELECT COUNT(*) FROM schedules WHERE doctor_id = ?',
        [doctorId]);
    final count = _firstIntValue(existing) ?? 0;

    if (count == 0) {
      // Cek apakah dokter memiliki jadwal kerja hasil registrasi (work_schedule)
      final docRows = await db.query(
        'doctors',
        columns: ['work_schedule'],
        where: 'id = ?',
        whereArgs: [doctorId],
        limit: 1,
      );
      final workSchedule = docRows.isNotEmpty
          ? (docRows.first['work_schedule']?.toString() ?? '')
          : '';
      if (workSchedule.trim().isNotEmpty) {
        await applyDoctorRegisteredSchedules(
          doctorId,
          workScheduleJson: workSchedule,
        );
        return;
      }

      final defaultTimes = [
        '09:00 - 09:20',
        '09:20 - 09:40',
        '10:00 - 10:20',
        '13:00 - 13:20',
        '14:00 - 14:20',
        '15:00 - 15:20',
      ];
      for (int i = 0; i < 7; i++) {
        final d = now.add(Duration(days: i));
        final dateStr =
            '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        for (final time in defaultTimes) {
          await db.insert('schedules', {
            'doctor_id': doctorId,
            'date': dateStr,
            'time': time,
            'status': 'available',
            'max_patients': 1,
          });
        }
      }
    }
  }

  Future<int> deleteSchedule(int id) async =>
      (await database).delete('schedules', where: 'id = ?', whereArgs: [id]);

  Future<int> deleteMultipleSchedules(List<int> ids) async {
    if (ids.isEmpty) return 0;
    final db = await database;
    final placeholders = List.filled(ids.length, '?').join(',');
    return await db.delete('schedules', where: 'id IN ($placeholders)', whereArgs: ids);
  }

  Future<List<Map<String, dynamic>>> getDoctorCalendarEvents(int doctorId) async {
    await migrateSchedulesToTimeRange();
    final rows = await (await database).rawQuery(
        '''SELECT s.id as schedule_id, s.date, s.time, s.status as schedule_status, s.max_patients, 
                  c.status as consultation_status, c.is_control, 
                  p.name as pet_name, p.breed 
           FROM schedules s 
           LEFT JOIN consultations c ON c.schedule_id = s.id 
                AND LOWER(c.status) NOT IN ('waiting_payment', 'waiting', 'menunggu', 'cancelled', 'batal')
           LEFT JOIN pets p ON p.id = c.pet_id 
           WHERE s.doctor_id=? 
           ORDER BY s.date, s.time''',
        [doctorId]);
        
    return rows.map((r) {
       final isPaid = r['consultation_status'] != null &&
           r['consultation_status'] != 'waiting_payment' &&
           r['schedule_status'] == 'booked';
       return {
          'id': r['schedule_id'],
          'schedule_id': r['schedule_id'],
          'date': r['date'],
          'time': formatToTimeRange(r['time']?.toString() ?? ''),
          'max_patients': r['max_patients'] ?? 1,
          'pet': isPaid ? (r['pet_name'] ?? 'Tersedia') : 'Tersedia',
          'breed': isPaid ? (r['breed'] ?? '-') : '-',
          'type': (r['is_control'] == 1) ? 'Kontrol' : 'Konsultasi Online',
          'status': isPaid ? (r['consultation_status'] ?? r['schedule_status']) : 'available',
       };
    }).toList();
  }

  Future<int> createConsultation(
      {required int petId,
      required int doctorId,
      required int scheduleId,
      required String complaint,
      String method = 'Chat',
      int isControl = 0,
      int? parentConsultationId}) async {
    final db = await database;
    return db.transaction((txn) async {
      final id = await txn.insert('consultations', {
        'pet_id': petId,
        'doctor_id': doctorId,
        'schedule_id': scheduleId,
        'complaint': complaint,
        'method': method,
        'status': 'waiting_payment',
        'is_control': isControl,
        'parent_consultation_id': parentConsultationId,
        'created_at': DateTime.now().toIso8601String()
      });
      // Jadwal tidak di-update ke 'booked' di sini karena belum dibayar.
      // Konsultasi hanya akan di-booking setelah pemilik menyelesaikan pembayaran.
      return id;
    });
  }

  Future<int> createConsultationWithDetails({
    required int petId,
    required int doctorId,
    required int scheduleId,
    required String complaint, // This maps to legacy "complaint" field
    required String method,
    required Map<String, Object?> complaintData,
    required Map<String, Object?> screeningData,
    int isControl = 0,
    int? parentConsultationId,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final id = await txn.insert('consultations', {
        'pet_id': petId,
        'doctor_id': doctorId,
        'schedule_id': scheduleId,
        'complaint': complaint,
        'method': method,
        'status': 'waiting_payment',
        'is_control': isControl,
        'parent_consultation_id': parentConsultationId,
        'created_at': DateTime.now().toIso8601String()
      });

      complaintData['consultation_id'] = id;
      screeningData['consultation_id'] = id;

      await txn.insert('complaints', complaintData);
      await txn.insert('screenings', screeningData);

      // Jadwal tidak di-update ke 'booked' di sini karena belum dibayar.
      // Konsultasi hanya akan di-booking setelah pemilik menyelesaikan pembayaran.
      return id;
    });
  }

  Future<List<Map<String, Object?>>> getOwnerConsultations(int ownerId) async {
    await autoUpdateExpiredConsultationStatuses();
    return (await database).rawQuery(
        '''SELECT c.*, p.name pet_name, p.species, u.name doctor_name, d.specialist, s.date schedule_date, s.time schedule_time, r.id as review_id FROM consultations c JOIN pets p ON p.id=c.pet_id JOIN doctors d ON d.id=c.doctor_id JOIN users u ON u.id=d.user_id LEFT JOIN schedules s ON s.id=c.schedule_id LEFT JOIN reviews r ON r.consultation_id=c.id WHERE p.owner_id=? ORDER BY c.id DESC''',
        [ownerId]);
  }

  Future<Map<String, dynamic>> getConsultationDetails(int consultationId) async {
    final db = await database;
    final complaints = await db.query('complaints', where: 'consultation_id=?', whereArgs: [consultationId]);
    final screenings = await db.query('screenings', where: 'consultation_id=?', whereArgs: [consultationId]);
    
    return {
      'complaint': complaints.isNotEmpty ? complaints.first : null,
      'screening': screenings.isNotEmpty ? screenings.first : null,
    };
  }

  Future<List<Map<String, dynamic>>> getDoctorPatients(int doctorId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT DISTINCT p.id as pet_id, p.name as pet_name, p.breed as pet_breed, p.species, p.gender, p.age, p.weight, p.photo, p.warna_ciri, p.status_steril, p.alergi, u.id as owner_id, u.name as owner_name, u.phone as owner_phone, u.email as owner_email
      FROM consultations c
      JOIN pets p ON c.pet_id = p.id
      JOIN users u ON p.owner_id = u.id
      WHERE c.doctor_id = ?
    ''', [doctorId]);
    return maps;
  }

  Future<List<Map<String, Object?>>> getDoctorConsultations(
      int doctorId) async {
    await autoUpdateExpiredConsultationStatuses();
    return (await database).rawQuery(
        '''SELECT c.*, p.name pet_name, p.species, p.breed, u.name owner_name, s.date schedule_date, s.time schedule_time FROM consultations c JOIN pets p ON p.id=c.pet_id JOIN users u ON u.id=p.owner_id LEFT JOIN schedules s ON s.id=c.schedule_id WHERE c.doctor_id=? AND LOWER(c.status) NOT IN ('waiting_payment', 'waiting', 'menunggu') ORDER BY c.id DESC''',
        [doctorId]);
  }

  Future<List<Map<String, dynamic>>> getPetFullMedicalHistory(int petId) async {
    final db = await database;
    final List<Map<String, dynamic>> items = [];

    try {
      // 1. Konsultasi yang sudah selesai (finished / completed / selesai)
      final consultations = await db.rawQuery('''
        SELECT c.id, c.pet_id, c.doctor_id, c.method, c.status, c.is_control, c.complaint, c.created_at,
               s.date as schedule_date, s.time as schedule_time,
               cr.id as result_id, cr.diagnosis, cr.advice, cr.observation, cr.control_decision,
               comp.main_complaints,
               pr.id as prescription_id, pr.notes as prescription_notes,
               u.name as doctor_name, d.specialist as doctor_specialist
        FROM consultations c
        LEFT JOIN schedules s ON s.id = c.schedule_id
        LEFT JOIN consultation_results cr ON cr.consultation_id = c.id
        LEFT JOIN complaints comp ON comp.consultation_id = c.id
        LEFT JOIN prescriptions pr ON pr.consultation_id = c.id
        LEFT JOIN doctors d ON d.id = c.doctor_id
        LEFT JOIN users u ON u.id = d.user_id
        WHERE c.pet_id = ? AND LOWER(c.status) IN ('finished', 'selesai', 'completed')
        ORDER BY c.id DESC
      ''', [petId]);

      final Set<int> consultationIdsFound = {};

      for (final c in consultations) {
        final cid = c['id'] as int? ?? 0;
        consultationIdsFound.add(cid);

        String? terapi = c['prescription_notes']?.toString();
        final pid = c['prescription_id'] as int?;
        if (pid != null) {
          try {
            final medItems = await db.rawQuery(
              'SELECT medicine_name, dose, qty FROM prescription_items WHERE prescription_id = ?',
              [pid],
            );
            if (medItems.isNotEmpty) {
              final medNames = medItems.map((m) {
                final name = m['medicine_name']?.toString() ?? '';
                final dose = m['dose']?.toString() ?? '';
                return dose.isNotEmpty ? '$name ($dose)' : name;
              }).where((s) => s.isNotEmpty).join(', ');
              if (medNames.isNotEmpty) {
                terapi = medNames;
              }
            }
          } catch (_) {}
        }

        final isControl = (c['is_control'] as int? ?? 0) == 1;
        final type = isControl
            ? 'Kontrol'
            : (c['method']?.toString().toLowerCase() == 'video'
                ? 'Konsultasi Video'
                : 'Konsultasi Online');

        final schedDate = c['schedule_date']?.toString();
        final schedTime = c['schedule_time']?.toString();

        items.add({
          'id': c['id'],
          'type': type,
          'date': schedDate ?? c['created_at']?.toString() ?? '',
          'time': schedTime ?? '',
          'keluhan': formatComplaintText(
            complaint: c['complaint'],
            mainComplaints: c['main_complaints'],
            isControl: isControl,
          ),
          'diagnosis': c['diagnosis']?.toString(),
          'terapi': terapi,
          'saran': c['advice']?.toString() ?? c['control_decision']?.toString(),
          'dokter': c['doctor_name']?.toString(),
          'doctor_specialist': c['doctor_specialist']?.toString(),
          'sort_date': schedDate ?? c['created_at']?.toString() ?? '',
        });
      }

      // 2. Rekam medis manual (medical_records) untuk hewan ini yang belum terdata di atas
      final medRecords = await db.rawQuery('''
        SELECT mr.*, u.name as doctor_name, d.specialist as doctor_specialist
        FROM medical_records mr
        LEFT JOIN doctors d ON d.id = mr.doctor_id
        LEFT JOIN users u ON u.id = d.user_id
        WHERE mr.pet_id = ?
        ORDER BY mr.id DESC
      ''', [petId]);

      for (final mr in medRecords) {
        final cid = mr['consultation_id'] as int?;
        if (cid != null && cid > 0 && consultationIdsFound.contains(cid)) {
          continue;
        }

        items.add({
          'id': mr['id'],
          'type': 'Pemeriksaan Medis',
          'date': mr['date']?.toString() ?? '',
          'time': '',
          'keluhan': mr['notes']?.toString(),
          'diagnosis': mr['diagnosis']?.toString(),
          'terapi': mr['treatment']?.toString() ?? mr['medicine']?.toString(),
          'saran': mr['treatment']?.toString(),
          'dokter': mr['doctor_name']?.toString(),
          'doctor_specialist': mr['doctor_specialist']?.toString(),
          'sort_date': mr['date']?.toString() ?? '',
        });
      }

      // 3. Vaksinasi (vaccinations) untuk hewan ini
      final vaccinations = await db.rawQuery('''
        SELECT id, pet_id, name, date, brand, batch_number, status
        FROM vaccinations
        WHERE pet_id = ?
        ORDER BY id DESC
      ''', [petId]);

      for (final v in vaccinations) {
        final brand = v['brand']?.toString() ?? '';
        final vacName = v['name']?.toString() ?? 'Vaksin';
        final fullName = brand.isNotEmpty ? '$vacName ($brand)' : vacName;
        items.add({
          'id': v['id'],
          'type': 'Vaksinasi',
          'date': v['date']?.toString() ?? '',
          'time': '',
          'vaksin': fullName,
          'dokter': 'Klinik HaloPet',
          'sort_date': v['date']?.toString() ?? '',
        });
      }

      // Urutkan riwayat dari yang paling baru ke paling lama
      items.sort((a, b) {
        final da = a['sort_date']?.toString() ?? '';
        final dbDate = b['sort_date']?.toString() ?? '';
        return dbDate.compareTo(da);
      });
    } catch (_) {}

    return items;
  }

  Future<List<Map<String, Object?>>> getConsultationsByPetId(int petId) async {
    return (await database).rawQuery(
        '''SELECT c.*, s.date schedule_date, s.time schedule_time, 
                  cr.diagnosis, cr.advice, p.notes as prescription,
                  comp.main_complaints
           FROM consultations c 
           LEFT JOIN schedules s ON s.id = c.schedule_id
           LEFT JOIN consultation_results cr ON cr.consultation_id = c.id
           LEFT JOIN prescriptions p ON p.consultation_id = c.id
           LEFT JOIN complaints comp ON comp.consultation_id = c.id
           WHERE c.pet_id=? AND c.status='finished' ORDER BY c.id DESC''',
        [petId]);
  }

  Future<List<Map<String, dynamic>>> getPetConsultations(int petId) async {
    await autoUpdateExpiredConsultationStatuses();
    final db = await database;
    final List<Map<String, dynamic>> results = [];

    try {
      final rows = await db.rawQuery('''
        SELECT c.*,
               p.name as pet_name, p.species, p.breed, p.photo as pet_photo,
               u.name as doctor_name, u.photo as doctor_photo, d.specialist as doctor_specialist,
               s.date as schedule_date, s.time as schedule_time,
               cr.id as result_id, cr.diagnosis, cr.advice, cr.observation, cr.control_decision,
               comp.main_complaints,
               pr.id as prescription_id, pr.notes as prescription_notes, pr.created_at as prescription_date,
               r.id as review_id,
               parent_c.complaint as parent_complaint,
               parent_cr.diagnosis as parent_diagnosis
        FROM consultations c
        JOIN pets p ON p.id = c.pet_id
        LEFT JOIN doctors d ON d.id = c.doctor_id
        LEFT JOIN users u ON u.id = d.user_id
        LEFT JOIN schedules s ON s.id = c.schedule_id
        LEFT JOIN consultation_results cr ON cr.consultation_id = c.id
        LEFT JOIN complaints comp ON comp.consultation_id = c.id
        LEFT JOIN prescriptions pr ON pr.consultation_id = c.id
        LEFT JOIN reviews r ON r.consultation_id = c.id
        LEFT JOIN consultations parent_c ON parent_c.id = c.parent_consultation_id
        LEFT JOIN consultation_results parent_cr ON parent_cr.consultation_id = c.parent_consultation_id
        WHERE c.pet_id = ?
        ORDER BY c.id DESC
      ''', [petId]);

      for (final r in rows) {
        final map = Map<String, dynamic>.from(r);
        final isControl = (map['is_control'] as int? ?? 0) == 1;
        map['clean_complaint'] = formatComplaintText(
          complaint: map['complaint'],
          mainComplaints: map['main_complaints'],
          isControl: isControl,
          parentComplaint: map['parent_complaint'],
          parentDiagnosis: map['parent_diagnosis'],
        );
        final pid = map['prescription_id'] as int?;
        if (pid != null) {
          final items = await db.query(
            'prescription_items',
            where: 'prescription_id = ?',
            whereArgs: [pid],
          );
          map['items'] = items;
        } else {
          map['items'] = <Map<String, dynamic>>[];
        }
        results.add(map);
      }

      final consultationIds = results.map((e) => e['id'] as int).toSet();
      final medRecords = await db.rawQuery('''
        SELECT mr.*, 
               p.name as pet_name, p.species, p.breed,
               u.name as doctor_name, u.photo as doctor_photo, d.specialist as doctor_specialist
        FROM medical_records mr
        JOIN pets p ON p.id = mr.pet_id
        LEFT JOIN doctors d ON d.id = mr.doctor_id
        LEFT JOIN users u ON u.id = d.user_id
        WHERE mr.pet_id = ?
        ORDER BY mr.id DESC
      ''', [petId]);

      for (final mr in medRecords) {
        final cid = mr['consultation_id'] as int?;
        if (cid != null && cid > 0 && consultationIds.contains(cid)) {
          continue;
        }
        final map = Map<String, dynamic>.from(mr);
        map['is_clinic_record'] = true;
        map['status'] = 'finished';
        map['method'] = 'Pemeriksaan Klinik';
        map['schedule_date'] = mr['date'];
        map['schedule_time'] = '';
        map['created_at'] = mr['date'];
        map['complaint'] = mr['notes']?.toString() ?? 'Pemeriksaan fisik hewan';
        map['main_complaints'] = mr['notes']?.toString() ?? '';
        map['items'] = <Map<String, dynamic>>[];
        results.add(map);
      }

      results.sort((a, b) {
        final dateA = (a['schedule_date'] ?? a['created_at'] ?? '').toString();
        final dateB = (b['schedule_date'] ?? b['created_at'] ?? '').toString();
        final cmp = dateB.compareTo(dateA);
        if (cmp != 0) return cmp;
        final idA = (a['id'] as int?) ?? 0;
        final idB = (b['id'] as int?) ?? 0;
        return idB.compareTo(idA);
      });
    } catch (_) {}

    return results;
  }

  Future<int> updateConsultationStatus(int id, String status) async {
    final db = await database;
    final lower = status.toLowerCase();
    if (lower == 'scheduled' || lower == 'accepted' || lower == 'in_progress') {
      // Pembayaran selesai / sesi aktif: Jadwal resmi di-booking
      try {
        final c = await db.query('consultations', columns: ['schedule_id'], where: 'id=?', whereArgs: [id]);
        if (c.isNotEmpty && c.first['schedule_id'] != null) {
          final sId = c.first['schedule_id'];
          await db.update('schedules', {'status': 'booked'}, where: 'id=?', whereArgs: [sId]);
        }
      } catch (_) {}
    } else if (lower == 'cancelled' || lower == 'batal') {
      try {
        final c = await db.query('consultations', columns: ['schedule_id'], where: 'id=?', whereArgs: [id]);
        if (c.isNotEmpty && c.first['schedule_id'] != null) {
          final sId = c.first['schedule_id'];
          await db.update('schedules', {'status': 'available'}, where: 'id=?', whereArgs: [sId]);
        }
      } catch (_) {}
    }
    return db.update('consultations', {'status': status},
        where: 'id=?', whereArgs: [id]);
  }

  /// Mengonfirmasi pembayaran konsultasi dan me-booking jadwal dokter.
  /// Memastikan jadwal belum terisi dan dibayar oleh orang lain terlebih dahulu.
  Future<Map<String, dynamic>> confirmConsultationPayment(int consultationId) async {
    final db = await database;
    return await db.transaction((txn) async {
      final cRows = await txn.query('consultations', where: 'id=?', whereArgs: [consultationId]);
      if (cRows.isEmpty) {
        return {'success': false, 'message': 'Data konsultasi tidak ditemukan.'};
      }
      final c = cRows.first;
      final scheduleId = (c['schedule_id'] as num?)?.toInt();

      if (scheduleId != null) {
        final sRows = await txn.query('schedules', where: 'id=?', whereArgs: [scheduleId]);
        if (sRows.isNotEmpty) {
          final sched = sRows.first;
          final date = sched['date']?.toString() ?? '';
          final time = sched['time']?.toString() ?? '';
          if (isScheduleExpired(date, time)) {
            return {
              'success': false,
              'message': 'Jadwal konsultasi ini sudah terlewat. Silakan pilih jadwal lain.'
            };
          }

          // Cek apakah jadwal sudah di-booking oleh konsultasi lain yang lunas
          final existingPaid = await txn.rawQuery('''
            SELECT id FROM consultations 
            WHERE schedule_id = ? AND id != ? AND LOWER(status) IN ('scheduled', 'accepted', 'in_progress', 'ongoing', 'finished', 'selesai', 'completed')
          ''', [scheduleId, consultationId]);

          if (existingPaid.isNotEmpty) {
            return {
              'success': false,
              'message': 'Maaf, jadwal ini sudah dipesan dan dibayar oleh pengguna lain. Silakan pilih jadwal lain.'
            };
          }

          // Kunci jadwal menjadi 'booked' karena pembayaran telah selesai
          await txn.update('schedules', {'status': 'booked'}, where: 'id=?', whereArgs: [scheduleId]);
        }
      }

      await txn.update('consultations', {'status': 'scheduled'}, where: 'id=?', whereArgs: [consultationId]);
      return {'success': true, 'message': 'Pembayaran berhasil dikonfirmasi dan jadwal berhasil di-booking.'};
    });
  }
  Future<List<Map<String, Object?>>> getMessages(int consultationId) async =>
      (await database).query('messages',
          where: 'consultation_id=?',
          whereArgs: [consultationId],
          orderBy: 'id');
  Future<int> addMessage(
          int consultationId, int senderId, String message) async =>
      (await database).insert('messages', {
        'consultation_id': consultationId,
        'sender_id': senderId,
        'message': message,
        'created_at': DateTime.now().toIso8601String()
      });

  Future<void> markMessagesAsRead(int consultationId, int userId) async {
    await (await database).update(
      'messages',
      {'is_read': 1},
      where: 'consultation_id = ? AND sender_id != ? AND is_read = 0',
      whereArgs: [consultationId, userId],
    );
  }

  Future<void> deleteMessage(int messageId) async {
    await (await database).delete('messages', where: 'id = ?', whereArgs: [messageId]);
  }

  static final Map<String, DateTime> _inMemoryPresence = {};
  static final Map<String, bool> _inMemoryInChat = {};

  Future<Map<String, Object?>?> getConsultationById(int consultationId) async {
    try {
      final db = await database;
      final rows = await db.rawQuery('''
        SELECT c.*, p.name as pet_name, p.breed as pet_breed, p.species as pet_species, p.owner_id, d.user_id as doctor_user_id, u.name as doctor_name, s.date as schedule_date, s.time as schedule_time
        FROM consultations c
        LEFT JOIN pets p ON p.id = c.pet_id
        LEFT JOIN doctors d ON d.id = c.doctor_id
        LEFT JOIN users u ON u.id = d.user_id
        LEFT JOIN schedules s ON s.id = c.schedule_id
        WHERE c.id = ?
        LIMIT 1
      ''', [consultationId]);
      if (rows.isNotEmpty) {
        return rows.first;
      }
      final fallbackRows = await db.query('consultations',
          where: 'id = ?', whereArgs: [consultationId], limit: 1);
      if (fallbackRows.isNotEmpty) {
        return fallbackRows.first;
      }
    } catch (e) {
      // ignore
    }
    return null;
  }

  Future<void> updateChatPresence(
      int consultationId, int userId, bool isInChat) async {
    final key = '$consultationId-$userId';
    _inMemoryPresence[key] = DateTime.now();
    _inMemoryInChat[key] = isInChat;

    try {
      final db = await database;
      final nowIso = DateTime.now().toIso8601String();
      await db.execute('''
        CREATE TABLE IF NOT EXISTS chat_presence(
          id SERIAL PRIMARY KEY,
          consultation_id INTEGER NOT NULL,
          user_id INTEGER NOT NULL,
          is_in_chat INTEGER DEFAULT 1,
          last_seen TEXT NOT NULL,
          UNIQUE(consultation_id, user_id)
        )
      ''');
      await db.execute('''
        INSERT INTO chat_presence (consultation_id, user_id, is_in_chat, last_seen)
        VALUES ($consultationId, $userId, ${isInChat ? 1 : 0}, '$nowIso')
        ON CONFLICT (consultation_id, user_id)
        DO UPDATE SET is_in_chat = ${isInChat ? 1 : 0}, last_seen = '$nowIso'
      ''');
    } catch (_) {}
  }

  Future<bool> isOtherPartyInChat(int consultationId, int myUserId) async {
    try {
      final cons = await getConsultationById(consultationId);
      if (cons != null) {
        final status = cons['status']?.toString().toLowerCase() ?? '';
        if (status == 'finished' ||
            status == 'completed' ||
            status == 'selesai' ||
            status == 'cancelled' ||
            status == 'refunded' ||
            status == 'batal') {
          return false;
        }

        final ownerId = cons['owner_id'] as int?;
        final doctorUserId = cons['doctor_user_id'] as int?;
        int? otherUserId;
        if (myUserId == doctorUserId) {
          otherUserId = ownerId;
        } else if (myUserId == ownerId) {
          otherUserId = doctorUserId;
        }

        if (otherUserId != null) {
          final memKey = '$consultationId-$otherUserId';
          final inChat = _inMemoryInChat[memKey];
          final lastSeen = _inMemoryPresence[memKey];
          if (inChat != null && lastSeen != null) {
            final diff = DateTime.now().difference(lastSeen).inSeconds;
            if (inChat && diff <= 8) {
              return true;
            } else if (!inChat) {
              return false;
            }
          }

          final db = await database;
          final rows = await db.rawQuery('''
            SELECT is_in_chat, last_seen FROM chat_presence 
            WHERE consultation_id = ? AND user_id = ?
            LIMIT 1
          ''', [consultationId, otherUserId]);

          if (rows.isNotEmpty) {
            final row = rows.first;
            final inChatDb = (row['is_in_chat'] as int? ?? 0) == 1;
            final lsStr = row['last_seen']?.toString();
            if (inChatDb && lsStr != null) {
              final ls = DateTime.tryParse(lsStr);
              if (ls != null && DateTime.now().difference(ls).inSeconds <= 8) {
                return true;
              }
            }
          }
          return false;
        }
      }

      // Fallback: check in-memory for any other participant
      for (final entry in _inMemoryInChat.entries) {
        if (entry.key.startsWith('$consultationId-') &&
            !entry.key.endsWith('-$myUserId')) {
          if (entry.value) {
            final lastSeen = _inMemoryPresence[entry.key];
            if (lastSeen != null &&
                DateTime.now().difference(lastSeen).inSeconds <= 8) {
              return true;
            }
          }
        }
      }

      // Fallback: check DB for any other participant
      final db = await database;
      final rows = await db.rawQuery('''
        SELECT is_in_chat, last_seen FROM chat_presence 
        WHERE consultation_id = ? AND user_id != ?
      ''', [consultationId, myUserId]);
      for (final row in rows) {
        final inChatDb = (row['is_in_chat'] as int? ?? 0) == 1;
        final lsStr = row['last_seen']?.toString();
        if (inChatDb && lsStr != null) {
          final ls = DateTime.tryParse(lsStr);
          if (ls != null && DateTime.now().difference(ls).inSeconds <= 8) {
            return true;
          }
        }
      }
    } catch (e) {
      // ignore
    }
    return false;
  }

  Future<List<Map<String, Object?>>> getMedicalRecordsForOwner(
      int ownerId) async {
    return (await database).rawQuery(
        '''SELECT mr.*, p.name pet_name, u.name doctor_name FROM medical_records mr JOIN pets p ON p.id=mr.pet_id JOIN doctors d ON d.id=mr.doctor_id JOIN users u ON u.id=d.user_id WHERE p.owner_id=? ORDER BY mr.date DESC''',
        [ownerId]);
  }

  Future<int> addMedicalRecord(Map<String, Object?> data) async =>
      (await database).insert('medical_records', data);

  Future<List<Map<String, dynamic>>> getDoctorMedicalRecords(int doctorId,
      {int? petId}) async {
    final db = await database;
    String whereClause = 'mr.doctor_id = ?';
    final List<dynamic> whereArgs = [doctorId];
    if (petId != null) {
      whereClause += ' AND mr.pet_id = ?';
      whereArgs.add(petId);
    }
    final List<Map<String, dynamic>> rows = await db.rawQuery('''
      SELECT mr.*, 
             p.name AS pet_name, p.species AS pet_species, p.breed AS pet_breed,
             p.age_years AS pet_age, p.weight AS pet_weight,
             u.id AS owner_id, u.name AS owner_name, u.phone AS owner_phone,
             c.status AS consultation_status,
             cr.observation, cr.advice, cr.forbidden, cr.warning_signs, cr.follow_up
      FROM medical_records mr
      JOIN pets p ON p.id = mr.pet_id
      JOIN users u ON u.id = p.owner_id
      LEFT JOIN consultations c ON c.id = mr.consultation_id
      LEFT JOIN consultation_results cr ON cr.consultation_id = mr.consultation_id
      WHERE $whereClause
      ORDER BY mr.date DESC, mr.id DESC
    ''', whereArgs);
    return rows;
  }

  Future<List<Map<String, dynamic>>> getDoctorAvailablePets(int doctorId) async {
    final db = await database;
    final List<Map<String, dynamic>> doctorPatients = await db.rawQuery('''
      SELECT DISTINCT p.id, p.name, p.species, p.breed, u.name AS owner_name, 1 AS is_patient
      FROM consultations c
      JOIN pets p ON c.pet_id = p.id
      JOIN users u ON p.owner_id = u.id
      WHERE c.doctor_id = ?
      ORDER BY p.name ASC
    ''', [doctorId]);

    final List<Map<String, dynamic>> allPets = await db.rawQuery('''
      SELECT DISTINCT p.id, p.name, p.species, p.breed, u.name AS owner_name, 0 AS is_patient
      FROM pets p
      JOIN users u ON p.owner_id = u.id
      ORDER BY p.name ASC
    ''');

    final Map<int, Map<String, dynamic>> map = {};
    for (final p in doctorPatients) {
      map[p['id'] as int] = p;
    }
    for (final p in allPets) {
      final id = p['id'] as int;
      if (!map.containsKey(id)) {
        map[id] = p;
      }
    }
    return map.values.toList();
  }

  Future<int> addDoctorMedicalRecord({
    required int doctorId,
    required int petId,
    required String diagnosis,
    String treatment = '',
    String medicine = '',
    String notes = '',
    String? date,
    double temperature = 0.0,
    int heartRate = 0,
    int respiratoryRate = 0,
    double weightAtVisit = 0.0,
    int? userId,
  }) async {
    final db = await database;
    final dateStr = date ?? DateTime.now().toIso8601String();
    final id = await db.insert('medical_records', {
      'pet_id': petId,
      'doctor_id': doctorId,
      'consultation_id': null,
      'diagnosis': diagnosis,
      'treatment': treatment,
      'medicine': medicine,
      'notes': notes,
      'date': dateStr,
      'temperature': temperature,
      'heart_rate': heartRate,
      'respiratory_rate': respiratoryRate,
      'weight_at_visit': weightAtVisit,
    });

    if (userId != null) {
      final petRows = await db.query('pets',
          columns: ['name'], where: 'id = ?', whereArgs: [petId]);
      final petName = petRows.isNotEmpty
          ? petRows.first['name']?.toString() ?? 'Hewan'
          : 'Hewan';
      await logUserActivity(
        userId: userId,
        category: 'kesehatan',
        actionType: 'create',
        title: 'Tambah Catatan Medis: $petName',
        description:
            'Menambahkan catatan medis untuk $petName dengan diagnosis $diagnosis.',
        changes: [
          {'field': 'Diagnosis', 'old': '-', 'new': diagnosis},
          if (treatment.isNotEmpty) {'field': 'Tindakan', 'old': '-', 'new': treatment},
          if (medicine.isNotEmpty) {'field': 'Obat', 'old': '-', 'new': medicine},
          if (notes.isNotEmpty) {'field': 'Catatan', 'old': '-', 'new': notes},
        ],
      );
    }
    return id;
  }

  Future<int> deleteDoctorMedicalRecord(int id, {int? userId}) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT mr.*, p.name AS pet_name 
      FROM medical_records mr 
      LEFT JOIN pets p ON p.id = mr.pet_id 
      WHERE mr.id = ?
    ''', [id]);

    final res =
        await db.delete('medical_records', where: 'id = ?', whereArgs: [id]);

    if (userId != null && rows.isNotEmpty) {
      final r = rows.first;
      final petName = r['pet_name']?.toString() ?? 'Hewan';
      final diag = r['diagnosis']?.toString() ?? '';
      await logUserActivity(
        userId: userId,
        category: 'kesehatan',
        actionType: 'delete',
        title: 'Hapus Catatan Medis: $petName',
        description: 'Menghapus catatan medis untuk $petName (Diagnosis: $diag)',
        changes: [
          {'field': 'Diagnosis', 'old': diag, 'new': 'Dihapus'},
        ],
      );
    }
    return res;
  }

  Future<Map<String, int>> getAdminStats() async {
    final db = await database;
    Future<int> count(String table) async =>
        _firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM $table')) ??
        0;
    return {
      'users': await count('users'),
      'doctors': await count('doctors'),
      'pets': await count('pets'),
      'consultations': await count('consultations'),
      'medical_records': await count('medical_records')
    };
  }

  Future<Map<String, int>> getAdminDashboardSummary({DateTime? startDate, DateTime? endDate}) async {
    final db = await database;

    // 1. Total Konsultasi
    String consultationQuery = "SELECT COUNT(*) FROM consultations";
    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      consultationQuery += " WHERE date(created_at) >= '$startStr' AND date(created_at) <= '$endStr'";
    }
    final totalConsultations = _firstIntValue(
      await db.rawQuery(consultationQuery)
    ) ?? 0;

    // 2. Total Pasien (Hewan)
    String petQuery = "SELECT COUNT(*) FROM pets";
    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      petQuery = "SELECT COUNT(DISTINCT pet_id) FROM consultations WHERE date(created_at) >= '$startStr' AND date(created_at) <= '$endStr'";
    }
    final totalPets = _firstIntValue(
      await db.rawQuery(petQuery)
    ) ?? 0;

    // 3. Total Dokter
    String doctorQuery = "SELECT COUNT(*) FROM doctors";
    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      doctorQuery = "SELECT COUNT(DISTINCT doctor_id) FROM consultations WHERE date(created_at) >= '$startStr' AND date(created_at) <= '$endStr'";
    }
    final totalDoctors = _firstIntValue(
      await db.rawQuery(doctorQuery)
    ) ?? 0;

    // 4. Total Pemilik Hewan
    String ownerQuery = "SELECT COUNT(*) FROM users WHERE role = 'owner'";
    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      ownerQuery = "SELECT COUNT(DISTINCT p.owner_id) FROM consultations c JOIN pets p ON p.id = c.pet_id WHERE date(c.created_at) >= '$startStr' AND date(c.created_at) <= '$endStr'";
    }
    final totalOwners = _firstIntValue(
      await db.rawQuery(ownerQuery)
    ) ?? 0;

    // 5. Total Pendapatan dari konsultasi selesai
    String revenueQuery = "SELECT COALESCE(SUM(d.consultation_fee), 0) FROM consultations c JOIN doctors d ON c.doctor_id = d.id WHERE LOWER(c.status) IN ('completed', 'selesai', 'finished')";
    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      revenueQuery += " AND date(c.created_at) >= '$startStr' AND date(c.created_at) <= '$endStr'";
    }
    final revenueResult = await db.rawQuery(revenueQuery);
    final totalRevenue = (revenueResult.first.values.first as num?)?.toInt() ?? 0;

    // 6. Status Breakdown
    String statusQuery = "SELECT status, COUNT(*) as count FROM consultations";
    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      statusQuery += " WHERE date(created_at) >= '$startStr' AND date(created_at) <= '$endStr'";
    }
    statusQuery += " GROUP BY status";
    final statusResult = await db.rawQuery(statusQuery);
    
    int statusFinished = 0;
    int statusCancelled = 0;
    int statusScheduled = 0;
    int statusMenunggu = 0;
    int statusBelumLunas = 0;
    int statusProgress = 0;
    
    for (var row in statusResult) {
      final status = (row['status'] as String?)?.toLowerCase();
      final count = (row['count'] as num?)?.toInt() ?? 0;
      if (status == 'finished' || status == 'completed' || status == 'selesai') {
        statusFinished += count;
      } else if (status == 'cancelled' || status == 'batal' || status == 'refunded') {
        statusCancelled += count;
      } else if (status == 'scheduled' || status == 'dijadwalkan' || status == 'booked') {
        statusScheduled += count;
      } else if (status == 'waiting_payment') {
        statusBelumLunas += count;
      } else if (status == 'menunggu' || status == 'waiting') {
        statusMenunggu += count;
      } else {
        statusProgress += count;
      }
    }

    // 7. Transaksi belum lunas (status menunggu pembayaran)
    String unpaidQuery = "SELECT COUNT(*) FROM consultations WHERE LOWER(status) IN ('waiting_payment', 'waiting', 'menunggu')";
    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      unpaidQuery += " AND date(created_at) >= '$startStr' AND date(created_at) <= '$endStr'";
    }
    final unpaidTransactions = _firstIntValue(
      await db.rawQuery(unpaidQuery)
    ) ?? 0;

    return {
      'konsultasi_hari_ini': totalConsultations,
      'total_konsultasi': totalConsultations,
      'jumlah_pasien': totalPets,
      'jumlah_dokter': totalDoctors,
      'jumlah_pemilik': totalOwners,
      'transaksi_belum_lunas': unpaidTransactions,
      'total_pendapatan': totalRevenue,
      'status_finished': statusFinished,
      'status_cancelled': statusCancelled,
      'status_scheduled': statusScheduled,
      'status_menunggu': statusMenunggu,
      'status_belum_lunas': statusBelumLunas,
      'status_progress': statusProgress,
    };
  }

  Future<Map<String, dynamic>> getAdminReportStats({DateTime? startDate, DateTime? endDate}) async {
    final db = await database;
    
    String dateFilter = "";
    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      dateFilter = " WHERE date(created_at) >= '$startStr' AND date(created_at) <= '$endStr'";
    }
    
    final totalConsultations = _firstIntValue(
      await db.rawQuery("SELECT COUNT(*) FROM consultations$dateFilter")
    ) ?? 0;
    
    final totalPets = _firstIntValue(
      await db.rawQuery("SELECT COUNT(*) FROM pets$dateFilter")
    ) ?? 0;
    
    // Using actual sum instead of mock if consultation_fee exists
    String revenueQuery = "SELECT SUM(d.consultation_fee) FROM consultations c JOIN doctors d ON c.doctor_id = d.id WHERE (c.status = 'completed' OR c.status = 'selesai' OR c.status = 'finished')";
    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      revenueQuery += " AND date(c.created_at) >= '$startStr' AND date(c.created_at) <= '$endStr'";
    }
    final revenue = (_firstDoubleValue(await db.rawQuery(revenueQuery)) ?? 0).toInt();
    
    String transactionQuery = "SELECT COUNT(*) FROM consultations WHERE (status = 'selesai' OR status = 'completed')";
    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      transactionQuery += " AND date(created_at) >= '$startStr' AND date(created_at) <= '$endStr'";
    }
    final totalTransactions = _firstIntValue(
      await db.rawQuery(transactionQuery)
    ) ?? 0;
    
    return {
      'total_konsultasi': totalConsultations,
      'total_pasien': totalPets,
      'pendapatan': revenue,
      'transaksi': totalTransactions,
    };
  }

  Future<List<Map<String, dynamic>>> getDetailedConsultationReport({DateTime? startDate, DateTime? endDate}) async {
    final db = await database;
    
    String dateFilter = "";
    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      dateFilter = " WHERE date(c.created_at) >= '$startStr' AND date(c.created_at) <= '$endStr'";
    }

    final query = '''
      SELECT 
        c.created_at as date,
        c.status,
        c.method,
        p.name as pet_name,
        u_owner.name as owner_name,
        d_user.name as doctor_name,
        c.complaint as diagnosis, 
        COALESCE(d.consultation_fee, 0) as fee
      FROM consultations c
      JOIN pets p ON c.pet_id = p.id
      JOIN users u_owner ON p.owner_id = u_owner.id
      JOIN doctors d ON c.doctor_id = d.id
      JOIN users d_user ON d.user_id = d_user.id
      $dateFilter
      ORDER BY c.created_at DESC
    ''';

    return await db.rawQuery(query);
  }


  Future<List<Map<String, dynamic>>> getAdminChartData({DateTime? startDate, DateTime? endDate}) async {
    final db = await database;
    
    // Default to last 7 days if no dates provided
    final end = endDate ?? DateTime.now();
    final start = startDate ?? end.subtract(const Duration(days: 6));
    
    final startStr = '${start.year}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
    final endStr = '${end.year}-${end.month.toString().padLeft(2, '0')}-${end.day.toString().padLeft(2, '0')}';
    
    final query = '''
      SELECT 
        date(c.created_at) as date,
        COUNT(c.id) as total_consultations,
        SUM(CASE WHEN c.status IN ('completed', 'selesai', 'finished') THEN d.consultation_fee ELSE 0 END) as total_revenue
      FROM consultations c
      JOIN doctors d ON c.doctor_id = d.id
      WHERE date(c.created_at) >= '$startStr' AND date(c.created_at) <= '$endStr'
      GROUP BY date(c.created_at)
      ORDER BY date(c.created_at) ASC
    ''';
    
    final result = await db.rawQuery(query);
    
    // Fill in missing dates with zero values
    final Map<String, Map<String, dynamic>> dataMap = {};
    for (var row in result) {
      final dateVal = row['date'];
      if (dateVal != null) {
        String dateKey;
        if (dateVal is DateTime) {
          dateKey = '${dateVal.year}-${dateVal.month.toString().padLeft(2, '0')}-${dateVal.day.toString().padLeft(2, '0')}';
        } else {
          // It's already a String if it's from SQLite
          // But PostgreSQL might return a DateTime depending on the driver
          // Actually, wait, if dateVal is String but contains timestamp like "2026-08-01T00:00:00.000Z",
          // splitting by 'T' and getting [0] is safer.
          dateKey = dateVal.toString().split('T')[0].split(' ')[0];
        }
        final normalizedRow = Map<String, dynamic>.from(row);
        normalizedRow['date'] = dateKey;
        dataMap[dateKey] = normalizedRow;
      }
    }
    
    final List<Map<String, dynamic>> finalData = [];
    DateTime currentDate = start;
    while (currentDate.isBefore(end) || currentDate.isAtSameMomentAs(end)) {
      final dateStr = '${currentDate.year}-${currentDate.month.toString().padLeft(2, '0')}-${currentDate.day.toString().padLeft(2, '0')}';
      if (dataMap.containsKey(dateStr)) {
        finalData.add(dataMap[dateStr]!);
      } else {
        finalData.add({
          'date': dateStr,
          'total_consultations': 0,
          'total_revenue': 0,
        });
      }
      currentDate = currentDate.add(const Duration(days: 1));
    }
    
    return finalData;
  }

  Future<List<Map<String, dynamic>>> getAllUsers() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT u.id as user_id, u.id as id, u.name, u.email, u.phone, u.photo, u.role, u.created_at,
             u.verified as user_verified, u.nip, u.department, u.surat_tugas,
             d.id as doctor_id, d.specialist, d.license, d.rating, d.experience,
             d.bio, d.consultation_fee, d.verified as doctor_verified, d.verified as verified,
             d.gender, d.clinic_address, d.birth_date, d.alumnus, d.surat_ijin,
             d.nik, d.strv_number, d.kta_pdhi, d.sip_expiry, d.clinic_name,
             d.clinic_city, d.ktp_photo, d.strv_photo, d.work_schedule
      FROM users u
      LEFT JOIN doctors d ON d.user_id = u.id
      ORDER BY u.id DESC
    ''');
    return rows.map((r) {
      final name = r['name']?.toString() ?? '';
      if (name.startsWith('drh.')) {
        final mod = Map<String, dynamic>.from(r);
        mod['name'] = 'Drh.${name.substring(4)}';
        return mod;
      }
      return r;
    }).toList();
  }

  Future<int> updateUserVerification(int userId, int verified) async {
    final db = await database;
    return await db.update(
      'users',
      {'verified': verified},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<void> deleteUserRegistration(int userId) async {
    final db = await database;
    String? email;
    try {
      final rows = await db.query(
        'users',
        columns: ['email'],
        where: 'id = ?',
        whereArgs: [userId],
      );
      if (rows.isNotEmpty) {
        email = rows.first['email']?.toString();
      }
    } catch (_) {}

    try {
      final petRows = await db.query('pets', columns: ['id'], where: 'owner_id = ?', whereArgs: [userId]);
      for (final pet in petRows) {
        final pId = pet['id'] as int?;
        if (pId != null) {
          await deletePet(pId);
        }
      }
      await db.delete('notifications', where: 'user_id = ?', whereArgs: [userId]);
    } catch (_) {}
    try {
      await db.delete('help_tickets', where: 'user_id = ?', whereArgs: [userId]);
    } catch (_) {}
    try {
      await db.delete('doctors', where: 'user_id = ?', whereArgs: [userId]);
    } catch (_) {}

    await db.delete('users', where: 'id = ?', whereArgs: [userId]);

    if (email != null && email.trim().isNotEmpty) {
      try {
        await db.rawQuery(
          'DELETE FROM auth.users WHERE LOWER(email) = LOWER(?)',
          [email.trim()],
        );
      } catch (_) {}
    }
  }

  Future<void> deleteDoctorRegistration(int doctorOrUserId) async {
    final db = await database;
    int? docId;
    int? userId;
    String? email;

    final docRows = await db.query(
      'doctors',
      columns: ['id', 'user_id'],
      where: 'id = ? OR user_id = ?',
      whereArgs: [doctorOrUserId, doctorOrUserId],
    );

    if (docRows.isNotEmpty) {
      docId = docRows.first['id'] as int?;
      userId = docRows.first['user_id'] as int?;
    } else {
      userId = doctorOrUserId;
    }

    if (userId != null) {
      try {
        final userRows = await db.query(
          'users',
          columns: ['email'],
          where: 'id = ?',
          whereArgs: [userId],
        );
        if (userRows.isNotEmpty) {
          email = userRows.first['email']?.toString();
        }
      } catch (_) {}
    }

    if (docId != null) {
      // Clean up all consultation-related child tables for this doctor first
      try {
        final consultRows = await db.query(
          'consultations',
          columns: ['id'],
          where: 'doctor_id = ?',
          whereArgs: [docId],
        );
        for (final row in consultRows) {
          final cid = row['id'] as int?;
          if (cid == null) continue;
          try {
            final prescRows = await db.query(
              'prescriptions',
              columns: ['id'],
              where: 'consultation_id = ?',
              whereArgs: [cid],
            );
            for (final pr in prescRows) {
              final pid = pr['id'] as int?;
              if (pid != null) {
                await db.delete('prescription_items', where: 'prescription_id = ?', whereArgs: [pid]);
              }
            }
          } catch (_) {}
          for (final table in [
            'prescriptions',
            'complaints',
            'screenings',
            'messages',
            'consultation_results',
            'medicine_orders',
            'monitoring_logs',
            'reviews',
            'medical_records',
          ]) {
            try {
              await db.delete(table, where: 'consultation_id = ?', whereArgs: [cid]);
            } catch (_) {}
          }
        }
      } catch (_) {}

      try {
        await db.delete('medical_records', where: 'doctor_id = ?', whereArgs: [docId]);
      } catch (_) {}
      try {
        await db.delete('consultations', where: 'doctor_id = ?', whereArgs: [docId]);
      } catch (_) {}
      try {
        await db.delete('schedules', where: 'doctor_id = ?', whereArgs: [docId]);
      } catch (_) {}
      try {
        await db.delete('doctors', where: 'id = ?', whereArgs: [docId]);
      } catch (_) {}
    }

    if (userId != null) {
      try {
        final petRows = await db.query('pets', columns: ['id'], where: 'owner_id = ?', whereArgs: [userId]);
      for (final pet in petRows) {
        final pId = pet['id'] as int?;
        if (pId != null) {
          await deletePet(pId);
        }
      }
      await db.delete('notifications', where: 'user_id = ?', whereArgs: [userId]);
      } catch (_) {}
      try {
        await db.delete('help_tickets', where: 'user_id = ?', whereArgs: [userId]);
      } catch (_) {}
      try {
        await db.delete('doctors', where: 'user_id = ?', whereArgs: [userId]);
      } catch (_) {}
      await db.delete('users', where: 'id = ?', whereArgs: [userId]);
    }

    if (email != null && email.trim().isNotEmpty) {
      try {
        await db.rawQuery(
          'DELETE FROM auth.users WHERE LOWER(email) = LOWER(?)',
          [email.trim()],
        );
      } catch (_) {}
    }
  }

  Future<void> updateAdminProfile({
    required int userId,
    String? name,
    String? phone,
    String? photo,
    String? nip,
    String? department,
    String? suratTugas,
  }) async {
    final db = await database;
    Map<String, Object?>? oldUser;
    try {
      final rows = await db.query('users', where: 'id = ?', whereArgs: [userId], limit: 1);
      if (rows.isNotEmpty) oldUser = rows.first;
    } catch (_) {}

    final updates = <String, Object?>{};
    if (name != null) updates['name'] = name;
    if (phone != null) updates['phone'] = phone;
    if (photo != null) updates['photo'] = photo;
    if (nip != null) updates['nip'] = nip;
    if (department != null) updates['department'] = department;
    if (suratTugas != null) updates['surat_tugas'] = suratTugas;
    if (updates.isNotEmpty) {
      await db.update(
        'users',
        updates,
        where: 'id = ?',
        whereArgs: [userId],
      );
      if (oldUser != null) {
        final changes = <Map<String, String>>[];
        if (name != null && (oldUser['name']?.toString() ?? '') != name) {
          changes.add({'field': 'Nama Lengkap', 'old': '${oldUser['name'] ?? '-'}', 'new': name});
        }
        if (phone != null && (oldUser['phone']?.toString() ?? '') != phone) {
          changes.add({'field': 'Nomor Telepon', 'old': '${oldUser['phone'] ?? '-'}', 'new': phone});
        }
        if (nip != null && (oldUser['nip']?.toString() ?? '') != nip) {
          changes.add({'field': 'NIP', 'old': '${oldUser['nip'] ?? '-'}', 'new': nip});
        }
        if (department != null && (oldUser['department']?.toString() ?? '') != department) {
          changes.add({'field': 'Departemen', 'old': '${oldUser['department'] ?? '-'}', 'new': department});
        }
        if (photo != null && (oldUser['photo']?.toString() ?? '') != photo) {
          changes.add({'field': 'Foto Profil', 'old': 'Foto sebelumnya', 'new': photo.isEmpty ? 'Dihapus' : 'Diperbarui'});
        }
        await logUserActivity(
          userId: userId,
          category: 'profil',
          actionType: 'update',
          title: 'Memperbarui Profil Admin',
          description: changes.isNotEmpty
              ? 'Mengubah ${changes.map((c) => c['field']).join(', ')} pada profil akun.'
              : 'Menyimpan pembaruan profil akun Admin.',
          changes: changes,
        );
      }
    }
  }

  Future<int> registerAdmin({
    required String name,
    required String email,
    required String password,
    required String phone,
    String nip = '',
    String department = 'Operasional',
    String suratTugas = '',
  }) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    return await db.insert('users', {
      'name': name,
      'email': email.toLowerCase().trim(),
      'password_hash': hashPassword(password),
      'phone': phone,
      'role': 'admin',
      'created_at': now,
      'verified': 0, // Admin baru berstatus 0 (Menunggu verifikasi admin lain)
      'nip': nip,
      'department': department,
      'surat_tugas': suratTugas,
    });
  }

  Future<void> updateDoctorClinicAddress(int doctorId, String address) async {
    await (await database).update(
      'doctors',
      {'clinic_address': address},
      where: 'id = ? OR user_id = ?',
      whereArgs: [doctorId, doctorId],
    );
  }

  Future<void> updateDoctorProfile({
    required int doctorId,
    required int userId,
    String? name,
    String? phone,
    String? photo,
    String? gender,
    String? specialist,
    String? license,
    String? clinicAddress,
    String? birthDate,
    String? alumnus,
    String? suratIjin,
    String? nik,
    String? strvNumber,
    String? ktaPdhi,
    String? sipExpiry,
    String? clinicName,
    String? clinicCity,
    String? ktpPhoto,
    String? strvPhoto,
    int? experience,
    double? consultationFee,
    String? bio,
  }) async {
    final db = await database;
    final doctorMap = <String, Object?>{};
    if (gender != null) doctorMap['gender'] = gender;
    if (specialist != null) doctorMap['specialist'] = specialist;
    if (license != null) doctorMap['license'] = license;
    if (clinicAddress != null) doctorMap['clinic_address'] = clinicAddress;
    if (birthDate != null) doctorMap['birth_date'] = birthDate;
    if (alumnus != null) doctorMap['alumnus'] = alumnus;
    if (suratIjin != null) doctorMap['surat_ijin'] = suratIjin;
    if (nik != null) doctorMap['nik'] = nik;
    if (strvNumber != null) doctorMap['strv_number'] = strvNumber;
    if (ktaPdhi != null) doctorMap['kta_pdhi'] = ktaPdhi;
    if (sipExpiry != null) doctorMap['sip_expiry'] = sipExpiry;
    if (clinicName != null) doctorMap['clinic_name'] = clinicName;
    if (clinicCity != null) doctorMap['clinic_city'] = clinicCity;
    if (ktpPhoto != null) doctorMap['ktp_photo'] = ktpPhoto;
    if (strvPhoto != null) doctorMap['strv_photo'] = strvPhoto;
    if (experience != null) doctorMap['experience'] = experience;
    if (consultationFee != null) doctorMap['consultation_fee'] = consultationFee;
    if (bio != null) doctorMap['bio'] = bio;

    if (doctorMap.isNotEmpty) {
      await db.update('doctors', doctorMap,
          where: 'id = ? OR user_id = ?', whereArgs: [doctorId, userId]);
    }

    final userMap = <String, Object?>{};
    if (name != null && name.trim().isNotEmpty) userMap['name'] = name.trim();
    if (phone != null && phone.trim().isNotEmpty) userMap['phone'] = phone.trim();
    if (photo != null) userMap['photo'] = photo;

    if (userMap.isNotEmpty) {
      await db.update('users', userMap, where: 'id = ?', whereArgs: [userId]);
    }

    await logUserActivity(
      userId: userId,
      category: 'profil',
      actionType: 'update',
      title: 'Memperbarui Profil Dokter',
      description: 'Menyimpan perubahan informasi profil dan data praktik dokter.',
      changes: [
        if (name != null) {'field': 'Nama Dokter', 'old': 'Sebelumnya', 'new': name.trim()},
        if (specialist != null) {'field': 'Spesialisasi', 'old': 'Sebelumnya', 'new': specialist},
        if (phone != null) {'field': 'Nomor Telepon', 'old': 'Sebelumnya', 'new': phone.trim()},
        if (clinicAddress != null && clinicAddress.isNotEmpty)
          {'field': 'Lokasi Klinik', 'old': 'Sebelumnya', 'new': clinicAddress},
      ],
    );
  }

  Future<List<Map<String, Object?>>> getAdminPatients({DateTime? startDate, DateTime? endDate}) async {
    String query = '''SELECT p.*, u.name as owner_name 
         FROM pets p 
         JOIN users u ON u.id = p.owner_id''';
    
    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      query += " WHERE EXISTS (SELECT 1 FROM consultations c WHERE c.pet_id = p.id AND date(c.created_at) >= '$startStr' AND date(c.created_at) <= '$endStr')";
    }
    query += " ORDER BY p.id DESC";
    
    return (await database).rawQuery(query);
  }

  Future<List<Map<String, Object?>>> getAdminDoctors({DateTime? startDate, DateTime? endDate}) async {
    String query = '''SELECT d.*, u.name as name, u.email as email, u.phone as phone
         FROM doctors d 
         JOIN users u ON u.id = d.user_id''';
         
    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      query += " WHERE EXISTS (SELECT 1 FROM consultations c WHERE c.doctor_id = d.id AND date(c.created_at) >= '$startStr' AND date(c.created_at) <= '$endStr')";
    }
    query += " ORDER BY d.id DESC";

    return (await database).rawQuery(query);
  }

  Future<void> updateDoctorFee(int doctorId, double newFee) async {
    await (await database).update(
      'doctors',
      {'consultation_fee': newFee},
      where: 'id = ?',
      whereArgs: [doctorId],
    );
  }

  Future<void> updateDoctorVerification(int doctorId, int verified) async {
    final db = await database;
    await db.update(
      'doctors',
      {'verified': verified},
      where: 'id = ? OR user_id = ?',
      whereArgs: [doctorId, doctorId],
    );
    final rows = await db.query(
      'doctors',
      columns: ['id', 'user_id', 'work_schedule'],
      where: 'id = ? OR user_id = ?',
      whereArgs: [doctorId, doctorId],
    );
    if (rows.isNotEmpty) {
      final userId = rows.first['user_id'];
      if (userId != null) {
        await db.update(
          'users',
          {'verified': verified},
          where: 'id = ?',
          whereArgs: [userId],
        );
      }
      if (verified == 1) {
        final actualDocId = rows.first['id'] as int?;
        final workSched = rows.first['work_schedule']?.toString() ?? '';
        if (actualDocId != null && workSched.trim().isNotEmpty) {
          try {
            await applyDoctorRegisteredSchedules(
              actualDocId,
              workScheduleJson: workSched,
            );
          } catch (_) {}
        }
      }
    }
  }

  Future<List<Map<String, Object?>>> getAdminTransactions() async {
    return (await database).rawQuery(
      '''SELECT c.*, p.name as pet_name, u.name as owner_name, docu.name as doctor_name
         FROM consultations c
         JOIN pets p ON p.id = c.pet_id
         JOIN users u ON u.id = p.owner_id
         JOIN doctors d ON d.id = c.doctor_id
         JOIN users docu ON docu.id = d.user_id
         ORDER BY c.created_at DESC'''
    );
  }

  Future<List<Map<String, Object?>>> getAdminFilteredTransactions({DateTime? startDate, DateTime? endDate}) async {
    String query = '''SELECT c.*, p.name as pet_name, u.name as owner_name, docu.name as doctor_name
         FROM consultations c
         JOIN pets p ON p.id = c.pet_id
         JOIN users u ON u.id = p.owner_id
         JOIN doctors d ON d.id = c.doctor_id
         JOIN users docu ON docu.id = d.user_id
         WHERE (c.status = 'menunggu' OR c.status = 'waiting' OR c.status = 'scheduled')''';
         
    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      query += " AND date(c.created_at) >= '$startStr' AND date(c.created_at) <= '$endStr'";
    }
    query += " ORDER BY c.created_at DESC";
    
    return (await database).rawQuery(query);
  }

  Future<List<Map<String, Object?>>> getAllServices() async {
    return (await database).query('services', orderBy: 'id DESC');
  }

  Future<List<Map<String, Object?>>> getAllMedicines() async {
    return (await database).query('medicines', orderBy: 'id DESC');
  }

  Future<int> addMedicine(Map<String, Object?> data) async {
    final db = await database;
    final stock = (data['stock'] as num?)?.toInt() ?? 0;
    return db.insert('medicines', {
      'name': (data['name'] ?? '').toString().trim(),
      'category': (data['category'] ?? 'Lainnya').toString().trim(),
      'stock': stock,
      'price': (data['price'] as num?)?.toDouble() ?? 0.0,
      'status': stock > 0 ? 'Tersedia' : 'Habis',
    });
  }

  Future<List<Map<String, Object?>>> getAdminNotifications() async {
    // Sebagai admin, kita ambil semua notifikasi atau buat sistem log
    return (await database).query('notifications', orderBy: 'created_at DESC');
  }

  Future<int> createNotification({
    required int userId,
    required String title,
    required String message,
    String type = 'consultation',
  }) async {
    final db = await database;
    return await db.insert('notifications', {
      'user_id': userId,
      'title': title,
      'message': message,
      'is_read': 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getUserNotifications(int userId) async {
    final db = await database;
    try {
      final list = await db.query(
        'notifications',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'created_at DESC',
      );
      return List<Map<String, dynamic>>.from(list);
    } catch (_) {
      return [];
    }
  }

  Future<int> getUnreadNotificationCount(int userId) async {
    final db = await database;
    try {
      final res = await db.rawQuery(
        'SELECT COUNT(*) as count FROM notifications WHERE user_id = ? AND is_read = 0',
        [userId],
      );
      if (res.isNotEmpty) {
        final count = res.first['count'];
        if (count is num) return count.toInt();
        if (count != null) return int.tryParse(count.toString()) ?? 0;
      }
    } catch (_) {}
    return 0;
  }

  Future<void> markNotificationAsRead(int notificationId) async {
    final db = await database;
    try {
      await db.update('notifications', {'is_read': 1}, where: 'id = ?', whereArgs: [notificationId]);
    } catch (_) {}
  }

  Future<void> markAllNotificationsAsRead(int userId) async {
    final db = await database;
    try {
      await db.update('notifications', {'is_read': 1}, where: 'user_id = ?', whereArgs: [userId]);
    } catch (_) {}
  }

  /// Mengirim notifikasi persiapan konsultasi untuk Owner maupun Dokter
  Future<void> sendConsultationPreparationNotifications(int consultationId) async {
    final db = await database;
    try {
      final rows = await db.rawQuery('''
        SELECT 
          c.id as consultation_id,
          c.method,
          c.status,
          p.id as pet_id,
          p.name as pet_name,
          p.owner_id as owner_user_id,
          u_owner.name as owner_name,
          d.id as doctor_id,
          d.user_id as doctor_user_id,
          u_doc.name as doctor_name,
          s.date as schedule_date,
          s.time as schedule_time
        FROM consultations c
        JOIN pets p ON p.id = c.pet_id
        JOIN users u_owner ON u_owner.id = p.owner_id
        JOIN doctors d ON d.id = c.doctor_id
        JOIN users u_doc ON u_doc.id = d.user_id
        LEFT JOIN schedules s ON s.id = c.schedule_id
        WHERE c.id = ?
        LIMIT 1
      ''', [consultationId]);

      if (rows.isEmpty) return;
      final data = rows.first;

      final ownerUserId = (data['owner_user_id'] as num?)?.toInt();
      final doctorUserId = (data['doctor_user_id'] as num?)?.toInt();
      final petName = data['pet_name']?.toString() ?? 'Anabul';
      final doctorName = data['doctor_name']?.toString() ?? 'Dokter';
      final ownerName = data['owner_name']?.toString() ?? 'Pemilik';
      final timeStr = data['schedule_time']?.toString() ?? '';
      final timeInfo = timeStr.isNotEmpty && timeStr != '-' ? ' pada pukul $timeStr WIB' : '';

      final now = DateTime.now().toIso8601String();

      // 1. Notifikasi untuk Pemilik (Owner)
      if (ownerUserId != null) {
        final existingOwnerNotif = await db.query(
          'notifications',
          where: 'user_id = ? AND title LIKE ? AND message LIKE ?',
          whereArgs: [ownerUserId, '%Bersiap-siap%', '%$petName%'],
          limit: 1,
        );

        if (existingOwnerNotif.isEmpty) {
          await db.insert('notifications', {
            'user_id': ownerUserId,
            'title': 'Segera Bersiap-siap untuk Konsultasi 🐾',
            'message': 'Konsultasi untuk $petName bersama Drh. $doctorName akan segera dimulai$timeInfo. Mohon segera bersiap-siap dan pastikan anabul dalam kondisi tenang.',
            'is_read': 0,
            'created_at': now,
          });
        }
      }

      // 2. Notifikasi untuk Dokter (Doctor)
      if (doctorUserId != null) {
        final existingDoctorNotif = await db.query(
          'notifications',
          where: 'user_id = ? AND title LIKE ? AND message LIKE ?',
          whereArgs: [doctorUserId, '%Bersiap-siap%', '%$petName%'],
          limit: 1,
        );

        if (existingDoctorNotif.isEmpty) {
          await db.insert('notifications', {
            'user_id': doctorUserId,
            'title': 'Segera Bersiap-siap untuk Konsultasi 🩺',
            'message': 'Jadwal konsultasi dengan $ownerName (Pasien: $petName) akan segera dimulai$timeInfo. Mohon segera bersiap-siap di ruang konsultasi.',
            'is_read': 0,
            'created_at': now,
          });
        }
      }
    } catch (_) {}
  }

  /// Cek konsultasi hari ini / mendatang dan kirim notifikasi persiapan jika belum dikirim
  Future<void> checkAndNotifyUpcomingConsultations({int? userId}) async {
    await autoUpdateExpiredConsultationStatuses();
    final db = await database;
    try {
      final now = DateTime.now();
      final todayStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      final rows = await db.rawQuery('''
        SELECT 
          c.id as consultation_id,
          s.date as schedule_date,
          s.time as schedule_time,
          c.status
        FROM consultations c
        LEFT JOIN schedules s ON s.id = c.schedule_id
        WHERE c.status IN ('scheduled', 'waiting', 'in_progress', 'accepted')
      ''');

      for (final r in rows) {
        final cId = (r['consultation_id'] as num?)?.toInt();
        if (cId == null) continue;

        final scheduleDate = r['schedule_date']?.toString().trim() ?? '';
        bool shouldNotify = false;
        if (scheduleDate.isEmpty || scheduleDate == todayStr) {
          shouldNotify = true;
        }

        if (shouldNotify) {
          await sendConsultationPreparationNotifications(cId);
        }
      }
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> getAdminRecentActivities({int limit = 10}) async {
    final db = await database;
    final List<Map<String, dynamic>> results = [];

    // 1. Ambil konsultasi terbaru
    try {
      final consults = await db.rawQuery('''
        SELECT 
          c.id, c.created_at, c.status, c.method, c.complaint,
          p.name as pet_name, p.species as pet_species, p.breed as pet_breed,
          owner.name as owner_name, owner.phone as owner_phone,
          doc.name as doctor_name, d.specialist as doctor_specialist,
          d.consultation_fee as amount
        FROM consultations c
        JOIN pets p ON p.id = c.pet_id
        JOIN users owner ON owner.id = p.owner_id
        JOIN doctors d ON d.id = c.doctor_id
        JOIN users doc ON doc.id = d.user_id
        ORDER BY c.id DESC
        LIMIT $limit
      ''');

      for (final c in consults) {
        final status = c['status']?.toString() ?? 'waiting';
        final petName = c['pet_name']?.toString() ?? 'Hewan';
        final docName = c['doctor_name']?.toString() ?? 'Dokter';
        final statusLabel = status == 'finished'
            ? 'Selesai'
            : (status == 'active' || status == 'progress')
                ? 'Berlangsung'
                : (status == 'cancelled')
                    ? 'Dibatalkan'
                    : 'Baru';

        results.add({
          'activity_type': 'consultation',
          'ref_id': c['id'],
          'title': 'Konsultasi $statusLabel dengan $docName',
          'subtitle': 'Pasien: $petName (${c['pet_species'] ?? 'Anabul'}) • Pemilik: ${c['owner_name'] ?? '-'}',
          'created_at': c['created_at'],
          'status': statusLabel,
          'method': c['method'] ?? 'Chat',
          'complaint': c['complaint'] ?? '-',
          'pet_name': petName,
          'pet_species': c['pet_species'] ?? '',
          'pet_breed': c['pet_breed'] ?? '',
          'owner_name': c['owner_name'] ?? '',
          'owner_phone': c['owner_phone'] ?? '',
          'doctor_name': docName,
          'doctor_specialist': c['doctor_specialist'] ?? '',
          'amount': c['amount'] ?? 50000,
        });

        // Catatan pembayaran terkait sesi konsultasi
        results.add({
          'activity_type': 'payment',
          'ref_id': c['id'],
          'title': 'Pembayaran Konsultasi #${c['id']}',
          'subtitle': 'Biaya: Rp ${NumberFormat.currency(locale: 'id_ID', symbol: '', decimalDigits: 0).format(c['amount'] ?? 50000)} • Pasien: $petName',
          'created_at': c['created_at'],
          'status': status == 'finished' ? 'Lunas (Selesai)' : 'Lunas',
          'method': 'Metode Pembayaran Online',
          'complaint': 'Pembayaran jasa konsultasi dokter hewan',
          'pet_name': petName,
          'pet_species': c['pet_species'] ?? '',
          'pet_breed': c['pet_breed'] ?? '',
          'owner_name': c['owner_name'] ?? '',
          'owner_phone': c['owner_phone'] ?? '',
          'doctor_name': docName,
          'doctor_specialist': c['doctor_specialist'] ?? '',
          'amount': c['amount'] ?? 50000,
        });
      }
    } catch (_) {}

    // 2. Ambil user / dokter baru yang terdaftar
    try {
      final newUsers = await db.rawQuery('''
        SELECT u.id as user_id, u.id as id, u.name, u.email, u.phone, u.photo, u.role, u.created_at,
               u.verified as user_verified, u.nip, u.department, u.surat_tugas,
               d.id as doctor_id, d.specialist, d.license, d.rating, d.experience,
               d.bio, d.consultation_fee, d.verified as doctor_verified, d.verified as verified,
               d.gender, d.clinic_address, d.birth_date, d.alumnus, d.surat_ijin,
               d.nik, d.strv_number, d.kta_pdhi, d.sip_expiry, d.clinic_name,
               d.clinic_city, d.ktp_photo, d.strv_photo
        FROM users u
        LEFT JOIN doctors d ON d.user_id = u.id
        WHERE u.email NOT IN (
          'admin@halopet.com', 'owner@halopet.com',
          'doctor@halopet.com', 'andipratama@halopet.com',
          'doctor2@halopet.com', 'budisantoso@halopet.com',
          'doctor3@halopet.com', 'citralestari@halopet.com'
        )
        ORDER BY u.id DESC
        LIMIT 10
      ''');

      for (final u in newUsers) {
        final role = u['role']?.toString() ?? 'owner';
        final isDoctor = role == 'doctor';
        final isAdmin = role == 'admin';
        final roleTitle = isDoctor ? 'Dokter Baru' : (isAdmin ? 'Admin Baru' : 'Pemilik Hewan Baru');
        final rawVerif = isDoctor ? (u['doctor_verified'] ?? u['verified']) : u['user_verified'];
        final isVerif = (rawVerif == 1 || rawVerif == true);
        final isRejected = (rawVerif == -1 || rawVerif == '-1');
        final statusLabel = isVerif
            ? 'Aktif'
            : (isRejected ? 'Non-Aktif' : 'Non-Aktif (Belum Terverifikasi)');

        results.add({
          'activity_type': isDoctor ? 'doctor_registration' : 'user_registration',
          'user_role': role,
          'user_data': Map<String, dynamic>.from(u),
          'ref_id': isDoctor ? (u['doctor_id'] ?? u['id']) : u['id'],
          'title': 'Pendaftaran $roleTitle: ${u['name']}',
          'subtitle': '${u['email']} • $statusLabel',
          'created_at': u['created_at'],
          'status': statusLabel,
          'method': role.toUpperCase(),
          'complaint': 'Pendaftaran akun pengguna sistem HaloPet',
          'pet_name': '',
          'pet_species': '',
          'pet_breed': '',
          'owner_name': u['name'] ?? '',
          'owner_phone': u['phone'] ?? '',
          'doctor_name': isDoctor ? (u['name'] ?? '') : '',
          'doctor_specialist': isDoctor ? (u['specialist'] ?? 'Dokter Hewan') : '',
          'amount': 0,
        });
      }
    } catch (_) {}

    // 3. Fallback dummy jika database masih sepi (agar tampilan selalu hidup dan lengkap)
    if (results.length < 2) {
      results.add({
        'activity_type': 'consultation',
        'ref_id': 99,
        'title': 'Konsultasi Baru dengan Drh. Budi Santoso',
        'subtitle': 'Pasien: Milo (Kucing Persia) • Pemilik: Adel Pemilik',
        'created_at': DateTime.now().subtract(const Duration(minutes: 15)).toIso8601String(),
        'status': 'Aktif',
        'method': 'Chat',
        'complaint': 'Kucing tidak mau makan sejak pagi dan lemas',
        'pet_name': 'Milo',
        'pet_species': 'Kucing',
        'pet_breed': 'Persia',
        'owner_name': 'Adel Pemilik',
        'owner_phone': '081234567890',
        'doctor_name': 'Drh. Budi Santoso',
        'doctor_specialist': 'Hewan Besar & Umum',
        'amount': 100000,
      });
      results.add({
        'activity_type': 'payment',
        'ref_id': 98,
        'title': 'Pembayaran Diterima - INV-2026-1022',
        'subtitle': 'Total: Rp 100.000 • Sesi Konsultasi Telemedicine',
        'created_at': DateTime.now().subtract(const Duration(minutes: 35)).toIso8601String(),
        'status': 'Lunas',
        'method': 'BCA Virtual Account',
        'complaint': 'Pembayaran terkonfirmasi otomatis oleh payment gateway',
        'pet_name': 'Milo',
        'pet_species': 'Kucing',
        'pet_breed': 'Persia',
        'owner_name': 'Adel Pemilik',
        'owner_phone': '081234567890',
        'doctor_name': 'Drh. Budi Santoso',
        'doctor_specialist': 'Hewan Besar & Umum',
        'amount': 100000,
      });
    }

    // Urutkan berdasarkan created_at DESC
    results.sort((a, b) {
      final aDate = a['created_at']?.toString() ?? '';
      final bDate = b['created_at']?.toString() ?? '';
      return bDate.compareTo(aDate);
    });

    return results.take(limit).toList();
  }
  Future<List<Map<String, Object?>>> getAllConsultations({DateTime? startDate, DateTime? endDate}) async {
    await autoUpdateExpiredConsultationStatuses();
    final db = await database;
    String query = '''SELECT c.*, p.name pet_name, owner.name owner_name, doctor.name doctor_name, d.consultation_fee FROM consultations c JOIN pets p ON p.id=c.pet_id JOIN users owner ON owner.id=p.owner_id JOIN doctors d ON d.id=c.doctor_id JOIN users doctor ON doctor.id=d.user_id''';

    if (startDate != null && endDate != null) {
      final startStr = '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
      final endStr = '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';
      query += " WHERE date(c.created_at) >= '$startStr' AND date(c.created_at) <= '$endStr'";
    }
    query += " ORDER BY c.id DESC";

    return await db.rawQuery(query);
  }
  // v5 Methods
  Future<int> saveConsultationResult(
      int consultationId, Map<String, dynamic> data) async {
    final db = await database;
    final existingResults = await db.query('consultation_results',
        where: 'consultation_id = ?', whereArgs: [consultationId], limit: 1);
    int id;
    if (existingResults.isNotEmpty) {
      await db.update(
        'consultation_results',
        {
          'observation': data['observation'] ?? '',
          'diagnosis': data['diagnosis'] ?? '',
          'advice': data['advice'] ?? '',
          'forbidden': data['forbidden'] ?? '',
          'warning_signs': data['warning_signs'] ?? '',
          'follow_up': data['follow_up'] ?? '',
          'control_decision': data['control_decision'] ?? '',
        },
        where: 'consultation_id = ?',
        whereArgs: [consultationId],
      );
      id = existingResults.first['id'] as int;
    } else {
      id = await db.insert('consultation_results', {
        'consultation_id': consultationId,
        'observation': data['observation'] ?? '',
        'diagnosis': data['diagnosis'] ?? '',
        'advice': data['advice'] ?? '',
        'forbidden': data['forbidden'] ?? '',
        'warning_signs': data['warning_signs'] ?? '',
        'follow_up': data['follow_up'] ?? '',
        'control_decision': data['control_decision'] ?? '',
      });
    }

    final consRows = await db.query('consultations', where: 'id = ?', whereArgs: [consultationId], limit: 1);
    if (consRows.isNotEmpty) {
      final cons = consRows.first;
      final existingMr = await db.query('medical_records',
          where: 'consultation_id = ?', whereArgs: [consultationId], limit: 1);
      if (existingMr.isNotEmpty) {
        await db.update(
          'medical_records',
          {
            'diagnosis': data['diagnosis'] ?? '',
            'treatment': data['advice'] ?? '',
            'notes': data['observation'] ?? '',
          },
          where: 'consultation_id = ?',
          whereArgs: [consultationId],
        );
      } else {
        await db.insert('medical_records', {
          'pet_id': cons['pet_id'],
          'doctor_id': cons['doctor_id'],
          'consultation_id': consultationId,
          'diagnosis': data['diagnosis'] ?? '',
          'treatment': data['advice'] ?? '',
          'medicine': '',
          'notes': data['observation'] ?? '',
          'date': cons['date'] ?? DateTime.now().toIso8601String(),
          'temperature': data['temperature'] ?? 0.0,
          'heart_rate': data['heart_rate'] ?? 0,
          'respiratory_rate': data['respiratory_rate'] ?? 0,
          'weight_at_visit': data['weight_at_visit'] ?? 0.0,
        });
      }
    }

    return id;
  }

  Future<Map<String, Object?>?> getConsultationResult(
      int consultationId) async {
    final rows = await (await database).query('consultation_results',
        where: 'consultation_id = ?', whereArgs: [consultationId], limit: 1);
    return rows.isNotEmpty ? rows.first : null;
  }

  Future<int> savePrescription(int consultationId, String notes,
      List<Map<String, dynamic>> items) async {
    final db = await database;
    final existingPres = await db.query('prescriptions',
        where: 'consultation_id = ?', whereArgs: [consultationId], limit: 1);
    int pid;
    if (existingPres.isNotEmpty) {
      pid = existingPres.first['id'] as int;
      await db.update(
        'prescriptions',
        {
          'notes': notes,
        },
        where: 'id = ?',
        whereArgs: [pid],
      );
      await db.delete('prescription_items',
          where: 'prescription_id = ?', whereArgs: [pid]);
    } else {
      pid = await db.insert('prescriptions', {
        'consultation_id': consultationId,
        'notes': notes,
        'created_at': DateTime.now().toIso8601String(),
      });
    }

    for (var item in items) {
      await db.insert('prescription_items', {
        'prescription_id': pid,
        'medicine_name': item['medicine_name'] ?? '',
        'form': item['form'] ?? '',
        'dose': item['dose'] ?? '',
        'frequency': item['frequency'] ?? '',
        'duration': item['duration'] ?? '',
        'method': item['method'] ?? '',
        'qty': item['qty'] ?? '',
      });
    }
    
    final medicineStr = items.map((i) => "${i['medicine_name']} (${i['dose']} - ${i['qty']})").join(', ');
    await db.update('medical_records', {'medicine': medicineStr}, where: 'consultation_id = ?', whereArgs: [consultationId]);
    
    return pid;
  }

  Future<Map<String, dynamic>?> getPrescription(int consultationId) async {
    final db = await database;
    final pRows = await db.query('prescriptions',
        where: 'consultation_id = ?', whereArgs: [consultationId], limit: 1);
    if (pRows.isEmpty) return null;
    final p = pRows.first;
    final iRows = await db.query('prescription_items',
        where: 'prescription_id = ?', whereArgs: [p['id']]);
    return {...p, 'items': iRows};
  }

  Future<List<Map<String, dynamic>>> getPrescriptionsByOwnerId(int ownerId) async {
    final db = await database;
    final query = '''
      SELECT 
        p.id as prescription_id,
        p.notes,
        p.created_at as prescription_date,
        c.id as consultation_id,
        c.complaint,
        COALESCE(u_doc.name, u_direct.name, 'Dokter Hewan') as doctor_name,
        pet.name as pet_name
      FROM prescriptions p
      JOIN consultations c ON p.consultation_id = c.id
      LEFT JOIN doctors d ON c.doctor_id = d.id
      LEFT JOIN users u_doc ON d.user_id = u_doc.id
      LEFT JOIN users u_direct ON c.doctor_id = u_direct.id AND u_direct.role = 'doctor'
      JOIN pets pet ON c.pet_id = pet.id
      WHERE pet.owner_id = ?
      ORDER BY p.created_at DESC
    ''';
    
    final pRows = await db.rawQuery(query, [ownerId]);
    
    List<Map<String, dynamic>> results = [];
    for (var pRow in pRows) {
      final items = await db.query('prescription_items', 
        where: 'prescription_id = ?', 
        whereArgs: [pRow['prescription_id']]
      );
      
      results.add({
        ...pRow,
        'items': items,
      });
    }
    
    return results;
  }


  Future<int> createMedicineOrder(int consultationId, String address,
      double medPrice, double delFee) async {
    return (await database).insert('medicine_orders', {
      'consultation_id': consultationId,
      'delivery_address': address,
      'medicine_price': medPrice,
      'delivery_fee': delFee,
      'total_price': medPrice + delFee,
      'status': 'waiting_payment',
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> updateMedicineOrderStatus(int orderId, String status) async {
    await (await database).update('medicine_orders', {'status': status},
        where: 'id = ?', whereArgs: [orderId]);
  }

  Future<Map<String, Object?>?> getMedicineOrder(int consultationId) async {
    final rows = await (await database).query('medicine_orders',
        where: 'consultation_id = ?', whereArgs: [consultationId], limit: 1);
    return rows.isNotEmpty ? rows.first : null;
  }

  Future<int> addMonitoringLog(
      int consultationId, Map<String, dynamic> data) async {
    return (await database).insert('monitoring_logs', {
      'consultation_id': consultationId,
      'date': DateTime.now().toIso8601String(),
      'appetite': data['appetite'] ?? '',
      'activity': data['activity'] ?? '',
      'condition': data['condition'] ?? '',
      'symptoms': data['symptoms'] ?? '',
      'medicine_effects': data['medicine_effects'] ?? '',
      'photo': data['photo'] ?? '',
    });
  }

  Future<List<Map<String, Object?>>> getMonitoringLogs(
      int consultationId) async {
    return (await database).query('monitoring_logs',
        where: 'consultation_id = ?',
        whereArgs: [consultationId],
        orderBy: 'id DESC');
  }

  // ==== Phase 17: Ratings & Reviews ====

  Future<int> submitReview(
      int consultationId, Map<String, dynamic> data) async {
    return (await database).insert('reviews', {
      'consultation_id': consultationId,
      'rating_doctor': data['rating_doctor'] ?? 0.0,
      'rating_info': data['rating_info'] ?? 0.0,
      'rating_app': data['rating_app'] ?? 0.0,
      'rating_quality': data['rating_quality'] ?? 0.0,
      'review_text': data['review_text'] ?? '',
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<Map<String, Object?>?> getReview(int consultationId) async {
    final rows = await (await database).query('reviews',
        where: 'consultation_id = ?', whereArgs: [consultationId]);
    return rows.isNotEmpty ? rows.first : null;
  }

  // ==== Phase 18: Help Center ====

  Future<int> submitHelpTicket(
      int userId, String category, String description) async {
    final id = await (await database).insert('help_tickets', {
      'user_id': userId,
      'category': category,
      'description': description,
      'status': 'open',
      'created_at': DateTime.now().toIso8601String(),
    });
    await logUserActivity(
      userId: userId,
      category: 'profil',
      actionType: 'create',
      title: 'Membuat Tiket Bantuan & Pengaduan',
      description: 'Mengirim laporan bantuan kategori "$category".',
      changes: [
        {'field': 'Kategori', 'old': '-', 'new': category},
        {'field': 'Deskripsi', 'old': '-', 'new': description},
      ],
    );
    return id;
  }

  Future<List<Map<String, Object?>>> getHelpTickets(int userId) async {
    return (await database).query('help_tickets',
        where: 'user_id = ?', whereArgs: [userId], orderBy: 'id DESC');
  }

  Future<List<Map<String, Object?>>> getAllHelpTickets() async {
    final db = await database;
    return db.rawQuery('''
      SELECT t.*, u.name as user_name 
      FROM help_tickets t 
      JOIN users u ON t.user_id = u.id 
      ORDER BY t.id DESC
    ''');
  }

  Future<void> replyHelpTicket(int ticketId, String reply) async {
    await (await database).update(
        'help_tickets',
        {
          'admin_reply': reply,
          'status': 'closed',
        },
        where: 'id = ?',
        whereArgs: [ticketId]);
  }

  Future<void> updateUserProfile(
    int id,
    String name,
    String phone,
    String photo, {
    String bankName = '',
    String bankAccount = '',
    String bankAccountName = '',
  }) async {
    final db = await database;
    Map<String, Object?>? oldUser;
    try {
      final rows = await db.query('users', where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isNotEmpty) oldUser = rows.first;
    } catch (_) {}

    await db.update(
        'users',
        {
          'name': name,
          'phone': phone,
          'photo': photo,
          'bank_name': bankName,
          'bank_account': bankAccount,
          'bank_account_name': bankAccountName,
        },
        where: 'id = ?',
        whereArgs: [id]);

    if (oldUser != null) {
      final changes = <Map<String, String>>[];
      final oldName = (oldUser['name']?.toString() ?? '').trim();
      final oldPhone = (oldUser['phone']?.toString() ?? '').trim();
      final oldPhoto = (oldUser['photo']?.toString() ?? '').trim();
      final oldBankName = (oldUser['bank_name']?.toString() ?? '').trim();
      final oldBankAccount = (oldUser['bank_account']?.toString() ?? '').trim();
      final oldBankAccountName = (oldUser['bank_account_name']?.toString() ?? '').trim();

      if (oldName != name.trim()) {
        changes.add({
          'field': 'Nama Lengkap',
          'old': oldName.isEmpty ? '-' : oldName,
          'new': name.trim().isEmpty ? '-' : name.trim(),
        });
      }
      if (oldPhone != phone.trim()) {
        changes.add({
          'field': 'Nomor Telepon',
          'old': oldPhone.isEmpty ? '-' : oldPhone,
          'new': phone.trim().isEmpty ? '-' : phone.trim(),
        });
      }
      if (oldPhoto != photo.trim()) {
        changes.add({
          'field': 'Foto Profil',
          'old': oldPhoto.isEmpty ? 'Tidak ada foto' : 'Foto sebelumnya',
          'new': photo.trim().isEmpty ? 'Foto dihapus' : 'Foto baru diperbarui',
        });
      }
      if (oldBankName != bankName.trim() || oldBankAccount != bankAccount.trim()) {
        changes.add({
          'field': 'Rekening Bank Refund',
          'old': oldBankAccount.isEmpty ? '-' : '$oldBankName $oldBankAccount',
          'new': bankAccount.trim().isEmpty ? '-' : '$bankName $bankAccount',
        });
      }
      if (oldBankAccountName != bankAccountName.trim()) {
        changes.add({
          'field': 'Nama Pemilik Rekening',
          'old': oldBankAccountName.isEmpty ? '-' : oldBankAccountName,
          'new': bankAccountName.trim().isEmpty ? '-' : bankAccountName.trim(),
        });
      }

      await logUserActivity(
        userId: id,
        category: 'profil',
        actionType: 'update',
        title: 'Memperbarui Data Profil Pemilik',
        description: changes.isNotEmpty
            ? 'Mengubah ${changes.map((c) => c['field']).join(', ')} pada profil akun.'
            : 'Menyimpan pembaruan pada profil akun.',
        changes: changes,
      );
    }
  }

  Future<void> updateUserBankAccount(
    int id, {
    required String bankName,
    required String bankAccount,
    required String bankAccountName,
  }) async {
    final db = await database;
    await db.update(
      'users',
      {
        'bank_name': bankName,
        'bank_account': bankAccount,
        'bank_account_name': bankAccountName,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    await logUserActivity(
      userId: id,
      category: 'profil',
      actionType: 'update',
      title: 'Memperbarui Rekening Bank Refund',
      description: 'Menyimpan rekening bank untuk keperluan pengembalian dana (refund).',
      changes: [
        {
          'field': 'Rekening Refund',
          'old': '-',
          'new': '$bankName $bankAccount a.n. $bankAccountName',
        }
      ],
    );
  }

  Future<void> logUserActivity({
    required int userId,
    required String category,
    required String actionType,
    required String title,
    required String description,
    List<Map<String, String>> changes = const [],
    String? createdAt,
  }) async {
    try {
      final db = await database;
      await db.insert('user_activity_logs', {
        'user_id': userId,
        'category': category,
        'action_type': actionType,
        'title': title,
        'description': description,
        'changes_json': jsonEncode(changes),
        'created_at': createdAt ?? DateTime.now().toIso8601String(),
      });
    } catch (e) {
      print('Error logging user activity: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getPetActivityLogs({
    required int petId,
    String? petName,
    int? ownerId,
  }) async {
    final db = await database;
    int targetOwnerId = ownerId ?? 0;
    String targetPetName = petName ?? '';

    if (targetOwnerId == 0 || targetPetName.isEmpty) {
      final petRows = await db.query('pets', where: 'id = ?', whereArgs: [petId], limit: 1);
      if (petRows.isNotEmpty) {
        targetOwnerId = (petRows.first['owner_id'] as int?) ?? targetOwnerId;
        if (targetPetName.isEmpty) {
          targetPetName = petRows.first['name']?.toString() ?? '';
        }
      }
    }

    if (targetOwnerId == 0) return [];

    final rows = await db.query(
      'user_activity_logs',
      where: 'user_id = ? AND category = ?',
      whereArgs: [targetOwnerId, 'hewan'],
      orderBy: 'id DESC',
    );

    final List<Map<String, dynamic>> logs = [];
    for (final r in rows) {
      final title = r['title']?.toString() ?? '';
      final description = r['description']?.toString() ?? '';

      if (targetPetName.isNotEmpty &&
          !title.toLowerCase().contains(targetPetName.toLowerCase()) &&
          !description.toLowerCase().contains(targetPetName.toLowerCase())) {
        continue;
      }

      List<Map<String, String>> parsedChanges = [];
      try {
        final rawJson = r['changes_json']?.toString() ?? '[]';
        final decoded = jsonDecode(rawJson);
        if (decoded is List) {
          parsedChanges = decoded
              .whereType<Map>()
              .map((m) {
                var field = m['field']?.toString() ?? '-';
                var oldVal = m['old']?.toString() ?? '-';
                var newVal = m['new']?.toString() ?? '-';
                if (field == 'Jenis Kelamin') {
                  if (oldVal.toLowerCase() == 'jantan') oldVal = 'Ganteng';
                  if (oldVal.toLowerCase() == 'betina') oldVal = 'Cantik';
                  if (newVal.toLowerCase() == 'jantan') newVal = 'Ganteng';
                  if (newVal.toLowerCase() == 'betina') newVal = 'Cantik';
                }
                return {
                  'field': field,
                  'old': oldVal,
                  'new': newVal,
                };
              })
              .where((m) => !(m['field'] == 'Jenis Kelamin' && m['old'] == m['new']))
              .toList();
        }
      } catch (_) {}

      logs.add({
        ...r,
        'changes': parsedChanges,
      });
    }

    return logs;
  }

  Future<List<Map<String, dynamic>>> getUserActivityLogs(int userId) async {
    final db = await database;
    final List<Map<String, dynamic>> logs = [];

    // 1. Ambil log perubahan dari tabel user_activity_logs
    try {
      final rows = await db.query(
        'user_activity_logs',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'id DESC',
      );
      for (final r in rows) {
        List<Map<String, String>> parsedChanges = [];
        try {
          final rawJson = r['changes_json']?.toString() ?? '[]';
          final decoded = jsonDecode(rawJson);
          if (decoded is List) {
            parsedChanges = decoded
                .whereType<Map>()
                .map((m) {
                  var field = m['field']?.toString() ?? '-';
                  field = field
                      .replaceAll('Nama Hewan', 'Nama Anabul')
                      .replaceAll('Foto Profil Hewan', 'Foto Profil Anabul')
                      .replaceAll('Hewan', 'Anabul')
                      .replaceAll('hewan', 'anabul');
                  var oldVal = m['old']?.toString() ?? '-';
                  var newVal = m['new']?.toString() ?? '-';
                  if (field == 'Jenis Kelamin') {
                    if (oldVal.toLowerCase() == 'jantan') oldVal = 'Ganteng';
                    if (oldVal.toLowerCase() == 'betina') oldVal = 'Cantik';
                    if (newVal.toLowerCase() == 'jantan') newVal = 'Ganteng';
                    if (newVal.toLowerCase() == 'betina') newVal = 'Cantik';
                  }
                  return {
                    'field': field,
                    'old': oldVal,
                    'new': newVal,
                  };
                })
                .where((m) => !(m['field'] == 'Jenis Kelamin' && m['old'] == m['new']))
                .toList();
          }
        } catch (_) {}

        var desc = r['description']?.toString() ?? '';
        desc = desc
            .replaceAll('daftar hewan', 'daftar anabul')
            .replaceAll('profil hewan', 'profil anabul')
            .replaceAll('hewan peliharaan', 'anabul peliharaan')
            .replaceAll('hewan kesayangan', 'anabul kesayangan')
            .replaceAll('Hewan', 'Anabul')
            .replaceAll('hewan', 'anabul');

        final actType = r['action_type']?.toString() ?? 'update';
        var titleStr = r['title']?.toString() ?? 'Perubahan Data';
        titleStr = titleStr
            .replaceAll('Data Hewan', 'Data Anabul')
            .replaceAll('Hewan Baru', 'Anabul Baru')
            .replaceAll('Hewan', 'Anabul')
            .replaceAll('hewan', 'anabul');

        if (actType == 'update' && parsedChanges.isNotEmpty) {
          final pName = titleStr.contains(':') ? titleStr.split(':').last.trim() : 'anabul';
          desc = 'Mengubah ${parsedChanges.map((c) => c['field']).join(', ')} pada profil $pName.';
        }

        logs.add({
          'id': r['id'],
          'category': r['category']?.toString() ?? 'umum',
          'action_type': actType,
          'title': titleStr,
          'description': desc,
          'changes': parsedChanges,
          'created_at': r['created_at']?.toString() ?? '',
        });
      }
    } catch (_) {}

    // 2. Jika belum ada riwayat awal, sertakan riwayat pembuatan akun & data awal yang sudah dimiliki pengguna
    try {
      final hasInitialPetsLog = logs.any((l) => l['category'] == 'hewan' && l['action_type'] == 'create');
      if (!hasInitialPetsLog) {
        final pets = await db.query('pets', where: 'owner_id = ?', whereArgs: [userId], orderBy: 'id DESC');
        for (final p in pets) {
          final petName = p['name']?.toString() ?? 'Anabul';
          final species = p['species']?.toString() ?? '-';
          final breed = p['breed']?.toString() ?? '-';
          logs.add({
            'id': 'pet_${p['id']}',
            'category': 'hewan',
            'action_type': 'create',
            'title': 'Menambahkan Data Anabul: $petName',
            'description': 'Data anabul peliharaan $petName ($species • $breed) terdaftar pada akun.',
            'changes': [
              {'field': 'Nama Anabul', 'old': '-', 'new': petName},
              {'field': 'Spesies & Ras', 'old': '-', 'new': '$species • $breed'},
              {'field': 'Jenis Kelamin', 'old': '-', 'new': '${p['gender'] ?? '-'}'},
              {'field': 'Berat Badan', 'old': '-', 'new': '${p['weight'] ?? 0} kg'},
              {'field': 'Status Steril', 'old': '-', 'new': '${p['status_steril'] ?? 'Belum Steril'}'},
            ],
            'created_at': '',
          });

          // Vaksinasi hewan
          final vacs = await db.query('vaccinations', where: 'pet_id = ?', whereArgs: [p['id']], orderBy: 'id DESC');
          for (final v in vacs) {
            logs.add({
              'id': 'vac_${v['id']}',
              'category': 'kesehatan',
              'action_type': 'create',
              'title': 'Menambah Riwayat Vaksinasi ($petName)',
              'description': 'Catatan vaksin "${v['name']}" tanggal ${v['date']}.',
              'changes': [
                {'field': 'Nama Anabul', 'old': '-', 'new': petName},
                {'field': 'Nama Vaksin', 'old': '-', 'new': '${v['name']}'},
                {'field': 'Tanggal Vaksin', 'old': '-', 'new': '${v['date']}'},
                {'field': 'Status', 'old': '-', 'new': '${v['status'] ?? 'Aktif'}'},
              ],
              'created_at': '',
            });
          }

          // Penyakit hewan
          final dis = await db.query('diseases', where: 'pet_id = ?', whereArgs: [p['id']], orderBy: 'id DESC');
          for (final d in dis) {
            logs.add({
              'id': 'dis_${d['id']}',
              'category': 'kesehatan',
              'action_type': 'create',
              'title': 'Menambah Riwayat Penyakit ($petName)',
              'description': 'Catatan riwayat penyakit "${d['name']}" tanggal ${d['date']}.',
              'changes': [
                {'field': 'Nama Anabul', 'old': '-', 'new': petName},
                {'field': 'Nama Penyakit', 'old': '-', 'new': '${d['name']}'},
                {'field': 'Tanggal', 'old': '-', 'new': '${d['date']}'},
                {'field': 'Status', 'old': '-', 'new': '${d['status'] ?? 'Sembuh'}'},
              ],
              'created_at': '',
            });
          }
        }
      }

      // Riwayat pembuatan profil pengguna
      final userRows = await db.query('users', where: 'id = ?', whereArgs: [userId], limit: 1);
      if (userRows.isNotEmpty) {
        final u = userRows.first;
        logs.add({
          'id': 'user_${u['id']}',
          'category': 'profil',
          'action_type': 'create',
          'title': 'Pendaftaran & Pembuatan Akun',
          'description': 'Akun berhasil dibuat dengan nama "${u['name']}" (${u['email']}).',
          'changes': [
            {'field': 'Nama Lengkap', 'old': '-', 'new': '${u['name']}'},
            {'field': 'Email', 'old': '-', 'new': '${u['email']}'},
            {'field': 'Nomor Telepon', 'old': '-', 'new': '${u['phone'] ?? '-'}'},
          ],
          'created_at': u['created_at']?.toString() ?? '',
        });
      }
    } catch (_) {}

    return logs;
  }
}
