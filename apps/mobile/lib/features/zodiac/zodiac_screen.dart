import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/saju_widgets.dart';
import '../fortune/period_math.dart' show weekdayKo;

/// 띠·별자리 운세: 12칸을 모두 보여 주고, 고른 프로필의 띠·별자리를 맨 위에 강조한다.
class ZodiacScreen extends ConsumerStatefulWidget {
  const ZodiacScreen({super.key, this.stars = false});
  final bool stars;

  @override
  ConsumerState<ZodiacScreen> createState() => _ZodiacScreenState();
}

class _ZodiacScreenState extends ConsumerState<ZodiacScreen> {
  late bool _stars = widget.stars;
  late DateTime _date = todayKst();

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(selectedProfileProvider);
    final saju = p == null ? null : ref.watch(sajuProvider(p.id)).value;
    final myTti = saju?.pillars.year.branch;
    final myStar = saju == null ? null : starSignOf(DateTime.parse(saju.solarDate));
    final today = todayKst();
    return Scaffold(
      appBar: AppBar(
        title: const Text('띠·별자리 운세'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('띠 운세')),
                ButtonSegment(value: true, label: Text('별자리 운세')),
              ],
              selected: {_stars},
              onSelectionChanged: (s) => setState(() => _stars = s.first),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: '전날',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(() => _date = _date.subtract(const Duration(days: 1))),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${_date.month}월 ${_date.day}일 ${weekdayKo(_date)}요일',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    if (_date != today)
                      TextButton(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => setState(() => _date = today),
                        child: const Text('오늘로'),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: '다음날',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => setState(() => _date = _date.add(const Duration(days: 1))),
              ),
            ],
          ),
          switch (ref.watch(zodiacProvider(_date))) {
            AsyncData(:final value) => _ZodiacList(z: value, stars: _stars, mine: _stars ? myStar : myTti),
            AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(zodiacProvider(_date))),
            _ => const Loading(),
          },
        ],
      ),
    );
  }
}

class _ZodiacList extends StatelessWidget {
  const _ZodiacList({required this.z, required this.stars, this.mine});
  final Zodiac z;
  final bool stars;
  final String? mine;

  @override
  Widget build(BuildContext context) {
    final items = stars ? z.stars : z.tti;
    final ordered = [...items.where((i) => i.code == mine), ...items.where((i) => i.code != mine)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          stars ? '오늘 달은 ${z.moonSign}에 있어요' : '오늘은 ${z.dayGanzhi}일이에요',
          style: const TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 8),
        for (final i in ordered)
          Card(
            key: Key('zodiac_${i.code}'),
            shape: i.code == mine
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppColors.gold, width: 2),
                  )
                : null,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(i.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      if (i.code == mine) ...[
                        const SizedBox(width: 6),
                        const Text(
                          '나',
                          style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800),
                        ),
                      ],
                      const Spacer(),
                      GradeBadge(i.grade),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    i.text ?? fallbackLine(i.grade),
                    style: TextStyle(height: 1.45, color: i.text == null ? AppColors.muted : AppColors.ink),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 6),
        Text(z.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        const SizedBox(height: 8),
        DisclaimerBanner(text: z.disclaimer),
      ],
    );
  }
}
