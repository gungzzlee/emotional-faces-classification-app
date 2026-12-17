import 'package:emotional_face_classification/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SlideToCameraButton extends StatefulWidget {
  const SlideToCameraButton({
    super.key,
    required this.onSlideComplete,
    this.width = 186,
    this.height = 62,
  });

  final VoidCallback onSlideComplete;
  final double width;
  final double height;

  @override
  State<SlideToCameraButton> createState() => _SlideToCameraButtonState();
}

class _SlideToCameraButtonState extends State<SlideToCameraButton> {
  double _dragOffset = 0;
  bool _isDragging = false;
  bool _isTriggered = false;

  static const double _padding = 5;
  static const double _borderWidth = 1;

  double get _innerHeight => widget.height - (_padding * 2) - (_borderWidth * 2);
  double get _innerWidth => widget.width - (_padding * 2) - (_borderWidth * 2);
  double get _knobSize => _innerHeight;
  double get _maxTravel => _innerWidth - _knobSize;

  void _handleDragStart(DragStartDetails details) {
    if (_isTriggered) return;
    setState(() => _isDragging = true);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_isTriggered) return;
    setState(() {
      _dragOffset = (_dragOffset + details.delta.dx).clamp(0.0, _maxTravel);
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    if (_isTriggered) return;
    final velocity = details.primaryVelocity ?? 0;
    if (_dragOffset >= _maxTravel * 0.6 || velocity > 350) {
      _triggerAction();
    } else {
      setState(() {
        _isDragging = false;
        _dragOffset = 0;
      });
    }
  }

  void _triggerAction() {
    setState(() {
      _isTriggered = true;
      _isDragging = false;
      _dragOffset = _maxTravel;
    });
    HapticFeedback.mediumImpact();
    widget.onSlideComplete();

    Future.delayed(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() {
        _isTriggered = false;
        _dragOffset = 0;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final progress =
        _maxTravel <= 0 ? 0.0 : (_dragOffset / _maxTravel).clamp(0.0, 1.0);

    return Container(
      width: widget.width,
      height: widget.height,
      padding: const EdgeInsets.all(_padding),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.height / 2),
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            AppColors.black.withValues(alpha: 0.24),
            AppColors.white.withValues(alpha: 0.45),
          ],
        ),
        border: Border.all(
          color: AppColors.white.withValues(alpha: 0.35),
          width: _borderWidth,
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Target camera circle on the right (also tappable as accessible shortcut)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: GestureDetector(
              onTap: _triggerAction,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 120),
                opacity: (1.0 - progress * 0.35).clamp(0.4, 1.0),
                child: Container(
                  width: _knobSize,
                  height: _knobSize,
                  decoration: const BoxDecoration(
                    color: AppColors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.photo_camera_outlined,
                    color: AppColors.black,
                    size: 24,
                  ),
                ),
              ),
            ),
          ),

          // Draggable black chevron circle on the left
          AnimatedPositioned(
            duration: _isDragging
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            left: _dragOffset,
            top: 0,
            bottom: 0,
            child: GestureDetector(
              onHorizontalDragStart: _handleDragStart,
              onHorizontalDragUpdate: _handleDragUpdate,
              onHorizontalDragEnd: _handleDragEnd,
              onHorizontalDragCancel: () {
                if (!_isTriggered) {
                  setState(() {
                    _isDragging = false;
                    _dragOffset = 0;
                  });
                }
              },
              onTap: _triggerAction,
              child: Container(
                width: _knobSize,
                height: _knobSize,
                decoration: BoxDecoration(
                  color: AppColors.black,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.black.withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.keyboard_double_arrow_right_rounded,
                  color: AppColors.white,
                  size: 26,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
