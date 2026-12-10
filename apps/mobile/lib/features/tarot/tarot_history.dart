import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/models.dart';
import '../../state/providers.dart';

/// 내 타로 기록: 뽑은 결과를 이 휴대폰에 최근 [TarotHistory.max]개까지 보관한다(서버에는 남기지 않음).
class TarotHistoryEntry {
  const TarotHistoryEntry(this.savedAt, this.result);
  final DateTime savedAt;
  final TarotResult result;
}

class TarotHistory extends Notifier<List<TarotHistoryEntry>> {
  static const key = 'tarot_history';
  static const max = 30;

  @override
  List<TarotHistoryEntry> build() {
    final raw = ref.read(sharedPrefsProvider).getString(key);
    if (raw == null) return const [];
    try {
      return [
        for (final e in jsonDecode(raw) as List)
          TarotHistoryEntry(DateTime.parse(e['at'] as String),
              TarotResult.fromJson(((e['result']) as Map).cast<String, dynamic>())),
      ];
    } catch (_) {
      return const [];
    }
  }

  void add(TarotResult r) {
    if (r.raw.isEmpty) return;
    state = [TarotHistoryEntry(DateTime.now(), r), ...state].take(max).toList();
    _save();
  }

  void remove(TarotHistoryEntry e) {
    state = state.where((x) => x != e).toList();
    _save();
  }

  void clear() {
    state = const [];
    _save();
  }

  void _save() => ref.read(sharedPrefsProvider).setString(
      key,
      jsonEncode([
        for (final e in state) {'at': e.savedAt.toIso8601String(), 'result': e.result.raw},
      ]));
}

final tarotHistoryProvider = NotifierProvider<TarotHistory, List<TarotHistoryEntry>>(TarotHistory.new);
