import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/destiny.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../home/profile_chips.dart';
import '../saju/saju_screens.dart' show NoProfile;

final destinyProvider = FutureProvider.family<Destiny, String>((ref, id) => ref.read(apiProvider).destiny(id));

/// 타고난 운명·액운 방지: 태어난 계절·탄생석·전생 이야기·타고난 복·살풀이·이번 주 행운의 숫자
class DestinyScreen extends ConsumerWidget {
  const DestinyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(selectedProfileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('타고난 운명')),
      body: p == null
          ? const NoProfile()
          : ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [
              const ProfileChips(),
              switch (ref.watch(destinyProvider(p.id))) {
                AsyncData(:final value) => DestinyView(d: value),
                AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(destinyProvider(p.id))),
                _ => const Loading(),
              },
            ]),
    );
  }
}

class DestinyView extends StatelessWidget {
  const DestinyView({super.key, required this.d});
  final Destiny d;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Section(key: const Key('destiny_season'), icon: Icons.eco_outlined, title: '태어난 계절 · ${d.seasonName}', text: d.seasonText),
        _Section(key: const Key('destiny_stone'), icon: Icons.diamond_outlined, title: '탄생석 · ${d.stoneMonth}월 ${d.stoneName}', text: d.stoneText),
        _Section(key: const Key('destiny_past'), icon: Icons.history_edu_outlined, title: '전생 이야기', text: d.pastText),
        _Section(
          key: const Key('destiny_bok'),
          icon: Icons.volunteer_activism_outlined,
          title: '타고난 복',
          badge: '귀인 띠 · ${d.guin.map((g) => '$g띠').join(', ')}',
          text: d.bokText,
        ),
        const SectionTitle('살풀이 · 내 사주의 센 기운 좋게 쓰기'),
        if (d.salpuri.isEmpty)
          const SoftCard(
            child: Text('사주에 두드러진 살(센 기운)이 보이지 않아요. 기운이 고르게 흐르는 편이라 큰 걱정 없이 지내도 좋아요.',
                style: TextStyle(height: 1.5)),
          )
        else
          for (final s in d.salpuri)
            _Section(
              key: Key('destiny_sal_${s.name}'),
              icon: Icons.shield_moon_outlined,
              title: s.name,
              badge: '${s.where}에 있어요',
              text: s.text,
            ),
        const SectionTitle('이번 주 행운의 숫자'),
        SoftCard(
          key: const Key('destiny_numbers'),
          child: Column(children: [
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              for (final n in d.numbers)
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(gradient: AppColors.deepGradient, shape: BoxShape.circle),
                  child: Text('$n', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                ),
            ]),
            const SizedBox(height: 10),
            Text(d.numbersNote, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ]),
        ),
        const SizedBox(height: 12),
        Text(d.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4)),
      ]);
}

class _Section extends StatelessWidget {
  const _Section({super.key, required this.icon, required this.title, this.badge, this.text});
  final IconData icon;
  final String title;
  final String? badge, text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: SoftCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, color: AppColors.accent),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            ]),
            if (badge != null) ...[
              const SizedBox(height: 6),
              Text(badge!, style: const TextStyle(fontSize: 12.5, color: AppColors.accentDeep, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 8),
            Text(text ?? '풀이는 준비 중이에요.',
                style: TextStyle(height: 1.55, color: text == null ? AppColors.muted : AppColors.ink)),
          ]),
        ),
      );
}
