import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../share/share_card.dart';
import 'tarot_widgets.dart';

export 'tarot_widgets.dart';

/// 타로 첫 화면: 오늘의 카드(하루 고정) + 주제 고르기 + 뽑는 방식 고르기 + 카드 사전·내 기록
class TarotScreen extends ConsumerStatefulWidget {
  const TarotScreen({super.key});

  @override
  ConsumerState<TarotScreen> createState() => _TarotScreenState();
}

class _TarotScreenState extends ConsumerState<TarotScreen> {
  bool _todayOpen = false;
  String _topic = 'general';

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(tarotTodayProvider);
    final spreads = ref.watch(tarotSpreadsProvider).value ?? TarotSpreads.fallback;
    return Scaffold(
      appBar: AppBar(title: const Text('타로'), actions: [
        IconButton(
          key: const Key('tarot_dictionary'),
          tooltip: '카드 사전',
          icon: const Icon(Icons.menu_book_rounded),
          onPressed: () => context.push('/tarot/cards'),
        ),
        IconButton(
          key: const Key('tarot_history'),
          tooltip: '내 타로 기록',
          icon: const Icon(Icons.history_rounded),
          onPressed: () => context.push('/tarot/history'),
        ),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
        const SectionTitle('오늘의 카드'),
        switch (today) {
          AsyncData(:final value) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: GestureDetector(
                  key: const Key('tarot_today_card'),
                  onTap: () => setState(() => _todayOpen = true),
                  child: FlipCard(open: _todayOpen, card: value.cards.first, width: 150),
                ),
              ),
              const SizedBox(height: 12),
              if (_todayOpen) ...[
                TarotReading(card: value.cards.first),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    key: const Key('tarot_share'),
                    onPressed: () => SharePreviewScreen.open(context, ShareContent.tarot(value.cards.first)),
                    icon: const Icon(Icons.ios_share, size: 18),
                    label: const Text('공유하기'),
                  ),
                ),
              ] else
                const TarotHint('카드를 눌러 뒤집어 보세요'),
            ]),
          AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(tarotTodayProvider)),
          _ => const Loading(),
        },
        const SectionTitle('이달의 타로'),
        SoftCard(
          key: const Key('tarot_month_open'),
          gradient: AppColors.heroGradient,
          onTap: () => context.push('/tarot/month'),
          child: Row(children: [
            SizedBox(
              width: 64,
              height: 52,
              child: Stack(children: [
                for (var i = 0; i < 3; i++) Positioned(left: i * 12.0, top: i.isEven ? 4 : 0, child: const TarotBack(width: 30)),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${DateTime.now().month}월, 나의 한 달은?', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 4),
                const Text('이달 초·중순·말을 한 장씩. 한 달 동안 같은 카드예요.',
                    style: TextStyle(color: AppColors.muted, fontSize: 13, height: 1.4)),
              ]),
            ),
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ]),
        ),
        if (ref.watch(tarotThemesProvider).value case final themes? when themes.isNotEmpty) ...[
          const SectionTitle('2027 주제별 타로'),
          for (final t in themes)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SoftCard(
                key: Key('tarot_theme_${t.code}'),
                onTap: () => context.push(Uri(path: '/tarot/draw', queryParameters: {'theme': t.code, 'spread': t.spread})
                    .toString()),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, height: 1.4)),
                      const SizedBox(height: 3),
                      Text('${t.tags.join(' ')} · ${t.count}장', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
                    child: const Text('2027', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.accentDeep)),
                  ),
                ]),
              ),
            ),
        ],
        const SectionTitle('무엇이 궁금한가요?'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (code, label) in spreads.topics)
            ChoiceChip(
              key: Key('tarot_topic_$code'),
              label: Text(label),
              selected: _topic == code,
              onSelected: (_) => setState(() => _topic = code),
            ),
        ]),
        const SectionTitle('어떻게 뽑을까요?'),
        for (final s in spreads.spreads) _SpreadTile(spread: s, topic: _topic),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: _LinkTile(
              icon: Icons.menu_book_rounded,
              label: '카드 사전',
              sub: '78장의 뜻 찾아보기',
              onTap: () => context.push('/tarot/cards'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _LinkTile(
              icon: Icons.history_rounded,
              label: '내 타로 기록',
              sub: '뽑았던 결과 다시 보기',
              onTap: () => context.push('/tarot/history'),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        if (today.value != null) ...[
          Text(today.value!.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          const SizedBox(height: 8),
          DisclaimerBanner(text: today.value!.disclaimer),
        ],
      ]),
    );
  }
}

class TarotHint extends StatelessWidget {
  const TarotHint(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted));
}

class _SpreadTile extends StatelessWidget {
  const _SpreadTile({required this.spread, required this.topic});
  final TarotSpread spread;
  final String topic;

  @override
  Widget build(BuildContext context) {
    final fan = spread.count.clamp(1, 5);
    final badge = spread.paid
        ? '${spread.price}P'
        : spread.price > 0
            ? '오늘 열림'
            : '무료';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        key: Key('tarot_spread_${spread.code}'),
        gradient: spread.code == 'celtic' ? AppColors.heroGradient : null,
        onTap: () => context.push(Uri(path: '/tarot/draw', queryParameters: {'spread': spread.code, 'topic': topic})
            .toString()),
        child: Row(children: [
          SizedBox(
            width: 64,
            height: 52,
            child: Stack(children: [
              for (var i = 0; i < fan; i++)
                Positioned(left: i * (34 / fan), top: (i.isEven ? 4 : 0), child: const TarotBack(width: 30)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(spread.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 4),
              Text(spread.desc, style: const TextStyle(color: AppColors.muted, fontSize: 13, height: 1.4)),
            ]),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: spread.paid ? AppColors.accent : AppColors.accentSoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(badge,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: spread.paid ? Colors.white : AppColors.accentDeep)),
          ),
        ]),
      ),
    );
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({required this.icon, required this.label, required this.sub, required this.onTap});
  final IconData icon;
  final String label, sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SoftCard(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: AppColors.accent),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(sub, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ]),
      );
}
