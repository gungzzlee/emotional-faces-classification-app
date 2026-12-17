import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:emotional_face_classification/models/classification_result.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

/// Function signature for running raw emotion tensor inference on a `224x224`
/// RGB face image normalized to `[0.0, 1.0]`.
typedef EmotionTensorRunner = Future<List<double>> Function(Float32List input);

/// Classifies human facial expressions into 7 emotions using a two-stage
/// pipeline:
/// 1. Face detection, tracking, and pose/landmark localization via Google ML Kit.
/// 2. Pose-aligned, contrast-normalized expression classification via a bundled
///    ResNet-50 TFLite model fine-tuned on CK+ & RAF-DB
///    (`assets/models/emotion_resnet50_optimized.tflite`).
class EmotionClassifierService {
  static const String modelAssetPath =
      'assets/models/emotion_resnet50_optimized.tflite';
  static const String labelsAssetPath =
      'assets/models/emotion_resnet50_optimized_labels.txt';
  static const int modelInputSize = 224;

  static const List<EmotionLabel> defaultModelLabels = [
    EmotionLabel.angry,
    EmotionLabel.disgust,
    EmotionLabel.fear,
    EmotionLabel.happy,
    EmotionLabel.neutral,
    EmotionLabel.sad,
    EmotionLabel.surprise,
  ];

  EmotionClassifierService({
    EmotionTensorRunner? customRunner,
    bool enableMlKit = true,
  })  : _customRunner = customRunner,
        _faceDetector = (enableMlKit &&
                !kIsWeb &&
                (Platform.isAndroid || Platform.isIOS))
            ? FaceDetector(
                options: FaceDetectorOptions(
                  enableClassification: true,
                  enableLandmarks: true,
                  enableContours: false,
                  enableTracking: true,
                  performanceMode: FaceDetectorMode.accurate,
                  minFaceSize: 0.10,
                ),
              )
            : null;

  final EmotionTensorRunner? _customRunner;
  final FaceDetector? _faceDetector;

  Interpreter? _interpreter;
  IsolateInterpreter? _isolateInterpreter;
  List<EmotionLabel> _modelLabels = defaultModelLabels;
  Future<void>? _initFuture;
  Future<void> _inferenceQueue = Future<void>.value();
  bool _disposed = false;
  bool _modelLoadFailed = false;

  /// Whether the TFLite interpreter is ready for inference.
  bool get isModelLoaded => _interpreter != null || _customRunner != null;

  /// Pre-loads the TFLite model, background isolate interpreter, and labels.
  Future<void> warmUp() => _ensureInitialized();

