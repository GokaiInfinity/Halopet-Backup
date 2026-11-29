import 'dart:io';
import 'dart:ui' as ui;
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:image_picker/image_picker.dart';
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:permission_handler/permission_handler.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

bool _initialPermissionRequested = false;

/// Meminta izin kamera (dan mikrofon untuk video call/rekam video) secara otomatis
/// saat aplikasi pertama kali dibuka di Android/iOS.
Future<void> requestInitialCameraPermissionOnStartup() async {
  if (_initialPermissionRequested) return;
  if (kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS)) {
    return;
  }
  _initialPermissionRequested = true;
  try {
    final camStatus = await Permission.camera.status;
    if (!camStatus.isGranted) {
      await Permission.camera.request();
    }
    final micStatus = await Permission.microphone.status;
    if (!micStatus.isGranted) {
      await Permission.microphone.request();
    }
  } catch (_) {}
}

/// Memastikan izin kamera (`Permission.camera`) diberikan secara otomatis
/// sebelum membuka kamera di seluruh halaman aplikasi.
Future<bool> ensureCameraPermission({
  BuildContext? context,
  bool forVideo = false,
}) async {
  if (kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS)) {
    return true;
  }

  try {
    var status = await Permission.camera.status;
    if (!status.isGranted) {
      status = await Permission.camera.request();
    }

    if (forVideo && status.isGranted) {
      var micStatus = await Permission.microphone.status;
      if (!micStatus.isGranted) {
        await Permission.microphone.request();
      }
    }

    if (status.isGranted) {
      return true;
    }

    final ctx = context ??
        rootNavigatorKey.currentState?.overlay?.context ??
        rootNavigatorKey.currentContext;

    if (status.isPermanentlyDenied && ctx != null && ctx.mounted) {
      final openSettings = await showDialog<bool>(
        context: ctx,
        builder: (dialogCtx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.camera_alt_rounded, color: Color(0xFF45A5C7)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Izin Kamera Diperlukan',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: const Text(
            'Akses kamera telah ditolak secara permanen. Silakan aktifkan izin Kamera di Pengaturan Aplikasi agar dapat mengambil foto/video.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF45A5C7),
                foregroundColor: Colors.white,
              ),
              child: const Text('Buka Pengaturan'),
            ),
          ],
        ),
      );
      if (openSettings == true) {
        await openAppSettings();
      }
    } else if (ctx != null && ctx.mounted) {
      ScaffoldMessenger.of(ctx).showSnackBar(
        const SnackBar(
          content: Text(
              'Izin kamera diperlukan untuk mengambil foto. Silakan izinkan akses kamera.'),
          backgroundColor: Colors.orange,
        ),
      );
    }
    return false;
  } catch (_) {
    return true;
  }
}

/// Mendaftarkan:
/// 1. `WindowsWebcamCameraDelegate` pada Windows Desktop untuk menangkap foto langsung dari webcam.
/// 2. `_AutoPermissionImagePickerPlatform` sebagai pembungkus universal `ImagePickerPlatform.instance`
///    agar setiap pemanggilan `ImagePicker().pickImage(source: ImageSource.camera)` di seluruh
///    layar aplikasi otomatis meminta izin kamera (`Permission.camera.request()`).
/// 3. Permintaan izin kamera otomatis saat aplikasi dibuka di Android/iOS.
void registerWindowsCameraDelegate() {
  if (kIsWeb) return;

  final current = ImagePickerPlatform.instance;
  if (defaultTargetPlatform == TargetPlatform.windows) {
    if (current is CameraDelegatingImagePickerPlatform) {
      current.cameraDelegate = WindowsWebcamCameraDelegate();
    } else if (current is _AutoPermissionImagePickerPlatform) {
      final inner = current._inner;
      if (inner is CameraDelegatingImagePickerPlatform) {
        inner.cameraDelegate = WindowsWebcamCameraDelegate();
      }
    }
  }

  if (current is! _AutoPermissionImagePickerPlatform) {
    ImagePickerPlatform.instance = _AutoPermissionImagePickerPlatform(current);
  }

  if (!_initialPermissionRequested &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      requestInitialCameraPermissionOnStartup();
    });
  }
}

