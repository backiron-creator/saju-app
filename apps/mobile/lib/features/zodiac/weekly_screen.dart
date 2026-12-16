import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/engage.dart';
import '../../models/models.dart' show starSignOf;
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../share/share_card.dart';

/// 이번 주 띠·별자리 순위(매주 월요일에 바뀜). 내 띠·별자리는 맨 위에 따로 보여 준다.
class WeeklyRankScreen extends ConsumerStatefulWidget {
  const WeeklyRankScreen({super.key, this.stars = false});
  final bool stars;

  @override
  ConsumerState<WeeklyRankScreen> createState() => _WeeklyRankScreenState();
}

class _WeeklyRankScreenState extends ConsumerState<WeeklyRankScreen> {
  late bool _stars = widget.stars;

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(selectedProfileProvider);
    final saju = p == null ? null : ref.watch(sajuProvider(p.id)).value;
    final mine = saju == null ? null : (_stars ? starSignOf(DateTime.parse(saju.solarDate)) : saju.pillars.year.branch);
    final w = ref.watch(zodiacWeeklyProvider(weekStart(todayKst())));
    return Scaffold(
      appBar: AppBar(
        title: const Text('이번 주 운세 순위'),
        actions: [
          if (w.value != null)
            IconButton(
              key: const Key('weekly_share'),
              tooltip: '공유하기',
              icon: const Icon(Icons.ios_share),
              onPressed: () => SharePreviewScreen.open(context, weeklyShare(w.value!, _stars)),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('띠 순위')),
                ButtonSegment(value: true, label: Text('별자리 순위')),
              ],
              selected: {_stars},
              onSelectionChanged: (s) => setState(() => _stars = s.first),
            ),
          ),
        ),
      ),
      body: switch (w) {
        AsyncData(:final value) => _RankList(w: value, stars: _stars, mine: mine),
        AsyncError(:final error) =>
          ErrorView(error, onRetry: () => ref.invalidate(zodiacWeeklyProvider(weekStart(todayKst())))),
        _ => const Loading(),
      },
    );
  }
}

DateTime weekStart(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

String weeklyRange(ZodiacWeekly w) {
  final s = DateTime.parse(w.start), e = DateTime.parse(w.end);
  return '${s.month}/${s.day} ~ ${e.month}/${e.day}';
}

ShareContent weeklyShare(ZodiacWeekly w, bool stars) {
  final list = stars ? w.stars : w.tti;
  String name(WeeklyRank r) => stars ? r.name : '${r.name}띠';
  return ShareContent(
    title: '이번 주 ${stars ? '별자리' : '띠'} 운세 순위',
    subtitle: weeklyRange(w),
    big: name(list.first),
    bigCaption: '이번 주 1위',
    lines: [for (final r in list.take(5)) ShareLine('${r.rank}위 ${name(r)}', null, r.line)],
    shareText: '[갓생사주] 이번 주 운 좋은 ${stars ? '별자리' : '띠'} 1위는 ${name(list.first)}! 내 순위도 확인해 보세요.',
  );
}

class _RankList extends StatelessWidget {
  const _RankList({required this.w, required this.stars, this.mine});
  final ZodiacWeekly w;
  final bool stars;
  final String? mine;

  @override
  Widget build(BuildContext context) {
    final list = stars ? w.stars : w.tti;
    final me = list.where((r) => r.key == mine).firstOrNull;
    String name(WeeklyRank r) => stars ? r.name : '${r.name}띠';
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
      Text('${weeklyRange(w)} · 매주 월요일에 바뀌어요', style: const TextStyle(color: AppColors.muted)),
      const SizedBox(height: 10),
      if (me != null)
        Container(
          key: const Key('weekly_mine'),
          padding: const EdgeInsets.all(18),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            Column(children: [
              Text('${me.rank}위', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.accentDeep)),
              Text('${me.score}점', style: const TextStyle(color: AppColors.muted)),
            ]),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('내 ${stars ? '별자리' : '띠'} ${name(me)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(me.line, style: const TextStyle(height: 1.45)),
                const SizedBox(height: 4),
                Text('이번 주 가장 좋은 날: ${me.bestWeekday}요일',
                    style: const TextStyle(fontSize: 12, color: AppColors.accentDeep, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
        ),
      for (final r in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Container(
            key: Key('weekly_${r.rank}'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: r.key == mine ? Border.all(color: AppColors.accent, width: 2) : null,
              boxShadow: AppColors.softShadow,
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 36,
                child: Text(r.rank <= 3 ? ['🥇', '🥈', '🥉'][r.rank - 1] : '${r.rank}',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: r.rank <= 3 ? 22 : 16, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(name(r), style: const TextStyle(fontWeight: FontWeight.w800)),
                    const Spacer(),
                    Text('${r.score}점', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.accentDeep)),
                  ]),
                  const SizedBox(height: 4),
                  Text(r.line, style: const TextStyle(height: 1.4, fontSize: 13)),
                  const SizedBox(height: 6),
                  Row(children: [
                    for (var i = 0; i < r.grades.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Container(
                          width: 26,
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          decoration: BoxDecoration(
                            color: gradeColor(r.grades[i]).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text('월화수목금토일'[i],
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 11, color: gradeColor(r.grades[i]), fontWeight: FontWeight.w700)),
                        ),
                      ),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      const SizedBox(height: 8),
      Text(w.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4)),
    ]);
  }
}
