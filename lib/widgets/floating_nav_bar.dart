import 'package:emotional_face_classification/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(40),
        border: Border.all(
          color: AppColors.darkCardBorder,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.55),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _NavIconButton(
            icon: Icons.home_rounded,
            isSelected: currentIndex == 0,
            tooltip: 'Home',
            onTap: () {
              HapticFeedback.selectionClick();
              onTap(0);
            },
          ),
          const SizedBox(width: 10),
          _NavIconButton(
            icon: Icons.history_rounded,
            isSelected: currentIndex == 1,
            tooltip: 'History',
            onTap: () {
              HapticFeedback.selectionClick();
              onTap(1);
            },
          ),
          const SizedBox(width: 10),
          _AvatarNavButton(
            isSelected: currentIndex == 2,
            onTap: () {
              HapticFeedback.selectionClick();
              onTap(2);
            },
          ),
        ],
      ),
    );
  }
}

class _NavIconButton extends StatelessWidget {
  const _NavIconButton({
    required this.icon,
    required this.isSelected,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final bool isSelected;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: isSelected ? AppColors.lime : AppColors.white,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: AppColors.black,
            size: 27,
          ),
        ),
      ),
    );
  }
}

class _AvatarNavButton extends StatelessWidget {
  const _AvatarNavButton({
    required this.isSelected,
    required this.onTap,
  });

  final bool isSelected;
  final VoidCallback onTap;

  static const ColorFilter _grayscaleFilter = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Profil & Model',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: 54,
          height: 54,
          padding: EdgeInsets.all(isSelected ? 2.5 : 0),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isSelected ? AppColors.lime : AppColors.white,
          ),
          child: ClipOval(
            child: Container(
              color: AppColors.white,
              child: ColorFiltered(
                colorFilter: _grayscaleFilter,
                child: Image.asset(
                  AppAssets.onboardingPortrait,
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.35),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
