import 'dart:convert';
import 'dart:typed_data';

import 'package:emotional_face_classification/models/classification_result.dart';
import 'package:emotional_face_classification/providers/history_provider.dart';
import 'package:emotional_face_classification/screens/camera_screen.dart';
import 'package:emotional_face_classification/screens/classification_result_screen.dart';
import 'package:emotional_face_classification/screens/main_shell_screen.dart';
import 'package:emotional_face_classification/screens/onboarding_screen.dart';
import 'package:emotional_face_classification/screens/splash_screen.dart';
import 'package:emotional_face_classification/services/emotion_classifier_service.dart';
import 'package:emotional_face_classification/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('SplashScreen renders branding with lime theme', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const SplashScreen(autoNavigate: false),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));

    expect(find.text('Emotional'), findsOneWidget);
    expect(find.text('Face Classification'), findsOneWidget);
    expect(find.text('App'), findsOneWidget);
  });

  testWidgets('OnboardingScreen uses Ribeye Happy. and slides to MainShell',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    final happyText = tester.widget<Text>(find.text('Happy.'));
    expect(happyText.style?.fontFamily, 'Ribeye');

    final titleText = tester.widget<Text>(
      find.text('Klasifikasi Wajah\nDengan Deep\nLearning.'),
    );
    expect(titleText.style?.fontFamily, 'MediaSans');

    expect(find.text('Get Started'), findsOneWidget);

    await tester.tap(find.text('Get Started'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(MainShellScreen), findsNothing);

    await tester.drag(
      find.byKey(const Key('get_started_knob')),
      const Offset(340, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.byType(MainShellScreen), findsOneWidget);
  });

  testWidgets('HomeScreen displays all 3 Figma cards and switches to History',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const MainShellScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('Upload atau ambil\nlangsung fotomu.'), findsOneWidget);
    expect(find.text('Buka\nKamera'), findsOneWidget);
    expect(find.text('Upload\ndari file.'), findsOneWidget);
    expect(find.text('History\nClassification.'), findsOneWidget);

    await tester.tap(find.text('History\nClassification.'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('0 Scan'), findsOneWidget);
    expect(find.text('Belum Ada.'), findsOneWidget);
  });

  testWidgets('ClassificationResultScreen renders Ribeye emotion headline',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final testImage = img.Image(width: 48, height: 48);
    img.fill(testImage, color: img.ColorRgb8(245, 200, 175));
    final bytes = Uint8List.fromList(img.encodePng(testImage));

    final sample = ClassificationResult(
      id: '1',
      emotion: EmotionLabel.happy,
      confidence: 0.91,
      scores: const {
        EmotionLabel.happy: 0.91,
        EmotionLabel.neutral: 0.05,
        EmotionLabel.surprise: 0.04,
      },
      imageBase64: base64Encode(bytes),
      createdAt: DateTime(2026, 12, 14, 9, 30),
      source: CaptureSource.camera,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.theme,
          home: ClassificationResultScreen(
            imageBytes: bytes,
            source: CaptureSource.camera,
            existingResult: sample,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));

    final resultHeadline = tester.widget<Text>(find.text('Happy.'));
    expect(resultHeadline.style?.fontFamily, 'Ribeye');
    expect(find.text('91.0% Match'), findsOneWidget);
    expect(find.text('LIVE CAMERA'), findsOneWidget);
  });

  testWidgets('RealtimeDetectionPopupStack shows stacked popups and saves on tap',
      (tester) async {
    final testImage = img.Image(width: 32, height: 32);
    img.fill(testImage, color: img.ColorRgb8(220, 180, 140));
    final b64 = base64Encode(img.encodeJpg(testImage));

    final items = [
      ClassificationResult(
        id: 'pop-1',
        emotion: EmotionLabel.happy,
        confidence: 0.87,
        scores: const {EmotionLabel.happy: 0.87},
        imageBase64: b64,
        createdAt: DateTime(2026, 12, 14, 10, 0),
        source: CaptureSource.realtime,
      ),
      ClassificationResult(
        id: 'pop-2',
        emotion: EmotionLabel.surprise,
        confidence: 0.76,
        scores: const {EmotionLabel.surprise: 0.76},
        imageBase64: b64,
        createdAt: DateTime(2026, 12, 14, 10, 1),
        source: CaptureSource.realtime,
      ),
    ];

    ClassificationResult? tappedItem;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(
          body: Stack(
            children: [
              Positioned(
                top: 12,
                right: 12,
                child: RealtimeDetectionPopupStack(
                  items: items,
                  savedIds: const {'pop-2'},
                  onTapSave: (item) => tappedItem = item,
                  onDismiss: (_) {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Happy.'), findsOneWidget);
    expect(find.text('87%'), findsOneWidget);
    expect(find.text('Ketuk untuk simpan'), findsOneWidget);
    expect(find.text('Surprise.'), findsOneWidget);
    expect(find.text('Tersimpan ✓'), findsOneWidget);

    await tester.tap(find.text('Happy.'));
    expect(tappedItem?.id, 'pop-1');
  });

  test('HistoryNotifier persists and loads full results via SharedPreferences',
      () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final sample = ClassificationResult(
      id: 'sp-1',
      emotion: EmotionLabel.happy,
      confidence: 0.89,
      scores: const {EmotionLabel.happy: 0.89},
      imageBase64: base64Encode([1, 2, 3, 4]),
      createdAt: DateTime(2026, 12, 14, 10, 30),
      source: CaptureSource.realtime,
    );

    await container.read(historyProvider.notifier).addResult(sample);
    expect(container.read(historyProvider).length, 1);

    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList('classification_history_v2');
    expect(stored, isNotNull);
    expect(stored!.length, 1);
  });

  test('EmotionClassifierService returns normalized probabilities across 7 classes',
      () async {
    final testImage = img.Image(width: 64, height: 64);
    img.fill(testImage, color: img.ColorRgb8(245, 200, 175));
    final bytes = Uint8List.fromList(img.encodePng(testImage));

    final service = EmotionClassifierService();
    addTearDown(service.dispose);
    final result = await service.classifyImage(
      bytes: bytes,
      source: CaptureSource.upload,
      simulatedDelay: Duration.zero,
    );

    expect(result.scores.length, EmotionLabel.values.length);
    expect(result.imageBase64, isNotNull);
    final totalProb = result.scores.values.reduce((a, b) => a + b);
    expect(totalProb, closeTo(1.0, 0.001));
    expect(result.confidence, greaterThan(0));
    expect(result.confidence, lessThanOrEqualTo(1.0));

    // Verify different visual inputs produce distinct top predictions (not always Happy)
    final darkCoolImage = img.Image(width: 64, height: 64);
    img.fill(darkCoolImage, color: img.ColorRgb8(28, 36, 72));
    final darkResult = await service.classifyImage(
      bytes: Uint8List.fromList(img.encodePng(darkCoolImage)),
      source: CaptureSource.upload,
      simulatedDelay: Duration.zero,
    );
    expect(darkResult.emotion, isNot(EmotionLabel.happy));
  });

  test('parseModelLabels maps ResNet50 CK+/RAF-DB label indices accurately', () {
    const raw = '''
0 Angry
1 Disgust
2 Fear
3 Happy
4 Neutral
5 Sad
6 Surprise
''';
    final labels = parseModelLabels(raw);
    expect(labels, const [
      EmotionLabel.angry,
      EmotionLabel.disgust,
      EmotionLabel.fear,
      EmotionLabel.happy,
      EmotionLabel.neutral,
      EmotionLabel.sad,
      EmotionLabel.surprise,
    ]);
  });

  test('computeSquareFaceCrop tightly squares face box inside image bounds', () {
    final crop = computeSquareFaceCrop(
      faceBox: const Rect.fromLTWH(20, 40, 100, 120),
      imageWidth: 300,
      imageHeight: 300,
    );
    expect(crop.width, closeTo(crop.height, 0.001));
    expect(crop.left, greaterThanOrEqualTo(0));
    expect(crop.top, greaterThanOrEqualTo(0));
    expect(crop.right, lessThanOrEqualTo(300));
    expect(crop.bottom, lessThanOrEqualTo(300));
  });

  test('buildEmotionInputTensor normalizes RGB pixels to [0.0, 1.0]', () {
    final sample = img.Image(width: 224, height: 224);
    img.fill(sample, color: img.ColorRgb8(0, 128, 255));
    final tensor = buildEmotionInputTensor(sample);
    expect(tensor.length, 224 * 224 * 3);
    expect(tensor[0], closeTo(0.0, 0.001));
    expect(tensor[1], closeTo(128 / 255.0, 0.005));
    expect(tensor[2], closeTo(1.0, 0.001));
  });

  test('prepareAlignedFaceCrop handles tilted faces and produces 224x224 crop',
      () {
    final source = img.Image(width: 400, height: 400);
    img.fill(source, color: img.ColorRgb8(180, 140, 120));
    final aligned = prepareAlignedFaceCrop(
      image: source,
      faceBox: const Rect.fromLTWH(110, 90, 160, 190),
      rollDegrees: 18.0,
      targetSize: 224,
    );
    expect(aligned, isNotNull);
    expect(aligned!.width, 224);
    expect(aligned.height, 224);
  });

  test('normalizeFaceLighting stretches flat low-contrast face crops', () {
    final flat = img.Image(width: 32, height: 32);
    for (int y = 0; y < 32; y++) {
      for (int x = 0; x < 32; x++) {
        final v = 70 + ((x + y) % 30);
        flat.setPixelRgb(x, y, v, v, v);
      }
    }
    final normalized = normalizeFaceLighting(flat);
    int minV = 255;
    int maxV = 0;
    for (int y = 0; y < 32; y++) {
      for (int x = 0; x < 32; x++) {
        final r = normalized.getPixel(x, y).r.toInt();
        if (r < minV) minV = r;
        if (r > maxV) maxV = r;
      }
    }
    expect(maxV - minV, greaterThan(35));
  });

  test('EmotionClassifierService with model runner detects all 7 emotions',
      () async {
    final testImage = img.Image(width: 120, height: 120);
    img.fill(testImage, color: img.ColorRgb8(200, 160, 140));
    final bytes = Uint8List.fromList(img.encodePng(testImage));

    for (int idx = 0; idx < EmotionClassifierService.defaultModelLabels.length; idx++) {
      final expectedEmotion = EmotionClassifierService.defaultModelLabels[idx];
      final service = EmotionClassifierService(
        enableMlKit: false,
        customRunner: (tensor) async {
          expect(tensor.length, 224 * 224 * 3);
          return List<double>.generate(7, (i) => i == idx ? 0.85 : 0.025);
        },
      );
      final result = await service.classifyImage(
        bytes: bytes,
        source: CaptureSource.upload,
        simulatedDelay: Duration.zero,
      );
      service.dispose();

      expect(result.emotion, expectedEmotion);
      expect(result.confidence, closeTo(0.85, 0.001));
    }
  });

  test('smoothEmotionScores snaps rapidly when expression changes', () {
    final prev = {
      for (final e in EmotionLabel.values) e: e == EmotionLabel.neutral ? 0.90 : 0.016,
    };
    final curr = {
      for (final e in EmotionLabel.values) e: e == EmotionLabel.surprise ? 0.65 : 0.058,
    };
    final smoothed = smoothEmotionScores(previous: prev, current: curr, alpha: 0.65);
    expect(smoothed[EmotionLabel.surprise]!, greaterThan(smoothed[EmotionLabel.neutral]!));
    final total = smoothed.values.reduce((a, b) => a + b);
    expect(total, closeTo(1.0, 0.0001));
  });
}