class _AutoPermissionImagePickerPlatform extends ImagePickerPlatform {
  final ImagePickerPlatform _inner;

  _AutoPermissionImagePickerPlatform(this._inner);

  @override
  bool supportsImageSource(ImageSource source) {
    return _inner.supportsImageSource(source);
  }

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    if (source == ImageSource.camera) {
      final granted = await ensureCameraPermission();
      if (!granted) return null;
    }
    return _inner.getImageFromSource(source: source, options: options);
  }

  @override
  Future<XFile?> getImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
  }) async {
    if (source == ImageSource.camera) {
      final granted = await ensureCameraPermission();
      if (!granted) return null;
    }
    // ignore: deprecated_member_use
    return _inner.getImage(
      source: source,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
      preferredCameraDevice: preferredCameraDevice,
    );
  }

  @override
  Future<PickedFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
  }) async {
    if (source == ImageSource.camera) {
      final granted = await ensureCameraPermission();
      if (!granted) return null;
    }
    // ignore: deprecated_member_use
    return _inner.pickImage(
      source: source,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
      preferredCameraDevice: preferredCameraDevice,
    );
  }

  @override
  Future<XFile?> getVideo({
    required ImageSource source,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    Duration? maxDuration,
  }) async {
    if (source == ImageSource.camera) {
      final granted = await ensureCameraPermission(forVideo: true);
      if (!granted) return null;
    }
    return _inner.getVideo(
      source: source,
      preferredCameraDevice: preferredCameraDevice,
      maxDuration: maxDuration,
    );
  }

  @override
  Future<PickedFile?> pickVideo({
    required ImageSource source,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    Duration? maxDuration,
  }) async {
    if (source == ImageSource.camera) {
      final granted = await ensureCameraPermission(forVideo: true);
      if (!granted) return null;
    }
    // ignore: deprecated_member_use
    return _inner.pickVideo(
      source: source,
      preferredCameraDevice: preferredCameraDevice,
      maxDuration: maxDuration,
    );
  }

  @override
  Future<List<XFile>> getMultiImageWithOptions({
    MultiImagePickerOptions options = const MultiImagePickerOptions(),
  }) {
    return _inner.getMultiImageWithOptions(options: options);
  }

  @override
  Future<List<XFile>?> getMultiImage({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
  }) {
    // ignore: deprecated_member_use
    return _inner.getMultiImage(
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
    );
  }

  @override
  Future<List<PickedFile>?> pickMultiImage({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
  }) {
    // ignore: deprecated_member_use
    return _inner.pickMultiImage(
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
    );
  }

  @override
  Future<List<XFile>> getMedia({required MediaOptions options}) {
    return _inner.getMedia(options: options);
  }

  @override
  Future<LostDataResponse> getLostData() {
    return _inner.getLostData();
  }

  @override
  Future<LostData> retrieveLostData() {
    // ignore: deprecated_member_use
    return _inner.retrieveLostData();
  }
}

class WindowsWebcamCameraDelegate extends ImagePickerCameraDelegate {
  @override
  Future<XFile?> takePhoto({
    ImagePickerCameraDelegateOptions options =
        const ImagePickerCameraDelegateOptions(),
  }) async {
    final ctx = rootNavigatorKey.currentState?.overlay?.context ??
        rootNavigatorKey.currentContext;
    if (ctx == null) {
      return ImagePicker().pickImage(source: ImageSource.gallery);
    }

    final result = await showDialog<XFile?>(
      context: ctx,
      barrierDismissible: false,
      builder: (_) => const _WebcamCaptureDialog(),
    );
    return result;
  }

  @override
  Future<XFile?> takeVideo({
    ImagePickerCameraDelegateOptions options =
        const ImagePickerCameraDelegateOptions(),
  }) async {
    return ImagePicker().pickVideo(source: ImageSource.gallery);
  }
}

class _WebcamCaptureDialog extends StatefulWidget {
  const _WebcamCaptureDialog();

  @override
  State<_WebcamCaptureDialog> createState() => _WebcamCaptureDialogState();
}

