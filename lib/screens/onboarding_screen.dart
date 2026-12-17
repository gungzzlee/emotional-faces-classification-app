import 'dart:math' as math;

import 'package:emotional_face_classification/screens/main_shell_screen.dart';
import 'package:emotional_face_classification/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  void _onGetStarted() {
    HapticFeedback.mediumImpact();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const MainShellScreen(),
        transitionDuration: const Duration(milliseconds: 700),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeInOutCubic,
          );
          final scale = Tween<double>(begin: 0.94, end: 1.0).animate(
            CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            ),
          );
          final fade = Tween<double>(begin: 0.25, end: 1.0).animate(
            CurvedAnimation(
              parent: animation,
              curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
            ),
          );

          return FadeTransition(
            opacity: fade,
            child: ClipPath(
              clipper: _CircularRevealClipper(progress: curved.value),
              child: ScaleTransition(
                scale: scale,
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth =
                  constraints.maxWidth > 480 ? 480.0 : constraints.maxWidth;
              return Center(
                child: SizedBox(
                  width: maxWidth,
                  height: constraints.maxHeight,
                  child: Stack(
                    children: [
                      // Top Ribeye single word title ("Happy.")
                      Positioned(
                        top: 28,
                        left: 24,
                        right: 24,
                        child: Center(
                          child: Text(
                            'Happy.',
                            style: AppTextStyles.ribeye(
                              fontSize: 52,
                              color: AppColors.black,
                              letterSpacing: -0.5,
                              height: 1.0,
                            ),
                          )
                              .animate()
                              .fadeIn(duration: 650.ms)
                              .slideY(begin: -0.15, end: 0),
                        ),
                      ),

                      // Center portrait with bottom soft fade into #E4EBF5
                      Positioned(
                        top: 105,
                        left: 0,
                        right: 0,
                        bottom: 120,
                        child: ShaderMask(
                          shaderCallback: (Rect bounds) {
                            return const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.white,
                                Colors.white,
                                Colors.transparent,
                              ],
                              stops: [0.0, 0.72, 1.0],
                            ).createShader(bounds);
                          },
                          blendMode: BlendMode.dstIn,
                          child: Image.asset(
                            AppAssets.onboardingPortrait,
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                          ),
                        )
                            .animate(delay: 120.ms)
                            .fadeIn(duration: 750.ms)
                            .scale(
                              begin: const Offset(0.97, 0.97),
                              end: const Offset(1, 1),
                              curve: Curves.easeOut,
                            ),
                      ),

                      // Bottom-left MediaSans headline & Slide-to-Get-Started Pill
                      Positioned(
                        left: 24,
                        right: 24,
                        bottom: 24,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Klasifikasi Wajah\nDengan Deep\nLearning.',
                              style: AppTextStyles.mediaSans(
                                fontSize: 38,
                                fontWeight: FontWeight.w700,
                                color: AppColors.black,
                                height: 0.98,
                                letterSpacing: -0.5,
                              ),
                            )
                                .animate(delay: 240.ms)
                                .fadeIn(duration: 600.ms)
                                .slideY(begin: 0.14, end: 0),
                            const SizedBox(height: 22),
                            _GetStartedSlider(onSlideComplete: _onGetStarted)
                                .animate(delay: 360.ms)
                                .fadeIn(duration: 600.ms)
                                .slideY(begin: 0.2, end: 0),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CircularRevealClipper extends CustomClipper<Path> {
  const _CircularRevealClipper({required this.progress});

  final double progress;

  @override
  Path getClip(Size size) {
    final center = Offset(size.width * 0.82, size.height - 62);
    final maxRadius = math.sqrt(
      math.pow(center.dx, 2) + math.pow(center.dy, 2),
    );
    final currentRadius = maxRadius * progress.clamp(0.0, 1.0);
    return Path()
      ..addOval(Rect.fromCircle(center: center, radius: currentRadius));
  }

  @override
  bool shouldReclip(covariant _CircularRevealClipper oldClipper) {
    return oldClipper.progress != progress;
  }
}

class _GetStartedSlider extends StatefulWidget {
  const _GetStartedSlider({required this.onSlideComplete});

  final VoidCallback onSlideComplete;

  @override
  State<_GetStartedSlider> createState() => _GetStartedSliderState();
}

class _GetStartedSliderState extends State<_GetStartedSlider>
    with SingleTickerProviderStateMixin {
  static const double _pillHeight = 68;
  static const double _horizontalPad = 8;
  static const double _knobSize = 52;

  double _dragOffset = 0;
  bool _isDragging = false;
  bool _completed = false;

  late final AnimationController _nudgeController;
  late final Animation<double> _nudgeAnim;

  @override
  void initState() {
    super.initState();
    _nudgeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _nudgeAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0, end: 22)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 22, end: 0)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 55,
      ),
    ]).animate(_nudgeController);
  }

  @override
  void dispose() {
    _nudgeController.dispose();
    super.dispose();
  }

  void _triggerNudgeHint() {
    if (_completed || _isDragging) return;
    HapticFeedback.selectionClick();
    _nudgeController.forward(from: 0);
  }

  void _completeSlide(double maxTravel) {
    setState(() {
      _completed = true;
      _isDragging = false;
      _dragOffset = maxTravel;
    });
    Future.delayed(const Duration(milliseconds: 140), () {
      if (!mounted) return;
      widget.onSlideComplete();
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxTravel = math.max(
          0.0,
          constraints.maxWidth - (_horizontalPad * 2) - _knobSize,
        );
        final progress =
            maxTravel == 0 ? 0.0 : (_dragOffset / maxTravel).clamp(0.0, 1.0);

        return GestureDetector(
          onTap: _triggerNudgeHint,
          child: Container(
            height: _pillHeight,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.black,
              borderRadius: BorderRadius.circular(36),
            ),
            padding: const EdgeInsets.symmetric(horizontal: _horizontalPad),
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                // Subtle lime trail behind the knob as user slides
                if (progress > 0.01)
                  Positioned(
                    left: 0,
                    top: (_pillHeight - _knobSize) / 2,
                    width: _knobSize + _dragOffset,
                    height: _knobSize,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(_knobSize / 2),
                        color: AppColors.lime.withValues(
                          alpha: 0.14 + (0.16 * progress),
                        ),
                      ),
                    ),
                  ),

                // Centered "Get Started" label that fades & shifts gently as knob slides
                Center(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 80),
                    opacity: (1.0 - progress * 1.45).clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(progress * 18, 0),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Get Started',
                            style: AppTextStyles.mediaSans(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.white,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Draggable Lime Circle Knob
                AnimatedBuilder(
                  animation: _nudgeAnim,
                  builder: (context, child) {
                    final effectiveLeft =
                        (_dragOffset + _nudgeAnim.value).clamp(0.0, maxTravel);
                    return AnimatedPositioned(
                      duration: _isDragging
                          ? Duration.zero
                          : const Duration(milliseconds: 280),
                      curve: _completed
                          ? Curves.easeOutCubic
                          : Curves.easeOutBack,
                      left: effectiveLeft,
                      top: (_pillHeight - _knobSize) / 2,
                      child: child!,
                    );
                  },
                  child: GestureDetector(
                    key: const Key('get_started_knob'),
                    onHorizontalDragStart: (_) {
                      if (_completed) return;
                      _nudgeController.stop();
                      setState(() => _isDragging = true);
                    },
                    onHorizontalDragUpdate: (details) {
                      if (_completed) return;
                      setState(() {
                        _dragOffset = (_dragOffset + details.delta.dx)
                            .clamp(0.0, maxTravel);
                      });
                    },
                    onHorizontalDragEnd: (details) {
                      if (_completed) return;
                      final velocity = details.primaryVelocity ?? 0;
                      if (_dragOffset >= maxTravel * 0.62 || velocity > 380) {
                        _completeSlide(maxTravel);
                      } else {
                        setState(() {
                          _isDragging = false;
                          _dragOffset = 0;
                        });
                      }
                    },
                    onHorizontalDragCancel: () {
                      if (_completed) return;
                      setState(() {
                        _isDragging = false;
                        _dragOffset = 0;
                      });
                    },
                    child: AnimatedScale(
                      scale: _isDragging ? 1.06 : 1.0,
                      duration: const Duration(milliseconds: 120),
                      child: Container(
                        width: _knobSize,
                        height: _knobSize,
                        decoration: BoxDecoration(
                          color: AppColors.lime,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.lime.withValues(
                                alpha: _isDragging ? 0.35 : 0.15,
                              ),
                              blurRadius: _isDragging ? 14 : 6,
                            ),
                          ],
                        ),
                        child: Icon(
                          _completed
                              ? Icons.check_rounded
                              : Icons.chevron_right_rounded,
                          color: AppColors.black,
                          size: 32,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
