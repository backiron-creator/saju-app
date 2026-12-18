// 이레치 행운 보고서: 오늘부터 7일, 요일을 골라 그날의 행운(코디·음식·색·물건·돈 관리·집·취미·숫자·방향)을 본다.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/chart.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../home/profile_chips.dart';
import '../saju/saju_screens.dart' show NoProfile;

final luckyWeekProvider = FutureProvider.family<LuckyWeek, String>((ref, id) => ref.read(apiProvider).luckyWeek(id));

class LuckyWeekScreen extends ConsumerStatefulWidget {
  const LuckyWeekScreen({super.key});
  @override
  ConsumerState<LuckyWeekScreen> createState() => _LuckyWeekScreenState();
}

class _LuckyWeekScreenState extends ConsumerState<LuckyWeekScreen> {
  int day = 0;

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(selectedProfileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('이레치 행운')),
      body: p == null
          ? const NoProfile()
          : ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [
              const ProfileChips(),
              switch (ref.watch(luckyWeekProvider(p.id))) {
                AsyncData(:final value) => _body(value),
                AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(luckyWeekProvider(p.id))),
                _ => const Loading(),
              },
            ]),
    );
  }

  Widget _body(LuckyWeek w) {
    final d = w.days[day.clamp(0, w.days.length - 1)];
    const rows = [
      ('outfit', '행운의 코디', Icons.checkroom),
      ('food', '행운의 음식', Icons.restaurant),
      ('color', '행운의 색', Icons.palette_outlined),
      ('item', '행운의 물건', Icons.redeem),
      ('money', '돈 관리 한 가지', Icons.savings_outlined),
      ('home', '집·공간 한 가지', Icons.home_outlined),
      ('hobby', '오늘의 취미', Icons.sports_tennis),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 4),
      Row(children: [
        for (final (i, x) in w.days.indexed)
          Expanded(
            child: GestureDetector(
              key: Key('lw_day_$i'),
              onTap: () => setState(() => day = i),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: i == day ? AppColors.ink : AppColors.track,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(children: [
                  Text(i == 0 ? '오늘' : x.weekday,
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: i == day ? Colors.white : AppColors.ink)),
                  Text('${x.date.day}', style: TextStyle(fontSize: 11, color: i == day ? Colors.white70 : AppColors.muted)),
                ]),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${d.date.month}월 ${d.date.day}일 ${d.weekday}요일 · ${d.ganzhi}일',
              key: const Key('lw_title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 6),
          Text('이날은 ${d.elementKo} 기운을 채우면 좋아요. 행운의 숫자 ${d['number']}, 방향은 ${d['direction']}이에요.',
              style: const TextStyle(height: 1.5)),
        ]),
      ),
      const SizedBox(height: 12),
      for (final (k, label, icon) in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SoftCard(
            child: Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
                child: Icon(icon, color: AppColors.accentDeep),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  const SizedBox(height: 2),
                  Text(d[k], key: Key('lw_$k'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, height: 1.4)),
                ]),
              ),
            ]),
          ),
        ),
      const SizedBox(height: 4),
      Text(d['reason'], style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.45)),
      const SizedBox(height: 6),
      Text(w.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.45)),
    ]);
  }
}
