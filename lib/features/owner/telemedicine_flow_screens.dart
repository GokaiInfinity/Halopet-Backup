import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import '../../app/theme.dart';
import 'package:provider/provider.dart';
import '../../app/routes.dart';
import '../../providers/auth_provider.dart';
import '../../providers/consultation_provider.dart';
import '../../database/database_helper.dart';
import 'screens/chat_screen.dart' as chat_screen;
import 'screens/owner_prescription_detail_screen.dart';
import '../../utils/pdf_invoice_generator.dart' as pdf_gen;
import '../../services/agora_token_helper.dart';
import '../../services/midtrans_service.dart';

// ==== MOCKUP 31: RUANG KONSULTASI CHAT ====
class ConsultationRoomScreen extends StatefulWidget {
  final Map<String, dynamic> args; // Expects doctor name, specialty, etc.
  const ConsultationRoomScreen({super.key, required this.args});

  @override
  State<ConsultationRoomScreen> createState() => _ConsultationRoomScreenState();
}

class _ConsultationRoomScreenState extends State<ConsultationRoomScreen> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Map<String, Uint8List> _decodedImageCache = {};
  List<Map<String, dynamic>> _messages = [];
  Timer? _timer;
  int _tickCount = 0;
  bool _isFinished = false;
  bool _isRefunded = false;
  bool _isOtherPartyInChat = false;
  int _userId = 1;
  Map<String, dynamic>? _consData;

  DateTime? get _endDateTime {
    if (_consData != null) {
      final dt = DatabaseHelper.getConsultationEndDateTime(_consData!);
      if (dt != null) return dt;
    }
    return DatabaseHelper.getConsultationEndDateTime(widget.args);
  }

  String get _scheduleTime {
    return (_consData?['schedule_time'] ?? widget.args['schedule_time'])?.toString().trim() ?? '';
  }

  String get _deadlineFormatted {
    final endDt = _endDateTime;
    if (endDt != null) {
      return '${endDt.hour.toString().padLeft(2, '0')}:${endDt.minute.toString().padLeft(2, '0')} WIB';
    }
    final st = _scheduleTime;
    if (st.contains('-')) {
      final end = st.split('-').last.trim();
      return end.contains('WIB') ? end : '$end WIB';
    }
    return st.isNotEmpty ? st : '-';
  }

  String get _remainingTimeString {
    if (_isFinished) return 'Sesi Selesai';
    final endDt = _endDateTime;
    if (endDt == null) {
      final sTime = _scheduleTime;
      return sTime.isNotEmpty ? 'Batas: $sTime' : 'Aktif';
    }
    final diff = endDt.difference(DateTime.now());
    if (diff.isNegative) return 'Waktu Habis';
    final m = diff.inMinutes;
    final s = (diff.inSeconds % 60).toString().padLeft(2, '0');
    if (m >= 60) {
      final h = m ~/ 60;
      final remM = (m % 60).toString().padLeft(2, '0');
      return '$h:$remM:$s';
    }
    return '${m.toString().padLeft(2, '0')}:$s';
  }

  int get consultationId {
    final raw = widget.args['consultation_id'] ?? widget.args['id'] ?? 1;
    return int.tryParse(raw.toString()) ?? 1;
  }

  Map<String, dynamic> get _medicalHistoryArgs {
    final copy = Map<String, dynamic>.from(widget.args);
    copy['consultation_id'] = consultationId;
    return copy;
  }

  @override
  void initState() {
    super.initState();
    _userId = context.read<AuthProvider>().user?.id ?? 1;
    final initialStatus = widget.args['status']?.toString().toLowerCase() ?? '';
    final isSchedulePassed = DatabaseHelper.isPaidConsultationExpired(widget.args);
    _isRefunded = initialStatus == 'refunded';
    _isFinished = initialStatus == 'finished' ||
        initialStatus == 'completed' ||
        initialStatus == 'selesai' ||
        initialStatus == 'cancelled' ||
        initialStatus == 'batal' ||
        initialStatus == 'refunded' ||
        isSchedulePassed;
    DatabaseHelper.instance.updateChatPresence(consultationId, _userId, true);
    _loadMessages();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _tickCount++;
      if (mounted) setState(() {});
      if (_tickCount % 2 == 0) {
        _loadMessages();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    DatabaseHelper.instance.updateChatPresence(consultationId, _userId, false);
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMessages() async {
    final userId = _userId;
    await DatabaseHelper.instance.updateChatPresence(consultationId, userId, true);
    await DatabaseHelper.instance.markMessagesAsRead(consultationId, userId);
    final msgs = await DatabaseHelper.instance.getMessages(consultationId);

    // Cek status konsultasi
    final cons = await DatabaseHelper.instance.getConsultationById(consultationId);
    _consData = cons;
    final status = cons?['status']?.toString().toLowerCase() ??
        widget.args['status']?.toString().toLowerCase() ??
        '';
    final isSchedulePassed = (cons != null && DatabaseHelper.isPaidConsultationExpired(cons)) ||
        DatabaseHelper.isPaidConsultationExpired(widget.args);

    final doctorAnswered = await DatabaseHelper.instance.hasDoctorAnsweredConsultation(consultationId);
    final isRefunded = status == 'refunded' || (isSchedulePassed && !doctorAnswered);

    if (isSchedulePassed && status != 'refunded') {
      final targetStatus = doctorAnswered ? 'finished' : 'refunded';
      if (status != targetStatus) {
        await DatabaseHelper.instance.updateConsultationStatus(consultationId, targetStatus);
        if (!doctorAnswered) {
          final ownerId = (cons?['owner_id'] as num?)?.toInt() ?? (widget.args['owner_id'] as num?)?.toInt();
          if (ownerId != null) {
            final petName = cons?['pet_name'] ?? widget.args['pet_name'] ?? 'hewan peliharaan';
            final docName = cons?['doctor_name'] ?? widget.args['doctor_name'] ?? 'Dokter';
            final db = await DatabaseHelper.instance.database;
            final existingNotif = await db.query(
              'notifications',
              where: 'user_id = ? AND title = ? AND message LIKE ?',
              whereArgs: [ownerId, 'Pengembalian Dana 100% (Refund Otomatis)', '%#$consultationId%'],
            );
            if (existingNotif.isEmpty) {
              await DatabaseHelper.instance.createNotification(
                userId: ownerId,
                title: 'Pengembalian Dana 100% (Refund Otomatis)',
                message: 'Sesi konsultasi #$consultationId untuk $petName bersama $docName telah berakhir tanpa respons dokter. Dana Anda dikembalikan 100%.',
              );
            }
          }
        }
      }
    }

    final isFinished = isRefunded ||
        status == 'finished' ||
        status == 'completed' ||
        status == 'selesai' ||
        status == 'cancelled' ||
        status == 'batal' ||
        isSchedulePassed;

    // Cek apakah pihak lawan (dokter atau pasien) sedang berada di ruang chat
    final otherInChat = !isFinished &&
        await DatabaseHelper.instance.isOtherPartyInChat(consultationId, userId);

    if (mounted) {
      final wasAtBottom = _scrollController.hasClients &&
          _scrollController.position.pixels >=
              _scrollController.position.maxScrollExtent - 50;
      
      setState(() {
        _messages = msgs;
        _isFinished = isFinished;
        _isRefunded = isRefunded;
        _isOtherPartyInChat = otherInChat;
      });

      if (wasAtBottom) {
        Future.delayed(const Duration(milliseconds: 100), () {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              _scrollController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
        });
      }
    }
  }

  void _sendMessage() async {
    if (_msgController.text.trim().isEmpty) return;
    final text = _msgController.text.trim();
    _msgController.clear();
    
    final userId = context.read<AuthProvider>().user?.id ?? 1;
    await DatabaseHelper.instance.addMessage(consultationId, userId, text);
    await _loadMessages();

    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendImage(ImageSource source) async {
    try {
      if (source == ImageSource.camera &&
          !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        final status = await Permission.camera.request();
        if (!status.isGranted) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Izin kamera diperlukan untuk mengambil foto.'),
              ),
            );
          }
          return;
        }
      }
      final picker = ImagePicker();
      XFile? pickedFile;
      try {
        pickedFile = await picker.pickImage(source: source, imageQuality: 50);
      } catch (e) {
        // Pada platform Windows/Desktop, ImageSource.camera memerlukan cameraDelegate
        // Jika tidak didukung, fallback otomatis ke pemilihan galeri/file
        if (source == ImageSource.camera) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                    'Kamera tidak didukung langsung di Windows. Membuka pemilihan galeri/file...'),
                duration: Duration(seconds: 2),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          pickedFile = await picker.pickImage(
              source: ImageSource.gallery, imageQuality: 50);
        } else {
          rethrow;
        }
      }

      if (pickedFile != null) {
        final bytes = await pickedFile.readAsBytes();
        final base64String = base64Encode(bytes);

        final userId = context.read<AuthProvider>().user?.id ?? 1;
        await DatabaseHelper.instance
            .addMessage(consultationId, userId, '[IMAGE]:$base64String');
        await _loadMessages();

        Future.delayed(const Duration(milliseconds: 100), () {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              _scrollController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memilih gambar: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showQuestionnaire() async {
    final details = await DatabaseHelper.instance.getConsultationDetails(consultationId);
    final complaint = details['complaint'] as Map<String, dynamic>?;
    final screening = details['screening'] as Map<String, dynamic>?;

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            padding: const EdgeInsets.all(20),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.8,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                    const Text('Hasil Kuesioner', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
                    const SizedBox(height: 16),
                    if (complaint == null && screening == null)
                      const Text('Tidak ada data kuesioner.')
                    else ...[
                      if (complaint != null)
                        Builder(
                          builder: (context) {
                            final mainComplaintsStr = complaint['main_complaints']?.toString() ?? '';
                            Map<String, dynamic>? parsedComplaints;
                            if (mainComplaintsStr.trim().startsWith('{')) {
                              try {
                                parsedComplaints = jsonDecode(mainComplaintsStr);
                              } catch (_) {}
                            }
                            
                            Widget buildField(String label, dynamic value, {bool isBool = false}) {
                              if (value == null || value.toString().isEmpty || value.toString() == 'null' || value.toString() == '-') return const SizedBox.shrink();
                              String displayValue = value.toString();
                              if (isBool && value is int) {
                                if (value == 0) return const SizedBox.shrink();
                                displayValue = value == 1 ? 'Ya' : 'Tidak';
                              }
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(label, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                                    Text(displayValue),
                                  ],
                                ),
                              );
                            }

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                buildField('Layanan', complaint['service_type']),
                                if (parsedComplaints != null) ...[
                                  const Text('Gejala Utama', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                                  const SizedBox(height: 4),
                                  ...parsedComplaints.entries
                                      .where((e) =>
                                          (parsedComplaints?.containsKey('gejala_dialami') != true ||
                                              ![
                                                'mengalami_muntah',
                                                'mengalami_diare',
                                                'batuk_bersin_sesak',
                                                'suhu_panas',
                                                'terlihat_lemas',
                                                'masih_aktif',
                                                'perubahan_perilaku'
                                              ].contains(e.key)) &&
                                          (parsedComplaints?.containsKey('apa_masih') != true ||
                                              ![
                                                'masih_makan',
                                                'masih_minum',
                                                'water_intake'
                                              ].contains(e.key)))
                                      .map((e) {
                                    final keyStr = e.key == 'apa_masih'
                                        ? 'Apa Masih'
                                        : e.key.split('_').map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '').join(' ');
                                    final valStr = e.value is List
                                        ? (e.value as List).join(', ')
                                        : e.value is Map
                                            ? (e.value as Map).entries.map((sub) {
                                                final subKey = sub.key.toString().isNotEmpty
                                                    ? '${sub.key[0].toUpperCase()}${sub.key.toString().substring(1)}'
                                                    : sub.key.toString();
                                                final subVal = sub.value == true
                                                    ? 'Ya'
                                                    : (sub.value == false
                                                        ? 'Tidak'
                                                        : sub.value.toString());
                                                return '$subKey: $subVal';
                                              }).join(', ')
                                            : (e.value == true
                                                ? 'Ya'
                                                : e.value == false
                                                    ? 'Tidak'
                                                    : e.value.toString());
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 4.0),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Expanded(flex: 2, child: Text(keyStr, style: const TextStyle(color: Colors.grey))),
                                          Expanded(flex: 3, child: Text(valStr, style: const TextStyle(fontWeight: FontWeight.w500))),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                  const SizedBox(height: 8),
                                ] else 
                                  buildField('Gejala Utama', complaint['main_complaints']),
                                buildField('Durasi', complaint['duration']),
                                buildField('Nafsu Makan', complaint['appetite']),
                                buildField('Aktivitas', complaint['activity']),
                                buildField('Urin', complaint['urine']),
                                buildField('Feses', complaint['feces']),
                                buildField('Muntah', complaint['vomit'], isBool: true),
                                buildField('Pernapasan', complaint['respiratory']),
                                buildField('Kulit & Bulu', complaint['skin_coat']),
                                buildField('Obat-obatan', complaint['medication']),
                                const Divider(height: 24),
                              ],
                            );
                          }
                        ),
                      if (screening != null) ...[
                        const Text('Hasil Skrining Darurat', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                        const SizedBox(height: 8),
                        Text('Kategori: ${screening['result_category']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text('Kesulitan Bernapas: ${screening['difficulty_breathing'] == 1 ? 'Ya' : 'Tidak'}'),
                        Text('Kejang: ${screening['seizures'] == 1 ? 'Ya' : 'Tidak'}'),
                        Text('Tidak Sadar: ${screening['unconscious'] == 1 ? 'Ya' : 'Tidak'}'),
                        Text('Pendarahan Hebat: ${screening['heavy_bleeding'] == 1 ? 'Ya' : 'Tidak'}'),
                        Text('Trauma Parah: ${screening['severe_trauma'] == 1 ? 'Ya' : 'Tidak'}'),
                        Text('Tidak Bisa Berdiri: ${screening['cannot_stand'] == 1 ? 'Ya' : 'Tidak'}'),
                        Text('Keracunan: ${screening['poisoning'] == 1 ? 'Ya' : 'Tidak'}'),
                        Text('Tidak Bisa Kencing: ${screening['cannot_urinate'] == 1 ? 'Ya' : 'Tidak'}'),
                        Text('Muntah Terus-menerus: ${screening['continuous_vomiting'] == 1 ? 'Ya' : 'Tidak'}'),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          );
      },
    );
  }

  Future<void> _showElectronicPrescriptionDialog() async {
    final existing = await DatabaseHelper.instance.getPrescription(consultationId);
    if (!mounted) return;

    final formKey = GlobalKey<FormState>();
    final notesController = TextEditingController(
      text: existing?['notes']?.toString() ?? '',
    );
    final List<Map<String, TextEditingController>> medicines = [];

    void addEmptyMedicine() {
      medicines.add({
        'name': TextEditingController(),
        'form': TextEditingController(),
        'dose': TextEditingController(),
        'method': TextEditingController(),
        'duration': TextEditingController(),
        'qty': TextEditingController(),
      });
    }

    final existingItems = (existing?['items'] as List<dynamic>?) ?? [];
    if (existingItems.isNotEmpty) {
      for (final it in existingItems) {
        medicines.add({
          'name': TextEditingController(text: it['medicine_name']?.toString() ?? ''),
          'form': TextEditingController(text: it['form']?.toString() ?? ''),
          'dose': TextEditingController(text: it['dose']?.toString() ?? ''),
          'method': TextEditingController(text: it['method']?.toString() ?? ''),
          'duration': TextEditingController(text: it['duration']?.toString() ?? ''),
          'qty': TextEditingController(text: it['qty']?.toString() ?? ''),
        });
      }
    } else {
      addEmptyMedicine();
    }

    Widget buildField(
      String label,
      TextEditingController controller, {
      int maxLines = 1,
      TextInputType? keyboardType,
      List<TextInputFormatter>? inputFormatters,
      String? Function(String?)? validator,
    }) {
      return TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        decoration: InputDecoration(
          labelText: label,
          alignLabelWithHint: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
        validator: validator,
      );
    }

    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Dialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
              insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: formKey,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Resep Elektronik',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F2646),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close, color: Color(0xFF7A93AA)),
                                onPressed: () => Navigator.pop(dialogCtx),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ...medicines.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final med = entry.value;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                border: Border.all(color: const Color(0xFFE0E5EC)),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Obat ${idx + 1}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0F2646),
                                        ),
                                      ),
                                      if (medicines.length > 1)
                                        IconButton(
                                          icon: const Icon(Icons.delete, color: Colors.red),
                                          onPressed: () {
                                            setDialogState(() {
                                              medicines.removeAt(idx);
                                            });
                                          },
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: buildField(
                                          'Nama Obat',
                                          med['name']!,
                                          validator: (v) {
                                            final val = v?.trim() ?? '';
                                            if (idx == 0 && val.isEmpty) {
                                              return 'Nama obat wajib diisi';
                                            }
                                            final hasDetails =
                                                med['dose']!.text.trim().isNotEmpty ||
                                                med['qty']!.text.trim().isNotEmpty;
                                            if (hasDetails && val.isEmpty) {
                                              return 'Nama obat wajib diisi';
                                            }
                                            return null;
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        flex: 2,
                                        child: buildField('Bentuk (cth: Tablet)', med['form']!),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        flex: 2,
                                        child: buildField(
                                          'Dosis (cth: 2x1)',
                                          med['dose']!,
                                          validator: (v) {
                                            final val = v?.trim() ?? '';
                                            final hasName = med['name']!.text.trim().isNotEmpty;
                                            if (hasName && val.isEmpty) {
                                              return 'Dosis wajib diisi';
                                            }
                                            return null;
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: buildField(
                                          'Jml',
                                          med['qty']!,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.digitsOnly,
                                          ],
                                          validator: (v) {
                                            final val = v?.trim() ?? '';
                                            final hasName = med['name']!.text.trim().isNotEmpty;
                                            if (hasName && val.isEmpty) {
                                              return 'Wajib diisi';
                                            }
                                            if (val.isNotEmpty) {
                                              final n = int.tryParse(val);
                                              if (n == null || n <= 0) {
                                                return 'Harus > 0';
                                              }
                                            }
                                            return null;
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: buildField(
                                          'Cara Pakai (cth: Sesudah makan)',
                                          med['method']!,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: buildField(
                                          'Durasi (cth: 3 hari)',
                                          med['duration']!,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          }),
                          Center(
                            child: TextButton.icon(
                              onPressed: () {
                                setDialogState(() {
                                  addEmptyMedicine();
                                });
                              },
                              icon: const Icon(Icons.add, color: Color(0xFF2196F3)),
                              label: const Text(
                                'Tambah Obat',
                                style: TextStyle(
                                  color: Color(0xFF2196F3),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          buildField(
                            'Catatan Resep (Opsional)',
                            notesController,
                            maxLines: 2,
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: isSaving
                                  ? null
                                  : () async {
                                      if (!formKey.currentState!.validate()) return;
                                      final List<Map<String, dynamic>> medItems = [];
                                      for (final med in medicines) {
                                        final name = med['name']!.text.trim();
                                        if (name.isNotEmpty) {
                                          medItems.add({
                                            'medicine_name': name,
                                            'form': med['form']?.text.trim() ?? '',
                                            'dose': med['dose']!.text.trim(),
                                            'method': med['method']?.text.trim() ?? '',
                                            'duration': med['duration']?.text.trim() ?? '',
                                            'qty': med['qty']!.text.trim(),
                                          });
                                        }
                                      }
                                      if (medItems.isEmpty) return;

                                      setDialogState(() => isSaving = true);
                                      try {
                                        final notes = notesController.text.trim();
                                        await DatabaseHelper.instance.savePrescription(
                                          consultationId,
                                          notes,
                                          medItems,
                                        );

                                        final petName = (_consData?['pet_name'] ??
                                                widget.args['pet_name'] ??
                                                widget.args['chat_title'] ??
                                                'Anabul')
                                            .toString();
                                        final doctorName = (_consData?['doctor_name'] ??
                                                widget.args['doctor_name'] ??
                                                context.read<AuthProvider>().user?.name ??
                                                'Dokter Hewan')
                                            .toString();
                                        final rxPayload = <String, dynamic>{
                                          'consultation_id': consultationId,
                                          'pet_name': petName,
                                          'doctor_name': doctorName,
                                          'prescription_date': DateTime.now().toIso8601String(),
                                          'notes': notes,
                                          'items': medItems,
                                        };

                                        final senderId =
                                            context.read<AuthProvider>().user?.id ?? _userId;
                                        await DatabaseHelper.instance.addMessage(
                                          consultationId,
                                          senderId,
                                          '[PRESCRIPTION]:${jsonEncode(rxPayload)}',
                                        );

                                        if (dialogCtx.mounted) {
                                          Navigator.pop(dialogCtx);
                                        }
                                        await _loadMessages();
                                        Future.delayed(const Duration(milliseconds: 100), () {
                                          if (_scrollController.hasClients) {
                                            _scrollController.animateTo(
                                              _scrollController.position.maxScrollExtent,
                                              duration: const Duration(milliseconds: 300),
                                              curve: Curves.easeOut,
                                            );
                                          }
                                        });
                                      } finally {
                                        if (dialogCtx.mounted) {
                                          setDialogState(() => isSaving = false);
                                        }
                                      }
                                    },
                              icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                              label: Text(
                                isSaving ? 'Mengirim...' : 'Simpan & Kirim Resep ke Chat',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2196F3),
                                minimumSize: const Size(double.infinity, 48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final chatTitle =
        (widget.args['chat_title'] ?? widget.args['doctor_name'] ?? 'Dokter')
            .toString();
    final chatSubtitle =
        (widget.args['chat_subtitle'] ?? widget.args['specialist'] ?? 'Kulit & Bulu')
            .toString();
    final role = context.read<AuthProvider>().user?.role;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 520;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        titleSpacing: 0,
        leadingWidth: isCompact ? 40 : 56,
        leading: IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F2646)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            CircleAvatar(
              radius: isCompact ? 15 : 18,
              backgroundColor: const Color(0xFFE6F4F8),
              child: Icon(Icons.person,
                  color: const Color(0xFF45A5C7), size: isCompact ? 18 : 20),
            ),
            SizedBox(width: isCompact ? 8 : 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    chatTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: const Color(0xFF0F2646),
                      fontSize: isCompact ? 13.5 : 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          chatSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Color(0xFF7A93AA), fontSize: 11),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: _isFinished
                              ? Colors.grey.shade200
                              : (_isOtherPartyInChat
                                  ? const Color(0xFFE8F5E9)
                                  : const Color(0xFFECEFF1)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _isFinished
                              ? 'Selesai'
                              : (_isOtherPartyInChat ? 'Online' : 'Offline'),
                          style: TextStyle(
                            color: _isFinished
                                ? Colors.grey.shade700
                                : (_isOtherPartyInChat
                                    ? const Color(0xFF4CAF50)
                                    : const Color(0xFF78909C)),
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (!isCompact) ...[
            if (role == 'doctor')
              IconButton(
                icon: const Icon(Icons.edit_note, color: Color(0xFF45A5C7)),
                tooltip: 'Buat Resep Elektronik',
                onPressed: _showElectronicPrescriptionDialog,
              ),
            IconButton(
              icon: const Icon(Icons.history, color: Color(0xFF45A5C7)),
              tooltip: 'Riwayat Medis',
              onPressed: () => Navigator.pushNamed(
                  context, AppRoutes.doctorMedicalHistory,
                  arguments: _medicalHistoryArgs),
            ),
            IconButton(
              icon: const Icon(Icons.assignment, color: Color(0xFF45A5C7)),
              tooltip: 'Kuesioner Pemilik',
              onPressed: _showQuestionnaire,
            ),
            if (!_isFinished)
              IconButton(
                icon: const Icon(Icons.videocam, color: Color(0xFF45A5C7)),
                onPressed: () => Navigator.pushNamed(
                    context, AppRoutes.videoCall,
                    arguments: widget.args),
              ),
            if (!_isFinished)
              if (role == 'doctor')
                TextButton(
                  onPressed: () {
                    Navigator.pushReplacementNamed(
                        context, AppRoutes.doctorConsultationResultForm,
                        arguments: widget.args);
                  },
                  child: const Text('Akhiri Sesi',
                      style: TextStyle(
                          color: Colors.red, fontWeight: FontWeight.bold)),
                )
              else
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Keluar Ruangan',
                      style: TextStyle(
                          color: Colors.red, fontWeight: FontWeight.bold)),
                ),
            const SizedBox(width: 8),
          ] else ...[
            if (!_isFinished)
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 34, minHeight: 36),
                tooltip: 'Video Call',
                icon: const Icon(Icons.videocam,
                    color: Color(0xFF45A5C7), size: 22),
                onPressed: () => Navigator.pushNamed(
                    context, AppRoutes.videoCall,
                    arguments: widget.args),
              ),
            PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 36),
              tooltip: 'Menu Konsultasi',
              icon: const Icon(Icons.more_vert,
                  color: Color(0xFF0F2646), size: 21),
              onSelected: (value) {
                switch (value) {
                  case 'resep':
                    _showElectronicPrescriptionDialog();
                    break;
                  case 'history':
                    Navigator.pushNamed(
                        context, AppRoutes.doctorMedicalHistory,
                        arguments: _medicalHistoryArgs);
                    break;
                  case 'questionnaire':
                    _showQuestionnaire();
                    break;
                }
              },
              itemBuilder: (context) => [
                if (role == 'doctor')
                  const PopupMenuItem(
                    value: 'resep',
                    child: Row(
                      children: [
                        Icon(Icons.edit_note, color: Color(0xFF45A5C7)),
                        SizedBox(width: 10),
                        Text('Buat Resep Elektronik'),
                      ],
                    ),
                  ),
                const PopupMenuItem(
                  value: 'history',
                  child: Row(
                    children: [
                      Icon(Icons.history, color: Color(0xFF45A5C7)),
                      SizedBox(width: 10),
                      Text('Riwayat Medis'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'questionnaire',
                  child: Row(
                    children: [
                      Icon(Icons.assignment, color: Color(0xFF45A5C7)),
                      SizedBox(width: 10),
                      Text('Kuesioner Pemilik'),
                    ],
                  ),
                ),
              ],
            ),
            if (!_isFinished)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () {
                    if (role == 'doctor') {
                      Navigator.pushReplacementNamed(
                          context, AppRoutes.doctorConsultationResultForm,
                          arguments: widget.args);
                    } else {
                      Navigator.pop(context);
                    }
                  },
                  child: Text(
                    role == 'doctor' ? 'Akhiri' : 'Keluar',
                    style: const TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
      body: Column(
        children: [
          _buildScheduleDeadlineBanner(),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length + ((!_isFinished && _isOtherPartyInChat && _messages.isNotEmpty && _messages.last['sender_id'] == (context.read<AuthProvider>().user?.id ?? _userId)) ? 1 : 0),
              itemBuilder: (context, index) {
                final myId = context.read<AuthProvider>().user?.id ?? _userId;
                final showWaiting = !_isFinished && _isOtherPartyInChat && _messages.isNotEmpty && _messages.last['sender_id'] == myId;
                if (showWaiting && index == _messages.length) {
                  return const chat_screen.WaitingIndicator();
                }
                final msg = _messages[index];
                final senderId = msg['sender_id'] as int;
                final isMe = senderId == myId;
                return _buildMessageBubble(msg, isMe);
              },
            ),
          ),
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildScheduleDeadlineBanner() {
    final scheduleTime = _scheduleTime;
    final deadlineFormatted = _deadlineFormatted;
    final endDt = _endDateTime;
    final now = DateTime.now();
    final isExpired = _isFinished || (endDt != null && now.isAfter(endDt));
    final remaining = _remainingTimeString;
    final isWarning = !isExpired && endDt != null && endDt.difference(now).inMinutes < 5;

    final isRefunded = _isRefunded;
    final bgColor = isRefunded
        ? const Color(0xFFF3E5F5)
        : (isExpired
            ? const Color(0xFFFEE2E2)
            : (isWarning ? const Color(0xFFFEF3C7) : const Color(0xFFEBF5FF)));
    final borderColor = isRefunded
        ? const Color(0xFFCE93D8)
        : (isExpired
            ? const Color(0xFFFCA5A5)
            : (isWarning ? const Color(0xFFFCD34D) : const Color(0xFFBFDBFE)));
    final textColor = isRefunded
        ? const Color(0xFF7B1FA2)
        : (isExpired
            ? const Color(0xFFB91C1C)
            : (isWarning ? const Color(0xFFB45309) : const Color(0xFF1D4ED8)));
    final icon = isRefunded
        ? Icons.monetization_on_outlined
        : (isExpired
            ? Icons.timer_off_outlined
            : (isWarning
                ? Icons.hourglass_bottom_rounded
                : Icons.access_time_filled_rounded));

    final badgeColor = isRefunded
        ? const Color(0xFF7B1FA2)
        : (isExpired
            ? const Color(0xFFDC2626)
            : (isWarning ? const Color(0xFFD97706) : const Color(0xFF2563EB)));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(bottom: BorderSide(color: borderColor, width: 1)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: textColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Batas Waktu: $deadlineFormatted',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: badgeColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        isRefunded ? 'Refund 100%' : (isExpired ? 'Waktu Habis' : 'Sisa: $remaining'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                if (isRefunded) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Dokter tidak menjawab hingga sesi selesai ($deadlineFormatted) - Uang kembali 100%',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ] else if (scheduleTime.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Jadwal Konsultasi: ${scheduleTime.contains('WIB') ? scheduleTime : '$scheduleTime WIB'}',
                    style: TextStyle(
                      fontSize: 11,
                      color: textColor.withOpacity(0.85),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrescriptionCardInChat(String rawPayload) {
    Map<String, dynamic> rxData = {};
    try {
      final decoded = jsonDecode(rawPayload);
      if (decoded is Map) {
        rxData = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}

    final items = (rxData['items'] as List<dynamic>?) ?? [];
    final notes = (rxData['notes']?.toString() ?? '').trim();
    final petName = (rxData['pet_name'] ??
            _consData?['pet_name'] ??
            widget.args['pet_name'] ??
            widget.args['chat_title'] ??
            '-')
        .toString();
    final doctorName = (rxData['doctor_name'] ??
            _consData?['doctor_name'] ??
            widget.args['doctor_name'] ??
            'Dokter Hewan')
        .toString();

    final fullPrescription = <String, dynamic>{
      'consultation_id': rxData['consultation_id'] ?? consultationId,
      'pet_name': petName,
      'doctor_name': doctorName,
      'prescription_date':
          rxData['prescription_date'] ?? DateTime.now().toIso8601String(),
      'notes': notes,
      'items': items,
    };

    return Container(
      constraints: const BoxConstraints(maxWidth: 320),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBBDEFB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF2196F3), Color(0xFF1976D2)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(11),
                topRight: Radius.circular(11),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.receipt_long, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Resep Elektronik Dokter',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${items.length} Obat',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...items.map((rawItem) {
                  final item = rawItem is Map
                      ? Map<String, dynamic>.from(rawItem)
                      : <String, dynamic>{};
                  final medName = (item['medicine_name'] ?? 'Obat').toString();
                  final form = (item['form'] ?? '').toString().trim();
                  final dose = (item['dose'] ?? '').toString().trim();
                  final qty = (item['qty'] ?? '').toString().trim();
                  final duration = (item['duration'] ?? '').toString().trim();
                  final method = (item['method'] ?? '').toString().trim();

                  final List<String> details = [];
                  if (dose.isNotEmpty) details.add('Dosis: $dose');
                  if (qty.isNotEmpty) details.add('Jml: $qty');
                  if (duration.isNotEmpty) details.add('Durasi: $duration');
                  if (method.isNotEmpty) details.add(method);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.medication,
                            color: Colors.green,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                form.isNotEmpty ? '$medName ($form)' : medName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: Color(0xFF0F2646),
                                ),
                              ),
                              if (details.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  details.join(' • '),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Text(
                      'Catatan: $notes',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OwnerPrescriptionDetailScreen(
                            prescription: fullPrescription,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.visibility_outlined, size: 16),
                    label: const Text(
                      'Lihat Detail Resep',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1976D2),
                      side: const BorderSide(color: Color(0xFF2196F3)),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> msg, bool isMe) {
    final text = msg['message'] as String;
    final isImage = text.startsWith('[IMAGE]:');
    final isPrescription = text.startsWith('[PRESCRIPTION]:');
    final content = isImage
        ? text.substring(8)
        : (isPrescription ? text.substring(15) : text);
    
    // Parse time
    final createdAt = msg['created_at'] as String;
    final time = "${DateTime.parse(createdAt).toLocal().hour.toString().padLeft(2, '0')}:${DateTime.parse(createdAt).toLocal().minute.toString().padLeft(2, '0')}";

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: isMe ? () {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Hapus Pesan?'),
              content: const Text('Pesan ini akan ditarik (unsend) secara permanen.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
                TextButton(
                  onPressed: () async {
                    Navigator.pop(context);
                    await DatabaseHelper.instance.deleteMessage(msg['id'] as int);
                    _loadMessages();
                  }, 
                  child: const Text('Tarik Pesan', style: TextStyle(color: Colors.red))
                ),
              ],
            ),
          );
        } : null,
        child: Container(
          margin: const EdgeInsets.only(bottom: 16),
          constraints:
              BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
          decoration: BoxDecoration(
            color: isMe ? const Color(0xFFE3F2FD) : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isMe ? 16 : 0),
              bottomRight: Radius.circular(isMe ? 0 : 16),
            ),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2)),
            ]),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isImage && !isPrescription)
              Text(content,
                  style: TextStyle(
                      color: isMe
                          ? const Color(0xFF0F2646)
                          : const Color(0xFF0F2646))),
            if (isPrescription)
              _buildPrescriptionCardInChat(content),
            if (isImage)
              content == 'mock_image'
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        height: 120,
                        width: 120,
                        color: const Color(0xFFE0E0E0),
                        child: const Icon(Icons.pets,
                            size: 40, color: Colors.grey),
                      ),
                    )
                  : Builder(builder: (context) {
                      final imageBytes = _decodedImageCache.putIfAbsent(
                        '${msg['id'] ?? content.hashCode}_${content.length}',
                        () => base64Decode(content),
                      );
                      final maxW = math.min(
                        MediaQuery.sizeOf(context).width * 0.68,
                        300.0,
                      );
                      return GestureDetector(
                        onTap: () => chat_screen.showChatImagePreviewDialog(
                          context,
                          imageBytes,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: maxW,
                            maxHeight: 340,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Stack(
                              alignment: Alignment.bottomRight,
                              children: [
                                Image.memory(
                                  imageBytes,
                                  fit: BoxFit.contain,
                                  gaplessPlayback: true,
                                ),
                                Container(
                                  margin: const EdgeInsets.all(6),
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.black45,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.zoom_in,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(time,
                    style:
                        const TextStyle(fontSize: 10, color: Color(0xFF7A93AA))),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.done_all, color: (msg['is_read'] as int? ?? 0) == 1 ? Colors.blue : Colors.grey, size: 12),
                ]
              ],
            )
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildMessageInput() {
    if (_isFinished) {
      if (_isRefunded) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          width: double.infinity,
          color: const Color(0xFFF3E5F5),
          child: Row(
            children: [
              const Icon(Icons.monetization_on_outlined, color: Color(0xFF7B1FA2), size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Uang Kembali 100% (Refund Otomatis)',
                      style: TextStyle(
                        color: Color(0xFF7B1FA2),
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Dokter tidak memulai konsultasi (tidak menjawab chat) hingga sesi selesai ($_deadlineFormatted). Dana Anda dikembalikan penuh.',
                      style: const TextStyle(
                        color: Color(0xFF4A148C),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }
      final isDoctor = context.read<AuthProvider>().user?.role == 'doctor';
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        width: double.infinity,
        color: const Color(0xFFF5F5F5),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Sesi konsultasi telah berakhir sesuai jadwal ($_deadlineFormatted).',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF7A93AA),
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            if (isDoctor) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppRoutes.doctorConsultationResultForm,
                    arguments: widget.args,
                  ),
                  icon: const Icon(Icons.edit_note, color: Colors.white, size: 20),
                  label: const Text(
                    'Tulis Hasil Konsultasi',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontSize: 13,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF45A5C7),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE0E5EC))),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F4F8),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 14),
                    Expanded(
                      child: TextField(
                        controller: _msgController,
                        minLines: 1,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          hintText: 'Ketik pesan...',
                          filled: false,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                    IconButton(
                      padding: const EdgeInsets.all(6),
                      constraints:
                          const BoxConstraints(minWidth: 36, minHeight: 36),
                      icon: const Icon(Icons.camera_alt,
                          color: Color(0xFF7A93AA), size: 22),
                      onPressed: () => _sendImage(ImageSource.camera),
                    ),
                    IconButton(
                      padding: const EdgeInsets.all(6),
                      constraints:
                          const BoxConstraints(minWidth: 36, minHeight: 36),
                      icon: const Icon(Icons.photo,
                          color: Color(0xFF7A93AA), size: 22),
                      onPressed: () => _sendImage(ImageSource.gallery),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: _sendMessage,
              child: const CircleAvatar(
                backgroundColor: Color(0xFF2196F3),
                radius: 22,
                child: Icon(Icons.send, color: Colors.white, size: 20),
              ),
            )
          ],
        ),
      ),
    );
  }
}

// ==== REAL-TIME VIDEO CALL VIA AGORA RTC ====
class VideoCallScreen extends StatefulWidget {
  final Map<String, dynamic> args;
  const VideoCallScreen({super.key, required this.args});

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  RtcEngine? _engine;
  int? _remoteUid;
  bool _localUserJoined = false;
  bool _localPreviewReady = false;
  bool _muted = false;
  bool _videoDisabled = false;
  bool _isAgoraConfigured = false;
  bool _isInitializing = true;
  bool _needsTokenUpdate = false;
  bool _retriedWithoutToken = false;
  String _statusMessage = 'Menghubungkan ke ruang video call...';
  Timer? _timer;
  int _secondsElapsed = 0;

  String _activeToken = '';
  String _activeChannel = '';
  String _activeCertificate = '';

  String get _appId => dotenv.env['AGORA_APP_ID']?.trim() ?? '';
  String get _envToken => dotenv.env['AGORA_TOKEN']?.trim() ?? '';
  String get _envCertificate => dotenv.env['AGORA_APP_CERTIFICATE']?.trim() ?? '';
  String get _defaultChannelName {
    final customChannel = dotenv.env['AGORA_CHANNEL']?.trim();
    if (customChannel != null && customChannel.isNotEmpty) {
      return customChannel;
    }
    final cId = widget.args['consultation_id'] ?? widget.args['id'] ?? 'default';
    return 'halopet_consultation_$cId';
  }

  String get _channelName =>
      _activeChannel.isNotEmpty ? _activeChannel : _defaultChannelName;

  @override
  void initState() {
    super.initState();
    _startTimer();
    _initVideoCall();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _secondsElapsed++;
        });
      }
    });
  }

  Future<void> _resolveAgoraCredentials() async {
    final remoteSettings = await DatabaseHelper.instance.getAgoraSettings();
    final dbCert = (remoteSettings['agora_certificate'] ?? '').trim();
    final dbToken = (remoteSettings['agora_token'] ?? '').trim();
    final dbChannel = (remoteSettings['agora_channel'] ?? '').trim();

    _activeCertificate = dbCert.isNotEmpty ? dbCert : _envCertificate;
    _activeChannel = dbChannel.isNotEmpty ? dbChannel : _defaultChannelName;

    // 1. Jika Primary Certificate (32 karakter) tersedia, buat token baru 24 jam otomatis
    if (_activeCertificate.length == 32 && _appId.length == 32) {
      _activeToken = AgoraTokenHelper.generateRtcToken006(
        appId: _appId,
        appCertificate: _activeCertificate,
        channelName: _activeChannel,
        uid: 0,
      );
      return;
    }

    // 2. Cek token dari Supabase DB terlebih dahulu
    if (dbToken.isNotEmpty && !AgoraTokenHelper.isToken007Expired(dbToken, appId: _appId)) {
      _activeToken = dbToken;
      final embeddedCh = AgoraTokenHelper.extractChannelFromToken007(dbToken, appId: _appId);
      if (embeddedCh != null && embeddedCh.isNotEmpty) {
        _activeChannel = embeddedCh;
      }
      return;
    }

    // 3. Cek token dari .env
    if (_envToken.isNotEmpty && !AgoraTokenHelper.isToken007Expired(_envToken, appId: _appId)) {
      _activeToken = _envToken;
      final embeddedCh = AgoraTokenHelper.extractChannelFromToken007(_envToken, appId: _appId);
      if (embeddedCh != null && embeddedCh.isNotEmpty) {
        _activeChannel = embeddedCh;
      }
      return;
    }

    // 4. Jika token .env sudah kedaluwarsa (>24 jam), coba tanpa token terlebih dahulu (Testing Mode)
    _activeToken = '';
    _retriedWithoutToken = true;
  }

  Future<void> _initVideoCall() async {
    if (_appId.isEmpty) {
      setState(() {
        _isAgoraConfigured = false;
        _isInitializing = false;
        _statusMessage = 'AGORA_APP_ID belum diatur di file .env';
      });
      return;
    }

    try {
      final statuses = await [Permission.microphone, Permission.camera].request();
      if (statuses[Permission.camera]?.isGranted != true ||
          statuses[Permission.microphone]?.isGranted != true) {
        if (mounted) {
          setState(() {
            _isInitializing = false;
            _statusMessage = 'Izin kamera dan mikrofon belum diberikan.';
          });
        }
        return;
      }

      await _resolveAgoraCredentials();

      if (_engine != null) {
        try {
          await _engine!.leaveChannel();
          await _engine!.release();
        } catch (_) {}
      }

      _engine = createAgoraRtcEngine();
      await _engine!.initialize(RtcEngineContext(
        appId: _appId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ));

      _engine!.registerEventHandler(
        RtcEngineEventHandler(
          onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
            if (mounted) {
              setState(() {
                _localUserJoined = true;
                _isAgoraConfigured = true;
                _isInitializing = false;
                _needsTokenUpdate = false;
                _statusMessage = 'Menunggu pihak lain bergabung...';
              });
            }
          },
          onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
            if (mounted) {
              setState(() {
                _remoteUid = remoteUid;
                _isInitializing = false;
                _needsTokenUpdate = false;
                _statusMessage = '';
              });
            }
          },
          onUserOffline: (RtcConnection connection, int remoteUid, UserOfflineReasonType reason) {
            if (mounted) {
              setState(() {
                _remoteUid = null;
                _statusMessage = 'Pihak lain telah meninggalkan panggilan.';
              });
            }
          },
          onTokenPrivilegeWillExpire: (RtcConnection connection, String token) {
            if (_activeCertificate.length == 32 && _appId.length == 32) {
              final fresh = AgoraTokenHelper.generateRtcToken006(
                appId: _appId,
                appCertificate: _activeCertificate,
                channelName: _channelName,
              );
              _engine?.renewToken(fresh);
            }
          },
          onConnectionStateChanged: (RtcConnection connection,
              ConnectionStateType state, ConnectionChangedReasonType reason) {
            if (!mounted) return;
            if (reason == ConnectionChangedReasonType.connectionChangedInvalidToken ||
                reason == ConnectionChangedReasonType.connectionChangedTokenExpired ||
                reason == ConnectionChangedReasonType.connectionChangedRejectedByServer) {
              _handleTokenFailure();
            } else if (state == ConnectionStateType.connectionStateFailed) {
              setState(() {
                _isInitializing = false;
                _needsTokenUpdate = true;
                _statusMessage =
                    'Koneksi Agora gagal ($reason). Ketuk tombol di bawah untuk memperbarui Token/Certificate Agora.';
              });
            }
          },
          onError: (ErrorCodeType err, String msg) {
            if (!mounted) return;
            if (err == ErrorCodeType.errTokenExpired ||
                err == ErrorCodeType.errInvalidToken) {
              _handleTokenFailure();
            } else {
              setState(() {
                _isInitializing = false;
                _statusMessage = 'Agora Error: $err';
              });
            }
          },
        ),
      );

      await _engine!.enableVideo();
      await _engine!.startPreview();

      if (mounted) {
        setState(() {
          _localPreviewReady = true;
          _isAgoraConfigured = true;
        });
      }

      await _engine!.joinChannel(
        token: _activeToken,
        channelId: _channelName,
        uid: 0,
        options: const ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          autoSubscribeAudio: true,
          autoSubscribeVideo: true,
        ),
      );

      // Guard timeout: jika dalam 6 detik onJoinChannelSuccess belum terpanggil
      // (misalnya karena token di .env kedaluwarsa), hentikan spinner dan tampilkan tombol pengaturan token.
      Future.delayed(const Duration(seconds: 6), () {
        if (mounted && _isInitializing && !_localUserJoined) {
          setState(() {
            _isInitializing = false;
            _needsTokenUpdate = true;
            _statusMessage =
                'Token sementara Agora di .env telah kedaluwarsa (>24 jam).\nKetuk tombol di bawah untuk memasukkan Primary Certificate atau Temp Token baru (otomatis tersinkron ke kedua HP).';
          });
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _statusMessage = 'Gagal inisialisasi video call: $e';
        });
      }
    }
  }

  Future<void> _handleTokenFailure() async {
    if (!_retriedWithoutToken) {
      _retriedWithoutToken = true;
      try {
        await _engine?.leaveChannel();
        await _engine?.joinChannel(
          token: '',
          channelId: _channelName,
          uid: 0,
          options: const ChannelMediaOptions(
            clientRoleType: ClientRoleType.clientRoleBroadcaster,
            autoSubscribeAudio: true,
            autoSubscribeVideo: true,
          ),
        );
        return;
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _isInitializing = false;
        _needsTokenUpdate = true;
        _statusMessage =
            'Token Agora kedaluwarsa (masa berlaku Temp Token 24 jam).\nKetuk tombol di bawah untuk memasukkan Primary Certificate atau Temp Token baru (otomatis tersinkron ke kedua HP).';
      });
    }
  }

  Future<void> _showAgoraConfigDialog() async {
    final certCtrl = TextEditingController(text: _activeCertificate);
    final tokenCtrl = TextEditingController(text: _activeToken);
    final channelCtrl = TextEditingController(text: _channelName);
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.videocam_rounded, color: Color(0xFF2196F3)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pengaturan Token Video Call (Agora)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: const Text(
                    'Pengaturan ini disimpan ke database Supabase sehingga otomatis berlaku untuk KEDUA handphone tanpa perlu install ulang APK.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF1E40AF), height: 1.35),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Opsi 1 (Rekomendasi Permanen): Primary Certificate',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Color(0xFF0F2646)),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Salin 32 karakter Primary Certificate dari console.agora.io agar aplikasi membuat token baru secara otomatis setiap panggilan (tidak pernah kedaluwarsa).',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: certCtrl,
                  decoration: InputDecoration(
                    hintText: 'Contoh: 7a8b9c0d1e2f3a4b5c6d7e8f9a0b1c2d',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 14),
                const Divider(),
                const SizedBox(height: 8),
                const Text(
                  'Opsi 2: Temp Token Agora (007...)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Color(0xFF0F2646)),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: tokenCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Tempel Temp Token (007eJxTY...)',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Nama Channel Agora',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Color(0xFF0F2646)),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: channelCtrl,
                  decoration: InputDecoration(
                    hintText: 'halopet',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(dialogCtx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      setDialogState(() => isSaving = true);
                      await DatabaseHelper.instance.saveAgoraSettings(
                        certificate: certCtrl.text.trim(),
                        token: tokenCtrl.text.trim(),
                        channel: channelCtrl.text.trim().isNotEmpty
                            ? channelCtrl.text.trim()
                            : 'halopet',
                      );
                      if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                      if (mounted) {
                        setState(() {
                          _isInitializing = true;
                          _needsTokenUpdate = false;
                          _localUserJoined = false;
                          _retriedWithoutToken = false;
                          _statusMessage = 'Menghubungkan ulang dengan konfigurasi baru...';
                        });
                        await _initVideoCall();
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2196F3),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(
                isSaving ? 'Menyimpan...' : 'Simpan & Hubungkan',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _engine?.leaveChannel();
    _engine?.release();
    super.dispose();
  }

  String _formatDuration(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final doctorName = widget.args['doctor_name'] ?? 'Dokter';
    final petName = widget.args['pet_name'] ?? widget.args['chat_title'] ?? 'Anabul';

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. TAMPILAN REMOTE VIDEO (LAWAN BICARA / FULL SCREEN)
          if (_isAgoraConfigured && _remoteUid != null && _engine != null)
            AgoraVideoView(
              controller: VideoViewController.remote(
                rtcEngine: _engine!,
                canvas: VideoCanvas(uid: _remoteUid),
                connection: RtcConnection(channelId: _channelName),
              ),
            )
          else
            Container(
              width: double.infinity,
              height: double.infinity,
              color: const Color(0xFF1E293B),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 50,
                      backgroundColor: const Color(0xFF334155),
                      child: Icon(
                        _isAgoraConfigured ? Icons.person : Icons.videocam,
                        size: 54,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      doctorName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pasien: $petName',
                      style: const TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                    const SizedBox(height: 20),
                    if (_isInitializing)
                      const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF38BDF8)),
                      )
                    else ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.black45,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            _statusMessage,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xFFFDBA74), fontSize: 12, height: 1.4),
                          ),
                        ),
                      ),
                      if (_needsTokenUpdate) ...[
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          onPressed: _showAgoraConfigDialog,
                          icon: const Icon(Icons.key_rounded, color: Colors.white, size: 18),
                          label: const Text(
                            'Perbarui Token / Certificate Agora',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2196F3),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),

          // 2. BANNER INFORMASI JIKA AGORA APP ID KOSONG
          if (!_isAgoraConfigured && !_isInitializing)
            Positioned(
              top: 50,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A).withOpacity(0.9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF38BDF8)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: Color(0xFF38BDF8), size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Untuk video call antar perangkat, tambahkan AGORA_APP_ID di file .env (Gratis di console.agora.io).',
                        style: TextStyle(color: Colors.white, fontSize: 11.5, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // 3. PIP: TAMPILAN KAMERA LOKAL (FLOATING CORNER)
          Positioned(
            top: !_isAgoraConfigured && !_isInitializing ? 120 : 60,
            right: 16,
            child: Container(
              width: 105,
              height: 145,
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF38BDF8), width: 1.5),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 8),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: (_localPreviewReady || _localUserJoined) && !_videoDisabled && _engine != null
                    ? AgoraVideoView(
                        controller: VideoViewController(
                          rtcEngine: _engine!,
                          canvas: const VideoCanvas(uid: 0),
                        ),
                      )
                    : Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _videoDisabled ? Icons.videocam_off : Icons.camera_alt,
                              color: Colors.white54,
                              size: 28,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _videoDisabled ? 'Video Off' : 'Anda',
                              style: const TextStyle(color: Colors.white54, fontSize: 10),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ),

          // 4. TOP BAR: TOMBOL KEMBALI & INDIKATOR WAKTU
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 32),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Video Call Konsultasi',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: Color(0xFF22C55E),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _formatDuration(_secondsElapsed),
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings_outlined, color: Colors.white70, size: 24),
                    tooltip: 'Pengaturan Token Agora',
                    onPressed: _showAgoraConfigDialog,
                  ),
                ],
              ),
            ),
          ),

          // 5. BOTTOM BAR: TOMBOL KONTROL PANGGILAN
          Positioned(
            bottom: 36,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Toggle Mic
                _buildCtrlBtn(
                  _muted ? Icons.mic_off : Icons.mic,
                  _muted ? Colors.red.shade700 : Colors.white24,
                  Colors.white,
                  () {
                    setState(() => _muted = !_muted);
                    _engine?.muteLocalAudioStream(_muted);
                  },
                ),
                // Toggle Video
                _buildCtrlBtn(
                  _videoDisabled ? Icons.videocam_off : Icons.videocam,
                  _videoDisabled ? Colors.red.shade700 : Colors.white24,
                  Colors.white,
                  () {
                    setState(() => _videoDisabled = !_videoDisabled);
                    _engine?.muteLocalVideoStream(_videoDisabled);
                  },
                ),
                // End Call
                _buildCtrlBtn(
                  Icons.call_end,
                  Colors.red,
                  Colors.white,
                  () {
                    Navigator.pop(context);
                  },
                  size: 64,
                ),
                // Switch Camera
                _buildCtrlBtn(
                  Icons.switch_camera,
                  Colors.white24,
                  Colors.white,
                  () {
                    _engine?.switchCamera();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCtrlBtn(
    IconData icon,
    Color bgColor,
    Color iconColor,
    VoidCallback onTap, {
    double size = 52,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
        child: Icon(icon, color: iconColor, size: size * 0.48),
      ),
    );
  }
}

// ==== MOCKUP 33: KONSULTASI SELESAI ====
class ConsultationFinishedScreen extends StatelessWidget {
  final Map<String, dynamic> args;
  const ConsultationFinishedScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    final doctorName = args['doctor_name'] ?? 'Dokter';
    final petName = args['pet_name'] ?? 'Hewan Anda';

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Color(0xFF0F2646)),
          onPressed: () =>
              Navigator.popUntil(context, (route) => route.isFirst),
        ),
        title: const Text('Konsultasi Selesai',
            style: TextStyle(color: Color(0xFF0F2646))),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Spacer(),
            CircleAvatar(
              radius: 60,
              backgroundColor: const Color(0xFFE3F2FD),
              child: const Icon(Icons.assignment_turned_in,
                  size: 60, color: Color(0xFF2196F3)),
            ),
            const SizedBox(height: 32),
            const Text('Konsultasi telah selesai',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F2646))),
            const SizedBox(height: 8),
            const Text('Terima kasih telah berkonsultasi\ndengan dokter.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF7A93AA))),
            const SizedBox(height: 48),

            // Info box
            _buildInfoRow(Icons.person, 'Dokter', doctorName),
            const SizedBox(height: 16),
            _buildInfoRow(Icons.pets, 'Hewan', petName),
            const SizedBox(height: 16),
            _buildInfoRow(
                Icons.calendar_today, 'Tanggal', 'Hari ini - Selesai'),

            const Spacer(),

            ElevatedButton(
              onPressed: () => Navigator.pushNamed(
                  context, AppRoutes.consultationResult,
                  arguments: args),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2196F3),
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Lihat Hasil Konsultasi',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.white)),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () =>
                  Navigator.popUntil(context, (route) => route.isFirst),
              child: const Text('Kembali ke Beranda',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String title, String value) {
    return Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: const Color(0xFFF0F4F8),
          child: Icon(icon, color: const Color(0xFF7A93AA), size: 20),
        ),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(fontSize: 12, color: Color(0xFF7A93AA))),
            Text(value,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
          ],
        )
      ],
    );
  }
}