class _WebcamCaptureDialogState extends State<_WebcamCaptureDialog> {
  final GlobalKey _boundaryKey = GlobalKey();
  RtcEngine? _engine;
  bool _isReady = false;
  bool _isCapturing = false;
  String? _errorMsg;

  String get _appId =>
      dotenv.env['AGORA_APP_ID']?.trim() ?? '1e904bb7ecdd4888983aa1498b70b0ca';

  @override
  void initState() {
    super.initState();
    _initWebcam();
  }

  Future<void> _initWebcam() async {
    try {
      final engine = createAgoraRtcEngine();
      await engine.initialize(
        RtcEngineContext(
          appId: _appId,
          channelProfile: ChannelProfileType.channelProfileCommunication,
        ),
      );
      await engine.enableVideo();
      await engine.startPreview();
      if (mounted) {
        setState(() {
          _engine = engine;
          _isReady = true;
        });
      } else {
        await engine.stopPreview();
        await engine.release();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = 'Tidak dapat membuka kamera perangkat: $e';
        });
      }
    }
  }

  Future<void> _releaseEngine() async {
    final eng = _engine;
    _engine = null;
    if (eng != null) {
      try {
        await eng.stopPreview();
      } catch (_) {}
      try {
        await eng.release();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _releaseEngine();
    super.dispose();
  }

  Future<void> _capturePhoto() async {
    if (_isCapturing || !_isReady) return;
    setState(() => _isCapturing = true);

    try {
      final boundary = _boundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Preview kamera belum siap.');
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 1.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception('Gagal mengonversi gambar kamera.');
      }

      final bytes = byteData.buffer.asUint8List();
      final filePath =
          '${Directory.systemTemp.path}${Platform.pathSeparator}halopet_cam_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File(filePath);
      await file.writeAsBytes(bytes, flush: true);

      await _releaseEngine();
      if (mounted) {
        Navigator.of(context).pop(XFile(file.path));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isCapturing = false;
          _errorMsg = 'Gagal mengambil foto: $e';
        });
      }
    }
  }

  Future<void> _fallbackGallery() async {
    await _releaseEngine();
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (mounted) {
      Navigator.of(context).pop(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 540),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.camera_alt_rounded, color: Color(0xFF38BDF8)),
                      SizedBox(width: 10),
                      Text(
                        'Ambil Foto Kamera 📸',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () async {
                      await _releaseEngine();
                      if (context.mounted) Navigator.of(context).pop(null);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: double.infinity,
                    color: Colors.black,
                    child: _errorMsg != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.videocam_off_rounded,
                                      color: Colors.orangeAccent, size: 48),
                                  const SizedBox(height: 12),
                                  Text(
                                    _errorMsg!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        color: Colors.white70, fontSize: 13),
                                  ),
                                  const SizedBox(height: 16),
                                  OutlinedButton.icon(
                                    onPressed: _fallbackGallery,
                                    icon: const Icon(Icons.photo_library_outlined,
                                        color: Colors.white),
                                    label: const Text(
                                      'Pilih dari File / Galeri',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : (_isReady && _engine != null)
                            ? RepaintBoundary(
                                key: _boundaryKey,
                                child: AgoraVideoView(
                                  controller: VideoViewController(
                                    rtcEngine: _engine!,
                                    canvas: const VideoCanvas(uid: 0),
                                  ),
                                ),
                              )
                            : const Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircularProgressIndicator(
                                        color: Color(0xFF38BDF8)),
                                    SizedBox(height: 12),
                                    Text(
                                      'Menyalakan kamera...',
                                      style: TextStyle(
                                          color: Colors.white70, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: _fallbackGallery,
                    icon: const Icon(Icons.folder_open,
                        color: Colors.white70, size: 18),
                    label: const Text(
                      'Pilih File',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: (_isReady && !_isCapturing) ? _capturePhoto : null,
                    icon: const Icon(Icons.camera, color: Colors.white, size: 20),
                    label: Text(
                      _isCapturing ? 'Menyimpan...' : 'Jepret Foto',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF45A5C7),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
