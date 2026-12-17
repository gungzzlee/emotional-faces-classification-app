import 'dart:convert';

import 'package:emotional_face_classification/models/classification_result.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kHistoryPrefsKey = 'classification_history_v2';
const _kMaxHistoryItems = 40;

final activeTabProvider = StateProvider<int>((ref) => 0);

final historyProvider =
    NotifierProvider<HistoryNotifier, List<ClassificationResult>>(
  HistoryNotifier.new,
);

class HistoryNotifier extends Notifier<List<ClassificationResult>> {
  @override
  List<ClassificationResult> build() {
    _loadHistory();
    return [];
  }

  Future<void> _loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_kHistoryPrefsKey);
      if (raw == null) return;

      final loaded = <ClassificationResult>[];
      for (final item in raw) {
        try {
          final map = jsonDecode(item) as Map<String, dynamic>;
          loaded.add(ClassificationResult.fromJson(map));
        } catch (_) {
          // Ignore malformed entry.
        }
      }
      state = loaded;
    } catch (_) {
      // SharedPreferences unavailable in isolated unit tests without mock.
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = state.map((e) => jsonEncode(e.toJson())).toList();
      await prefs.setStringList(_kHistoryPrefsKey, encoded);
    } catch (_) {
      // Ignore persistence errors.
    }
  }

  Future<void> addResult(ClassificationResult result) async {
    if (state.any((e) => e.id == result.id)) return;
    final updated = [result, ...state];
    if (updated.length > _kMaxHistoryItems) {
      updated.removeRange(_kMaxHistoryItems, updated.length);
    }
    state = updated;
    await _persist();
  }

  bool containsId(String id) => state.any((e) => e.id == id);

  Future<void> removeResult(String id) async {
    state = state.where((e) => e.id != id).toList();
    await _persist();
  }

  Future<void> clearAll() async {
    state = [];
    await _persist();
  }
}
