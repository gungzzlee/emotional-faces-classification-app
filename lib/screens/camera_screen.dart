import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:emotional_face_classification/models/classification_result.dart';
import 'package:emotional_face_classification/providers/history_provider.dart';
import 'package:emotional_face_classification/screens/classification_result_screen.dart';
import 'package:emotional_face_classification/services/emotion_classifier_service.dart';
import 'package:emotional_face_classification/theme/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const double _confidentThreshold = 0.55;
  static const Duration _frameThrottle = Duration(milliseconds: 220);
  static const Duration _snapshotCooldown = Duration(milliseconds: 2200);
  static const Duration _emotionChangeCooldown = Duration(milliseconds: 500);
  static const Duration _popupAutoDismissDelay = Duration(seconds: 6);
  static const int _maxMissedFaceFrames = 2;
  static const int _maxQueuedPopups = 4;

  final EmotionClassifierService _classifier = EmotionClassifierService();
  final ImagePicker _picker = ImagePicker();

  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  int _selectedCameraIndex = 0;
  FlashMode _flashMode = FlashMode.off;

  bool _isInitializing = true;
  bool _isCapturing = false;
  bool _isRealtimeEnabled = true;
  bool _isStreaming = false;
  bool _isProcessingFrame = false;
  String? _errorMessage;

  DateTime _lastFrameTime = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastPopupTime = DateTime.fromMillisecondsSinceEpoch(0);
  EmotionLabel? _lastPopupEmotion;
  int _missedFaceFrames = 0;
  int? _lastTrackingId;
  Rect? _lastNormalizedFaceBox;
  double? _lastYaw;
  double? _lastRoll;

  ClassificationResult? _liveResult;
  Map<EmotionLabel, double>? _smoothedScores;
  final List<ClassificationResult> _pendingPopups = [];
  final Set<String> _savedPopupIds = {};
  final Map<String, Timer> _popupTimers = {};

  late final AnimationController _scanAnimController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scanAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _classifier.warmUp();
    _setupCameras();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive) {
      _stopRealtimeStream();
      controller.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initializeCamera(_cameras[_selectedCameraIndex]);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final timer in _popupTimers.values) {
      timer.cancel();
    }
    _popupTimers.clear();
    _scanAnimController.dispose();
    _stopRealtimeStream();
    _controller?.dispose();
    _classifier.dispose();
    super.dispose();
  }

  bool get _isFrontCamera =>
      _cameras.isNotEmpty &&
      _cameras[_selectedCameraIndex].lensDirection == CameraLensDirection.front;

  Future<void> _setupCameras() async {
    setState(() {
      _isInitializing = true;
      _errorMessage = null;
    });

    try {
      final cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) {
        setState(() {
          _isInitializing = false;
          _errorMessage = 'Kamera tidak ditemukan pada perangkat ini.';
        });
        return;
      }

      final frontIndex = cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
      );
      _cameras = cameras;
      _selectedCameraIndex = frontIndex >= 0 ? frontIndex : 0;

      await _initializeCamera(_cameras[_selectedCameraIndex]);
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage = _friendlyCameraError(e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage =
            'Izin kamera ditolak atau kamera sedang digunakan aplikasi lain.';
      });
    }
  }

  Future<void> _initializeCamera(CameraDescription description) async {
    await _stopRealtimeStream();
    final oldController = _controller;

    final newController = CameraController(
      description,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: !kIsWeb && Platform.isIOS
          ? ImageFormatGroup.bgra8888
          : ImageFormatGroup.yuv420,
    );

    _controller = newController;
    await oldController?.dispose();

    try {
      await newController.initialize();
      await newController.setFlashMode(_flashMode).catchError((_) {});
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage = null;
      });
      if (_isRealtimeEnabled) {
        await _startRealtimeStream();
      }
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage = _friendlyCameraError(e);
      });
    }
  }

  Future<void> _startRealtimeStream() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isStreaming) {
      return;
    }

    try {
      await controller.startImageStream(_onCameraFrame);
      if (mounted) {
        setState(() => _isStreaming = true);
      }
    } catch (_) {
      // Some platforms (e.g. web or simulators) may not support image stream.
    }
  }

  Future<void> _stopRealtimeStream() async {
    final controller = _controller;
    if (controller == null || !_isStreaming) return;
    _isStreaming = false;
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (_) {}
  }

  void _resetTrackingState() {
    _smoothedScores = null;
    _lastTrackingId = null;
    _lastNormalizedFaceBox = null;
    _lastYaw = null;
    _lastRoll = null;
    _missedFaceFrames = 0;
  }

  bool _didPoseOrFaceShift(ClassificationResult next) {
    if (next.faceTrackingId != null &&
        _lastTrackingId != null &&
        next.faceTrackingId != _lastTrackingId) {
      return true;
    }

    final nextBox = next.normalizedFaceBox;
    final prevBox = _lastNormalizedFaceBox;
    if (nextBox != null && prevBox != null) {
      final dx = (nextBox.center.dx - prevBox.center.dx).abs();
      final dy = (nextBox.center.dy - prevBox.center.dy).abs();
      if (dx > 0.18 || dy > 0.18) {
        return true;
      }
    }

    if (next.headEulerAngleY != null &&
        _lastYaw != null &&
        (next.headEulerAngleY! - _lastYaw!).abs() > 16.0) {
      return true;
    }
    if (next.headEulerAngleZ != null &&
        _lastRoll != null &&
        (next.headEulerAngleZ! - _lastRoll!).abs() > 16.0) {
      return true;
    }

    return false;
  }

  void _onCameraFrame(CameraImage image) {
    if (!_isRealtimeEnabled || _isProcessingFrame || _isCapturing) return;

    final now = DateTime.now();
    if (now.difference(_lastFrameTime) < _frameThrottle) return;

    _lastFrameTime = now;
    _isProcessingFrame = true;

    final sensorOrientation = _cameras.isNotEmpty
        ? _cameras[_selectedCameraIndex].sensorOrientation
        : 0;
    final isFront = _isFrontCamera;

    _classifier
        .classifyCameraFrame(
      image: image,
      sensorOrientation: sensorOrientation,
      isFrontCamera: isFront,
    )
        .then((result) {
      _isProcessingFrame = false;
      if (!mounted) return;

      if (result == null) {
        _missedFaceFrames++;
        if (_missedFaceFrames >= _maxMissedFaceFrames) {
          _resetTrackingState();
          if (_liveResult != null) {
            setState(() => _liveResult = null);
          }
        }
        return;
      }

      _missedFaceFrames = 0;
      if (_didPoseOrFaceShift(result)) {
        // Clear old smoothed scores when pose/face jumps so the new
        // expression is classified immediately without lag.
        _smoothedScores = null;
      }

      _lastTrackingId = result.faceTrackingId ?? _lastTrackingId;
      _lastNormalizedFaceBox = result.normalizedFaceBox;
      _lastYaw = result.headEulerAngleY;
      _lastRoll = result.headEulerAngleZ;

      final smoothed = smoothEmotionScores(
        previous: _smoothedScores,
        current: result.scores,
        alpha: 0.65,
      );
      _smoothedScores = smoothed;
      final sorted = smoothed.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final top = sorted.first;
      final smoothedResult = ClassificationResult(
        id: result.id,
        emotion: top.key,
        confidence: top.value,
        scores: smoothed,
        imageBase64: result.imageBase64,
        createdAt: result.createdAt,
        source: result.source,
        normalizedFaceBox: result.normalizedFaceBox,
        faceTrackingId: result.faceTrackingId,
        headEulerAngleY: result.headEulerAngleY,
        headEulerAngleZ: result.headEulerAngleZ,
      );

      setState(() {
        _liveResult = smoothedResult;
      });

      final elapsedSincePopup = DateTime.now().difference(_lastPopupTime);
      final emotionChanged = _lastPopupEmotion != smoothedResult.emotion;

      if (smoothedResult.confidence >= _confidentThreshold &&
          (elapsedSincePopup >= _snapshotCooldown ||
              (emotionChanged && elapsedSincePopup >= _emotionChangeCooldown))) {
        _lastPopupTime = DateTime.now();
        _lastPopupEmotion = smoothedResult.emotion;
        _enqueueNotificationPopup(smoothedResult);
      }
    }).catchError((_) {
      _isProcessingFrame = false;
    });
  }

  void _enqueueNotificationPopup(ClassificationResult result) {
    setState(() {
      _pendingPopups.insert(0, result);
      if (_pendingPopups.length > _maxQueuedPopups) {
        final removed = _pendingPopups.sublist(_maxQueuedPopups);
        for (final item in removed) {
          _popupTimers.remove(item.id)?.cancel();
        }
        _pendingPopups.removeRange(_maxQueuedPopups, _pendingPopups.length);
      }
    });

    _popupTimers[result.id] = Timer(_popupAutoDismissDelay, () {
      if (!mounted || _savedPopupIds.contains(result.id)) return;
      _dismissPopup(result.id);
    });
  }

  Future<void> _savePopupToHistory(ClassificationResult item) async {
    _popupTimers.remove(item.id)?.cancel();
    HapticFeedback.mediumImpact();
    await ref.read(historyProvider.notifier).addResult(item);
    if (!mounted) return;

    setState(() {
      _savedPopupIds.add(item.id);
    });

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${item.emotion.displayTitle} (${(item.confidence * 100).toStringAsFixed(0)}%) disimpan ke History.',
          ),
        ),
      );

    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        _pendingPopups.removeWhere((e) => e.id == item.id);
      });
    });
  }

  void _dismissPopup(String id) {
    _popupTimers.remove(id)?.cancel();
    setState(() {
      _pendingPopups.removeWhere((e) => e.id == id);
    });
  }

  Future<void> _saveCurrentLiveDetection() async {
    final current = _liveResult;
    if (current != null) {
      await _savePopupToHistory(current);
      return;
    }

    // Fallback: take a manual snapshot if stream hasn't produced a frame yet
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _isCapturing) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tunggu sebentar hingga kamera mendeteksi wajah.'),
        ),
      );
      return;
    }

    setState(() => _isCapturing = true);
    try {
      await _stopRealtimeStream();
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      final result = await _classifier.classifyImage(
        bytes: bytes,
        source: CaptureSource.camera,
        simulatedDelay: Duration.zero,
      );
      await ref.read(historyProvider.notifier).addResult(result);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${result.emotion.displayTitle} disimpan ke History.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan snapshot: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
        if (_isRealtimeEnabled) {
          _startRealtimeStream();
        }
      }
    }
  }

  Future<void> _toggleRealtime() async {
    HapticFeedback.selectionClick();
    final next = !_isRealtimeEnabled;
    setState(() {
      _isRealtimeEnabled = next;
      if (!next) {
        _resetTrackingState();
        _liveResult = null;
      }
    });
    if (next) {
      await _startRealtimeStream();
    } else {
      await _stopRealtimeStream();
    }
  }

  String _friendlyCameraError(CameraException e) {
    if (e.code.toLowerCase().contains('access')) {
      return 'Akses kamera belum diizinkan. Aktifkan izin kamera di pengaturan perangkat atau pilih foto dari galeri.';
    }
    return e.description ?? 'Gagal mengaktifkan kamera.';
  }

  Future<void> _toggleCamera() async {
    if (_cameras.length < 2 || _isInitializing) return;
    HapticFeedback.selectionClick();
    setState(() {
      _isInitializing = true;
      _liveResult = null;
      _resetTrackingState();
      _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
    });
    await _initializeCamera(_cameras[_selectedCameraIndex]);
  }

  Future<void> _toggleFlash() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    final nextMode = switch (_flashMode) {
      FlashMode.off => FlashMode.auto,
      FlashMode.auto => FlashMode.torch,
      _ => FlashMode.off,
    };

    try {
      await controller.setFlashMode(nextMode);
      HapticFeedback.selectionClick();
      if (mounted) {
        setState(() => _flashMode = nextMode);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Flash tidak tersedia pada lensa ini.'),
        ),
      );
    }
  }

  Future<void> _capturePhoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isCapturing) {
      return;
    }

    HapticFeedback.mediumImpact();
    setState(() => _isCapturing = true);

    try {
      await _stopRealtimeStream();
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ClassificationResultScreen(
            imageBytes: bytes,
            source: CaptureSource.camera,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengambil foto: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
        if (_isRealtimeEnabled) {
          _startRealtimeStream();
        }
      }
    }
  }

  Future<void> _pickFromGallery() async {
    HapticFeedback.lightImpact();
    try {
      await _stopRealtimeStream();
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1440,
        maxHeight: 1440,
        imageQuality: 92,
      );
      if (picked == null || !mounted) {
        if (mounted && _isRealtimeEnabled) _startRealtimeStream();
        return;
      }
      final bytes = await picked.readAsBytes();
      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ClassificationResultScreen(
            imageBytes: bytes,
            source: CaptureSource.upload,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuka galeri: $e')),
      );
    } finally {
      if (mounted && _isRealtimeEnabled) {
        _startRealtimeStream();
      }
    }
  }

  IconData get _flashIcon => switch (_flashMode) {
        FlashMode.auto => Icons.flash_auto_rounded,
        FlashMode.torch => Icons.flash_on_rounded,
        _ => Icons.flash_off_rounded,
      };

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.black,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.black,
        body: SafeArea(
          child: Column(
            children: [
              // Top HUD Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _CircleHudButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: GestureDetector(
                        onTap: _toggleRealtime,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.darkCard,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: _isRealtimeEnabled
                                  ? AppColors.lime.withValues(alpha: 0.6)
                                  : AppColors.darkCardBorder,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _errorMessage != null
                                      ? Colors.redAccent
                                      : (_isRealtimeEnabled
                                          ? AppColors.lime
                                          : AppColors.mutedText),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  _isRealtimeEnabled
                                      ? 'Realtime AI ON'
                                      : 'Realtime Paused',
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.mediaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _CircleHudButton(
                          icon: _flashIcon,
                          isActive: _flashMode != FlashMode.off,
                          onTap: _toggleFlash,
                        ),
                        const SizedBox(width: 8),
                        _CircleHudButton(
                          icon: Icons.cameraswitch_rounded,
                          isEnabled: _cameras.length > 1,
                          onTap: _toggleCamera,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Viewfinder Frame with Top-Right Stacked Notification Queue
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(32),
                    child: Container(
                      width: double.infinity,
                      color: AppColors.darkSurface,
                      child: _buildViewfinderContent(),
                    ),
                  ),
                ),
              ),

              // Bottom Action Bar: Upload | Shutter | Simpan
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _LabeledHudAction(
                      icon: Icons.photo_library_outlined,
                      label: 'Upload',
                      onTap: _pickFromGallery,
                    ),

                    // Tactile Lime Shutter Button
                    GestureDetector(
                      onTap: _capturePhoto,
                      child: AnimatedScale(
                        scale: _isCapturing ? 0.9 : 1.0,
                        duration: const Duration(milliseconds: 120),
                        child: Container(
                          width: 80,
                          height: 80,
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.white,
                              width: 3,
                            ),
                          ),
                          child: Container(
                            decoration: const BoxDecoration(
                              color: AppColors.lime,
                              shape: BoxShape.circle,
                            ),
                            child: _isCapturing
                                ? const Center(
                                    child: SizedBox(
                                      width: 26,
                                      height: 26,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.8,
                                        color: AppColors.black,
                                      ),
                                    ),
                                  )
                                : const Icon(
                                    Icons.camera_alt_rounded,
                                    color: AppColors.black,
                                    size: 32,
                                  ),
                          ),
                        ),
                      ),
                    ),

                    _LabeledHudAction(
                      icon: Icons.bookmark_add_rounded,
                      label: 'Simpan',
                      accent: _liveResult != null,
                      onTap: _saveCurrentLiveDetection,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildViewfinderContent() {
    if (_isInitializing) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppColors.lime),
            const SizedBox(height: 14),
            Text(
              'Menyiapkan Kamera...',
              style: AppTextStyles.mediaSans(
                fontSize: 15,
                color: AppColors.white,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null ||
        _controller == null ||
        !_controller!.value.isInitialized) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: AppColors.lime,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.videocam_off_rounded,
                color: AppColors.black,
                size: 34,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Kamera Tidak Tersedia',
              textAlign: TextAlign.center,
              style: AppTextStyles.ribeye(
                fontSize: 26,
                color: AppColors.white,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _errorMessage ?? 'Kamera belum dapat diakses saat ini.',
              textAlign: TextAlign.center,
              style: AppTextStyles.mediaSans(
                fontSize: 14,
                color: AppColors.mutedText,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: _setupCameras,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.white,
                    side: const BorderSide(color: AppColors.darkCardBorder),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: const Text('Coba Lagi'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _pickFromGallery,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.lime,
                    foregroundColor: AppColors.black,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: Text(
                    'Upload Foto',
                    style: AppTextStyles.mediaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        // Live Camera Preview
        FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: _controller!.value.previewSize?.height ?? 720,
            height: _controller!.value.previewSize?.width ?? 1280,
            child: CameraPreview(_controller!),
          ),
        ),

        // Subtle dark vignette at edges so HUD & reticle stand out
        IgnorePointer(
          child: Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 0.92,
                colors: [
                  Colors.transparent,
                  AppColors.black.withValues(alpha: 0.45),
                ],
              ),
            ),
          ),
        ),

        // Live Tracked Face Bounding Box or Guide Reticle
        if (_isRealtimeEnabled && _liveResult?.normalizedFaceBox != null)
          LayoutBuilder(
            builder: (context, constraints) {
              final previewW =
                  _controller!.value.previewSize?.height ?? 720.0;
              final previewH =
                  _controller!.value.previewSize?.width ?? 1280.0;
              final scale = math.max(
                constraints.maxWidth / previewW,
                constraints.maxHeight / previewH,
              );
              final renderedW = previewW * scale;
              final renderedH = previewH * scale;
              final dx = (constraints.maxWidth - renderedW) / 2.0;
              final dy = (constraints.maxHeight - renderedH) / 2.0;

              final norm = _liveResult!.normalizedFaceBox!;
              final boxLeft =
                  (dx + norm.left * renderedW).clamp(8.0, constraints.maxWidth - 48.0);
              final boxTop =
                  (dy + norm.top * renderedH).clamp(8.0, constraints.maxHeight - 48.0);
              final boxWidth = (norm.width * renderedW)
                  .clamp(44.0, constraints.maxWidth - boxLeft - 8.0);
              final boxHeight = (norm.height * renderedH)
                  .clamp(44.0, constraints.maxHeight - boxTop - 8.0);

              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOutCubic,
                    left: boxLeft,
                    top: boxTop,
                    width: boxWidth,
                    height: boxHeight,
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _FaceReticlePainter(),
                      ),
                    ),
                  ),
                ],
              );
            },
          )
        else
          Center(
            child: SizedBox(
              width: 230,
              height: 280,
              child: Stack(
                children: [
                  CustomPaint(
                    size: const Size(230, 280),
                    painter: _FaceReticlePainter(),
                  ),
                  if (_isRealtimeEnabled)
                    AnimatedBuilder(
                      animation: _scanAnimController,
                      builder: (context, child) {
                        return Positioned(
                          top: 16 + (_scanAnimController.value * 246),
                          left: 16,
                          right: 16,
                          child: Container(
                            height: 2,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.lime.withValues(alpha: 0),
                                  AppColors.lime,
                                  AppColors.lime.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),

        // TOP-RIGHT STACKED NOTIFICATION QUEUE (Confident Realtime Captures)
        if (_pendingPopups.isNotEmpty)
          Positioned(
            top: 12,
            right: 12,
            child: RealtimeDetectionPopupStack(
              items: _pendingPopups,
              savedIds: _savedPopupIds,
              onTapSave: _savePopupToHistory,
              onDismiss: _dismissPopup,
            ),
          ),

        // Bottom Live Classification Status Pill
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.black.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppColors.lime.withValues(alpha: 0.5),
                ),
              ),
              child: _liveResult != null && _isRealtimeEnabled
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _liveResult!.emotion.emoji,
                          style: const TextStyle(fontSize: 16),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _liveResult!.emotion.displayTitle,
                          style: AppTextStyles.ribeye(
                            fontSize: 16,
                            color: AppColors.lime,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.lime,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${(_liveResult!.confidence * 100).toStringAsFixed(0)}%',
                            style: AppTextStyles.mediaSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.black,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Text(
                      _isRealtimeEnabled
                          ? 'Mengarahkan wajah untuk klasifikasi realtime...'
                          : 'Klasifikasi realtime dijeda',
                      style: AppTextStyles.mediaSans(
                        fontSize: 13,
                        color: AppColors.white,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Stacked notification queue shown at the top-right of the camera viewfinder
/// whenever live inference reaches the confidence threshold.
class RealtimeDetectionPopupStack extends StatelessWidget {
  const RealtimeDetectionPopupStack({
    super.key,
    required this.items,
    required this.savedIds,
    required this.onTapSave,
    required this.onDismiss,
  });

  final List<ClassificationResult> items;
  final Set<String> savedIds;
  final ValueChanged<ClassificationResult> onTapSave;
  final ValueChanged<String> onDismiss;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 232),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: items.map((item) {
          final isSaved = savedIds.contains(item.id);
          final bytes = item.imageBytes;

          return Padding(
            key: ValueKey(item.id),
            padding: const EdgeInsets.only(bottom: 8),
            child: GestureDetector(
              onTap: isSaved ? null : () => onTapSave(item),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.black.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isSaved ? AppColors.lime : AppColors.white.withValues(alpha: 0.25),
                    width: 1.3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.black.withValues(alpha: 0.45),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Snapshot Thumbnail
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: bytes != null
                            ? Image.memory(bytes, fit: BoxFit.cover)
                            : Container(
                                color: AppColors.white,
                                child: Center(
                                  child: Text(
                                    item.emotion.emoji,
                                    style: const TextStyle(fontSize: 22),
                                  ),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 9),

                    // Label + Confidence + Save hint
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  item.emotion.headlineWithDot,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.ribeye(
                                    fontSize: 15,
                                    color: AppColors.white,
                                    height: 1.05,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.lime,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${(item.confidence * 100).toStringAsFixed(0)}%',
                                  style: AppTextStyles.mediaSans(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.black,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isSaved ? 'Tersimpan ✓' : 'Ketuk untuk simpan',
                            style: AppTextStyles.mediaSans(
                              fontSize: 11,
                              fontWeight:
                                  isSaved ? FontWeight.w700 : FontWeight.w400,
                              color: isSaved
                                  ? AppColors.lime
                                  : AppColors.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () => onDismiss(item.id),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: AppColors.mutedText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
                .animate()
                .fadeIn(duration: 240.ms)
                .slideX(begin: 0.25, end: 0, curve: Curves.easeOutCubic),
          );
        }).toList(),
      ),
    );
  }
}

class _LabeledHudAction extends StatelessWidget {
  const _LabeledHudAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.accent = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: accent ? AppColors.lime : AppColors.darkCard,
              shape: BoxShape.circle,
              border: Border.all(
                color: accent ? AppColors.lime : AppColors.darkCardBorder,
              ),
            ),
            child: Icon(
              icon,
              color: accent ? AppColors.black : AppColors.white,
              size: 24,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: AppTextStyles.mediaSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: accent ? AppColors.lime : AppColors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleHudButton extends StatelessWidget {
  const _CircleHudButton({
    required this.icon,
    required this.onTap,
    this.isActive = false,
    this.isEnabled = true,
  });

  static const double _size = 44;

  final IconData icon;
  final VoidCallback onTap;
  final bool isActive;
  final bool isEnabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: isEnabled ? 1.0 : 0.35,
      child: GestureDetector(
        onTap: isEnabled ? onTap : null,
        child: Container(
          width: _size,
          height: _size,
          decoration: BoxDecoration(
            color: isActive ? AppColors.lime : AppColors.darkCard,
            shape: BoxShape.circle,
            border: Border.all(
              color: isActive ? AppColors.lime : AppColors.darkCardBorder,
            ),
          ),
          child: Icon(
            icon,
            color: isActive ? AppColors.black : AppColors.white,
            size: _size * 0.48,
          ),
        ),
      ),
    );
  }
}

class _FaceReticlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.lime
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const corner = 34.0;
    const radius = 16.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(0, corner)
        ..lineTo(0, radius)
        ..quadraticBezierTo(0, 0, radius, 0)
        ..lineTo(corner, 0),
      paint,
    );

    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - corner, 0)
        ..lineTo(size.width - radius, 0)
        ..quadraticBezierTo(size.width, 0, size.width, radius)
        ..lineTo(size.width, corner),
      paint,
    );

    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height - corner)
        ..lineTo(0, size.height - radius)
        ..quadraticBezierTo(0, size.height, radius, size.height)
        ..lineTo(corner, size.height),
      paint,
    );

    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - corner, size.height)
        ..lineTo(size.width - radius, size.height)
        ..quadraticBezierTo(
          size.width,
          size.height,
          size.width,
          size.height - radius,
        )
        ..lineTo(size.width, size.height - corner),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
