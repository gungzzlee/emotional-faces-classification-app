import 'package:emotional_face_classification/screens/splash_screen.dart';
import 'package:emotional_face_classification/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:responsive_framework/responsive_framework.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
  ));
  runApp(
    ProviderScope(
      child: ResponsiveBreakpoints.builder(
        breakpoints: const [
          Breakpoint(start: 0, end: 600, name: 'MOBILE_SMALL'),
          Breakpoint(start: 600, end: 768, name: 'MOBILE_LARGE'),
          Breakpoint(start: 768, end: 1024, name: 'TABLET'),
          Breakpoint(start: 1024, end: 1280, name: 'LAPTOP_SMALL'),
          Breakpoint(start: 1280, end: 1536, name: 'LAPTOP_MEDIUM'),
          Breakpoint(start: 1536, end: 1920, name: 'LAPTOP_LARGE'),
          Breakpoint(start: 1920, end: double.infinity, name: '4K'),
        ],
        child: const MyApp(),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Emotion Classification',
      theme: AppTheme.theme,
      home: const SplashScreen(),
    );
  }
}
