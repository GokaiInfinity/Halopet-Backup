import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../app/routes.dart';
import '../../../app/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../database/database_helper.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/consultation_provider.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.doctor});
  final Map<String, Object?> doctor;
  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  List<Map<String, Object?>> pets = [];
  List<Map<String, Object?>> schedules = [];
  int? petId, scheduleId;
  String? selectedDate;
  String consultationMethod = 'Chat';
  final complaint = TextEditingController();
  bool loading = true;
  bool isSubmitting = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    complaint.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final user = context.read<AuthProvider>().user;
      if (user == null) {
        if (mounted) setState(() => loading = false);
        return;
      }
      final owner = user.id;
      pets = await DatabaseHelper.instance.getPets(owner);
      final rawDoctorId = widget.doctor['id'];
      final doctorId = rawDoctorId is int
          ? rawDoctorId
          : int.tryParse(rawDoctorId?.toString() ?? '') ?? 1;
      schedules = await DatabaseHelper.instance.getSchedules(doctorId);

      int? targetPetId;
      if (widget.doctor['pet_id'] != null) {
        targetPetId = int.tryParse(widget.doctor['pet_id'].toString());
      }

      final parentCid = widget.doctor['parent_consultation_id'] as int? ??
          int.tryParse(widget.doctor['parent_consultation_id']?.toString() ?? '');

      if (targetPetId == null && parentCid != null) {
        final parentRows = await (await DatabaseHelper.instance.database).query(
          'consultations',
          columns: ['pet_id'],
          where: 'id = ?',
          whereArgs: [parentCid],
          limit: 1,
        );
        if (parentRows.isNotEmpty && parentRows.first['pet_id'] != null) {
          targetPetId = int.tryParse(parentRows.first['pet_id'].toString());
        }
      }

      final rawArgs = widget.doctor['consultationArgs'];
      Map<String, dynamic>? consultationArgs;
      if (rawArgs is Map) {
        consultationArgs = Map<String, dynamic>.from(rawArgs);
      }
      if (targetPetId == null && consultationArgs != null && consultationArgs['pet_id'] != null) {
        targetPetId = int.tryParse(consultationArgs['pet_id'].toString());
      }

      if (targetPetId != null && pets.any((p) => (p['id'] as num?)?.toInt() == targetPetId)) {
        petId = targetPetId;
      } else if (pets.isNotEmpty && petId == null) {
        petId = (pets.first['id'] as num?)?.toInt();
      }

      if (complaint.text.trim().isEmpty) {
        if (widget.doctor['complaint'] != null) {
          complaint.text = widget.doctor['complaint'].toString();
        } else if (consultationArgs != null && consultationArgs['complaint'] != null) {
          complaint.text = consultationArgs['complaint'].toString();
        }
      }

      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

      // Cari jadwal yang masih berstatus available dan belum kedaluwarsa dari waktu sekarang
      final validFutureSchedules = schedules.where((s) {
        if (s['status'] != 'available') return false;
        final date = s['date']?.toString() ?? '';
        final time = s['time']?.toString() ?? '';
        return !DatabaseHelper.isScheduleExpired(date, time);
      }).toList();

      if (validFutureSchedules.isNotEmpty) {
        final availableDates = validFutureSchedules
            .map((s) => s['date'] as String)
            .toSet()
            .toList()
          ..sort();

        // Utamakan hari ini jika masih ada slot yang tersedia di waktu setelahnya
        if (availableDates.contains(todayStr)) {
          selectedDate = todayStr;
        } else {
          selectedDate = availableDates.first;
        }
      } else {
        selectedDate = null;
      }
    } catch (e) {
      debugPrint('Error loading booking data: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Koneksi terputus saat memuat jadwal: $e'),
            action: SnackBarAction(label: 'Coba Lagi', onPressed: load),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> submit() async {
    final rawArgs = widget.doctor['consultationArgs'];
    final Map<String, dynamic>? consultationArgs =
        rawArgs is Map ? Map<String, dynamic>.from(rawArgs) : null;
    final provider = context.read<ConsultationProvider>();
    final int? parentConsultationId =
        int.tryParse(widget.doctor['parent_consultation_id']?.toString() ?? '') ??
        int.tryParse(consultationArgs?['parent_consultation_id']?.toString() ?? '');

    final bool isControlBooking =
        (widget.doctor['is_control']?.toString() == '1') ||
        (consultationArgs?['is_control']?.toString() == '1');
    if (consultationArgs == null) {
      if (petId == null ||
          scheduleId == null ||
          (!isControlBooking && complaint.text.trim().isEmpty)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(isControlBooking
                ? 'Lengkapi hewan dan jadwal kontrol.'
                : 'Lengkapi hewan, jadwal, dan keluhan.')));
        return;
      }
    } else {
      if (scheduleId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pilih jadwal terlebih dahulu.')));
        return;
      }
    }

    // Double check availability and expiration to prevent race conditions
    final schedIdx = schedules.indexWhere((s) => s['id'] == scheduleId);
    if (schedIdx == -1) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Jadwal yang dipilih tidak ditemukan. Silakan pilih ulang.')));
      return;
    }
    final selectedSchedule = schedules[schedIdx];
    if (selectedSchedule['status'] != 'available' ||
        DatabaseHelper.isScheduleExpired(
            selectedSchedule['date']?.toString() ?? '',
            selectedSchedule['time']?.toString() ?? '')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Jadwal ini sudah lewat atau tidak tersedia. Silakan pilih jadwal lain.')));
      return;
    }

    setState(() => isSubmitting = true);

    try {
      int newConsultationId;
      final int resolvedPetId =
          petId ?? int.parse(consultationArgs!['pet_id'].toString());
      final int resolvedDoctorId = int.parse(widget.doctor['id'].toString());
      final String cleanComplaint = complaint.text.trim().isNotEmpty
          ? complaint.text.trim()
          : (consultationArgs?['complaint']?.toString().trim().isNotEmpty == true
              ? consultationArgs!['complaint'].toString().trim()
              : (isControlBooking
                  ? 'Pemeriksaan Ulang / Kontrol'
                  : 'Pemeriksaan Kesehatan'));

      final rawComplaintData = consultationArgs?['complaint_data'];
      final rawScreeningData = consultationArgs?['screening_data'];
      final Map<String, dynamic>? complaintData = rawComplaintData is Map
          ? Map<String, dynamic>.from(rawComplaintData)
          : null;
      final Map<String, dynamic>? screeningData = rawScreeningData is Map
          ? Map<String, dynamic>.from(rawScreeningData)
          : null;

      if (complaintData != null && screeningData != null) {
        if (isControlBooking) {
          newConsultationId = await provider.createControlConsultation(
              petId: resolvedPetId,
              doctorId: resolvedDoctorId,
              scheduleId: scheduleId!,
              complaint: cleanComplaint,
              method: consultationMethod,
              complaintData: complaintData,
              screeningData: screeningData,
              parentConsultationId: parentConsultationId ?? 0);
        } else {
          newConsultationId = await provider.createWithDetails(
              petId: resolvedPetId,
              doctorId: resolvedDoctorId,
              scheduleId: scheduleId!,
              complaint: cleanComplaint,
              method: consultationMethod,
              complaintData: complaintData,
              screeningData: screeningData);
        }
      } else {
        newConsultationId = await provider.create(
            petId: resolvedPetId,
            doctorId: resolvedDoctorId,
            scheduleId: scheduleId!,
            complaint: cleanComplaint,
            method: consultationMethod,
            isControl: isControlBooking ? 1 : 0,
            parentConsultationId: parentConsultationId);
      }

      if (mounted) {
        Navigator.pushNamed(context, AppRoutes.payment, arguments: {
          'consultationId': newConsultationId,
          'doctor': Map<String, dynamic>.from(widget.doctor),
          'method': consultationMethod
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Terjadi kesalahan: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

    Map<String, List<Map<String, Object?>>> groupedSchedules = {};
    for (var s in schedules.where((s) => s['status'] == 'available')) {
      final date = s['date']?.toString() ?? '';
      final time = s['time']?.toString() ?? '';

      // Lewati jadwal yang sudah lewat dari waktu saat ini
      if (DatabaseHelper.isScheduleExpired(date, time)) continue;

      groupedSchedules.putIfAbsent(date, () => []).add(s);
    }

    // Urutkan jam slot per tanggal agar urut dari yang paling pagi
    for (var entry in groupedSchedules.entries) {
      entry.value.sort((a, b) =>
          (a['time']?.toString() ?? '').compareTo(b['time']?.toString() ?? ''));
    }

    // Reset scheduleId jika tidak ada dalam pilihan jam yang valid pada tanggal terpilih
    if (scheduleId != null &&
        selectedDate != null &&
        !(groupedSchedules[selectedDate]?.any((s) => s['id'] == scheduleId) ?? false)) {
      scheduleId = null;
    }

    return Scaffold(
        appBar: AppBar(title: const Text('Booking konsultasi')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.all(20), children: [
                InfoCard(
                    child: Row(children: [
                  AvatarInitials('${widget.doctor['name']}',
                      icon: Icons.medical_services),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('${widget.doctor['name']}',
                            style:
                                const TextStyle(fontWeight: FontWeight.w900)),
                        Text('${widget.doctor['specialist']}',
                            style: const TextStyle(color: AppColors.muted))
                      ]))
                ])),
                const SizedBox(height: 18),
                DropdownButtonFormField<int>(
                    value: petId,
                    decoration: InputDecoration(
                      labelText: 'Pilih hewan',
                      helperText: (widget.doctor['is_control'] == 1 || widget.doctor['pet_id'] != null || widget.doctor['consultationArgs'] != null)
                          ? 'Otomatis terisi dari pilihan anabul sebelumnya'
                          : null,
                    ),
                    items: pets
                        .map((p) => DropdownMenuItem(
                            value: (p['id'] as num).toInt(),
                            child: Text('${p['name']} (${p['species']})')))
                        .toList(),
                    onChanged: (v) => setState(() => petId = v)),
                const SizedBox(height: 14),
                if (groupedSchedules.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.event_busy, color: Colors.red.shade700, size: 24),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Tidak ada jadwal konsultasi yang tersedia untuk dokter ini di waktu mendatang.',
                            style: TextStyle(color: Colors.red.shade900, fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  const Text('Pilih Tanggal',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 8),
                  ListTile(
                    title: Text(selectedDate != null ? DateFormat('dd-MM-yyyy').format(DateTime.parse(selectedDate!)) : 'Pilih Tanggal'),
                    trailing: const Icon(Icons.calendar_month, color: Colors.blue),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: Colors.grey.shade300),
                    ),
                    onTap: () async {
                      if (groupedSchedules.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                            content: Text('Tidak ada jadwal tersedia di waktu mendatang untuk dokter ini.')));
                        return;
                      }
                      
                      final now = DateTime.now();
                      final today = DateTime(now.year, now.month, now.day);
                      
                      final validDates = groupedSchedules.keys.where((d) {
                        return !DateTime.parse(d).isBefore(today);
                      }).toList()..sort();

                      if (validDates.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                            content: Text('Tidak ada jadwal tersedia di waktu mendatang untuk dokter ini.')));
                        return;
                      }

                      final initialStr = selectedDate != null && validDates.contains(selectedDate)
                          ? selectedDate!
                          : validDates.first;
                          
                      final date = await showDatePicker(
                        context: context,
                        initialDate: DateTime.parse(initialStr),
                        firstDate: today,
                        lastDate: DateTime(2030),
                        selectableDayPredicate: (day) {
                          final dateStr = DateFormat('yyyy-MM-dd').format(day);
                          return groupedSchedules.containsKey(dateStr) && (groupedSchedules[dateStr]?.isNotEmpty ?? false);
                        },
                      );
                      if (date != null) {
                        setState(() {
                          selectedDate = DateFormat('yyyy-MM-dd').format(date);
                          scheduleId = null;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  if (selectedDate != null) ...[
                    const Text('Pilih Jam',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 8),
                    if (groupedSchedules[selectedDate] == null || groupedSchedules[selectedDate]!.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.amber.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, size: 18, color: Colors.amber.shade800),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                selectedDate == todayStr
                                    ? 'Tidak ada jadwal tersedia di waktu setelahnya untuk hari ini.'
                                    : 'Tidak ada jadwal tersedia di tanggal ini.',
                                style: TextStyle(color: Colors.amber.shade900, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: (groupedSchedules[selectedDate] ?? []).map((s) {
                          final isSelected = scheduleId == s['id'];
                          return ChoiceChip(
                            label: Text(DatabaseHelper.formatToTimeRange(s['time']?.toString() ?? '')),
                            selected: isSelected,
                            onSelected: (bool selected) {
                              setState(() {
                                scheduleId = s['id'] as int;
                              });
                            },
                          );
                        }).toList(),
                      ),
                  ],
                ],
                const SizedBox(height: 14),
                if (widget.doctor['consultationArgs'] == null) ...[
                  TextField(
                      controller: complaint,
                      maxLines: 4,
                      decoration: const InputDecoration(
                          labelText: 'Deskripsi singkat',
                          alignLabelWithHint: true)),
                  const SizedBox(height: 20),
                ],
                // Kebijakan Refund Notice
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color.fromARGB(255, 250, 240, 240),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color.fromARGB(255, 241, 188, 188)),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, color: Color.fromARGB(255, 209, 2, 2), size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pemesanan & Pembatalan',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: Color.fromARGB(255, 212, 15, 15),
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              '• Jadwal konsultasi akan di-booking resmi setelah pembayaran berhasil diselesaikan.\n• Pembatalan maksimal 30 menit sebelum jadwal sesi: Dana kembali 100% (Refund penuh).\n• Pembatalan kurang dari 30 menit sebelum jadwal sesi: Dana hangus / uang tidak dapat dikembalikan.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF4A6572),
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                isSubmitting
                    ? const Center(child: CircularProgressIndicator())
                    : ElevatedButton(
                        onPressed: submit,
                        child: const Text('Lanjut ke Pembayaran'))
              ]));
  }
}
