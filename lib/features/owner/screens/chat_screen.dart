import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/common_widgets.dart';

import '../../../database/database_helper.dart';
import '../../../providers/auth_provider.dart';




class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.consultation});
  final Map<String, Object?> consultation;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  List<Map<String, Object?>> messages = [];
  final Map<String, Uint8List> _decodedImageCache = {};
  final text = TextEditingController();
  Timer? _timer;
  int _tick = 0;
  bool _isOtherPartyInChat = false;
  int _userId = 1;

  DateTime? get _endDateTime {
    return DatabaseHelper.getConsultationEndDateTime(widget.consultation);
  }

  String get _scheduleTime {
    return (widget.consultation['schedule_time'] ?? widget.consultation['time'])?.toString().trim() ?? '';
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

  bool get _isExpired {
    final status = widget.consultation['status']?.toString().toLowerCase();
    if (status == 'finished' || status == 'completed' || status == 'selesai' || status == 'cancelled' || status == 'refunded' || status == 'batal') return true;
    final endDt = _endDateTime;
    if (endDt != null) {
      return DateTime.now().isAfter(endDt);
    }
    if (messages.isEmpty) return false;
    final start = DateTime.tryParse(messages.first['created_at']?.toString() ?? '') ?? DateTime.now();
    final expiry = start.add(const Duration(minutes: 20));
    return DateTime.now().isAfter(expiry);
  }

  String get _remainingTime {
    final endDt = _endDateTime;
    if (endDt != null) {
      final diff = endDt.difference(DateTime.now());
      if (diff.isNegative) return '00:00';
      final m = diff.inMinutes;
      final s = (diff.inSeconds % 60).toString().padLeft(2, '0');
      if (m >= 60) {
        final h = m ~/ 60;
        final remM = (m % 60).toString().padLeft(2, '0');
        return '$h:$remM:$s';
      }
      return '${m.toString().padLeft(2, '0')}:$s';
    }
    if (messages.isEmpty) return '20:00';
    final start = DateTime.tryParse(messages.first['created_at']?.toString() ?? '') ?? DateTime.now();
    final expiry = start.add(const Duration(minutes: 20));
    final diff = expiry.difference(DateTime.now());
    if (diff.isNegative) return '00:00';
    final m = diff.inMinutes.toString().padLeft(2, '0');
    final s = (diff.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Widget _buildScheduleDeadlineBanner() {
    final scheduleTime = _scheduleTime;
    final deadlineFormatted = _deadlineFormatted;
    final endDt = _endDateTime;
    final now = DateTime.now();
    final isExpired = _isExpired || (endDt != null && now.isAfter(endDt));
    final remaining = _remainingTime;
    final isWarning = !isExpired && endDt != null && endDt.difference(now).inMinutes < 5;

    final bgColor = isExpired
        ? const Color(0xFFFEE2E2)
        : (isWarning ? const Color(0xFFFEF3C7) : const Color(0xFFEBF5FF));
    final borderColor = isExpired
        ? const Color(0xFFFCA5A5)
        : (isWarning ? const Color(0xFFFCD34D) : const Color(0xFFBFDBFE));
    final textColor = isExpired
        ? const Color(0xFFB91C1C)
        : (isWarning ? const Color(0xFFB45309) : const Color(0xFF1D4ED8));
    final icon = isExpired
        ? Icons.timer_off_outlined
        : (isWarning
            ? Icons.hourglass_bottom_rounded
            : Icons.access_time_filled_rounded);

    final badgeColor = isExpired
        ? const Color(0xFFDC2626)
        : (isWarning ? const Color(0xFFD97706) : const Color(0xFF2563EB));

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
                        isExpired ? 'Waktu Habis' : 'Sisa: $remaining',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                if (scheduleTime.isNotEmpty) ...[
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

  @override
  void initState() {
    super.initState();
    _userId = context.read<AuthProvider>().user?.id ?? 1;
    final cid = widget.consultation['id'] as int? ?? widget.consultation['consultation_id'] as int? ?? 0;
    DatabaseHelper.instance.updateChatPresence(cid, _userId, true);
    load();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _tick++;
      if (_tick % 2 == 0) {
        load();
      }
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    final cid = widget.consultation['id'] as int? ?? widget.consultation['consultation_id'] as int? ?? 0;
    DatabaseHelper.instance.updateChatPresence(cid, _userId, false);
    text.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final cid = widget.consultation['id'] as int? ?? widget.consultation['consultation_id'] as int? ?? 0;
    await DatabaseHelper.instance.updateChatPresence(cid, _userId, true);
    final newMessages = await DatabaseHelper.instance.getMessages(cid);
    final otherInChat = !_isExpired && await DatabaseHelper.instance.isOtherPartyInChat(cid, _userId);
    if (mounted) {
      setState(() {
        messages = newMessages;
        _isOtherPartyInChat = otherInChat;
      });
    }
  }

  Future<void> send() async {
    if (text.text.trim().isEmpty) return;
    final cid = widget.consultation['id'] as int? ?? widget.consultation['consultation_id'] as int? ?? 0;
    await DatabaseHelper.instance.addMessage(
        cid,
        context.read<AuthProvider>().user!.id, text.text.trim());
    text.clear();
    await load();
  }

  Future<void> sendImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      XFile? pickedFile;
      try {
        pickedFile = await picker.pickImage(source: source, imageQuality: 50);
      } catch (e) {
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

        await DatabaseHelper.instance.addMessage(widget.consultation['id'] as int,
            context.read<AuthProvider>().user!.id, '[IMAGE]$base64String');
        await load();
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

  @override
  Widget build(BuildContext context) {
    final me = context.read<AuthProvider>().user!.id;
    return Scaffold(
        appBar: AppBar(
            title:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${widget.consultation['doctor_name'] ?? 'Konsultasi'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          Text('${widget.consultation['pet_name'] ?? ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.muted))
        ]),
          actions: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 16),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _isExpired ? Colors.red.shade50 : Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _isExpired ? Colors.red.shade200 : Colors.blue.shade200)
                ),
                child: Text(
                  _isExpired ? 'Waktu Habis' : _remainingTime,
                  style: TextStyle(
                    color: _isExpired ? Colors.red : Colors.blue,
                    fontWeight: FontWeight.bold,
                    fontSize: 12
                  )
                )
              )
            )
          ]
        ),
        body: Column(children: [
          _buildScheduleDeadlineBanner(),
          Expanded(
              child: messages.isEmpty
                  ? const EmptyState(
                      title: 'Belum ada pesan',
                      message: 'Kirim pesan pertama kepada dokter.',
                      icon: Icons.forum_outlined)
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length + ((!_isExpired && _isOtherPartyInChat && messages.isNotEmpty && messages.last['sender_id'] == me) ? 1 : 0),
                      itemBuilder: (_, i) {
                        final showWaiting = !_isExpired && _isOtherPartyInChat && messages.isNotEmpty && messages.last['sender_id'] == me;
                        if (showWaiting && i == messages.length) {
                          return const WaitingIndicator();
                        }
                        final m = messages[i];
                        final mine = m['sender_id'] == me;
                        final msgText = m['message'].toString();
                        final isImage = msgText.startsWith('[IMAGE]');
                        return Align(
                            alignment: mine
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: GestureDetector(
                                onLongPress: mine ? () {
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
                                            await DatabaseHelper.instance.deleteMessage(m['id'] as int);
                                            await load();
                                          }, 
                                          child: const Text('Tarik Pesan', style: TextStyle(color: Colors.red))
                                        ),
                                      ],
                                    ),
                                  );
                                } : null,
                                child: Container(
                                    margin: const EdgeInsets.only(bottom: 9),
                                    padding: isImage
                                        ? EdgeInsets.zero
                                        : const EdgeInsets.symmetric(
                                            horizontal: 14, vertical: 11),
                                    constraints:
                                        const BoxConstraints(maxWidth: 290),
                                    decoration: BoxDecoration(
                                        color: isImage
                                            ? Colors.transparent
                                            : (mine
                                                ? AppColors.primary
                                                : Colors.white),
                                        borderRadius: BorderRadius.circular(16)),
                                    child: isImage
                                        ? Builder(builder: (context) {
                                            final rawB64 =
                                                msgText.startsWith('[IMAGE]:')
                                                    ? msgText.substring(8)
                                                    : msgText.substring(7);
                                            final imageBytes =
                                                _decodedImageCache.putIfAbsent(
                                              '${m['id'] ?? msgText.hashCode}_${msgText.length}',
                                              () => base64Decode(rawB64),
                                            );
                                            final maxW = math.min(
                                              MediaQuery.sizeOf(context).width *
                                                  0.72,
                                              290.0,
                                            );
                                            return GestureDetector(
                                              onTap: () =>
                                                  showChatImagePreviewDialog(
                                                context,
                                                imageBytes,
                                              ),
                                              child: ConstrainedBox(
                                                constraints: BoxConstraints(
                                                  maxWidth: maxW,
                                                  maxHeight: 340,
                                                ),
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                  child: Image.memory(
                                                    imageBytes,
                                                    fit: BoxFit.contain,
                                                    gaplessPlayback: true,
                                                  ),
                                                ),
                                              ),
                                            );
                                          })
                                        : Text(msgText,
                                            style: TextStyle(
                                                color: mine
                                                    ? Colors.white
                                                    : AppColors.text)))));
                      })),
          SafeArea(
              top: false,
              child: _isExpired 
                ? Container(
                    padding: const EdgeInsets.all(16),
                    width: double.infinity,
                    color: Colors.grey.shade100,
                    alignment: Alignment.center,
                    child: const Text('Sesi konsultasi telah berakhir.', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.bold))
                  )
                : Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    IconButton(
                        onPressed: () => sendImage(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt,
                            color: AppColors.muted)),
                    IconButton(
                        onPressed: () => sendImage(ImageSource.gallery),
                        icon: const Icon(Icons.image, color: AppColors.muted)),
                    const SizedBox(width: 4),
                    Expanded(
                        child: TextField(
                            controller: text,
                            decoration: const InputDecoration(
                                hintText: 'Tulis pesan...', isDense: true))),
                    const SizedBox(width: 8),
                    IconButton.filled(
                        onPressed: send, icon: const Icon(Icons.send))
                  ])))
        ]));
  }
}

class WaitingIndicator extends StatefulWidget {
  const WaitingIndicator({super.key});
  @override
  State<WaitingIndicator> createState() => _WaitingIndicatorState();
}

class _WaitingIndicatorState extends State<WaitingIndicator> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();
  }
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 9, top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            return AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                return Opacity(
                  opacity: (math.sin((_controller.value * 2 * math.pi) - (index * math.pi / 3)) + 1) / 2 * 0.7 + 0.3,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: AppColors.muted,
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              },
            );
          }),
        ),
      ),
    );
  }
}

/// Membuka tampilan detail gambar layar penuh dengan fitur zoom & geser.
Future<void> showChatImagePreviewDialog(
  BuildContext context,
  Uint8List imageBytes,
) {
  return showDialog<void>(
    context: context,
    useSafeArea: false,
    barrierColor: Colors.black87,
    builder: (dialogCtx) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 5.0,
              child: Center(
                child: Image.memory(
                  imageBytes,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Detail Gambar (Cubit/scroll untuk zoom)',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
