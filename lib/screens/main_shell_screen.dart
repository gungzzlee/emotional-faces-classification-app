import 'package:emotional_face_classification/providers/history_provider.dart';
import 'package:emotional_face_classification/screens/history_screen.dart';
import 'package:emotional_face_classification/screens/home_screen.dart';
import 'package:emotional_face_classification/screens/profile_screen.dart';
import 'package:emotional_face_classification/theme/app_theme.dart';
import 'package:emotional_face_classification/widgets/floating_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MainShellScreen extends ConsumerWidget {
  const MainShellScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeTab = ref.watch(activeTabProvider);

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
          bottom: false,
          child: Stack(
            children: [
              IndexedStack(
                index: activeTab,
                children: const [
                  HomeScreen(),
                  HistoryScreen(),
                  ProfileScreen(),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 24,
                child: SafeArea(
                  top: false,
                  child: Center(
                    child: FloatingNavBar(
                      currentIndex: activeTab,
                      onTap: (index) {
                        ref.read(activeTabProvider.notifier).state = index;
                      },
                    ),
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
