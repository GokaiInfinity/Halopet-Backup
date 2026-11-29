import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../database/database_helper.dart';
import '../../../providers/auth_provider.dart';

class DoctorAddScheduleScreen extends StatefulWidget {
  const DoctorAddScheduleScreen({super.key});

  /// Mengembalikan true jika jam mulai sudah terlewat pada tanggal hari ini.
  static bool isStartTimeInPastForDate(
    DateTime selectedDate,
    TimeOfDay startTime, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final selectedDay = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
    final today = DateTime(current.year, current.month, current.day);
    if (selectedDay.isBefore(today)) return true;
    if (selectedDay.isAfter(today)) return false;

    final startDateTime = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      startTime.hour,
      startTime.minute,
    );
    return !startDateTime.isAfter(current);
  }

  @override
  State<DoctorAddScheduleScreen> createState() => _DoctorAddScheduleScreenState();
}

class _DoctorAddScheduleScreenState extends State<DoctorAddScheduleScreen> {
  DateTime? _selectedDate;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  int _durationMinutes = 20; // Default 20 menit (maksimal)
  bool _isRecurring = false;
  int _recurringWeeks = 4;
  final int _maxPatients = 1;
  bool _isLoading = false;

  TimeOfDay _addMinutes(TimeOfDay time, int minutes) {
    final totalMinutes = (time.hour * 60 + time.minute + minutes) % (24 * 60);
    return TimeOfDay(hour: totalMinutes ~/ 60, minute: totalMinutes % 60);
  }

  int _calculateDiffMinutes(TimeOfDay start, TimeOfDay end) {
    return (end.hour * 60 + end.minute) - (start.hour * 60 + start.minute);
  }

  String _formatTimeOfDay(TimeOfDay? time) {
    if (time == null) return '--:--';
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  void _saveSchedule() async {
    if (_selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih tanggal praktik terlebih dahulu.')),
      );
      return;
    }

    if (_startTime == null || _endTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan tentukan jam mulai dan jam selesai praktik.')),
      );
      return;
    }

    final diff = _calculateDiffMinutes(_startTime!, _endTime!);
    if (diff <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Jam selesai harus setelah jam mulai.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final startMinutes = _startTime!.hour * 60 + _startTime!.minute;
    final endMinutes = _endTime!.hour * 60 + _endTime!.minute;
    if (startMinutes < 6 * 60 || endMinutes > 23 * 60) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Jam konsultasi hanya berlaku pukul 06:00 hingga 23:00 WIB setiap hari.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (DoctorAddScheduleScreen.isStartTimeInPastForDate(_selectedDate!, _startTime!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Jam mulai tidak boleh pada waktu yang sudah lewat.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final user = context.read<AuthProvider>().user;
      int? doctorId;
      if (user != null) {
        final doc = await DatabaseHelper.instance.getDoctorByUser(user.id);
        if (doc != null && doc['id'] != null) {
          doctorId = (doc['id'] as num).toInt();
        }
      }

      if (doctorId == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profil dokter tidak ditemukan. Silakan masuk ulang.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Hitung slot jadwal (tiap slot maksimal 20 menit)
      final List<String> slotTimes = [];

      if (diff <= 20) {
        // Rentang 1 sesi (<= 20 menit)
        final startStr = _formatTimeOfDay(_startTime);
        final endStr = _formatTimeOfDay(_endTime);
        slotTimes.add('$startStr - $endStr');
      } else {
        // Jika rentang > 20 menit (misal 09:00 - 11:00), otomatis dipecah menjadi slot-slot per 20 menit
        int curr = startMinutes;
        while (curr + 20 <= endMinutes) {
          final sH = (curr ~/ 60).toString().padLeft(2, '0');
          final sM = (curr % 60).toString().padLeft(2, '0');
          final eH = ((curr + 20) ~/ 60).toString().padLeft(2, '0');
          final eM = ((curr + 20) % 60).toString().padLeft(2, '0');
          slotTimes.add('$sH:$sM - $eH:$eM');
          curr += 20;
        }
        if (curr < endMinutes) {
          final sH = (curr ~/ 60).toString().padLeft(2, '0');
          final sM = (curr % 60).toString().padLeft(2, '0');
          final eH = (endMinutes ~/ 60).toString().padLeft(2, '0');
          final eM = (endMinutes % 60).toString().padLeft(2, '0');
          slotTimes.add('$sH:$sM - $eH:$eM');
        }
      }

      int iterations = _isRecurring ? _recurringWeeks : 1;
      int totalInserted = 0;

      for (int i = 0; i < iterations; i++) {
        final date = _selectedDate!.add(Duration(days: i * 7));
        final dateStr = DateFormat('yyyy-MM-dd').format(date);

        for (final timeStr in slotTimes) {
          final schedule = {
            'doctor_id': doctorId,
            'date': dateStr,
            'time': timeStr,
            'max_patients': _maxPatients,
            'status': 'available',
          };

          await DatabaseHelper.instance.insertSchedule(schedule);
          totalInserted++;
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              totalInserted > 1
                  ? 'Berhasil menambahkan $totalInserted slot jadwal (maks. 20 mnt/sesi)!'
                  : 'Jadwal berhasil ditambahkan (${slotTimes.first})!',
            ),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan jadwal: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            primaryColor: const Color(0xFF2196F3),
            colorScheme: const ColorScheme.light(primary: Color(0xFF2196F3)),
          ),
          child: child!,
        );
      },
    );
    if (date != null) {
      setState(() {
        _selectedDate = date;
      });
    }
  }