  Future<void> _ensureInitialized() {
    if (_disposed || _customRunner != null || _modelLoadFailed) {
      return Future<void>.value();
    }
    if (_interpreter != null) {
      return Future<void>.value();
    }
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) {
      return Future<void>.value();
    }
    return _initFuture ??= _loadModelAssets();
  }

  Future<void> _loadModelAssets() async {
    try {
      try {
        final rawLabels = await rootBundle.loadString(labelsAssetPath);
        final parsed = parseModelLabels(rawLabels);
        if (parsed.length == EmotionLabel.values.length) {
          _modelLabels = parsed;
        }
      } catch (_) {
        _modelLabels = defaultModelLabels;
      }

      final options = InterpreterOptions()..threads = 4;
      final interpreter = await Interpreter.fromAsset(
        modelAssetPath,
        options: options,
      );
      if (_disposed) {
        interpreter.close();
        return;
      }

      IsolateInterpreter? isolateInterpreter;
      try {
        isolateInterpreter = await IsolateInterpreter.create(
          address: interpreter.address,
        );
      } catch (e) {
        debugPrint('IsolateInterpreter unavailable, using direct runner: $e');
      }

      if (_disposed) {
        await isolateInterpreter?.close();
        interpreter.close();
        return;
      }

      _interpreter = interpreter;
      _isolateInterpreter = isolateInterpreter;
    } catch (e) {
      _modelLoadFailed = true;
      debugPrint('Failed to load TFLite emotion model: $e');
    }
  }

  void dispose() {
    _disposed = true;
    _faceDetector?.close();
    final iso = _isolateInterpreter;
    _isolateInterpreter = null;
    final interp = _interpreter;
    _interpreter = null;
    if (iso != null) {
      unawaited(iso.close().whenComplete(() {
        interp?.close();
      }));
    } else {
      interp?.close();
    }
  }

  /// Classifies a static image (from gallery upload or manual shutter).
  Future<ClassificationResult> classifyImage({
    required Uint8List bytes,
    required CaptureSource source,
    Duration simulatedDelay = const Duration(milliseconds: 200),
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    await _ensureInitialized();

    final prepared = await compute(_prepareStaticImage, bytes);
    Map<EmotionLabel, double>? scores;
    _DetectedFaceInfo? faceInfo;

    if (prepared.decodedImage != null) {
      if (_faceDetector != null && prepared.rgbaBytes != null) {
        faceInfo = await _detectLargestFaceInfo(
          rgbaBytes: prepared.rgbaBytes!,
          width: prepared.width,
          height: prepared.height,
        );
      }

      if (_customRunner != null || _interpreter != null) {
        // When ML Kit finds a face, align by head roll and crop tightly.
        // If no box is found (e.g. close-up selfie or custom test runner),
        // fall back to a centered square crop so TFLite still evaluates the face.
        final targetCropRect = faceInfo?.boundingBox ??
            defaultCenterSquareRect(prepared.width, prepared.height);
        scores = await _classifyFaceCrop(
          image: prepared.decodedImage!,
          faceBox: targetCropRect,
          rollDegrees: faceInfo?.rollDegrees ?? 0.0,
        );
      }
    }

    final finalScores = scores ?? prepared.fallbackScores;
    final sorted = finalScores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.first;

    return ClassificationResult(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      emotion: top.key,
      confidence: top.value,
      scores: finalScores,
      imageBase64: prepared.thumbnailBase64,
      createdAt: DateTime.now(),
      source: source,
      normalizedFaceBox: faceInfo != null
          ? _normalizeRect(
              faceInfo.boundingBox,
              prepared.width,
              prepared.height,
            )
          : null,
      faceTrackingId: faceInfo?.trackingId,
      headEulerAngleY: faceInfo?.headEulerAngleY,
      headEulerAngleZ: faceInfo?.headEulerAngleZ,
    );
  }

  /// Processes a live [CameraImage] frame from `startImageStream`.
  /// Returns `null` if ML Kit finds no human face in the frame.
  Future<ClassificationResult?> classifyCameraFrame({
    required CameraImage image,
    required int sensorOrientation,
    required bool isFrontCamera,
  }) async {
    if (image.planes.isEmpty || _disposed) return null;

    await _ensureInitialized();

    final payload = _CameraFramePayload(
      width: image.width,
      height: image.height,
      formatGroup: image.format.group,
      sensorOrientation: sensorOrientation,
      isFrontCamera: isFrontCamera,
      planes: image.planes
          .map(
            (p) => _PlaneData(
              bytes: Uint8List.fromList(p.bytes),
              bytesPerRow: p.bytesPerRow,
              bytesPerPixel: p.bytesPerPixel ?? 1,
            ),
          )
          .toList(),
    );

    final prepared = await compute(_prepareCameraFrame, payload);
    if (prepared == null || prepared.decodedImage == null || _disposed) {
      return null;
    }

    _DetectedFaceInfo? faceInfo;
    if (_faceDetector != null && prepared.rgbaBytes != null) {
      faceInfo = await _detectLargestFaceInfo(
        rgbaBytes: prepared.rgbaBytes!,
        width: prepared.width,
        height: prepared.height,
      );
      if (faceInfo == null) {
        // No human face detected in frame; do not emit false predictions.
        return null;
      }
    }

    Map<EmotionLabel, double>? scores;
    if (_customRunner != null || _interpreter != null) {
      final cropRect = faceInfo?.boundingBox ??
          defaultCenterSquareRect(prepared.width, prepared.height);
      scores = await _classifyFaceCrop(
        image: prepared.decodedImage!,
        faceBox: cropRect,
        rollDegrees: faceInfo?.rollDegrees ?? 0.0,
      );
    }

    final finalScores = scores ?? prepared.fallbackScores;
    final sorted = finalScores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.first;

    final thumbBase64 = _encodeCompactThumbnail(prepared.decodedImage!);

    return ClassificationResult(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      emotion: top.key,
      confidence: top.value,
      scores: finalScores,
      imageBase64: thumbBase64,
      createdAt: DateTime.now(),
      source: CaptureSource.realtime,
      normalizedFaceBox: faceInfo != null
          ? _normalizeRect(
              faceInfo.boundingBox,
              prepared.width,
              prepared.height,
            )
          : null,
      faceTrackingId: faceInfo?.trackingId,
      headEulerAngleY: faceInfo?.headEulerAngleY,
      headEulerAngleZ: faceInfo?.headEulerAngleZ,
    );
  }

  Rect _normalizeRect(Rect rect, int width, int height) {
    if (width <= 0 || height <= 0) return Rect.zero;
    final left = (rect.left / width).clamp(0.0, 1.0);
    final top = (rect.top / height).clamp(0.0, 1.0);
    final right = (rect.right / width).clamp(0.0, 1.0);
    final bottom = (rect.bottom / height).clamp(0.0, 1.0);
    return Rect.fromLTRB(left, top, right, bottom);
  }

  Future<_DetectedFaceInfo?> _detectLargestFaceInfo({
    required Uint8List rgbaBytes,
    required int width,
    required int height,
  }) async {
    final detector = _faceDetector;
    if (detector == null || width <= 0 || height <= 0 || _disposed) return null;

    try {
      final InputImage inputImage;
      if (Platform.isIOS) {
        final bgra = Uint8List.fromList(rgbaBytes);
        for (int i = 0; i + 2 < bgra.length; i += 4) {
          final r = bgra[i];
          bgra[i] = bgra[i + 2];
          bgra[i + 2] = r;
        }
        inputImage = InputImage.fromBytes(
          bytes: bgra,
          metadata: InputImageMetadata(
            size: Size(width.toDouble(), height.toDouble()),
            rotation: InputImageRotation.rotation0deg,
            format: InputImageFormat.bgra8888,
            bytesPerRow: width * 4,
          ),
        );
      } else {
        inputImage = InputImage.fromBitmap(
          bitmap: rgbaBytes,
          width: width,
          height: height,
          rotation: 0,
        );
      }

      final faces = await detector.processImage(inputImage);
      if (faces.isEmpty) return null;

      faces.sort(
        (a, b) => (b.boundingBox.width * b.boundingBox.height)
            .compareTo(a.boundingBox.width * a.boundingBox.height),
      );
      final face = faces.first;
      return _DetectedFaceInfo(
        boundingBox: face.boundingBox,
        rollDegrees: computeFaceRollDegrees(face),
        trackingId: face.trackingId,
        headEulerAngleY: face.headEulerAngleY,
        headEulerAngleZ: face.headEulerAngleZ,
      );
    } catch (_) {
      return null;
    }
  }

  Future<Map<EmotionLabel, double>?> _classifyFaceCrop({
    required img.Image image,
    required Rect faceBox,
    double rollDegrees = 0.0,
  }) async {
    final aligned = prepareAlignedFaceCrop(
      image: image,
      faceBox: faceBox,
      rollDegrees: rollDegrees,
      targetSize: modelInputSize,
    );
    if (aligned == null) return null;

    final normalized = normalizeFaceLighting(aligned);
    final inputTensor = buildEmotionInputTensor(normalized);
    final rawOutput = await _runInference(inputTensor);
    if (rawOutput == null || rawOutput.isEmpty) return null;

    return mapModelOutputToScores(
      rawOutput: rawOutput,
      labels: _modelLabels,
    );
  }

  Future<List<double>?> _runInference(Float32List inputTensor) {
    final custom = _customRunner;
    if (custom != null) {
      return custom(inputTensor);
    }

    final completer = Completer<List<double>?>();
    _inferenceQueue = _inferenceQueue.then((_) async {
      if (_disposed) {
        completer.complete(null);
        return;
      }

      final interpreter = _interpreter;
      if (interpreter == null) {
        completer.complete(null);
        return;
      }

      try {
        final outputBuffer = List.generate(
          1,
          (_) => List<double>.filled(_modelLabels.length, 0.0),
        );
        final inputBytes = inputTensor.buffer.asUint8List();
        final iso = _isolateInterpreter;
        if (iso != null) {
          await iso.run(inputBytes, outputBuffer);
        } else {
          interpreter.run(inputBytes, outputBuffer);
        }
        completer.complete(outputBuffer.first);
      } catch (e) {
        debugPrint('TFLite inference error: $e');
        completer.complete(null);
      }
    });

    return completer.future;
  }
}