// ==== MOCKUP 8: PEMBAYARAN KONSULTASI ====
class PaymentScreen extends StatefulWidget {
  final Map<String, dynamic> args; // Needs consultationId, doctor, method
  const PaymentScreen({super.key, required this.args});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  String selectedMethod = 'Transfer Bank';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final cid = (widget.args['consultationId'] as num?)?.toInt();
      if (cid != null) {
        final consult = await DatabaseHelper.instance.getConsultationById(cid);
        if (consult != null && DatabaseHelper.isUnpaidConsultationExpired(consult)) {
          await DatabaseHelper.instance.updateConsultationStatus(cid, 'cancelled');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Waktu sesi konsultasi telah selesai. Pembayaran telah dibatalkan otomatis.'),
                backgroundColor: Colors.red,
                behavior: SnackBarBehavior.floating,
              ),
            );
            Navigator.pop(context);
          }
        }
      }
    });
  }

  Future<void> _processPayment() async {
    BuildContext? loadingDialogCtx;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        loadingDialogCtx = ctx;
        return const Center(child: CircularProgressIndicator());
      },
    );

    try {
      final cid = (widget.args['consultationId'] as num).toInt();
      final consult = await DatabaseHelper.instance.getConsultationById(cid);
      if (consult != null && DatabaseHelper.isUnpaidConsultationExpired(consult)) {
        await DatabaseHelper.instance.updateConsultationStatus(cid, 'cancelled');
        if (loadingDialogCtx != null && loadingDialogCtx!.mounted) {
          Navigator.pop(loadingDialogCtx!);
          loadingDialogCtx = null;
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Waktu sesi konsultasi telah selesai. Pembayaran tidak dapat diproses dan jadwal telah dibatalkan otomatis.'),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
            ),
          );
          Navigator.pop(context);
        }
        return;
      }
      final doctor = widget.args['doctor'] as Map<String, dynamic>;
      final fee = (doctor['consultation_fee'] as num?)?.toInt() ?? 50000;
      final adminFee = 5000;
      final total = fee + adminFee;
      final user = context.read<AuthProvider>().user;

      final orderId = 'HALOPET-$cid-${DateTime.now().millisecondsSinceEpoch}';
      final data = await MidtransService.createTransaction(
        orderId: orderId,
        grossAmount: total,
        customerName: user?.name ?? 'Pengguna Halopet',
        customerEmail: user?.email ?? 'user@halopet.id',
        itemDetails: [
          {
            'id': 'CONSULTATION',
            'price': fee,
            'quantity': 1,
            'name': 'Konsultasi: ${doctor['name'] ?? 'Dokter Hewan'}',
          },
          {
            'id': 'ADMIN_FEE',
            'price': adminFee,
            'quantity': 1,
            'name': 'Biaya Layanan Aplikasi',
          },
        ],
      );

      // Tutup loading dialog dengan aman
      if (loadingDialogCtx != null && loadingDialogCtx!.mounted) {
        Navigator.pop(loadingDialogCtx!);
        loadingDialogCtx = null;
      }

      if (data['status'] == 'success') {
        final redirectUrl = data['redirect_url']?.toString() ?? '';
        final isOfflineFallback = data['offline_fallback'] == true;

        if (!isOfflineFallback && redirectUrl.isNotEmpty) {
          try {
            final uri = Uri.parse(redirectUrl);
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          } catch (e) {
            debugPrint('launchUrl Midtrans warning: $e');
          }
        }

        // Selalu tampilkan dialog konfirmasi pembayaran (termasuk tombol Simulasi Lunas Sandbox)
        if (mounted) {
          _showSimulationDialog(cid, orderId);
        }
      } else {
        throw Exception(data['message'] ?? 'Gagal mendapatkan token Midtrans');
      }

    } catch (e) {
      if (loadingDialogCtx != null && loadingDialogCtx!.mounted) {
        Navigator.pop(loadingDialogCtx!);
        loadingDialogCtx = null;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  void _showSimulationDialog(int cid, [String? orderId]) {
    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.payment, color: Color(0xFF45A5C7)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Konfirmasi Pembayaran',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFF0F2646)),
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
                  'Selesaikan pembayaran di halaman Midtrans yang terbuka di browser.',
                  style: TextStyle(fontSize: 13.5, color: Color(0xFF475569), height: 1.4),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F9FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBAE6FD)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.info_outline, size: 16, color: Color(0xFF0284C7)),
                          SizedBox(width: 6),
                          Text(
                            'Status Midtrans: PENDING',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF0369A1)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Di lingkungan Sandbox, status transaksi awal adalah "Pending" hingga diselesaikan lewat Simulator Midtrans.',
                        style: TextStyle(fontSize: 11.5, color: Color(0xFF0C4A6E)),
                      ),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () async {
                          final simUri = Uri.parse('https://simulator.sandbox.midtrans.com/qris/index');
                          if (await canLaunchUrl(simUri)) {
                            await launchUrl(simUri, mode: LaunchMode.externalApplication);
                          }
                        },
                        child: const Row(
                          children: [
                            Icon(Icons.open_in_new, size: 14, color: Color(0xFF2563EB)),
                            SizedBox(width: 4),
                            Text(
                              'Buka Simulator QRIS Midtrans',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF2563EB),
                                fontWeight: FontWeight.bold,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.pop(dialogCtx),
              child: const Text('Batal', style: TextStyle(color: Colors.grey)),
            ),
            if (!MidtransService.isProduction)
              OutlinedButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        setDialogState(() => isSubmitting = true);
                        try {
                          final result = await DatabaseHelper.instance.confirmConsultationPayment(cid);
                          if (result['success'] == true) {
                            await DatabaseHelper.instance.sendConsultationPreparationNotifications(cid);
                            if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                            if (mounted) {
                              Navigator.of(context).pushReplacementNamed(
                                AppRoutes.paymentSuccess,
                                arguments: widget.args,
                              );
                            }
                            return;
                          } else {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(result['message']?.toString() ?? 'Gagal memproses pembayaran'), backgroundColor: Colors.red),
                              );
                            }
                          }
                        } catch (e) {
                          debugPrint('Error simulasi bayar: $e');
                        } finally {
                          setDialogState(() => isSubmitting = false);
                        }
                      },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF16A34A)),
                  foregroundColor: const Color(0xFF16A34A),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Simulasi Lunas (Sandbox)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      setDialogState(() => isSubmitting = true);
                      final nav = Navigator.of(context);
                      try {
                        if (orderId != null) {
                          final statusRes = await MidtransService.checkTransactionStatus(orderId);
                          final isPaid = MidtransService.isPaymentSuccess(statusRes);

                          if (!isPaid) {
                            final transStatus = (statusRes['transaction_status'] ?? '').toString().toLowerCase();
                            String msg = 'Pembayaran belum terverifikasi selesai di Midtrans.';
                            if (transStatus == 'pending') {
                              msg = 'Status pembayaran masih PENDING di Midtrans. Silakan selesaikan di Simulator QRIS Midtrans atau klik "Simulasi Lunas" untuk uji coba.';
                            } else if (transStatus == 'expire') {
                              msg = 'Waktu pembayaran di Midtrans telah kedaluwarsa.';
                            } else if (transStatus == 'cancel' || transStatus == 'deny') {
                              msg = 'Pembayaran dibatalkan atau ditolak di Midtrans.';
                            } else if (statusRes['status_code'] == '404') {
                              msg = 'Metode pembayaran belum dipilih di Midtrans. Harap selesaikan proses pembayaran.';
                            }

                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(msg),
                                  backgroundColor: const Color(0xFFE65100),
                                  behavior: SnackBarBehavior.floating,
                                  duration: const Duration(seconds: 4),
                                ),
                              );
                            }
                            setDialogState(() => isSubmitting = false);
                            return;
                          }
                        }

                        final result = await DatabaseHelper.instance.confirmConsultationPayment(cid);
                        if (result['success'] != true) {
                          if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(result['message']?.toString() ?? 'Pembayaran gagal diproses.'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                          if (dialogCtx.mounted) {
                            setDialogState(() => isSubmitting = false);
                          }
                          return;
                        }
                        await DatabaseHelper.instance.sendConsultationPreparationNotifications(cid);

                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        if (mounted) {
                          nav.pushReplacementNamed(
                            AppRoutes.paymentSuccess,
                            arguments: widget.args,
                          );
                        }
                      } catch (e) {
                        debugPrint('Error updating consultation status: $e');
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Gagal memverifikasi status pembayaran: $e'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                        if (dialogCtx.mounted) {
                          setDialogState(() => isSubmitting = false);
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              child: isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Cek Status Midtrans', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doctor = widget.args['doctor'] as Map<String, dynamic>? ?? {};
    final fee = (doctor['consultation_fee'] as num?)?.toInt() ?? 50000;
    final adminFee = 5000;
    final total = fee + adminFee;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('Pembayaran',
            style: TextStyle(color: Color(0xFF0F2646))),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF0F2646)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text('Ringkasan Pemesanan',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                _buildRow('Dokter', doctor['name']?.toString() ?? 'Drh.'),
                const Divider(height: 24),
                _buildRow(
                    'Metode', widget.args['method']?.toString() ?? 'Chat'),
                const Divider(height: 24),
                _buildRow('Biaya Konsultasi', 'Rp $fee'),
                const SizedBox(height: 8),
                _buildRow('Biaya Layanan', 'Rp $adminFee'),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total Pembayaran',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('Rp $total',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2196F3),
                            fontSize: 16)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text('Metode Pembayaran',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 16),
          _buildMethodOption('Transfer Bank', Icons.account_balance),
          _buildMethodOption('Virtual Account', Icons.credit_card),
          _buildMethodOption(
              'Dompet Digital (OVO, GoPay)', Icons.account_balance_wallet),
          const SizedBox(height: 24),
          // Kebijakan Pembatalan & Refund Notice
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFFD54F)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.verified_user_outlined, color: Color(0xFFE65100), size: 22),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kebijakan Pembatalan & Refund',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Color(0xFFE65100),
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Pembatalan konsultasi dapat dilakukan maksimal 30 menit sebelum jadwal sesi dimulai dengan pengembalian dana 100%. Kurang dari 30 menit sebelum sesi, uang tidak dapat dikembalikan.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6D4C41),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _processPayment,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2196F3),
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Bayar Sekarang',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFF7A93AA))),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildMethodOption(String title, IconData icon) {
    final isSelected = selectedMethod == title;
    return GestureDetector(
      onTap: () => setState(() => selectedMethod = title),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: isSelected ? const Color(0xFF2196F3) : Colors.transparent,
              width: 2),
        ),
        child: Row(
          children: [
            Icon(icon,
                color: isSelected
                    ? const Color(0xFF2196F3)
                    : const Color(0xFF7A93AA)),
            const SizedBox(width: 16),
            Expanded(
                child: Text(title,
                    style: TextStyle(
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.normal))),
            if (isSelected)
              const Icon(Icons.check_circle, color: Color(0xFF2196F3)),
          ],
        ),
      ),
    );
  }
}

