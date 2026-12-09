import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../share/share_card.dart';

/// 타로: 오늘의 카드 한 장(하루 고정)과 세 장 뽑기(과거·현재·미래). 카드를 눌러 뒤집는다.
class TarotScreen extends ConsumerStatefulWidget {
  const TarotScreen({super.key});

  @override
  ConsumerState<TarotScreen> createState() => _TarotScreenState();
}

class _TarotScreenState extends ConsumerState<TarotScreen> {
  bool _todayOpen = false;
  TarotResult? _three;
  final _opened = <int>{};
  bool _drawing = false;

  Future<void> _draw() async {
    setState(() => _drawing = true);
    try {
      final r = await ref.read(apiProvider).tarotDraw();
      setState(() {
        _three = r;
        _opened.clear();
      });
    } catch (e) {
      if (mounted) showSnack(context, e);
    } finally {
      if (mounted) setState(() => _drawing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(tarotTodayProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('타로')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          const SectionTitle('오늘의 카드'),
          switch (today) {
            AsyncData(:final value) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: GestureDetector(
                    key: const Key('tarot_today_card'),
                    onTap: () => setState(() => _todayOpen = true),
                    child: FlipCard(open: _todayOpen, card: value.cards.first, width: 150),
                  ),
                ),
                const SizedBox(height: 10),
                if (_todayOpen) ...[
                  _Reading(card: value.cards.first),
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
                  const _Hint('카드를 눌러 뒤집어 보세요'),
              ],
            ),
            AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(tarotTodayProvider)),
            _ => const Loading(),
          },
          const SectionTitle('세 장 뽑기'),
          const Text('마음속으로 궁금한 것을 떠올린 뒤 뽑아 보세요. 과거·현재·미래 자리에 한 장씩 놓여요.', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 10),
          if (_three != null) ...[
            Row(
              children: [
                for (var i = 0; i < _three!.cards.length; i++)
                  Expanded(
                    child: Column(
                      children: [
                        Text(_three!.cards[i].positionLabel ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        GestureDetector(
                          key: Key('tarot_three_$i'),
                          onTap: () => setState(() => _opened.add(i)),
                          child: FlipCard(open: _opened.contains(i), card: _three!.cards[i], width: 96),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (_opened.isEmpty) const _Hint('카드를 하나씩 눌러 뒤집어 보세요'),
            for (var i = 0; i < _three!.cards.length; i++)
              if (_opened.contains(i)) _Reading(card: _three!.cards[i]),
            const SizedBox(height: 6),
          ],
          FilledButton.icon(
            key: const Key('tarot_draw'),
            onPressed: _drawing ? null : _draw,
            icon: const Icon(Icons.style),
            label: Text(_three == null ? '카드 세 장 뽑기' : '다시 뽑기'),
          ),
          const SizedBox(height: 16),
          if (today.value != null) ...[
            Text(today.value!.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 8),
            DisclaimerBanner(text: today.value!.disclaimer),
          ],
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: const TextStyle(color: AppColors.muted),
  );
}

class _Reading extends StatelessWidget {
  const _Reading({required this.card});
  final TarotCard card;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              if (card.positionLabel != null) '${card.positionLabel} · ',
              card.name,
              card.reversed ? ' (역방향)' : '',
            ].join(),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            card.text ?? '이 카드의 풀이는 준비 중이에요.',
            style: TextStyle(height: 1.45, color: card.text == null ? AppColors.muted : AppColors.ink),
          ),
        ],
      ),
    ),
  );
}

/// 뒷면 ↔ 앞면을 돌려 보여 주는 카드
class FlipCard extends StatelessWidget {
  const FlipCard({super.key, required this.open, required this.card, required this.width});
  final bool open;
  final TarotCard card;
  final double width;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: open ? 1 : 0),
    duration: const Duration(milliseconds: 450),
    builder: (_, t, _) {
      final showFace = t >= 0.5;
      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.001)
          ..rotateY(math.pi * t + (showFace ? math.pi : 0)),
        child: showFace ? TarotFace(card: card, width: width) : _Back(width: width),
      );
    },
  );
}

class _Back extends StatelessWidget {
  const _Back({required this.width});
  final double width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: width * 1.6,
    decoration: BoxDecoration(
      gradient: AppColors.deepGradient,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.onDeepAccent, width: 2),
      boxShadow: AppColors.softShadow,
    ),
    child: Center(
      child: Icon(Icons.brightness_3, color: AppColors.onDeepAccent, size: width * 0.35),
    ),
  );
}

/// 우리 앱의 카드 앞면: 번호, 상징 아이콘, 이름. 역방향이면 그림을 거꾸로.
class TarotFace extends StatelessWidget {
  const TarotFace({super.key, required this.card, required this.width});
  final TarotCard card;
  final double width;

  static const _roman = [
    '0',
    'I',
    'II',
    'III',
    'IV',
    'V',
    'VI',
    'VII',
    'VIII',
    'IX',
    'X',
    'XI',
    'XII',
    'XIII',
    'XIV',
    'XV',
    'XVI',
    'XVII',
    'XVIII',
    'XIX',
    'XX',
    'XXI',
  ];

  IconData get _icon => switch (card.suit) {
    'wands' => Icons.local_fire_department,
    'cups' => Icons.water_drop,
    'swords' => Icons.air,
    'pentacles' => Icons.paid,
    _ => Icons.auto_awesome,
  };

  @override
  Widget build(BuildContext context) {
    final top = card.arcana == 'major' ? _roman[card.number] : '';
    return Container(
      width: width,
      height: width * 1.6,
      padding: EdgeInsets.all(width * 0.06),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gold, width: 2),
      ),
      child: Column(
        children: [
          Text(
            top,
            style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w800, fontSize: width * 0.1),
          ),
          Expanded(
            child: RotatedBox(
              quarterTurns: card.reversed ? 2 : 0,
              child: Center(
                child: Icon(_icon, color: AppColors.navy, size: width * 0.42),
              ),
            ),
          ),
          Text(
            card.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700, fontSize: width * 0.1),
          ),
          if (card.reversed)
            Text(
              '역방향',
              style: TextStyle(color: AppColors.low, fontSize: width * 0.08),
            ),
        ],
      ),
    );
  }
}