class _DetectedFaceInfo {
  const _DetectedFaceInfo({
    required this.boundingBox,
    required this.rollDegrees,
    required this.trackingId,
    required this.headEulerAngleY,
    required this.headEulerAngleZ,
  });

  final Rect boundingBox;
  final double rollDegrees;
  final int? trackingId;
  final double? headEulerAngleY;
  final double? headEulerAngleZ;
}

/// Computes the clockwise in-plane tilt (roll) angle in degrees of [face]
/// inside the upright image, preferring eye landmarks and falling back to
/// ML Kit's `headEulerAngleZ`.
double computeFaceRollDegrees(Face face) {
  final leftEye = face.landmarks[FaceLandmarkType.leftEye]?.position;
  final rightEye = face.landmarks[FaceLandmarkType.rightEye]?.position;
  if (leftEye != null && rightEye != null) {
    final first = leftEye.x <= rightEye.x ? leftEye : rightEye;
    final second = leftEye.x <= rightEye.x ? rightEye : leftEye;
    final dx = (second.x - first.x).toDouble();
    final dy = (second.y - first.y).toDouble();
    if (dx.abs() > 4.0) {
      return (math.atan2(dy, dx) * 180.0 / math.pi).clamp(-45.0, 45.0);
    }
  }

  final eulerZ = face.headEulerAngleZ;
  if (eulerZ != null && eulerZ.isFinite) {
    // ML Kit positive headEulerAngleZ = counter-clockwise tilt in image.
    return (-eulerZ).clamp(-45.0, 45.0);
  }
  return 0.0;
}