// ==== PAYMENT SUCCESS SCREEN ====
class PaymentSuccessScreen extends StatelessWidget {
  final Map<String, dynamic> args; // Needs consultationId, doctor, method, total, date
  const PaymentSuccessScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    final doctor = args['doctor'] as Map<String, dynamic>? ?? {};
    final fee = (doctor['consultation_fee'] as num?)?.toInt() ?? 50000;
    final adminFee = 5000;
    final total = fee + adminFee;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Pembayaran Berhasil', style: TextStyle(color: Color(0xFF0F2646))),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF0F2646)),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 80),
              const SizedBox(height: 16),
              const Text('Pembayaran Anda Berhasil!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('Rp $total', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF2196F3))),
              Container(
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.shield_outlined, color: Color(0xFF16A34A), size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Garansi refund 100% jika pembatalan diajukan maksimal 30 menit sebelum jadwal sesi.',
                        style: TextStyle(color: Color(0xFF166534), fontSize: 11.5, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Export Invoice PDF'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2196F3),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                ),
                onPressed: () async {
                  await pdf_gen.PdfInvoiceGenerator.generateAndShareInvoice(
                    consultationId: (args['consultationId'] as num).toInt(),
                    doctorName: doctor['name']?.toString() ?? 'Drh.',
                    method: args['method']?.toString() ?? 'Chat',
                    fee: fee,
                    adminFee: adminFee,
                  );
                },
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                child: const Text('Lihat Konsultasi'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                ),
                onPressed: () {
                  Navigator.pushNamedAndRemoveUntil(context, AppRoutes.ownerConsultations, (r) => r.isFirst);
                },
              )
            ],
          ),
        ),
      ),
    );
  }
}

