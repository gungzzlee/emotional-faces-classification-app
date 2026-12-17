import 'package:emotional_face_classification/models/classification_result.dart';
import 'package:emotional_face_classification/providers/history_provider.dart';
import 'package:emotional_face_classification/screens/camera_screen.dart';
import 'package:emotional_face_classification/services/emotion_classifier_service.dart';
import 'package:emotional_face_classification/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ClassificationResultScreen extends ConsumerStatefulWidget {
  const ClassificationResultScreen({
    super.key,
    required this.imageBytes,
    required this.source,
    this.existingResult,
  });

  final Uint8List? imageBytes;
  final CaptureSource source;
  final ClassificationResult? existingResult;

  @override
  ConsumerState<ClassificationResultScreen> createState() =>
      _ClassificationResultScreenState();
}

class _ClassificationResultScreenState
    extends ConsumerState<ClassificationResultScreen> {
  final EmotionClassifierService _classifier = EmotionClassifierService();

  @override
  void dispose() {
    _classifier.dispose();
    super.dispose();
  }

  ClassificationResult? _result;
  bool _isAnalyzing = true;
  bool _savedToHistory = false;

  @override
  void initState() {
    super.initState();
    if (widget.existingResult != null) {
      _result = widget.existingResult;
      _isAnalyzing = false;
      _savedToHistory = true;
    } else {
      _runClassification();
    }
  }

  Future<void> _runClassification() async {
    final bytes = widget.imageBytes;
    if (bytes == null) return;

    final result = await _classifier.classifyImage(
      bytes: bytes,
      source: widget.source,
    );

    if (!mounted) return;
    setState(() {
      _result = result;
      _isAnalyzing = false;
    });
  }

  Future<void> _saveToHistory() async {
    final result = _result;
    if (result == null || _savedToHistory) return;

    HapticFeedback.mediumImpact();
    await ref.read(historyProvider.notifier).addResult(result);
    if (!mounted) return;

    setState(() => _savedToHistory = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${result.emotion.displayTitle} berhasil disimpan ke History.',
        ),
      ),
    );
  }

  String get _sourceBadgeLabel => switch (widget.source) {
        CaptureSource.camera => 'LIVE CAMERA',
        CaptureSource.realtime => 'REALTIME SCAN',
        CaptureSource.upload => 'FILE UPLOAD',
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top bar
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.of(context).pop(),
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: AppColors.darkCard,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: AppColors.darkCardBorder),
                            ),
                            child: const Icon(
                              Icons.arrow_back_rounded,
                              color: AppColors.white,
                              size: 22,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.lime,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Text(
                            _sourceBadgeLabel,
                            style: AppTextStyles.mediaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.black,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    // Preview Image Card
                    ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: AspectRatio(
                        aspectRatio: 1.05,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _buildPreviewImage(),
                            if (_isAnalyzing)
                              Container(
                                color: AppColors.black.withValues(alpha: 0.55),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const CircularProgressIndicator(
                                      color: AppColors.lime,
                                      strokeWidth: 3,
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      'Menganalisis Ekspresi...',
                                      style: AppTextStyles.mediaSans(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    if (!_isAnalyzing && _result != null) ...[
                      // Result Hero Card in #E4EBF5 matching Get Started typography
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(28),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Hasil Klasifikasi',
                                    style: AppTextStyles.mediaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.black
                                          .withValues(alpha: 0.65),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.lime,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '${(_result!.confidence * 100).toStringAsFixed(1)}% Match',
                                    style: AppTextStyles.mediaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.black,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    _result!.emotion.headlineWithDot,
                                    style: AppTextStyles.ribeye(
                                      fontSize: 44,
                                      color: AppColors.black,
                                      height: 1.05,
                                    ),
                                  ),
                                ),
                                Text(
                                  _result!.emotion.emoji,
                                  style: const TextStyle(fontSize: 38),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Ekspresi: ${_result!.emotion.indonesianLabel}',
                              style: AppTextStyles.mediaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.black,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _result!.emotion.description,
                              style: AppTextStyles.mediaSans(
                                fontSize: 14,
                                color: AppColors.black.withValues(alpha: 0.78),
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      )
                          .animate()
                          .fadeIn(duration: 450.ms)
                          .slideY(begin: 0.08, end: 0),

                      const SizedBox(height: 16),

                      // Emotion Probability Breakdown Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.darkCard,
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(color: AppColors.darkCardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Distribusi Skor Emosi',
                              style: AppTextStyles.mediaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.white,
                              ),
                            ),
                            const SizedBox(height: 14),
                            ..._result!.sortedScores.take(5).map((entry) {
                              final isTop = entry.key == _result!.emotion;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${entry.key.displayTitle} (${entry.key.indonesianLabel})',
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.mediaSans(
                                              fontSize: 13,
                                              fontWeight: isTop
                                                  ? FontWeight.w700
                                                  : FontWeight.w400,
                                              color: isTop
                                                  ? AppColors.lime
                                                  : AppColors.white,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '${(entry.value * 100).toStringAsFixed(1)}%',
                                          style: AppTextStyles.mediaSans(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: isTop
                                                ? AppColors.lime
                                                : AppColors.mutedText,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: entry.value.clamp(0.0, 1.0),
                                        minHeight: 7,
                                        backgroundColor:
                                            AppColors.darkCardBorder,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                          isTop
                                              ? AppColors.lime
                                              : AppColors.white
                                                  .withValues(alpha: 0.5),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      )
                          .animate(delay: 120.ms)
                          .fadeIn(duration: 450.ms)
                          .slideY(begin: 0.08, end: 0),

                      const SizedBox(height: 18),

                      // Primary Save / View History CTA + Scan Ulang
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(context).pushReplacement(
                                  MaterialPageRoute(
                                    builder: (_) => const CameraScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.camera_alt_outlined),
                              label: Text(
                                'Scan Ulang',
                                style: AppTextStyles.mediaSans(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.white,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.white,
                                side: const BorderSide(
                                  color: AppColors.darkCardBorder,
                                ),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _savedToHistory
                                  ? () {
                                      ref
                                          .read(activeTabProvider.notifier)
                                          .state = 1;
                                      Navigator.of(context).popUntil(
                                        (route) => route.isFirst,
                                      );
                                    }
                                  : _saveToHistory,
                              icon: Icon(
                                _savedToHistory
                                    ? Icons.check_circle_outline_rounded
                                    : Icons.bookmark_add_rounded,
                              ),
                              label: Text(
                                _savedToHistory
                                    ? 'Lihat History'
                                    : 'Simpan History',
                                style: AppTextStyles.mediaSans(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.black,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.lime,
                                foregroundColor: AppColors.black,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewImage() {
    final bytes = widget.imageBytes ?? _result?.imageBytes;
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
      );
    }
    return Container(
      color: AppColors.darkCard,
      child: Center(
        child: Text(
          _result?.emotion.emoji ?? '🙂',
          style: const TextStyle(fontSize: 72),
        ),
      ),
    );
  }
}