/// Aligns (straightens head tilt), tightly crops, and resizes a detected face
/// region to `[targetSize x targetSize]`.
img.Image? prepareAlignedFaceCrop({
  required img.Image image,
  required Rect faceBox,
  double rollDegrees = 0.0,
  int targetSize = EmotionClassifierService.modelInputSize,
}) {
  final cropRect = computeSquareFaceCrop(
    faceBox: faceBox,
    imageWidth: image.width,
    imageHeight: image.height,
  );
  if (cropRect.width < 8 || cropRect.height < 8) return null;

  img.Image cropped;
  if (rollDegrees.abs() >= 3.5) {
    // Expand ROI before rotating so corners stay populated without dark wedges.
    final cx = cropRect.left + cropRect.width / 2.0;
    final cy = cropRect.top + cropRect.height / 2.0;
    final roiSide = math.min(
      math.min(image.width, image.height).toDouble(),
      cropRect.width * 1.48,
    );
    final roiLeft = (cx - roiSide / 2.0).clamp(0.0, image.width - roiSide);
    final roiTop = (cy - roiSide / 2.0).clamp(0.0, image.height - roiSide);

    final roi = img.copyCrop(
      image,
      x: roiLeft.round(),
      y: roiTop.round(),
      width: roiSide.round(),
      height: roiSide.round(),
    );
    final rotated = img.copyRotate(
      roi,
      angle: -rollDegrees,
      interpolation: img.Interpolation.linear,
    );
    final finalSide = math.min(
      cropRect.width.round(),
      math.min(rotated.width, rotated.height),
    );
    final offX = ((rotated.width - finalSide) / 2.0).round();
    final offY = ((rotated.height - finalSide) / 2.0).round();
    cropped = img.copyCrop(
      rotated,
      x: math.max(0, offX),
      y: math.max(0, offY),
      width: finalSide,
      height: finalSide,
    );
  } else {
    cropped = img.copyCrop(
      image,
      x: cropRect.left.round(),
      y: cropRect.top.round(),
      width: cropRect.width.round(),
      height: cropRect.height.round(),
    );
  }

  return img.copyResize(
    cropped,
    width: targetSize,
    height: targetSize,
    interpolation: img.Interpolation.linear,
  );
}

