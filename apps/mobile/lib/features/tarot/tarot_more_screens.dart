import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'tarot_draw_screen.dart';
import 'tarot_history.dart';
import 'tarot_widgets.dart';

/// 카드 사전: 78장을 묶음별로 보고, 눌러서 키워드·상징·정/역방향 풀이를 본다.
class TarotDictionaryScreen extends ConsumerStatefulWidget {
  const TarotDictionaryScreen({super.key});

  @override
  ConsumerState<TarotDictionaryScreen> createState() => _TarotDictionaryScreenState();
}

class _TarotDictionaryScreenState extends ConsumerState<TarotDictionaryScreen> {
  String _group = 'major';
  static const _groups = [
    ('major', '메이저'),
    ('wands', '완드·불'),
    ('cups', '컵·물'),
    ('swords', '소드·바람'),
    ('pentacles', '펜타클·흙'),
  ];

  @override
  Widget build(BuildContext context) {
    final cards = ref.watch(tarotCardsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('카드 사전')),
      body: switch (cards) {
        AsyncData(:final value) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            const Text('메이저 22장은 삶의 큰 흐름을, 마이너 56장은 하루하루의 일을 이야기해요.',
                style: TextStyle(color: AppColors.muted, height: 1.4)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (code, label) in _groups)
                ChoiceChip(
                  key: Key('dict_group_$code'),
                  label: Text(label),
                  selected: _group == code,
                  onSelected: (_) => setState(() => _group = code),
                ),
            ]),
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 12, children: [
              for (final e in value.where((e) => (e.card.suit ?? 'major') == _group))
                GestureDetector(
                  key: Key('dict_${e.card.code}'),
                  onTap: () => _show(context, e),
                  child: TarotFace(card: e.card, width: 74),
                ),
            ]),
          ]),
        AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(tarotCardsProvider)),
        _ => const Loading(),
      },
    );
  }

  void _show(BuildContext context, TarotDictEntry e) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.8,
          maxChildSize: 0.95,
          builder: (_, scroll) => ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [
            Center(child: TarotFace(card: e.card, width: 120)),
            const SizedBox(height: 12),
            Text(e.card.name,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(e.symbol, style: const TextStyle(height: 1.6)),
            const SectionTitle('바로 섰을 때'),
            KeywordChips(e.keywordsUp),
            const SizedBox(height: 8),
            Text(e.textUp ?? '풀이를 준비하고 있어요.', key: const Key('dict_text_up'), style: const TextStyle(height: 1.6)),
            const SectionTitle('거꾸로 섰을 때'),
            KeywordChips(e.keywordsRev, color: AppColors.peach),
            const SizedBox(height: 8),
            Text(e.textRev ?? '풀이를 준비하고 있어요.', style: const TextStyle(height: 1.6)),
          ]),
        ),
      );
}

/// 내 타로 기록: 이 휴대폰에 쌓인 뽑기 결과
class TarotHistoryScreen extends ConsumerWidget {
  const TarotHistoryScreen({super.key});

  static String _when(DateTime t) =>
      '${t.year}.${t.month.toString().padLeft(2, '0')}.${t.day.toString().padLeft(2, '0')} '
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(tarotHistoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('내 타로 기록'), actions: [
        if (items.isNotEmpty)
          TextButton(
            onPressed: () async {
              if (await confirm(context, '기록 모두 지우기', '이 휴대폰에 저장된 타로 기록을 모두 지울까요?', ok: '지우기')) {
                ref.read(tarotHistoryProvider.notifier).clear();
              }
            },
            child: const Text('모두 지우기'),
          ),
      ]),
      body: items.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('아직 뽑은 카드가 없어요.\n타로를 뽑으면 여기에 차곡차곡 쌓여요.',
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, height: 1.5)),
              ),
            )
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
              Text('최근 ${TarotHistory.max}개까지 이 휴대폰에만 보관돼요.',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              const SizedBox(height: 8),
              for (final (i, e) in items.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Dismissible(
                    key: ValueKey('${e.savedAt.toIso8601String()}_$i'),
                    direction: DismissDirection.endToStart,
                    onDismissed: (_) => ref.read(tarotHistoryProvider.notifier).remove(e),
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      child: const Icon(Icons.delete_outline, color: AppColors.low),
                    ),
                    child: SoftCard(
                      key: Key('tarot_history_$i'),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => _HistoryDetail(entry: e, when: _when(e.savedAt)))),
                      child: Row(children: [
                        if (e.result.summary != null) ScoreRing(score: e.result.summary!.score, size: 52),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${e.result.spreadLabel ?? '타로'} · ${e.result.topicLabel}',
                                style: const TextStyle(fontWeight: FontWeight.w800)),
                            if (e.result.question != null)
                              Text(e.result.question!, maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text(e.result.cards.map((c) => c.name).join(', '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                            Text(_when(e.savedAt), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                          ]),
                        ),
                        const Icon(Icons.chevron_right, color: AppColors.muted),
                      ]),
                    ),
                  ),
                ),
            ]),
    );
  }
}

class _HistoryDetail extends StatelessWidget {
  const _HistoryDetail({required this.entry, required this.when});
  final TarotHistoryEntry entry;
  final String when;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(when)),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
          TarotResultView(
            result: entry.result,
            opened: {for (var i = 0; i < entry.result.cards.length; i++) i},
          ),
          DisclaimerBanner(text: entry.result.disclaimer),
        ]),
      );
}

/// 이달의 타로: 이달 초·중순·말 세 장(한 달 동안 같음)
class TarotMonthScreen extends ConsumerStatefulWidget {
  const TarotMonthScreen({super.key});
  @override
  ConsumerState<TarotMonthScreen> createState() => _TarotMonthScreenState();
}

class _TarotMonthScreenState extends ConsumerState<TarotMonthScreen> {
  final _opened = <int>{};

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('${DateTime.now().month}월의 타로')),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
          switch (ref.watch(tarotMonthProvider)) {
            AsyncData(:final value) => TarotResultView(
                result: value,
                opened: _opened,
                onOpen: (i) => setState(() => _opened.add(i)),
                onOpenAll: () => setState(() => _opened.addAll(List.generate(value.cards.length, (i) => i))),
              ),
            AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(tarotMonthProvider)),
            _ => const Loading(),
          },
        ]),
      );
}
