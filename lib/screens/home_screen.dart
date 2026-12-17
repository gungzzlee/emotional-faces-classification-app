import 'package:emotional_face_classification/models/classification_result.dart';
import 'package:emotional_face_classification/providers/history_provider.dart';
import 'package:emotional_face_classification/screens/camera_screen.dart';
import 'package:emotional_face_classification/screens/classification_result_screen.dart';
import 'package:emotional_face_classification/theme/app_theme.dart';
import 'package:emotional_face_classification/widgets/slide_to_camera_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _isPickingImage = false;

  void _openCamera() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const CameraScreen(),
        transitionDuration: const Duration(milliseconds: 350),
        transitionsBuilder: (_, animation, __, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            )),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
      ),
    );
  }

  Future<void> _pickImageFromFile() async {
    if (_isPickingImage) return;
    HapticFeedback.lightImpact();
    setState(() => _isPickingImage = true);

    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1440,
        maxHeight: 1440,
        imageQuality: 92,
      );
      if (picked == null || !mounted) return;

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
        SnackBar(
          content: Text('Gagal membuka file gambar: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isPickingImage = false);
      }
    }
  }

  void _openHistory() {
    HapticFeedback.lightImpact();
    ref.read(activeTabProvider.notifier).state = 1;
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 118),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),
              Text(
                'Upload atau ambil\nlangsung fotomu.',
                style: AppTextStyles.mediaSans(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: AppColors.white,
                  height: 1.04,
                  letterSpacing: -0.3,
                ),
              )
                  .animate()
                  .fadeIn(duration: 450.ms)
                  .slideY(begin: 0.1, end: 0),

              const SizedBox(height: 24),

              // Hero Lime Card ("Buka Kamera")
              _BukaKameraCard(onOpenCamera: _openCamera)
                  .animate(delay: 100.ms)
                  .fadeIn(duration: 500.ms)
                  .slideY(begin: 0.08, end: 0),

              const SizedBox(height: 16),

              // Two Action Cards ("Upload dari file." & "History Classification.")
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _ActionPhotoCard(
                        title: 'Upload\ndari file.',
                        backgroundColor: AppColors.darkCard,
                        textColor: AppColors.white,
                        buttonColor: AppColors.lime,
                        buttonIconColor: AppColors.black,
                        imagePath: AppAssets.uploadFileMan,
                        imageAlignment: Alignment.bottomLeft,
                        isLoading: _isPickingImage,
                        onTap: _pickImageFromFile,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _ActionPhotoCard(
                        title: 'History\nClassification.',
                        backgroundColor: AppColors.white,
                        textColor: AppColors.black,
                        buttonColor: AppColors.darkCard,
                        buttonIconColor: AppColors.white,
                        imagePath: AppAssets.historyMan,
                        imageAlignment: Alignment.bottomCenter,
                        onTap: _openHistory,
                      ),
                    ),
                  ],
                ),
              )
                  .animate(delay: 200.ms)
                  .fadeIn(duration: 500.ms)
                  .slideY(begin: 0.08, end: 0),
            ],
          ),
        ),
      ),
    );
  }
}

class _BukaKameraCard extends StatelessWidget {
  const _BukaKameraCard({required this.onOpenCamera});

  final VoidCallback onOpenCamera;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 274,
      width: double.infinity,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Rounded Lime Background Container
          Container(
            width: double.infinity,
            height: 274,
            decoration: BoxDecoration(
              color: AppColors.lime,
              borderRadius: BorderRadius.circular(28),
            ),
          ),

          // Selfie model photo: full uncropped hand & phone popping at top-right
          Positioned(
            top: -22,
            right: -12,
            bottom: 0,
            width: 252,
            child: Image.asset(
              AppAssets.cameraSelfieMan,
              fit: BoxFit.contain,
              alignment: Alignment.bottomRight,
            ),
          ),

          // Left Typography + Slide to Open Camera Control
          Positioned(
            left: 20,
            top: 22,
            bottom: 20,
            width: 210,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Buka\nKamera',
                          style: AppTextStyles.mediaSans(
                            fontSize: 36,
                            fontWeight: FontWeight.w700,
                            color: AppColors.black,
                            height: 0.96,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Geser tombol\nuntuk membuka\nkamera.',
                          style: AppTextStyles.mediaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: AppColors.black,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SlideToCameraButton(
                  onSlideComplete: onOpenCamera,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionPhotoCard extends StatefulWidget {
  const _ActionPhotoCard({
    required this.title,
    required this.backgroundColor,
    required this.textColor,
    required this.buttonColor,
    required this.buttonIconColor,
    required this.imagePath,
    required this.imageAlignment,
    required this.onTap,
    this.isLoading = false,
  });

  final String title;
  final Color backgroundColor;
  final Color textColor;
  final Color buttonColor;
  final Color buttonIconColor;
  final String imagePath;
  final Alignment imageAlignment;
  final VoidCallback onTap;
  final bool isLoading;

  @override
  State<_ActionPhotoCard> createState() => _ActionPhotoCardState();
}

class _ActionPhotoCardState extends State<_ActionPhotoCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: Container(
          height: 248,
          decoration: BoxDecoration(
            color: widget.backgroundColor,
            borderRadius: BorderRadius.circular(26),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              // Model image anchored at bottom
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                top: 72,
                child: Image.asset(
                  widget.imagePath,
                  fit: BoxFit.contain,
                  alignment: widget.imageAlignment,
                ),
              ),

              // Title at top-left
              Positioned(
                left: 16,
                right: 14,
                top: 18,
                child: Text(
                  widget.title,
                  style: AppTextStyles.mediaSans(
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    color: widget.textColor,
                    height: 1.02,
                    letterSpacing: -0.2,
                  ),
                ),
              ),

              // Bottom-right diagonal arrow circle button
              Positioned(
                right: 12,
                bottom: 12,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: widget.buttonColor,
                    shape: BoxShape.circle,
                  ),
                  child: widget.isLoading
                      ? Padding(
                          padding: const EdgeInsets.all(13),
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: widget.buttonIconColor,
                          ),
                        )
                      : Icon(
                          Icons.north_east_rounded,
                          color: widget.buttonIconColor,
                          size: 23,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