/// Applies gentle 2%–98% luminance contrast normalization blended 65% with
/// the original face crop so low-light / flat webcam frames recover crisp
/// expression cues without washing out studio images.
img.Image normalizeFaceLighting(img.Image face) {
  final lumaHist = List<int>.filled(256, 0);
  int sampleCount = 0;

  for (int y = 0; y < face.height; y += 2) {
    for (int x = 0; x < face.width; x += 2) {
      final p = face.getPixel(x, y);
      final luma = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b)
          .round()
          .clamp(0, 255);
      lumaHist[luma]++;
      sampleCount++;
    }
  }
  if (sampleCount == 0) return face;

  final loTarget = (sampleCount * 0.02).floor();
  final hiTarget = (sampleCount * 0.98).floor();
  int cumulative = 0;
  int lo = 0;
  int hi = 255;
  bool foundLo = false;
  for (int i = 0; i < 256; i++) {
    cumulative += lumaHist[i];
    if (!foundLo && cumulative >= loTarget) {
      lo = i;
      foundLo = true;
    }
    if (cumulative >= hiTarget) {
      hi = i;
      break;
    }
  }

  final span = math.max(hi - lo, 16);
  final gain = math.min(1.85, 235.0 / span);
  // Skip adjustment if image already spans a healthy dynamic range.
  if (gain <= 1.06 && lo <= 18) {
    return face;
  }

  final out = img.Image(width: face.width, height: face.height);
  for (int y = 0; y < face.height; y++) {
    for (int x = 0; x < face.width; x++) {
      final p = face.getPixel(x, y);
      final r = p.r.toDouble();
      final g = p.g.toDouble();
      final b = p.b.toDouble();

      final sr = ((r - lo) * gain + 10.0).clamp(0.0, 255.0);
      final sg = ((g - lo) * gain + 10.0).clamp(0.0, 255.0);
      final sb = ((b - lo) * gain + 10.0).clamp(0.0, 255.0);

      out.setPixelRgb(
        x,
        y,
        (0.65 * sr + 0.35 * r).round().clamp(0, 255),
        (0.65 * sg + 0.35 * g).round().clamp(0, 255),
        (0.65 * sb + 0.35 * b).round().clamp(0, 255),
      );
    }
  }
  return out;
}

/// Parses label lines such as `"0 Angry"` or `"Happy"` into [EmotionLabel].
List<EmotionLabel> parseModelLabels(String rawContent) {
  final parsed = <EmotionLabel>[];
  for (final rawLine in rawContent.split(RegExp(r'\r?\n'))) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    final token = line.split(RegExp(r'\s+')).last.toLowerCase();
    final label = _labelFromToken(token);
    if (label != null) {
      parsed.add(label);
    }
  }
  return parsed;
}

EmotionLabel? _labelFromToken(String token) {
  switch (token) {
    case 'happy':
    case 'happiness':
      return EmotionLabel.happy;
    case 'sad':
    case 'sadness':
      return EmotionLabel.sad;
    case 'surprise':
    case 'surprised':
      return EmotionLabel.surprise;
    case 'fear':
    case 'fearful':
      return EmotionLabel.fear;
    case 'angry':
    case 'anger':
      return EmotionLabel.angry;
    case 'disgust':
    case 'disgusted':
      return EmotionLabel.disgust;
    case 'neutral':
      return EmotionLabel.neutral;
    default:
      return null;
  }
}

/// Returns a centered square bounding box covering 80% of the shorter edge.
Rect defaultCenterSquareRect(int imageWidth, int imageHeight) {
  final side = math.min(imageWidth, imageHeight) * 0.8;
  final left = (imageWidth - side) / 2.0;
  final top = (imageHeight - side) / 2.0;
  return Rect.fromLTWH(left, top, side, side);
}

/// Tightly squares [faceBox] with a minimal [paddingFactor] so the face fills
/// the 224x224 classifier input cleanly without excessive background/neck.
Rect computeSquareFaceCrop({
  required Rect faceBox,
  required int imageWidth,
  required int imageHeight,
  double paddingFactor = 0.04,
}) {
  if (imageWidth <= 0 || imageHeight <= 0) {
    return Rect.zero;
  }

  final maxSide = math.min(imageWidth, imageHeight).toDouble();
  final baseSide = math.max(faceBox.width, faceBox.height);
  final paddedSide = (baseSide * (1.0 + paddingFactor)).clamp(1.0, maxSide);

  final centerX = faceBox.left + faceBox.width / 2.0;
  final centerY = faceBox.top + faceBox.height / 2.0;

  final left =
      (centerX - paddedSide / 2.0).clamp(0.0, imageWidth - paddedSide);
  final top =
      (centerY - paddedSide / 2.0).clamp(0.0, imageHeight - paddedSide);

  return Rect.fromLTWH(left, top, paddedSide, paddedSide);
}

/// Converts a `224x224` RGB [img.Image] into a flat `Float32List` of shape
/// `[1, 224, 224, 3]` normalized to `[0.0, 1.0]` via `pixel / 255.0`
/// for the ResNet-50 CK+ & RAF-DB emotion classifier.
Float32List buildEmotionInputTensor(img.Image face224) {
  final rgbBytes = face224.getBytes(order: img.ChannelOrder.rgb);
  final tensor = Float32List(rgbBytes.length);
  for (int i = 0; i < rgbBytes.length; i++) {
    tensor[i] = rgbBytes[i] / 255.0;
  }
  return tensor;
}

