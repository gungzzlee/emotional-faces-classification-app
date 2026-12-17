import 'package:emotional_face_classification/models/classification_result.dart';
import 'package:emotional_face_classification/providers/history_provider.dart';
import 'package:emotional_face_classification/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider);
    final totalScans = history.length;

    final avgConfidence = totalScans == 0
        ? 0.0
        : history.map((e) => e.confidence).reduce((a, b) => a + b) / totalScans;

    EmotionLabel dominantEmotion = EmotionLabel.happy;
    if (totalScans > 0) {
      final counts = <EmotionLabel, int>{};
      for (final item in history) {
        counts[item.emotion] = (counts[item.emotion] ?? 0) + 1;
      }
      dominantEmotion = counts.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 120),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ringkasan\n& Info Model.',
                style: AppTextStyles.mediaSans(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: AppColors.white,
                  height: 1.04,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 20),

              // Dominant Emotion Spotlight Card (#E4EBF5)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: AppColors.lime,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Image.asset(
                          AppAssets.onboardingPortrait,
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -0.35),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            totalScans == 0
                                ? 'Ekspresi Utama'
                                : 'Ekspresi Terbanyak',
                            style: AppTextStyles.mediaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.black.withValues(alpha: 0.65),
                            ),
                          ),
                          Text(
                            dominantEmotion.headlineWithDot,
                            style: AppTextStyles.ribeye(
                              fontSize: 34,
                              color: AppColors.black,
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      dominantEmotion.emoji,
                      style: const TextStyle(fontSize: 34),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Stats Row
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.lime,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total Scan',
                            style: AppTextStyles.mediaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.black,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '$totalScans',
                            style: AppTextStyles.mediaSans(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              color: AppColors.black,
                              height: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.darkCard,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppColors.darkCardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Rata-rata Match',
                            style: AppTextStyles.mediaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.mutedText,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${(avgConfidence * 100).toStringAsFixed(1)}%',
                            style: AppTextStyles.mediaSans(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              color: AppColors.white,
                              height: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Supported Emotions & Model Info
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
                      '7 Kelas Ekspresi Wajah',
                      style: AppTextStyles.mediaSans(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Klasifikasi berbasis Deep Learning untuk mengenali ekspresi wajah secara instan melalui kamera maupun unggahan foto.',
                      style: AppTextStyles.mediaSans(
                        fontSize: 13,
                        color: AppColors.mutedText,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: EmotionLabel.values.map((e) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.black,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppColors.darkCardBorder),
                          ),
                          child: Text(
                            '${e.emoji} ${e.displayTitle}',
                            style: AppTextStyles.mediaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.white,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),

              if (totalScans > 0) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: AppColors.darkCard,
                          title: Text(
                            'Hapus Semua Riwayat?',
                            style: AppTextStyles.mediaSans(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.white,
                            ),
                          ),
                          content: Text(
                            'Semua hasil klasifikasi yang tersimpan akan dihapus permanen.',
                            style: AppTextStyles.mediaSans(
                              fontSize: 14,
                              color: AppColors.mutedText,
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: const Text('Batal'),
                            ),
                            ElevatedButton(
                              onPressed: () => Navigator.of(ctx).pop(true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.lime,
                                foregroundColor: AppColors.black,
                              ),
                              child: const Text('Hapus'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        await ref.read(historyProvider.notifier).clearAll();
                      }
                    },
                    icon: const Icon(Icons.delete_sweep_rounded),
                    label: Text(
                      'Hapus Semua Riwayat',
                      style: AppTextStyles.mediaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.redAccent,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: BorderSide(
                        color: Colors.redAccent.withValues(alpha: 0.4),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
