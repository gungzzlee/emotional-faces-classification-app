import 'dart:async';

import 'package:emotional_face_classification/screens/onboarding_screen.dart';
import 'package:emotional_face_classification/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key, this.autoNavigate = true});

  final bool autoNavigate;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  Timer? _navigationTimer;
  late final AnimationController _strokeController;
  late final Animation<double> _strokeProgress;

  @override
  void initState() {
    super.initState();
    _strokeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _strokeProgress = CurvedAnimation(
      parent: _strokeController,
      curve: Curves.easeOutCubic,
    );
    Future.delayed(const Duration(milliseconds: 480), () {
      if (mounted) {
        _strokeController.forward();
      }
    });
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ));

    if (widget.autoNavigate) {
      _navigationTimer = Timer(const Duration(seconds: 3), () {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            pageBuilder: (context, animation1, animation2) =>
                const OnboardingScreen(),
            transitionDuration: const Duration(milliseconds: 500),
            transitionsBuilder: (context, animation1, animation2, child) {
              return SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(1, 0),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                  parent: animation1,
                  curve: Curves.easeOutCubic,
                )),
                child: child,
              );
            },
          ),
        );
      });
    }
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _strokeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lime,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Emotional',
                    style: AppTextStyles.mediaSans(
                      fontSize: 48,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black,
                      letterSpacing: 0.5,
                      height: 1.0,
                    ),
                  )
                      .animate()
                      .fadeIn(duration: 700.ms)
                      .slideY(begin: 0.2, end: 0, curve: Curves.easeOut),
                  Text(
                    'Face Classification',
                    style: AppTextStyles.mediaSans(
                      fontSize: 38,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black,
                      letterSpacing: 0.3,
                      height: 1.05,
                    ),
                  )
                      .animate(delay: 150.ms)
                      .fadeIn(duration: 700.ms)
                      .slideY(begin: 0.2, end: 0, curve: Curves.easeOut),
                  const SizedBox(height: 2),
                  Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.bottomCenter,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 36),
                        child: Text(
                          'App',
                          style: AppTextStyles.mediaSans(
                            fontSize: 132,
                            fontWeight: FontWeight.w900,
                            color: AppColors.black,
                            letterSpacing: -1.5,
                            height: 0.92,
                          ),
                        )
                            .animate(delay: 280.ms)
                            .fadeIn(duration: 700.ms)
                            .scale(
                              begin: const Offset(0.92, 0.92),
                              end: const Offset(1, 1),
                              curve: Curves.easeOutBack,
                            ),
                      ),
                      Positioned(
                        left: -18,
                        right: -30,
                        bottom: 0,
                        height: 46,
                        child: AnimatedBuilder(
                          animation: _strokeProgress,
                          builder: (context, _) {
                            return CustomPaint(
                              painter: _SplashUnderlinePainter(
                                progress: _strokeProgress.value,
                                color: AppColors.black,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SplashUnderlinePainter extends CustomPainter {
  const _SplashUnderlinePainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final w = size.width;
    final h = size.height;

    final fullPath = Path()
      ..moveTo(w * 0.03, h * 0.14)
      ..quadraticBezierTo(w * 0.48, h * 0.04, w * 0.86, h * 0.34)
      ..quadraticBezierTo(w * 0.91, h * 0.39, w * 0.81, h * 0.41)
      ..lineTo(w * 0.64, h * 0.43)
      ..quadraticBezierTo(w * 0.57, h * 0.44, w * 0.65, h * 0.50)
      ..lineTo(w * 0.97, h * 0.90);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final metrics = fullPath.computeMetrics().toList();
    if (metrics.isEmpty) return;

    final metric = metrics.first;
    final drawnPath = metric.extractPath(0, metric.length * progress.clamp(0.0, 1.0));
    canvas.drawPath(drawnPath, paint);
  }

  @override
  bool shouldRepaint(covariant _SplashUnderlinePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