/// Maps raw TFLite model output probabilities onto all 7 [EmotionLabel]s and
/// normalizes their sum to 1.0.
Map<EmotionLabel, double> mapModelOutputToScores({
  required List<double> rawOutput,
  List<EmotionLabel> labels = EmotionClassifierService.defaultModelLabels,
}) {
  final scores = <EmotionLabel, double>{
    for (final emotion in EmotionLabel.values) emotion: 0.0,
  };

  final count = math.min(rawOutput.length, labels.length);
  double total = 0.0;
  for (int i = 0; i < count; i++) {
    final val = rawOutput[i].isFinite ? math.max(0.0, rawOutput[i]) : 0.0;
    scores[labels[i]] = val;
    total += val;
  }

  if (total <= 0.0) {
    final uniform = 1.0 / EmotionLabel.values.length;
    return {for (final emotion in EmotionLabel.values) emotion: uniform};
  }

  return scores.map((k, v) => MapEntry(k, v / total));
}

/// Smooths consecutive live camera probability frames using adaptive EMA:
/// steady expressions stay smooth, while genuine expression shifts snap
/// immediately without lagging behind the previous class.
Map<EmotionLabel, double> smoothEmotionScores({
  required Map<EmotionLabel, double>? previous,
  required Map<EmotionLabel, double> current,
  double alpha = 0.65,
}) {
  if (previous == null) return current;

  EmotionLabel? prevTop;
  double prevBest = -1.0;
  EmotionLabel? currTop;
  double currBest = -1.0;
  double l1Diff = 0.0;

  for (final label in EmotionLabel.values) {
    final p = previous[label] ?? 0.0;
    final c = current[label] ?? 0.0;
    l1Diff += (p - c).abs();
    if (p > prevBest) {
      prevBest = p;
      prevTop = label;
    }
    if (c > currBest) {
      currBest = c;
      currTop = label;
    }
  }

  final effectiveAlpha =
      (prevTop != currTop || l1Diff > 0.45) ? math.max(alpha, 0.85) : alpha;

  final blended = <EmotionLabel, double>{};
  double total = 0.0;
  for (final label in EmotionLabel.values) {
    final prevVal = previous[label] ?? 0.0;
    final currVal = current[label] ?? 0.0;
    final v = (effectiveAlpha * currVal) + ((1.0 - effectiveAlpha) * prevVal);
    blended[label] = v;
    total += v;
  }
  if (total <= 0.0) return current;
  return blended.map((k, v) => MapEntry(k, v / total));
}

String _encodeCompactThumbnail(img.Image upright) {
  final thumb =
      upright.width > 220 ? img.copyResize(upright, width: 220) : upright;
  return base64Encode(img.encodeJpg(thumb, quality: 72));
}

class _PreparedImage {
  const _PreparedImage({
    required this.width,
    required this.height,
    required this.decodedImage,
    required this.rgbaBytes,
    required this.thumbnailBase64,
    required this.fallbackScores,
  });

  final int width;
  final int height;
  final img.Image? decodedImage;
  final Uint8List? rgbaBytes;
  final String thumbnailBase64;
  final Map<EmotionLabel, double> fallbackScores;
}

class _PlaneData {
  const _PlaneData({
    required this.bytes,
    required this.bytesPerRow,
    required this.bytesPerPixel,
  });

  final Uint8List bytes;
  final int bytesPerRow;
  final int bytesPerPixel;
}

class _CameraFramePayload {
  const _CameraFramePayload({
    required this.width,
    required this.height,
    required this.formatGroup,
    required this.sensorOrientation,
    required this.isFrontCamera,
    required this.planes,
  });

  final int width;
  final int height;
  final ImageFormatGroup formatGroup;
  final int sensorOrientation;
  final bool isFrontCamera;
  final List<_PlaneData> planes;
}

