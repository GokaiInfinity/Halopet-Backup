import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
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
                minimumSize: const Size(0, 44),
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
      if (_useInAppCamera) return WindowsWebcamCameraDelegate().takePhoto();
    }
    return _inner.getImageFromSource(source: source, options: options);
  }

  /// Android memakai kamera di dalam aplikasi (paket `camera`), bukan intent
  /// ke aplikasi kamera HP yang bisa membuat aplikasi crash/restart.
  bool get _useInAppCamera =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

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
      if (_useInAppCamera) return WindowsWebcamCameraDelegate().takePhoto();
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

class _WebcamCaptureDialogState extends State<_WebcamCaptureDialog>
    with WidgetsBindingObserver {
  static const MethodChannel _cameraUtilsChannel =
      MethodChannel('com.example.halopet_mobile/camera_utils');

  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _selectedCameraIndex = 0;
  int _displayRotationDegrees = 0;
  int _androidSdkInt = 30;
  bool _isReady = false;
  bool _isCapturing = false;
  bool _isClosing = false;
  int _quarterTurns = 0;
  String? _errorMsg;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initWebcam();
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (_isAndroid) {
      _refreshDisplayInfo();
      Future.delayed(const Duration(milliseconds: 120), () {
        if (mounted) _refreshDisplayInfo();
      });
    }
  }

  Future<void> _refreshDisplayInfo() async {
    if (!_isAndroid) return;
    try {
      final info =
          await _cameraUtilsChannel.invokeMapMethod<String, dynamic>('getDisplayInfo');
      if (info == null || !mounted) return;
      final rot = (info['displayRotation'] as num?)?.toInt() ?? 0;
      final sdk = (info['sdkInt'] as num?)?.toInt() ?? 30;
      if (rot != _displayRotationDegrees || sdk != _androidSdkInt) {
        setState(() {
          _displayRotationDegrees = rot;
          _androidSdkInt = sdk;
        });
      }
    } catch (_) {}
  }

  DeviceOrientation _deviceOrientationFromDisplayRotation(int degrees) {
    switch (degrees % 360) {
      case 90:
        return DeviceOrientation.landscapeLeft;
      case 180:
        return DeviceOrientation.portraitDown;
      case 270:
        return DeviceOrientation.landscapeRight;
      default:
        return DeviceOrientation.portraitUp;
    }
  }

  Future<void> _initWebcam({int? cameraIndex}) async {
    try {
      if (_isAndroid) {
        await _refreshDisplayInfo();
      }
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }
      if (_cameras.isEmpty) {
        throw Exception('Kamera tidak ditemukan pada perangkat ini.');
      }

      if (cameraIndex != null) {
        _selectedCameraIndex = cameraIndex % _cameras.length;
      } else {
        final backIdx = _cameras.indexWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
        );
        _selectedCameraIndex = backIdx >= 0 ? backIdx : 0;
      }

      await _releaseEngine();

      final controller = CameraController(
        _cameras[_selectedCameraIndex],
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _isReady = true;
        _errorMsg = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = 'Tidak dapat membuka kamera perangkat: $e';
        });
      }
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isCapturing) return;
    setState(() {
      _isReady = false;
      _quarterTurns = 0;
    });
    await _initWebcam(cameraIndex: _selectedCameraIndex + 1);
  }

  Future<void> _releaseEngine({bool closing = false}) async {
    final c = _controller;
    _controller = null;
    _isReady = false;
    if (closing) _isClosing = true;
    if (mounted) {
      setState(() {});
      // Pastikan CameraPreview sudah dilepas dari widget tree sebelum dispose()
      // agar ValueListenableBuilder tidak memanggil buildPreview() pada controller yang sudah disposed.
      try {
        await WidgetsBinding.instance.endOfFrame;
      } catch (_) {}
    }
    try {
      await c?.dispose();
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final c = _controller;
    _controller = null;
    c?.dispose();
    super.dispose();
  }

  /// Menghitung rotasi pratinjau Android secara akurat berdasarkan
  /// `sensorOrientation` dan `Display.getRotation()`, melewati bug `~/ 4`
  /// dan asumsi portrait-lock pada plugin `camera_android_camerax 0.6.10+3`.
  Widget _buildCameraPreviewWidget(CameraController controller) {
    if (!controller.value.isInitialized) {
      return const SizedBox.shrink();
    }
    if (!_isAndroid) {
      return Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: RotatedBox(
            quarterTurns: _quarterTurns,
            child: CameraPreview(controller),
          ),
        ),
      );
    }

    final sensor = controller.description.sensorOrientation;
    final isFront =
        controller.description.lensDirection == CameraLensDirection.front;

    final int autoTurns;
    if (_androidSdkInt < 29) {
      // Android < 10 (SurfaceTexture sudah pre-transformed ke ROTATION_0)
      autoTurns = ((360 - _displayRotationDegrees) % 360) ~/ 90;
    } else {
      // Android 10+ (ImageReaderSurfaceProducer): rumus resmi Camera2/CameraX
      final degrees = isFront
          ? (sensor + _displayRotationDegrees) % 360
          : (sensor - _displayRotationDegrees + 360) % 360;
      autoTurns = degrees ~/ 90;
    }

    final totalTurns = (autoTurns + _quarterTurns) % 4;
    final previewSize = controller.value.previewSize;
    final rawRatio = (previewSize != null && previewSize.height > 0)
        ? (previewSize.width / previewSize.height)
        : (4.0 / 3.0);
    final displayRatio = totalTurns.isEven ? rawRatio : (1.0 / rawRatio);

    return Center(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: AspectRatio(
          aspectRatio: displayRatio,
          child: RotatedBox(
            quarterTurns: totalTurns,
            child: Texture(textureId: controller.cameraId),
          ),
        ),
      ),
    );
  }

  /// Memutar hasil foto sesuai tombol "Putar" (kelipatan 90 derajat).
  Future<String> _rotateSavedPhoto(String path, int turns) async {
    try {
      final bytes = await File(path).readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return path;
      final baked = img.bakeOrientation(decoded);
      final rotated = img.copyRotate(baked, angle: 90 * turns);
      final out = '${path}_rot.jpg';
      await File(out).writeAsBytes(img.encodeJpg(rotated, quality: 90));
      return out;
    } catch (_) {
      return path;
    }
  }

  Future<void> _capturePhoto() async {
    final c = _controller;
    if (_isCapturing || !_isReady || c == null) return;
    setState(() => _isCapturing = true);
    try {
      if (_isAndroid) {
        await _refreshDisplayInfo();
        try {
          await c.lockCaptureOrientation(
            _deviceOrientationFromDisplayRotation(_displayRotationDegrees),
          );
        } catch (_) {}
      }
      final shot = await c.takePicture();
      var path = shot.path;
      if (_quarterTurns % 4 != 0) {
        path = await _rotateSavedPhoto(shot.path, _quarterTurns % 4);
      }
      await _releaseEngine(closing: true);
      if (mounted) Navigator.of(context).pop(XFile(path));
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
    await _releaseEngine(closing: true);
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (mounted) {
      Navigator.of(context).pop(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final isCompact = screenSize.width < 480;
    final isShortScreen = screenSize.height < 540;
    final maxDialogHeight = isShortScreen
        ? screenSize.height * 0.92
        : (isCompact ? (screenSize.height * 0.80).clamp(420.0, 660.0) : 580.0);
    final maxDialogWidth =
        isCompact ? screenSize.width - 28 : 540.0;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: isCompact ? 14 : 32,
        vertical: isShortScreen ? 12 : 20,
      ),
      backgroundColor: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxDialogWidth,
          maxHeight: maxDialogHeight,
        ),
        child: Padding(
          padding: EdgeInsets.all(isCompact ? 14 : 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.camera_alt_rounded,
                      color: Color(0xFF38BDF8)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Ambil Foto Kamera 📸',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isCompact ? 15.5 : 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_cameras.length > 1)
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                              minWidth: 36, minHeight: 36),
                          tooltip: 'Ganti Kamera',
                          icon: const Icon(Icons.cameraswitch_rounded,
                              color: Colors.white70),
                          onPressed: _isReady && !_isCapturing
                              ? _switchCamera
                              : null,
                        ),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints:
                            const BoxConstraints(minWidth: 36, minHeight: 36),
                        icon: const Icon(Icons.close, color: Colors.white70),
                        onPressed: () async {
                          await _releaseEngine(closing: true);
                          if (context.mounted) Navigator.of(context).pop(null);
                        },
                      ),
                    ],
                  ),
                ],
              ),
              SizedBox(height: isShortScreen ? 8 : 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: double.infinity,
                    color: (_isReady && _controller != null && _errorMsg == null)
                        ? Colors.transparent
                        : Colors.black,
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
                                    style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(0, 44)),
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
                        : _isClosing
                            ? const Center(
                                child: CircularProgressIndicator(
                                    color: Color(0xFF38BDF8)),
                              )
                            : (_isReady && _controller != null)
                                ? _buildCameraPreviewWidget(_controller!)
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
              SizedBox(height: isShortScreen ? 10 : 14),
              Row(
                children: [
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 36, minHeight: 36),
                    tooltip: 'Putar',
                    onPressed: _isReady
                        ? () => setState(
                            () => _quarterTurns = (_quarterTurns + 1) % 4)
                        : null,
                    icon: const Icon(Icons.screen_rotation_alt_rounded,
                        color: Colors.white70),
                  ),
                  Flexible(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: EdgeInsets.symmetric(
                            horizontal: isCompact ? 8 : 12, vertical: 6),
                      ),
                      onPressed: _fallbackGallery,
                      icon: const Icon(Icons.folder_open,
                          color: Colors.white70, size: 18),
                      label: Text(
                        isCompact ? 'Galeri' : 'Pilih File',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 13),
                      ),
                    ),
                  ),
                  const Spacer(),
                  Flexible(
                    flex: 2,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: ElevatedButton.icon(
                        onPressed:
                            (_isReady && !_isCapturing) ? _capturePhoto : null,
                        icon: const Icon(Icons.camera,
                            color: Colors.white, size: 18),
                        label: Text(
                          _isCapturing ? 'Menyimpan...' : 'Jepret Foto',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: isCompact ? 13.5 : 15,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                          backgroundColor: const Color(0xFF45A5C7),
                          padding: EdgeInsets.symmetric(
                              horizontal: isCompact ? 14 : 22,
                              vertical: isCompact ? 10 : 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                        ),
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
