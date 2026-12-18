import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';

/// 뒷면 ↔ 앞면을 돌려 보여 주는 카드
class FlipCard extends StatelessWidget {
  const FlipCard({super.key, required this.open, required this.card, required this.width});
  final bool open;
  final TarotCard card;
  final double width;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: open ? 1 : 0),
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
        builder: (_, t, _) {
          final showFace = t >= 0.5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(math.pi * t + (showFace ? math.pi : 0)),
            child: showFace ? TarotFace(card: card, width: width) : TarotBack(width: width),
          );
        },
      );
}

/// 카드 뒷면: 새벽 하늘 그라데이션에 초승달과 별
class TarotBack extends StatelessWidget {
  const TarotBack({super.key, required this.width, this.glow = false});
  final double width;
  final bool glow;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: width * 1.6,
        decoration: BoxDecoration(
          gradient: AppColors.deepGradient,
          borderRadius: BorderRadius.circular(width * 0.1),
          border: Border.all(color: glow ? AppColors.peach : AppColors.onDeepAccent.withValues(alpha: 0.8),
              width: glow ? 2.5 : 1.5),
          boxShadow: glow
              ? [BoxShadow(color: AppColors.peach.withValues(alpha: 0.7), blurRadius: 14, spreadRadius: 1)]
              : AppColors.softShadow,
        ),
        child: Stack(alignment: Alignment.center, children: [
          Container(
            margin: EdgeInsets.all(width * 0.08),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(width * 0.06),
              border: Border.all(color: AppColors.onDeepAccent.withValues(alpha: 0.35)),
            ),
          ),
          Icon(Icons.brightness_3, color: AppColors.onDeepAccent, size: width * 0.34),
          Positioned(
            top: width * 0.22,
            right: width * 0.24,
            child: Icon(Icons.star_rounded, color: AppColors.onDeepAccent.withValues(alpha: 0.8), size: width * 0.12),
          ),
          Positioned(
            bottom: width * 0.26,
            left: width * 0.24,
            child: Icon(Icons.star_rounded, color: AppColors.onDeepAccent.withValues(alpha: 0.6), size: width * 0.09),
          ),
        ]),
      );
}

/// 우리 앱의 카드 앞면: 번호, 상징 아이콘, 이름. 역방향이면 그림을 거꾸로.
class TarotFace extends StatelessWidget {
  const TarotFace({super.key, required this.card, required this.width});
  final TarotCard card;
  final double width;

  static const _roman = ['0', 'I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI', 'XII', 'XIII',
    'XIV', 'XV', 'XVI', 'XVII', 'XVIII', 'XIX', 'XX', 'XXI'];

  static IconData iconOf(String? suit) => switch (suit) {
        'wands' => Icons.local_fire_department,
        'cups' => Icons.water_drop,
        'swords' => Icons.air,
        'pentacles' => Icons.paid,
        _ => Icons.auto_awesome,
      };

  static Color tintOf(String? suit) => switch (suit) {
        'wands' => AppColors.peach,
        'cups' => const Color(0xFFDCEBFF),
        'swords' => AppColors.lavender,
        'pentacles' => const Color(0xFFFFF1C9),
        _ => AppColors.pink,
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
        borderRadius: BorderRadius.circular(width * 0.1),
        border: Border.all(color: AppColors.gold, width: 2),
        boxShadow: AppColors.softShadow,
      ),
      child: Column(children: [
        Text(top, style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w800, fontSize: width * 0.1)),
        Expanded(
          child: Container(
            margin: EdgeInsets.symmetric(vertical: width * 0.03),
            decoration: BoxDecoration(color: tintOf(card.suit), borderRadius: BorderRadius.circular(width * 0.08)),
            child: RotatedBox(
              quarterTurns: card.reversed ? 2 : 0,
              child: Center(child: Icon(iconOf(card.suit), color: AppColors.navy, size: width * 0.4)),
            ),
          ),
        ),
        Text(card.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700, fontSize: width * 0.1)),
        if (card.reversed) Text('역방향', style: TextStyle(color: AppColors.low, fontSize: width * 0.08)),
      ]),
    );
  }
}

/// 키워드 칩 줄
class KeywordChips extends StatelessWidget {
  const KeywordChips(this.words, {super.key, this.color = AppColors.accentSoft});
  final List<String> words;
  final Color color;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final w in words)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
            child: Text('#$w', style: const TextStyle(fontSize: 13, color: AppColors.accentDeep, fontWeight: FontWeight.w600)),
          ),
      ]);
}

/// 카드 한 장의 풀이: 자리 설명 → 키워드 → 기본 풀이 → 주제 풀이
class TarotReading extends StatelessWidget {
  const TarotReading({super.key, required this.card, this.topicLabel});
  final TarotCard card;
  final String? topicLabel;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SoftCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(card.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ),
              if (card.score != null)
                Text('${card.score}점', style: const TextStyle(color: AppColors.accentDeep, fontWeight: FontWeight.w700)),
            ]),
            if (card.positionDesc != null) ...[
              const SizedBox(height: 4),
              Text(card.positionDesc!, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            ],
            if (card.keywords.isNotEmpty) ...[
              const SizedBox(height: 10),
              KeywordChips(card.keywords),
            ],
            const SizedBox(height: 10),
            Text(card.text ?? '이 카드의 풀이는 준비 중이에요.',
                style: TextStyle(height: 1.6, color: card.text == null ? AppColors.muted : AppColors.ink)),
            if (card.topicText != null) ...[
              const SizedBox(height: 10),
              Text('${topicLabel ?? '주제'} 풀이',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.accentDeep, fontSize: 13)),
              const SizedBox(height: 4),
              Text(card.topicText!, style: const TextStyle(height: 1.6, color: AppColors.ink)),
            ],
            if (card.symbol != null) ...[
              const SizedBox(height: 10),
              Text(card.symbol!, style: const TextStyle(height: 1.5, color: AppColors.muted, fontSize: 13)),
            ],
          ]),
        ),
      );
}