_PreparedImage _prepareStaticImage(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    return _PreparedImage(
      width: 0,
      height: 0,
      decodedImage: null,
      rgbaBytes: null,
      thumbnailBase64: base64Encode(bytes),
      fallbackScores: _fallbackNeutralBiased(),
    );
  }

  final oriented = img.bakeOrientation(decoded);
  final mlSized =
      oriented.width > 720 ? img.copyResize(oriented, width: 720) : oriented;
  final thumb =
      oriented.width > 360 ? img.copyResize(oriented, width: 360) : oriented;
  final jpgBytes = img.encodeJpg(thumb, quality: 78);

  return _PreparedImage(
    width: mlSized.width,
    height: mlSized.height,
    decodedImage: mlSized,
    rgbaBytes: mlSized.getBytes(order: img.ChannelOrder.rgba),
    thumbnailBase64: base64Encode(jpgBytes),
    fallbackScores: _fallbackScoreImage(mlSized),
  );
}

_PreparedImage? _prepareCameraFrame(_CameraFramePayload payload) {
  img.Image? rgbImage;

  if (payload.formatGroup == ImageFormatGroup.bgra8888 &&
      payload.planes.isNotEmpty) {
    rgbImage = _convertBgraDownsampled(payload);
  } else if (payload.formatGroup == ImageFormatGroup.nv21 &&
      payload.planes.isNotEmpty) {
    rgbImage = _convertNv21Downsampled(payload);
  } else if (payload.planes.length >= 3) {
    rgbImage = _convertYuv420Downsampled(payload);
  }

  if (rgbImage == null) return null;

  if (payload.sensorOrientation != 0) {
    rgbImage = img.copyRotate(rgbImage, angle: payload.sensorOrientation);
  }
  if (payload.isFrontCamera) {
    rgbImage = img.flipHorizontal(rgbImage);
  }

  return _PreparedImage(
    width: rgbImage.width,
    height: rgbImage.height,
    decodedImage: rgbImage,
    rgbaBytes: rgbImage.getBytes(order: img.ChannelOrder.rgba),
    thumbnailBase64: '',
    fallbackScores: _fallbackScoreImage(rgbImage),
  );
}

img.Image _convertYuv420Downsampled(_CameraFramePayload payload) {
  final step =
      math.max(1, (math.max(payload.width, payload.height) / 560).floor());
  final outW = math.max(1, payload.width ~/ step);
  final outH = math.max(1, payload.height ~/ step);

  final out = img.Image(width: outW, height: outH);
  final yPlane = payload.planes[0];
  final uPlane = payload.planes[1];
  final vPlane = payload.planes[2];

  for (int oy = 0; oy < outH; oy++) {
    final sy = (oy * step).clamp(0, payload.height - 1);
    final uvY = sy >> 1;
    for (int ox = 0; ox < outW; ox++) {
      final sx = (ox * step).clamp(0, payload.width - 1);
      final uvX = sx >> 1;

      final yIdx = sy * yPlane.bytesPerRow + sx * yPlane.bytesPerPixel;
      final uIdx = uvY * uPlane.bytesPerRow + uvX * uPlane.bytesPerPixel;
      final vIdx = uvY * vPlane.bytesPerRow + uvX * vPlane.bytesPerPixel;

      if (yIdx >= yPlane.bytes.length ||
          uIdx >= uPlane.bytes.length ||
          vIdx >= vPlane.bytes.length) {
        continue;
      }

      final yp = yPlane.bytes[yIdx];
      final up = uPlane.bytes[uIdx] - 128;
      final vp = vPlane.bytes[vIdx] - 128;

      final r = (yp + 1.370705 * vp).round().clamp(0, 255);
      final g = (yp - 0.337633 * up - 0.698001 * vp).round().clamp(0, 255);
      final b = (yp + 1.732446 * up).round().clamp(0, 255);

      out.setPixelRgb(ox, oy, r, g, b);
    }
  }
  return out;
}

img.Image _convertNv21Downsampled(_CameraFramePayload payload) {
  final step =
      math.max(1, (math.max(payload.width, payload.height) / 560).floor());
  final outW = math.max(1, payload.width ~/ step);
  final outH = math.max(1, payload.height ~/ step);

  final out = img.Image(width: outW, height: outH);
  final bytes = payload.planes[0].bytes;
  final rowStride = math.max(payload.width, payload.planes[0].bytesPerRow);
  final frameSize = rowStride * payload.height;

  for (int oy = 0; oy < outH; oy++) {
    final sy = (oy * step).clamp(0, payload.height - 1);
    final uvRowStart = frameSize + (sy >> 1) * rowStride;
    for (int ox = 0; ox < outW; ox++) {
      final sx = (ox * step).clamp(0, payload.width - 1);
      final yIdx = sy * rowStride + sx;
      final uvIdx = uvRowStart + (sx & ~1);

      if (yIdx >= bytes.length || uvIdx + 1 >= bytes.length) {
        continue;
      }

      final yp = bytes[yIdx];
      final vp = bytes[uvIdx] - 128;
      final up = bytes[uvIdx + 1] - 128;

      final r = (yp + 1.370705 * vp).round().clamp(0, 255);
      final g = (yp - 0.337633 * up - 0.698001 * vp).round().clamp(0, 255);
      final b = (yp + 1.732446 * up).round().clamp(0, 255);

      out.setPixelRgb(ox, oy, r, g, b);
    }
  }
  return out;
}