// ==== MOCKUP 9: PERSIAPAN KONSULTASI ====
class ConsultationPrepScreen extends StatelessWidget {
  final Map<String, dynamic> args; // Needs consultation ID, doctor details etc
  const ConsultationPrepScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Persiapan Konsultasi',
            style: TextStyle(color: Color(0xFF0F2646))),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF0F2646)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Konsultasi Anda akan segera dimulai.',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text(
                'Sambil menunggu dokter bergabung, pastikan Anda menyiapkan hal-following:',
                style: TextStyle(color: Color(0xFF7A93AA))),
            const SizedBox(height: 32),
            _buildPrepItem(Icons.pets, 'Siapkan Hewan Anda',
                'Pastikan hewan berada di dekat Anda dan dalam kondisi tenang.'),
            const SizedBox(height: 24),
            _buildPrepItem(Icons.description, 'Siapkan Rekam Medis',
                'Siapkan buku vaksin atau hasil pemeriksaan sebelumnya jika ada.'),
            const SizedBox(height: 24),
            _buildPrepItem(Icons.wifi, 'Koneksi Internet',
                'Pastikan koneksi internet stabil untuk kelancaran konsultasi (terutama untuk Video Call).'),
            const Spacer(),
            ElevatedButton(
              onPressed: () async {
                if (!DatabaseHelper.canEnterConsultation(args)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          const Icon(Icons.access_time_filled, color: Colors.white, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Waktu konsultasi belum tiba. Anda dapat masuk mulai 5 menit sebelum jadwal (${args['schedule_time'] ?? '-'}).',
                            ),
                          ),
                        ],
                      ),
                      backgroundColor: const Color(0xFFE65100),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                  return;
                }
                // Ke Ruang Konsultasi
                try {
                  final cid = (args['id'] as num?)?.toInt();
                  if (cid != null) {
                    await context
                        .read<ConsultationProvider>()
                        .updateStatus(cid, 'in_progress');
                  }
                } catch (_) {}

                if (context.mounted) {
                  Navigator.pushReplacementNamed(
                      context, AppRoutes.consultationRoom,
                      arguments: args);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4CAF50), // Green for go
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Saya Sudah Siap, Masuk Ruang',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrepItem(IconData icon, String title, String desc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: const Color(0xFFE6F4F8),
              borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, color: const Color(0xFF45A5C7)),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Color(0xFF0F2646))),
              const SizedBox(height: 4),
              Text(desc,
                  style:
                      const TextStyle(color: Color(0xFF7A93AA), fontSize: 13)),
            ],
          ),
        )
      ],
    );
  }
}