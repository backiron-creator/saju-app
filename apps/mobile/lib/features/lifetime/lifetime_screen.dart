import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ganji.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/saju_widgets.dart' show fallbackLine;
import '../home/profile_chips.dart';
import '../saju/saju_screens.dart' show NoProfile;

/// 평생운세: 타고난 성향과 분야별 평생 경향, 10년 단위 큰 흐름(대운)
class LifetimeScreen extends ConsumerWidget {
  const LifetimeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(selectedProfileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('평생운세')),
      body: p == null
          ? const NoProfile()
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              children: [
                const ProfileChips(),
                switch (ref.watch(lifetimeProvider(p.id))) {
                  AsyncData(:final value) => LifetimeView(l: value),
                  AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(lifetimeProvider(p.id))),
                  _ => const Loading(),
                },
              ],
            ),
    );
  }
}

class LifetimeView extends StatelessWidget {
  const LifetimeView({super.key, required this.l});
  final Lifetime l;

  static const _icons = {
    'personality': Icons.person_outline,
    'wealth': Icons.savings_outlined,
    'love': Icons.favorite_border,
    'career': Icons.work_outline,
    'health': Icons.spa_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final personality = l.sections.where((s) => s.field == 'personality').firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const Key('lifetime_head'),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(gradient: AppColors.deepGradient, borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${l.dayMaster}(${stemHanja[l.dayMaster] ?? ''}) 일간으로 태어난 사람',
                style: const TextStyle(color: AppColors.onDeepAccent, fontWeight: FontWeight.w800, fontSize: 18),
              ),
              const SizedBox(height: 8),
              Text(
                personality?.text ?? '타고난 성향 풀이는 준비 중이에요.',
                style: const TextStyle(color: Colors.white, height: 1.55),
              ),
            ],
          ),
        ),
        if (l.elements.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final e in l.elements)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(12)),
                child: Text(
                  '${e.elementKo} 기운이 ${e.kind == 'many' ? '많아요' : '없어요'}. ${e.text ?? ''}'.trim(),
                  style: const TextStyle(height: 1.45),
                ),
              ),
            ),
        ],
        const SectionTitle('분야별 평생 흐름'),
        for (final s in l.sections.where((s) => s.field != 'personality'))
          Card(
            child: ListTile(
              leading: Icon(_icons[s.field], color: AppColors.gold),
              title: Text(s.label, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(s.text ?? '풀이는 준비 중이에요.', style: const TextStyle(height: 1.45)),
              ),
            ),
          ),
        const SectionTitle('10년 단위 큰 흐름 (대운)'),
        if (l.peakAge != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '가장 힘이 실리는 때: ${l.peakAge}세부터 10년',
              key: const Key('lifetime_peak'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        for (final d in l.daeun) _DaeunRow(d: d),
        const SizedBox(height: 8),
        Text(l.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4)),
        const SizedBox(height: 6),
        DisclaimerBanner(text: l.disclaimer),
      ],
    );
  }
}

class _DaeunRow extends StatelessWidget {
  const _DaeunRow({required this.d});
  final LifetimeDaeun d;

  @override
  Widget build(BuildContext context) => Container(
    key: d.current ? const Key('daeun_current') : null,
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: d.current ? AppColors.goldSoft : Colors.white,
      border: Border.all(color: d.current ? AppColors.gold : AppColors.line),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 74,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${d.age}~${d.age + 9}세', style: const TextStyle(fontWeight: FontWeight.w700)),
              Text('${d.ganzhi} · ${d.tenGod}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              if (d.current)
                const Text(
                  '지금',
                  style: TextStyle(fontSize: 12, color: AppColors.gold, fontWeight: FontWeight.w800),
                ),
            ],
          ),
        ),
        Expanded(child: Text(d.text ?? fallbackLine(d.grade), style: const TextStyle(height: 1.45))),
        const SizedBox(width: 8),
        Text(
          '${d.total}',
          style: TextStyle(fontWeight: FontWeight.w800, color: gradeColor(d.grade)),
        ),
      ],
    ),
  );
}