  Future<void> _pickStartTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _startTime ?? const TimeOfDay(hour: 9, minute: 0),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: Theme(
            data: ThemeData.light().copyWith(
              primaryColor: const Color(0xFF2196F3),
              colorScheme: const ColorScheme.light(primary: Color(0xFF2196F3)),
            ),
            child: child!,
          ),
        );
      },
    );
    if (time != null) {
      setState(() {
        _startTime = time;
        _endTime = _addMinutes(time, _durationMinutes);
      });
    }
  }

  Future<void> _pickEndTime() async {
    if (_startTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih jam mulai terlebih dahulu.')),
      );
      return;
    }

    final time = await showTimePicker(
      context: context,
      initialTime: _endTime ?? _addMinutes(_startTime!, _durationMinutes),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: Theme(
            data: ThemeData.light().copyWith(
              primaryColor: const Color(0xFF2196F3),
              colorScheme: const ColorScheme.light(primary: Color(0xFF2196F3)),
            ),
            child: child!,
          ),
        );
      },
    );
    if (time != null) {
      final diff = _calculateDiffMinutes(_startTime!, time);
      if (diff <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Jam selesai harus setelah jam mulai.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
      setState(() {
        _endTime = time;
        if (diff <= 30) {
          _durationMinutes = diff;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final diff = (_startTime != null && _endTime != null)
        ? _calculateDiffMinutes(_startTime!, _endTime!)
        : 0;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Color(0xFF0F2646), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Tambah Jadwal Praktik',
            style: TextStyle(color: Color(0xFF0F2646), fontWeight: FontWeight.bold, fontSize: 18)),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pilih Tanggal & Jam Praktik',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F2646),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Setiap jadwal konsultasi dibatasi rentang waktu praktik maksimal 20 menit per sesi (jam operasional 06:00 – 23:00 WIB).',
                    style: TextStyle(color: Color(0xFF7A93AA), fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 24),

                  // 1. DATE PICKER
                  const Text('Tanggal Praktik',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646), fontSize: 14)),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFE0E5EC)),
                        borderRadius: BorderRadius.circular(12),
                        color: const Color(0xFFF8FAFC),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_month, color: Color(0xFF2196F3), size: 22),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              _selectedDate == null
                                  ? 'Pilih Tanggal Praktik'
                                  : DateFormat('EEEE, dd MMMM yyyy', 'id_ID').format(_selectedDate!),
                              style: TextStyle(
                                fontSize: 14,
                                color: _selectedDate == null ? const Color(0xFF7A93AA) : const Color(0xFF0F2646),
                                fontWeight: _selectedDate == null ? FontWeight.normal : FontWeight.w600,
                              ),
                            ),
                          ),
                          const Icon(Icons.chevron_right, color: Color(0xFF7A93AA)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 2. JAM MULAI & JAM SELESAI ROW
                  Row(
                    children: [
                      // JAM MULAI
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Jam Mulai',
                                style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646), fontSize: 14)),
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: _pickStartTime,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                decoration: BoxDecoration(
                                  border: Border.all(color: const Color(0xFFE0E5EC)),
                                  borderRadius: BorderRadius.circular(12),
                                  color: const Color(0xFFF8FAFC),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.access_time_rounded, color: Color(0xFF2196F3), size: 20),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _startTime == null ? 'Mulai' : _formatTimeOfDay(_startTime),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: _startTime == null ? FontWeight.normal : FontWeight.bold,
                                          color: _startTime == null ? const Color(0xFF7A93AA) : const Color(0xFF0F2646),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      // JAM SELESAI
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Jam Selesai',
                                style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646), fontSize: 14)),
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: _pickEndTime,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: (diff > 30) ? const Color(0xFFF59E0B) : const Color(0xFFE0E5EC),
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  color: (diff > 30) ? const Color(0xFFFFFBEB) : const Color(0xFFF8FAFC),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.access_time_filled_rounded,
                                      color: (diff > 30) ? const Color(0xFFF59E0B) : const Color(0xFF2196F3),
                                      size: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _endTime == null ? 'Selesai' : _formatTimeOfDay(_endTime),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: _endTime == null ? FontWeight.normal : FontWeight.bold,
                                          color: _endTime == null ? const Color(0xFF7A93AA) : const Color(0xFF0F2646),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 3. PILIHAN DURASI CEPAT (MAX 20 MENIT)
                  const Text('Pilihan Durasi Sesi (Maks. 20 Menit):',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF7A93AA))),
                  const SizedBox(height: 8),
                  Row(
                    children: [15, 20].map((mins) {
                      final isSelected = (_durationMinutes == mins && diff <= 20);
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: ChoiceChip(
                          label: Text(
                            mins == 20 ? '$mins Menit (Maksimal)' : '$mins Menit',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              color: isSelected ? Colors.white : const Color(0xFF0F2646),
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: const Color(0xFF2196F3),
                          backgroundColor: const Color(0xFFF1F5F9),
                          onSelected: (selected) {
                            if (selected) {
                              setState(() {
                                _durationMinutes = mins;
                                if (_startTime != null) {
                                  _endTime = _addMinutes(_startTime!, mins);
                                }
                              });
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // 4. KOTAK INFORMASI / PREVIEW RENTANG WAKTU
                  if (_startTime != null && _endTime != null) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: diff > 20 ? const Color(0xFFFFFBEB) : const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: diff > 20 ? const Color(0xFFFDE68A) : const Color(0xFFBFDBFE),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                diff > 20 ? Icons.info_outline_rounded : Icons.check_circle_outline_rounded,
                                color: diff > 20 ? const Color(0xFFD97706) : const Color(0xFF2563EB),
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  diff > 20
                                      ? 'Rentang Total: $diff Menit (Otomatis Dibagi per 20 Menit)'
                                      : 'Rentang Praktik: $diff Menit (Sesuai Batas Maksimal)',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: diff > 20 ? const Color(0xFFB45309) : const Color(0xFF1D4ED8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            diff > 20
                                ? 'Karena rentang waktu melebihi 20 menit, sistem akan otomatis membuat ${(diff / 20).ceil()} slot jadwal berdurasi 20 menit dari ${_formatTimeOfDay(_startTime)} s/d ${_formatTimeOfDay(_endTime)}.'
                                : 'Jadwal yang dibuat: ${_formatTimeOfDay(_startTime)} - ${_formatTimeOfDay(_endTime)} WIB.',
                            style: TextStyle(
                              fontSize: 12,
                              color: diff > 20 ? const Color(0xFF92400E) : const Color(0xFF1E40AF),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // 5. RECURRING CHECKBOX
                  CheckboxListTile(
                    title: const Text(
                      'Ulangi jadwal ini',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F2646)),
                    ),
                    subtitle: const Text(
                      'Jadwal akan disalin secara otomatis pada minggu-minggu berikutnya di hari yang sama.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF7A93AA)),
                    ),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _isRecurring,
                    activeColor: const Color(0xFF2196F3),
                    onChanged: (val) {
                      setState(() {
                        _isRecurring = val ?? false;
                      });
                    },
                  ),
                  if (_isRecurring)
                    Padding(
                      padding: const EdgeInsets.only(left: 48.0, bottom: 12),
                      child: Row(
                        children: [
                          const Text('Selama: ', style: TextStyle(color: Color(0xFF0F2646), fontWeight: FontWeight.w600)),
                          const SizedBox(width: 12),
                          DropdownButton<int>(
                            value: _recurringWeeks,
                            icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF2196F3)),
                            underline: Container(height: 1, color: const Color(0xFF2196F3)),
                            items: [2, 3, 4, 8, 12]
                                .map((w) => DropdownMenuItem(value: w, child: Text('$w minggu')))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _recurringWeeks = val);
                            },
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 24),

                  // SUBMIT BUTTON
                  ElevatedButton(
                    onPressed: _saveSchedule,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2196F3),
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Simpan Jadwal Praktik',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }
}