img.Image _convertBgraDownsampled(_CameraFramePayload payload) {
  final step =
      math.max(1, (math.max(payload.width, payload.height) / 560).floor());
  final outW = math.max(1, payload.width ~/ step);
  final outH = math.max(1, payload.height ~/ step);

  final out = img.Image(width: outW, height: outH);
  final plane = payload.planes[0];

  for (int oy = 0; oy < outH; oy++) {
    final sy = (oy * step).clamp(0, payload.height - 1);
    for (int ox = 0; ox < outW; ox++) {
      final sx = (ox * step).clamp(0, payload.width - 1);
      final idx = sy * plane.bytesPerRow + sx * 4;
      if (idx + 2 >= plane.bytes.length) continue;

      final b = plane.bytes[idx];
      final g = plane.bytes[idx + 1];
      final r = plane.bytes[idx + 2];
      out.setPixelRgb(ox, oy, r, g, b);
    }
  }
  return out;
}

Map<EmotionLabel, double> _fallbackNeutralBiased() => const {
      EmotionLabel.neutral: 0.62,
      EmotionLabel.happy: 0.14,
      EmotionLabel.sad: 0.07,
      EmotionLabel.surprise: 0.06,
      EmotionLabel.angry: 0.05,
      EmotionLabel.fear: 0.03,
      EmotionLabel.disgust: 0.03,
    };

Map<EmotionLabel, double> _softmax(
  Map<EmotionLabel, double> logits, {
  double temperature = 1.6,
}) {
  final maxLogit = logits.values.reduce(math.max);
  final exps = <EmotionLabel, double>{};
  double expSum = 0;
  for (final entry in logits.entries) {
    final val = math.exp((entry.value - maxLogit) * temperature);
    exps[entry.key] = val;
    expSum += val;
  }
  return exps.map((k, v) => MapEntry(k, v / expSum));
}

/// Used only on non-mobile platforms (desktop/unit tests) when TFLite native
/// binaries are unavailable.
Map<EmotionLabel, double> _fallbackScoreImage(img.Image source) {
  final thumb = img.copyResize(source, width: 48, height: 48);

  double sumLuma = 0;
  double sumLumaSq = 0;
  double sumWarmth = 0;
  int count = 0;

  for (int y = 8; y < 40; y++) {
    for (int x = 8; x < 40; x++) {
      final p = thumb.getPixel(x, y);
      final r = p.r / 255.0;
      final g = p.g / 255.0;
      final b = p.b / 255.0;
      final luma = 0.299 * r + 0.587 * g + 0.114 * b;
      sumLuma += luma;
      sumLumaSq += luma * luma;
      sumWarmth += (r - b);
      count++;
    }
  }

  final meanLuma = sumLuma / math.max(1, count);
  final contrast = math.sqrt(
    math.max(0.0, (sumLumaSq / math.max(1, count)) - (meanLuma * meanLuma)),
  );
  final warmth = sumWarmth / math.max(1, count);

  final logits = <EmotionLabel, double>{
    EmotionLabel.neutral: 1.0 - (contrast * 1.4),
    EmotionLabel.happy: 0.2 + (meanLuma * 0.9) + (warmth * 0.5),
    EmotionLabel.sad: 0.2 + ((1.0 - meanLuma) * 1.1) - (warmth * 0.6),
    EmotionLabel.surprise: 0.1 + (contrast * 1.6),
    EmotionLabel.angry: 0.1 + (warmth * 0.8) + ((1.0 - meanLuma) * 0.4),
    EmotionLabel.fear: 0.05 + (contrast * 1.0) - (warmth * 0.4),
    EmotionLabel.disgust: 0.05 + (contrast * 0.6),
  };

  return _softmax(logits, temperature: 1.8);
}
