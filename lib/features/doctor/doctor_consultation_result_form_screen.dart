import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../app/routes.dart';
import '../../providers/consultation_provider.dart';
import '../../database/database_helper.dart';

class DoctorConsultationResultFormScreen extends StatefulWidget {
  final Map<String, dynamic> args; // Needs consultation ID
  const DoctorConsultationResultFormScreen({super.key, required this.args});

  @override
  State<DoctorConsultationResultFormScreen> createState() =>
      _DoctorConsultationResultFormScreenState();
}

class _DoctorConsultationResultFormScreenState
    extends State<DoctorConsultationResultFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _diagnosisController = TextEditingController();
  final _adviceController = TextEditingController();
  final _warningController = TextEditingController();
  final _prescriptionNotesController = TextEditingController();
  String? _controlDecision;
  bool _isControl = false;

  final List<Map<String, TextEditingController>> _medicines = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _isControl = widget.args['is_control'] == 1;
    _addMedicine(); // Start with one empty medicine row
    _loadExistingData();
  }

  Future<void> _loadExistingData() async {
    try {
      final cid = (widget.args['id'] ?? widget.args['consultation_id']) as int?;
      if (cid == null) return;
      final provider = context.read<ConsultationProvider>();
      final result = await provider.getConsultationResult(cid);
      final prescription = await DatabaseHelper.instance.getPrescription(cid);

      if (!mounted) return;

      if (result != null) {
        setState(() {
          if (result['diagnosis'] != null && result['diagnosis'].toString().isNotEmpty) {
            _diagnosisController.text = result['diagnosis'].toString();
          }
          if (result['advice'] != null && result['advice'].toString().isNotEmpty) {
            _adviceController.text = result['advice'].toString();
          }
          if (result['warning_signs'] != null && result['warning_signs'].toString().isNotEmpty) {
            _warningController.text = result['warning_signs'].toString();
          }
          if (result['control_decision'] != null &&
              result['control_decision'].toString().isNotEmpty) {
            _controlDecision = result['control_decision'].toString();
            _isControl = true;
          }
        });
      }

      if (prescription != null) {
        final notes = prescription['notes']?.toString() ?? '';
        final items = (prescription['items'] as List<dynamic>?) ?? [];
        if (mounted) {
          setState(() {
            if (notes.isNotEmpty) {
              _prescriptionNotesController.text = notes;
            }
            if (items.isNotEmpty) {
              for (var med in _medicines) {
                med['name']?.dispose();
                med['form']?.dispose();
                med['dose']?.dispose();
                med['method']?.dispose();
                med['duration']?.dispose();
                med['qty']?.dispose();
              }
              _medicines.clear();

              for (var it in items) {
                _medicines.add({
                  'name': TextEditingController(text: it['medicine_name']?.toString() ?? ''),
                  'form': TextEditingController(text: it['form']?.toString() ?? ''),
                  'dose': TextEditingController(text: it['dose']?.toString() ?? ''),
                  'method': TextEditingController(text: it['method']?.toString() ?? ''),
                  'duration': TextEditingController(text: it['duration']?.toString() ?? ''),
                  'qty': TextEditingController(text: it['qty']?.toString() ?? ''),
                });
              }
            }
          });
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _diagnosisController.dispose();
    _adviceController.dispose();
    _warningController.dispose();
    _prescriptionNotesController.dispose();
    for (var med in _medicines) {
      med['name']?.dispose();
      med['form']?.dispose();
      med['dose']?.dispose();
      med['method']?.dispose();
      med['duration']?.dispose();
      med['qty']?.dispose();
    }
    super.dispose();
  }

  void _addMedicine() {
    setState(() {
      _medicines.add({
        'name': TextEditingController(),
        'form': TextEditingController(),
        'dose': TextEditingController(),
        'method': TextEditingController(),
        'duration': TextEditingController(),
        'qty': TextEditingController(),
      });
    });
  }

  void _removeMedicine(int index) {
    if (index < 0 || index >= _medicines.length) return;
    final removed = _medicines.removeAt(index);
    for (final ctrl in removed.values) {
      ctrl.dispose();
    }
    setState(() {});
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final rawCid = widget.args['id'] ?? widget.args['consultation_id'];
    final cid = rawCid is num ? rawCid.toInt() : int.tryParse(rawCid?.toString() ?? '');
    if (cid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ID konsultasi tidak valid.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final provider = context.read<ConsultationProvider>();

      // Save consultation result
      await provider.saveConsultationResult(cid, {
        'diagnosis': _diagnosisController.text.trim(),
        'advice': _adviceController.text.trim(),
        'warning_signs': _warningController.text.trim(),
        'control_decision': _controlDecision ?? '',
        'temperature': 0.0,
        'heart_rate': 0,
        'respiratory_rate': 0,
        'weight_at_visit': 0.0,
      });

      // Save prescription if filled
      List<Map<String, dynamic>> medItems = [];
      for (var med in _medicines) {
        if (med['name']!.text.trim().isNotEmpty) {
          medItems.add({
            'medicine_name': med['name']!.text.trim(),
            'form': med['form']?.text.trim() ?? '',
            'dose': med['dose']!.text.trim(),
            'method': med['method']?.text.trim() ?? '',
            'duration': med['duration']?.text.trim() ?? '',
            'qty': med['qty']!.text.trim(),
          });
        }
      }

      if (medItems.isNotEmpty ||
          _prescriptionNotesController.text.trim().isNotEmpty) {
        await provider.savePrescription(
            cid, _prescriptionNotesController.text.trim(), medItems);
      }

      // Update consultation status to finished
      await provider.updateStatus(cid, 'finished');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Hasil Konsultasi Berhasil Disimpan')));
        // Return to doctor home
        Navigator.pushNamedAndRemoveUntil(
            context, AppRoutes.doctorHome, (route) => false);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Input Hasil Konsultasi',
            style: TextStyle(color: Color(0xFF0F2646))),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Color(0xFF0F2646)),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  _buildSectionTitle('Diagnosis & Saran'),
                  CheckboxListTile(
                    title: const Text('Tandai sebagai Konsultasi Kontrol',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text(
                        'Pilih jika ini adalah kunjungan lanjutan dari perawatan sebelumnya.'),
                    value: _isControl,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (val) {
                      setState(() {
                        _isControl = val ?? false;
                        if (!_isControl) _controlDecision = null;
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  if (_isControl) ...[
                    DropdownButtonFormField<String>(
                      value: _controlDecision,
                      decoration: const InputDecoration(
                        labelText: 'Keputusan Kontrol',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'Perawatan dihentikan',
                            child: Text('Perawatan dihentikan')),
                        DropdownMenuItem(
                            value: 'Perawatan dilanjutkan',
                            child: Text('Perawatan dilanjutkan')),
                        DropdownMenuItem(
                            value: 'Dosis obat disesuaikan',
                            child: Text('Dosis obat disesuaikan')),
                        DropdownMenuItem(
                            value: 'Obat diganti', child: Text('Obat diganti')),
                        DropdownMenuItem(
                            value: 'Hewan harus diperiksa langsung',
                            child: Text('Hewan harus diperiksa langsung')),
                      ],
                      onChanged: (val) =>
                          setState(() => _controlDecision = val),
                      validator: (val) =>
                          val == null ? 'Pilih keputusan kontrol' : null,
                    ),
                    const SizedBox(height: 16),
                  ],
                  _buildTextField('Diagnosis Sementara', _diagnosisController,
                      maxLines: 2),
                  const SizedBox(height: 16),
                  _buildTextField('Saran Perawatan', _adviceController,
                      maxLines: 3),
                  const SizedBox(height: 16),
                  _buildTextField(
                      'Tanda Bahaya (Warning Signs)', _warningController,
                      required: false, maxLines: 2),
                  const SizedBox(height: 32),
                  _buildSectionTitle('Resep Elektronik'),
                  ..._medicines.asMap().entries.map((entry) {
                    int idx = entry.key;
                    var med = entry.value;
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
                              Text('Obat ${idx + 1}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              if (_medicines.length > 1)
                                IconButton(
                                  icon: const Icon(Icons.delete,
                                      color: Colors.red),
                                  onPressed: () => _removeMedicine(idx),
                                )
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: _buildTextField('Nama Obat', med['name']!,
                                    required: false,
                                    validator: (v) {
                                      final val = v?.trim() ?? '';
                                      final hasDetails =
                                          med['dose']!.text.trim().isNotEmpty ||
                                              med['qty']!.text.trim().isNotEmpty;
                                      if (hasDetails && val.isEmpty) {
                                        return 'Nama obat wajib diisi';
                                      }
                                      return null;
                                    }),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 2,
                                child: _buildTextField(
                                    'Bentuk (cth: Tablet)', med['form']!,
                                    required: false),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                  flex: 2,
                                  child: _buildTextField(
                                      'Dosis (cth: 2x1)', med['dose']!,
                                      required: false,
                                      validator: (v) {
                                        final val = v?.trim() ?? '';
                                        final hasName =
                                            med['name']!.text.trim().isNotEmpty;
                                        if (hasName && val.isEmpty) {
                                          return 'Dosis wajib diisi';
                                        }
                                        return null;
                                      })),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: _buildTextField('Jml', med['qty']!,
                                      required: false,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly
                                      ],
                                      validator: (v) {
                                        final val = v?.trim() ?? '';
                                        final hasName =
                                            med['name']!.text.trim().isNotEmpty;
                                        if (hasName && val.isEmpty) {
                                          return 'Wajib diisi';
                                        }
                                        if (val.isNotEmpty) {
                                          final n = int.tryParse(val);
                                          if (n == null || n <= 0) {
                                            return 'Harus angka > 0';
                                          }
                                        }
                                        return null;
                                      })),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _buildTextField(
                                    'Cara Pakai (cth: Sesudah makan)',
                                    med['method']!,
                                    required: false),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildTextField(
                                    'Durasi (cth: 3 hari)',
                                    med['duration']!,
                                    required: false),
                              ),
                            ],
                          )
                        ],
                      ),
                    );
                  }),
                  TextButton.icon(
                    onPressed: _addMedicine,
                    icon: const Icon(Icons.add, color: Color(0xFF2196F3)),
                    label: const Text('Tambah Obat',
                        style: TextStyle(color: Color(0xFF2196F3))),
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                      'Catatan Resep (Opsional)', _prescriptionNotesController,
                      required: false, maxLines: 2),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF45A5C7),
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Simpan & Selesaikan Konsultasi',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, color: Colors.white)),
                  )
                ],
              ),
            ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(title,
          style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F2646))),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller,
      {bool required = true,
      int maxLines = 1,
      TextInputType? keyboardType,
      List<TextInputFormatter>? inputFormatters,
      String? Function(String?)? validator}) {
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
      validator: validator ??
          (required
              ? (v) => v == null || v.trim().isEmpty ? 'Wajib diisi' : null
              : null),
    );
  }
}
