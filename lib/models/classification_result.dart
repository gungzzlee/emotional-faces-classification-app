import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Rect;

enum EmotionLabel {
  happy,
  surprise,
  neutral,
  sad,
  angry,
  fear,
  disgust,
}

extension EmotionLabelX on EmotionLabel {
  String get displayTitle {
    switch (this) {
      case EmotionLabel.happy:
        return 'Happy';
      case EmotionLabel.surprise:
        return 'Surprise';
      case EmotionLabel.neutral:
        return 'Neutral';
      case EmotionLabel.sad:
        return 'Sad';
      case EmotionLabel.angry:
        return 'Angry';
      case EmotionLabel.fear:
        return 'Fear';
      case EmotionLabel.disgust:
        return 'Disgust';
    }
  }

  String get headlineWithDot => '$displayTitle.';

  String get indonesianLabel {
    switch (this) {
      case EmotionLabel.happy:
        return 'Senang';
      case EmotionLabel.surprise:
        return 'Terkejut';
      case EmotionLabel.neutral:
        return 'Netral';
      case EmotionLabel.sad:
        return 'Sedih';
      case EmotionLabel.angry:
        return 'Marah';
      case EmotionLabel.fear:
        return 'Takut';
      case EmotionLabel.disgust:
        return 'Jijik';
    }
  }

  String get emoji {
    switch (this) {
      case EmotionLabel.happy:
        return '😄';
      case EmotionLabel.surprise:
        return '😮';
      case EmotionLabel.neutral:
        return '😌';
      case EmotionLabel.sad:
        return '😢';
      case EmotionLabel.angry:
        return '😠';
      case EmotionLabel.fear:
        return '😨';
      case EmotionLabel.disgust:
        return '😖';
    }
  }

  String get description {
    switch (this) {
      case EmotionLabel.happy:
        return 'Sudut bibir terangkat dan area mata tampak rileks, menandakan ekspresi bahagia dan positif.';
      case EmotionLabel.surprise:
        return 'Alis terangkat tinggi dan mata terbuka lebar, mengindikasikan respons terkejut atau antusias.';
      case EmotionLabel.neutral:
        return 'Kontur wajah seimbang tanpa ketegangan berlebih pada alis maupun mulut, menunjukkan kondisi tenang.';
      case EmotionLabel.sad:
        return 'Garis alis bagian dalam sedikit menurun dan ekspresi tampak redup, menandakan emosi sedih.';
      case EmotionLabel.angry:
        return 'Alis mengerut ke tengah dengan rahang menegang, menunjukkan ekspresi tegas atau marah.';
      case EmotionLabel.fear:
        return 'Mata membesar disertai ketegangan pada area dahi dan bibir, mengindikasikan kewaspadaan tinggi.';
      case EmotionLabel.disgust:
        return 'Area pangkal hidung dan bibir atas tampak mengerut, menandakan ketidaknyamanan atau jijik.';
    }
  }
}

enum CaptureSource { camera, upload, realtime }

class ClassificationResult {
  final String id;
  final EmotionLabel emotion;
  final double confidence;
  final Map<EmotionLabel, double> scores;
  final String? imageBase64;
  final DateTime createdAt;
  final CaptureSource source;

  /// Transient normalized `[0..1]` face bounding box in the upright frame,
  /// used for live tracking overlay on the camera preview.
  final Rect? normalizedFaceBox;

  /// Transient ML Kit tracking identifier for detecting face switches.
  final int? faceTrackingId;

  /// Transient head pose angles (degrees) for detecting pose transitions.
  final double? headEulerAngleY;
  final double? headEulerAngleZ;

  const ClassificationResult({
    required this.id,
    required this.emotion,
    required this.confidence,
    required this.scores,
    this.imageBase64,
    required this.createdAt,
    required this.source,
    this.normalizedFaceBox,
    this.faceTrackingId,
    this.headEulerAngleY,
    this.headEulerAngleZ,
  });

  Uint8List? get imageBytes {
    if (imageBase64 == null || imageBase64!.isEmpty) return null;
    try {
      return base64Decode(imageBase64!);
    } catch (_) {
      return null;
    }
  }

  List<MapEntry<EmotionLabel, double>> get sortedScores {
    final entries = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'emotion': emotion.name,
        'confidence': confidence,
        'scores': scores.map((k, v) => MapEntry(k.name, v)),
        'imageBase64': imageBase64,
        'createdAt': createdAt.toIso8601String(),
        'source': source.name,
      };

  factory ClassificationResult.fromJson(Map<String, dynamic> json) {
    final emotionName = json['emotion'] as String? ?? 'neutral';
    final emotion = EmotionLabel.values.firstWhere(
      (e) => e.name == emotionName,
      orElse: () => EmotionLabel.neutral,
    );

    final rawScores = (json['scores'] as Map<String, dynamic>? ?? {});
    final parsedScores = <EmotionLabel, double>{};
    for (final label in EmotionLabel.values) {
      final val = rawScores[label.name];
      parsedScores[label] = val is num ? val.toDouble() : 0.0;
    }

    final sourceName = json['source'] as String? ?? 'camera';
    final source = CaptureSource.values.firstWhere(
      (s) => s.name == sourceName,
      orElse: () => CaptureSource.camera,
    );

    return ClassificationResult(
      id: json['id'] as String,
      emotion: emotion,
      confidence: (json['confidence'] as num).toDouble(),
      scores: parsedScores,
      imageBase64: json['imageBase64'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      source: source,
    );
  }
}
