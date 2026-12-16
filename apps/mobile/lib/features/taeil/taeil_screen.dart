import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/engage.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../home/profile_chips.dart';
import '../saju/saju_screens.dart' show NoProfile;

/// 중요한 날 고르기(택일): 목적을 고르면 앞으로 두 달 가운데 좋은 날 다섯과 피하면 좋은 날을 보여 준다.
class TaeilScreen extends ConsumerStatefulWidget {
  const TaeilScreen({super.key, this.purpose});
  final String? purpose;

  @override
  ConsumerState<TaeilScreen> createState() => _TaeilScreenState();
}

class _TaeilScreenState extends ConsumerState<TaeilScreen> {
  late String _purpose = widget.purpose ?? taeilPurposes.first.$1;

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(selectedProfileProvider);
    if (p == null) return Scaffold(appBar: AppBar(title: const Text('좋은 날 고르기')), body: const NoProfile());
    final q = (profileId: p.id, purpose: _purpose);
    return Scaffold(
      appBar: AppBar(title: const Text('좋은 날 고르기')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [
        const ProfileChips(),
        const Text('어떤 날을 찾으세요?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final (id, label) in taeilPurposes)
            ChoiceChip(
              key: Key('taeil_$id'),
              label: Text(label),
              selected: _purpose == id,
              onSelected: (_) => setState(() => _purpose = id),
            ),
        ]),
        const SizedBox(height: 14),
        switch (ref.watch(taeilProvider(q))) {
          AsyncData(:final value) => TaeilView(t: value),
          AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(taeilProvider(q))),
          _ => const Loading(),
        },
      ]),
    );
  }
}

class TaeilView extends StatelessWidget {
  const TaeilView({super.key, required this.t});
  final Taeil t;

  static String md(TaeilDay d) {
    final x = d.dateTime;
    return '${x.month}월 ${x.day}일 (${d.weekday})';
  }

  @override
  Widget build(BuildContext context) {
    final s = DateTime.parse(t.start), e = DateTime.parse(t.end);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${s.month}월 ${s.day}일 ~ ${e.month}월 ${e.day}일 가운데 ${t.label}에 좋은 날',
          style: const TextStyle(color: AppColors.muted, fontSize: 13)),
      const SizedBox(height: 8),
      for (final d in t.best)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
            key: Key('taeil_best_${d.rank}'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: d.rank == 1 ? AppColors.heroGradient : null,
              color: d.rank == 1 ? null : Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: AppColors.softShadow,
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(17)),
                child: Text('${d.rank}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(md(d), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    ),
                    Text('${d.score}점',
                        style: TextStyle(fontWeight: FontWeight.w800, color: gradeColor(d.grade))),
                  ]),
                  const SizedBox(height: 2),
                  Text('${d.lunar} · ${d.ganzhi}일', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  const SizedBox(height: 6),
                  Text(d.reason ?? '', style: const TextStyle(height: 1.45)),
                  if (d.good.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      for (final g in d.good)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(10)),
                          child: Text(g, style: const TextStyle(fontSize: 11.5, color: AppColors.accentDeep)),
                        ),
                    ]),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      if (t.avoid.isNotEmpty) ...[
        const SectionTitle('피하면 좋은 날'),
        SoftCard(
          key: const Key('taeil_avoid'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final d in t.avoid)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 110, child: Text(md(d), style: const TextStyle(fontWeight: FontWeight.w700))),
                  Expanded(child: Text(d.reason ?? '', style: const TextStyle(color: AppColors.muted, height: 1.4))),
                ]),
              ),
          ]),
        ),
      ],
      const SectionTitle('날짜별 점수'),
      _DayGrid(days: t.days),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(14)),
        child: Text('💡 ${t.tip}', style: const TextStyle(height: 1.45)),
      ),
      const SizedBox(height: 12),
      Text(t.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4)),
      const SizedBox(height: 8),
      const DisclaimerBanner(),
    ]);
  }
}

/// 모든 날을 작은 칸으로: 날짜 + 점수, 좋은 날 다섯은 진하게
class _DayGrid extends StatelessWidget {
  const _DayGrid({required this.days});
  final List<TaeilDay> days;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final d in days)
          Container(
            width: 44,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: d.bad.isNotEmpty ? const Color(0xFFFCEDEC) : d.grade == '상' ? AppColors.accentSoft : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: d.weekday == '일' || d.weekday == '토' ? AppColors.peach : AppColors.line),
            ),
            child: Column(children: [
              Text('${d.dateTime.month}/${d.dateTime.day}', style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
              Text('${d.score}',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: gradeColor(d.grade))),
              if (d.son) const Text('손없음', style: TextStyle(fontSize: 8.5, color: AppColors.accentDeep)),
            ]),
          ),
      ]);
}
