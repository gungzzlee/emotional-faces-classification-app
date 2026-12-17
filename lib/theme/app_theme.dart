import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color lime = Color(0xFFD4FF58);
  static const Color black = Color(0xFF000000);
  static const Color white = Color(0xFFE4EBF5);

  static const Color darkSurface = Color(0xFF121212);
  static const Color darkCard = Color(0xFF1A1A1A);
  static const Color darkCardBorder = Color(0xFF2B2B2B);
  static const Color mutedText = Color(0xFF9BA3AE);
}

class AppAssets {
  AppAssets._();

  static const String splashCurve = 'assets/images/vector/garis_melengkung.png';
  static const String onboardingPortrait =
      'assets/images/creative-smart-asian-male-with-glasses-facial-emotional-portrait-with-happiness-confident-feeling-white-background 2.png';
  static const String cameraSelfieMan =
      'assets/images/smiling-young-guy-taking-selfie-photo-smartphone-indian-man-using-digital-device-Photoroom 2.png';
  static const String uploadFileMan =
      'assets/images/sociable-happy-relaxed-young-stylish-modern-unshaven-guy-glasses-black-beanie-blue-shirt-holding-smartphone-paper-cup-coffee-smiling-device-screen-joyfully-Photoroom 2.png';
  static const String historyMan =
      'assets/images/cheerful-smiling-young-man-glasses-drinking-coffee-holding-smartphone-looking-excited-camera-standing-white-background-Photoroom 2.png';
}

class AppTextStyles {
  AppTextStyles._();

  static TextStyle mediaSans({
    double fontSize = 16,
    FontWeight fontWeight = FontWeight.w400,
    Color color = AppColors.white,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: 'MediaSans',
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle ribeye({
    double fontSize = 44,
    Color color = AppColors.black,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: 'Ribeye',
      fontSize: fontSize,
      fontWeight: FontWeight.w400,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData get theme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.black,
      fontFamily: 'MediaSans',
      colorScheme: const ColorScheme.dark(
        primary: AppColors.lime,
        onPrimary: AppColors.black,
        secondary: AppColors.white,
        onSecondary: AppColors.black,
        surface: AppColors.darkCard,
        onSurface: AppColors.white,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.darkCard,
        contentTextStyle: AppTextStyles.mediaSans(
          fontSize: 14,
          color: AppColors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.darkCardBorder),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
