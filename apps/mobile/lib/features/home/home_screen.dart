import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ganji.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/saju_widgets.dart';
import '../saju/saju_screens.dart' show NoProfile;
import 'profile_chips.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(profilesProvider);
    final p = ref.watch(selectedProfileProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('홈'),
        automaticallyImplyLeading: false,
      ),
      body: switch (profiles) {
        AsyncError(:final error) when p == null =>
          ErrorView(error, onRetry: () => ref.invalidate(profilesProvider)),
        _ when p == null => profiles.isLoading ? const Loading() : const NoProfile(),
        _ => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(fortuneProvider);
              ref.invalidate(profilesProvider);
              await ref.read(profilesProvider.future);
            },
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [
              const ProfileChips(),
              const SizedBox(height: 8),
              _TodayCard(profile: p),
              const SizedBox(height: 10),
              const _AttendanceCard(),
              const SectionTitle('분야별 운세'),
              const _Shortcuts(),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: _MiniCard(
                      key: const Key('home_tti'), icon: Icons.pets, label: '띠 운세', onTap: () => context.push('/zodiac')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniCard(
                      key: const Key('home_star'),
                      icon: Icons.auto_awesome,
                      label: '별자리 운세',
                      onTap: () => context.push('/zodiac?tab=star')),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: _MiniCard(
                      key: const Key('home_tarot'),
                      icon: Icons.style,
                      label: '타로',
                      onTap: () => context.push('/tarot')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniCard(
                      key: const Key('home_dream'),
                      icon: Icons.nights_stay_outlined,
                      label: '꿈해몽',
                      onTap: () => context.push('/dream')),
                ),
              ]),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  key: const Key('home_compat'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: const Icon(Icons.favorite_border, color: AppColors.navy),
                  title: const Text('궁합 보기', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('가족·연인·친구와 얼마나 잘 맞는지 알아봐요'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/compat'),
                ),
              ),
              const SizedBox(height: 12),
              const _NewYearCard(),
              const SizedBox(height: 12),
              const _TojeongCard(),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  key: const Key('home_lifetime'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: const Icon(Icons.timeline, color: AppColors.gold),
                  title: const Text('평생운세', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('타고난 성향과 10년 단위 큰 흐름'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/lifetime'),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                color: AppColors.navy,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: const Icon(Icons.chat_bubble_outline, color: AppColors.gold),
                  title: const Text('AI 사주 상담', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  subtitle: const Text('내 사주를 바탕으로 묻고 답해요', style: TextStyle(color: Colors.white70)),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(12)),
                    child: const Text('곧 출시', style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const DisclaimerBanner(),
            ]),
          ),
      },
    );
  }
}

class _TodayCard extends ConsumerWidget {
  const _TodayCard({required this.profile});
  final Profile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = (profile.id, todayKst());
    final f = ref.watch(fortuneProvider((profileId: q.$1, period: Period.day, date: q.$2)));
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => context.go('/fortune'),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [AppColors.navy, AppColors.navyLight]),
          borderRadius: BorderRadius.circular(16),
        ),
        child: switch (f) {
          AsyncData(:final value) => _todayContent(value),
          AsyncError(:final error) => Text(errorTextShort(error), style: const TextStyle(color: Colors.white)),
          _ => const SizedBox(height: 110, child: Center(child: CircularProgressIndicator(color: AppColors.gold))),
        },
      ),
    );
  }

  Widget _todayContent(Fortune f) {
    final total = f.section('total');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Text('오늘의 운세', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700)),
        const Spacer(),
        if (f.ganzhi != null)
          Text('${f.ganzhi}(${ganzhiHanja(f.ganzhi!)})일 · ${f.tenGod}',
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ]),
      const SizedBox(height: 12),
      if (total != null) ...[
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${total.score}', style: const TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w800, height: 1)),
          const Padding(
            padding: EdgeInsets.only(bottom: 4, left: 2),
            child: Text('점', style: TextStyle(color: Colors.white70)),
          ),
          const SizedBox(width: 10),
          Padding(padding: const EdgeInsets.only(bottom: 6), child: _GradeOnDark(total.grade)),
        ]),
        const SizedBox(height: 10),
        Text(total.text ?? fallbackLine(total.grade), style: const TextStyle(color: Colors.white, height: 1.4)),
      ],
      const SizedBox(height: 8),
      const Text('자세히 보기 ›', style: TextStyle(color: AppColors.gold, fontSize: 12)),
    ]);
  }
}

String errorTextShort(Object e) => '운세를 불러오지 못했어요. 아래로 당겨 다시 시도해 주세요.';

class _GradeOnDark extends StatelessWidget {
  const _GradeOnDark(this.grade);
  final String grade;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
        child: Text('등급 $grade', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      );
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts();
  static const items = [
    ('wealth', '재물', Icons.savings_outlined),
    ('love', '애정', Icons.favorite_border),
    ('career', '직장·사업', Icons.work_outline),
    ('health', '건강', Icons.spa_outlined),
  ];

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (field, label, icon) in items)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => context.go('/fortune?field=$field'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(children: [
                      Icon(icon, color: AppColors.navy),
                      const SizedBox(height: 6),
                      Text(label),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]);
}

/// 신년운세 바로가기. 11·12월에는 다음 해를, 그 밖에는 올해를 보여 준다.
class _NewYearCard extends StatelessWidget {
  const _NewYearCard();

  static int targetYear(DateTime today) => today.month >= 11 ? today.year + 1 : today.year;

  @override
  Widget build(BuildContext context) {
    final y = targetYear(todayKst());
    return Card(
      child: ListTile(
        key: const Key('home_newyear'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: const Icon(Icons.wb_sunny_outlined, color: AppColors.gold),
        title: Text('$y년 신년운세', style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: const Text('한 해의 흐름과 1월부터 12월까지 달별 운세'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.go('/fortune?period=year&date=$y-01-01'),
      ),
    );
  }
}

/// 토정비결 바로가기(신년운세와 같은 해)
class _TojeongCard extends StatelessWidget {
  const _TojeongCard();

  @override
  Widget build(BuildContext context) {
    final y = _NewYearCard.targetYear(todayKst());
    return Card(
      child: ListTile(
        key: const Key('home_tojeong'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: const Icon(Icons.menu_book_outlined, color: AppColors.gold),
        title: Text('$y년 토정비결', style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: const Text('생년월일로 뽑은 괘와 계절별 흐름'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/tojeong?year=$y'),
      ),
    );
  }
}

/// 출석 도장: 연속 출석을 보여 주고 누르면 출석 화면으로
class _AttendanceCard extends ConsumerWidget {
  const _AttendanceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(attendanceProvider(null)).value;
    final done = a?.checkedToday ?? false;
    return Card(
      child: ListTile(
        key: const Key('home_attendance'),
        leading: Icon(done ? Icons.verified : Icons.approval, color: AppColors.gold),
        title: Text(done ? '오늘 출석 완료' : '오늘 출석 도장 찍기', style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(a == null || a.streak == 0 ? '매일 들러 도장을 모아 보세요' : '${a.streak}일 연속 출석 중'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/attendance'),
      ),
    );
  }
}

class _MiniCard extends StatelessWidget {
  const _MiniCard({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(children: [
              Icon(icon, color: AppColors.gold),
              const SizedBox(height: 6),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );
}
