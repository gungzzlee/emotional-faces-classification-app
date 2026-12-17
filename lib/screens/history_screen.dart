import 'package:emotional_face_classification/models/classification_result.dart';
import 'package:emotional_face_classification/providers/history_provider.dart';
import 'package:emotional_face_classification/screens/camera_screen.dart';
import 'package:emotional_face_classification/screens/classification_result_screen.dart';
import 'package:emotional_face_classification/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  EmotionLabel? _selectedFilter;

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(historyProvider);
    final filtered = _selectedFilter == null
        ? history
        : history.where((item) => item.emotion == _selectedFilter).toList();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'History\nClassification.',
                      style: AppTextStyles.mediaSans(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        color: AppColors.white,
                        height: 1.04,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.lime,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Text(
                      '${history.length} Scan',
                      style: AppTextStyles.mediaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Filter Chips
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  _FilterChipPill(
                    label: 'Semua',
                    isSelected: _selectedFilter == null,
                    onTap: () => setState(() => _selectedFilter = null),
                  ),
                  ...EmotionLabel.values.map((emotion) {
                    return Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: _FilterChipPill(
                        label: emotion.displayTitle,
                        isSelected: _selectedFilter == emotion,
                        onTap: () => setState(() => _selectedFilter = emotion),
                      ),
                    );
                  }),
                ],
              ),
            ),

            const SizedBox(height: 16),

            Expanded(
              child: filtered.isEmpty
                  ? _EmptyHistoryState(
                      isFiltered: _selectedFilter != null,
                      onClearFilter: () =>
                          setState(() => _selectedFilter = null),
                      onOpenCamera: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const CameraScreen(),
                          ),
                        );
                      },
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 118),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        return _HistoryItemCard(
                          item: item,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ClassificationResultScreen(
                                  imageBytes: item.imageBytes,
                                  source: item.source,
                                  existingResult: item,
                                ),
                              ),
                            );
                          },
                          onDelete: () {
                            ref
                                .read(historyProvider.notifier)
                                .removeResult(item.id);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.lime : AppColors.darkCard,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected ? AppColors.lime : AppColors.darkCardBorder,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.mediaSans(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: isSelected ? AppColors.black : AppColors.white,
          ),
        ),
      ),
    );
  }
}

class _HistoryItemCard extends StatelessWidget {
  const _HistoryItemCard({
    required this.item,
    required this.onTap,
    required this.onDelete,
  });

  final ClassificationResult item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final formattedDate =
        DateFormat('d MMM yyyy • HH:mm', 'id_ID').format(item.createdAt);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.darkCard,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.darkCardBorder),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                width: 72,
                height: 72,
                child: _buildThumbnail(),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.emotion.headlineWithDot,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.ribeye(
                            fontSize: 22,
                            color: AppColors.white,
                            height: 1.1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lime,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${(item.confidence * 100).toStringAsFixed(0)}%',
                          style: AppTextStyles.mediaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.emotion.indonesianLabel} • ${_sourceLabel(item.source)}',
                    style: AppTextStyles.mediaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.white.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formattedDate,
                    style: AppTextStyles.mediaSans(
                      fontSize: 12,
                      color: AppColors.mutedText,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onDelete,
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.mutedText,
                size: 20,
              ),
              tooltip: 'Hapus',
            ),
          ],
        ),
      ),
    );
  }

  String _sourceLabel(CaptureSource source) => switch (source) {
        CaptureSource.camera => 'Kamera',
        CaptureSource.realtime => 'Realtime',
        CaptureSource.upload => 'Upload File',
      };

  Widget _buildThumbnail() {
    final bytes = item.imageBytes;
    if (bytes != null) {
      return Image.memory(bytes, fit: BoxFit.cover);
    }
    return Container(
      color: AppColors.white,
      child: Center(
        child: Text(
          item.emotion.emoji,
          style: const TextStyle(fontSize: 32),
        ),
      ),
    );
  }
}

class _EmptyHistoryState extends StatelessWidget {
  const _EmptyHistoryState({
    required this.isFiltered,
    required this.onClearFilter,
    required this.onOpenCamera,
  });

  final bool isFiltered;
  final VoidCallback onClearFilter;
  final VoidCallback onOpenCamera;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(26),
        decoration: BoxDecoration(
          color: AppColors.darkCard,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppColors.darkCardBorder),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: AppColors.lime,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.history_toggle_off_rounded,
                color: AppColors.black,
                size: 34,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              isFiltered ? 'Kosong.' : 'Belum Ada.',
              style: AppTextStyles.ribeye(
                fontSize: 30,
                color: AppColors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isFiltered
                  ? 'Tidak ada hasil klasifikasi untuk filter emosi ini.'
                  : 'Ambil foto atau upload gambar wajah untuk melihat riwayat klasifikasi emosimu.',
              textAlign: TextAlign.center,
              style: AppTextStyles.mediaSans(
                fontSize: 14,
                color: AppColors.mutedText,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: isFiltered ? onClearFilter : onOpenCamera,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.lime,
                foregroundColor: AppColors.black,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
              ),
              child: Text(
                isFiltered ? 'Tampilkan Semua' : 'Buka Kamera Sekarang',
                style: AppTextStyles.mediaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
