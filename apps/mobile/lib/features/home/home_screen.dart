import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/ganji.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/saju_widgets.dart';
import '../attendance/ounwan_widgets.dart' show ounwanNextText;
import '../zodiac/weekly_screen.dart' show weekStart;
import '../saju/saju_screens.dart' show NoProfile;
import 'profile_chips.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(profilesProvider);
    final p = ref.watch(selectedProfileProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: switch (profiles) {
          AsyncError(:final error) when p == null => ErrorView(error, onRetry: () => ref.invalidate(profilesProvider)),
          _ when p == null => profiles.isLoading ? const Loading() : const NoProfile(),
          _ => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(fortuneProvider);
              ref.invalidate(profilesProvider);
              await ref.read(profilesProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                _Greeting(name: p.nickname),
                const SizedBox(height: 14),
                const ProfileChips(),
                const SizedBox(height: 10),
                _TodayCard(profile: p),
                const SizedBox(height: 12),
                const _AttendanceCard(),
                const SectionTitle('무엇이 궁금하세요?'),
                const _Shortcuts(),
                const SizedBox(height: 6),
                const _DayShortcuts(),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: IconTile(
                        key: const Key('home_tti'),
                        icon: Icons.pets,
                        label: '띠 운세',
                        onTap: () => context.push('/zodiac'),
                      ),
                    ),
                    Expanded(
                      child: IconTile(
                        key: const Key('home_star'),
                        icon: Icons.auto_awesome,
                        label: '별자리',
                        onTap: () => context.push('/zodiac?tab=star'),
                      ),
                    ),
                    Expanded(
                      child: IconTile(
                        key: const Key('home_tarot'),
                        icon: Icons.style,
                        label: '타로',
                        onTap: () => context.push('/tarot'),
                      ),
                    ),
                    Expanded(
                      child: IconTile(
                        key: const Key('home_dream'),
                        icon: Icons.nights_stay_outlined,
                        label: '꿈해몽',
                        onTap: () => context.push('/dream'),
                      ),
                    ),
                    Expanded(
                      child: IconTile(
                        key: const Key('home_psych'),
                        icon: Icons.psychology_outlined,
                        label: '심리풀이',
                        onTap: () => context.push('/psych'),
                      ),
                    ),
                  ],
                ),
                const SectionTitle('함께 즐기기'),
                const _WeeklyCard(),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: IconTile(
                        key: const Key('home_family'),
                        icon: Icons.groups_2_outlined,
                        label: '가족 운세',
                        onTap: () => context.push('/family'),
                      ),
                    ),
                    Expanded(
                      child: IconTile(
                        key: const Key('home_diary'),
                        icon: Icons.edit_note_rounded,
                        label: '운세 일기',
                        onTap: () => context.push('/diary'),
                      ),
                    ),
                    Expanded(
                      child: IconTile(
                        key: const Key('home_taeil'),
                        icon: Icons.event_available_outlined,
                        label: '좋은 날',
                        onTap: () => context.push('/taeil'),
                      ),
                    ),
                    Expanded(
                      child: IconTile(
                        key: const Key('home_wish'),
                        icon: Icons.auto_awesome_outlined,
                        label: '소원 빌기',
                        onTap: () => context.push('/wish'),
                      ),
                    ),
                  ],
                ),
                SectionTitle('${_NewYearCard.targetYear(todayKst())}년 미리 보기'),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _NewYearCard()),
                    SizedBox(width: 12),
                    Expanded(child: _TojeongCard()),
                  ],
                ),
                const SizedBox(height: 12),
                _WideCard(
                  key: const Key('home_compat'),
                  icon: Icons.favorite_rounded,
                  iconColor: const Color(0xFFE5709B),
                  title: '궁합 보기',
                  subtitle: '가족·연인·친구와 얼마나 잘 맞는지 알아봐요',
                  onTap: () => context.go('/compat'),
                ),
                const SizedBox(height: 12),
                _WideCard(
                  key: const Key('home_lifetime'),
                  icon: Icons.timeline,
                  title: '평생운세',
                  subtitle: '타고난 성향과 10년 단위 큰 흐름',
                  onTap: () => context.push('/lifetime'),
                ),
                const SizedBox(height: 12),
                _WideCard(
                  key: const Key('home_destiny'),
                  icon: Icons.diamond_outlined,
                  title: '타고난 운명',
                  subtitle: '태어난 계절·탄생석·전생 이야기·살풀이·행운의 숫자',
                  onTap: () => context.push('/destiny'),
                ),
                const SizedBox(height: 12),
                _WideCard(
                  key: const Key('home_mbti'),
                  icon: Icons.psychology_alt_outlined,
                  title: 'MBTI × 사주 × 타로',
                  subtitle: '내 MBTI와 사주로 본 성향, 오늘의 카드를 함께',
                  onTap: () => context.push('/mbti'),
                ),
                const SizedBox(height: 12),
                const _AiCard(),
                const SizedBox(height: 20),
                const DisclaimerBanner(helpline: true),
              ],
            ),
          ),
        },
      ),
    );
  }
}

/// 맨 위 인사: 날짜 + "○○님, 좋은 하루예요" + 알림 단추
class _Greeting extends StatelessWidget {
  const _Greeting({required this.name});
  final String name;
  static const _wd = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context) {
    final t = todayKst();
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${t.month}월 ${t.day}일 ${_wd[t.weekday - 1]}요일',
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 2),
              Text(
                '$name님, 좋은 하루예요',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4),
              ),
            ],
          ),
        ),
        Material(
          color: AppColors.accentSoft,
          shape: const CircleBorder(),
          child: IconButton(
            key: const Key('home_menu'),
            tooltip: '전체 메뉴',
            icon: const Icon(Icons.search_rounded, color: AppColors.accent),
            onPressed: () => context.push('/menu'),
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: AppColors.accentSoft,
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: '알림 설정',
            icon: const Icon(Icons.notifications_none_rounded, color: AppColors.accent),
            onPressed: () => context.push('/my/notifications'),
          ),
        ),
      ],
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
    return SoftCard(
      gradient: AppColors.heroGradient,
      padding: EdgeInsets.zero,
      onTap: () => context.go('/fortune'),
      child: Stack(
        children: [
          // 오른쪽 아래 은은한 달 장식
          Positioned(
            right: -36,
            bottom: -46,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: AppColors.accent.withValues(alpha: 0.16), offset: const Offset(-22, -10))],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: switch (f) {
              AsyncData(:final value) => _todayContent(value),
              AsyncError(:final error) => Text(errorTextShort(error)),
              _ => const SizedBox(height: 120, child: Center(child: CircularProgressIndicator())),
            },
          ),
        ],
      ),
    );
  }

  Widget _todayContent(Fortune f) {
    final total = f.section('total');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              '오늘의 운세',
              style: TextStyle(color: AppColors.accentDeep, fontWeight: FontWeight.w800),
            ),
            const Spacer(),
            if (f.ganzhi != null)
              Text(
                '${f.ganzhi}(${ganzhiHanja(f.ganzhi!)})일 · ${f.tenGod}',
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (total != null)
          Row(
            children: [
              ScoreRing(score: total.score),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      total.text ?? fallbackLine(total.grade),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.45),
                    ),
                    const SizedBox(height: 8),
                    _GradePill(total.grade),
                  ],
                ),
              ),
            ],
          ),
        if (f.lucky != null) ...[
          const SizedBox(height: 12),
          Container(
            key: const Key('home_lucky'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(12)),
            child: Text(
              '🍀 행운의 색 ${f.lucky!.color} · 행운템 ${f.lucky!.item}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink),
            ),
          ),
        ],
        const SizedBox(height: 12),
        const Text(
          '자세히 보기 ›',
          style: TextStyle(color: AppColors.accentDeep, fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

String errorTextShort(Object e) => '운세를 불러오지 못했어요. 아래로 당겨 다시 시도해 주세요.';

class _GradePill extends StatelessWidget {
  const _GradePill(this.grade);
  final String grade;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
    child: Text(
      '등급 $grade',
      style: TextStyle(color: gradeColor(grade), fontWeight: FontWeight.w700, fontSize: 12),
    ),
  );
}

/// 내일의 운세·날짜 골라 보기(지정일 운세)
class _DayShortcuts extends StatelessWidget {
  const _DayShortcuts();

  static String _iso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final today = todayKst();
    Widget chip(Key key, IconData icon, String label, VoidCallback onTap) => Expanded(
          child: OutlinedButton.icon(
            key: key,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 44),
              foregroundColor: AppColors.accentDeep,
              side: const BorderSide(color: AppColors.lavender),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: Icon(icon, size: 18),
            label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
            onPressed: onTap,
          ),
        );
    return Row(children: [
      chip(const Key('home_tomorrow'), Icons.wb_twilight, '내일의 운세',
          () => context.go('/fortune?date=${_iso(today.add(const Duration(days: 1)))}')),
      const SizedBox(width: 10),
      chip(const Key('home_pickday'), Icons.event_outlined, '날짜 골라 보기', () async {
        final d = await showDatePicker(
          context: context,
          initialDate: today.add(const Duration(days: 2)),
          firstDate: DateTime(today.year - 1),
          lastDate: DateTime(today.year + 2, 12, 31),
          helpText: '운세를 볼 날짜를 골라요',
        );
        if (d != null && context.mounted) context.go('/fortune?date=${_iso(d)}');
      }),
    ]);
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts();
  static const items = [
    ('wealth', '재물', Icons.savings_outlined),
    ('love', '애정', Icons.favorite_border),
    ('career', '직장·사업', Icons.work_outline),
    ('health', '건강', Icons.spa_outlined),
    ('study', '학업', Icons.menu_book_outlined),
  ];

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (field, label, icon) in items)
        Expanded(
          child: IconTile(icon: icon, label: label, onTap: () => context.go('/fortune?field=$field')),
        ),
    ],
  );
}

/// 가로로 긴 메뉴 카드(아이콘 + 제목 + 설명 + 화살표)
class _WideCard extends StatelessWidget {
  const _WideCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconColor,
  });
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SoftCard(
    onTap: onTap,
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: iconColor ?? AppColors.accent),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
            ],
          ),
        ),
        const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
      ],
    ),
  );
}

/// 작은 메뉴 카드(두 개씩 나란히): 아이콘 + 제목 + 한 줄 설명
class _SmallCard extends StatelessWidget {
  const _SmallCard({super.key, required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SoftCard(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: AppColors.peach, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: const Color(0xFFE0754F), size: 22),
        ),
        const SizedBox(height: 12),
        Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(subtitle, maxLines: 2, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.35)),
      ],
    ),
  );
}

class _AiCard extends ConsumerWidget {
  const _AiCard();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(aiStatusProvider).value;
    final open = s != null && s.available && s.ready;
    // 스토어 출시 빌드에서는 아직 열지 않은 AI 상담을 "곧 출시"로 보이지 않고 카드를 숨긴다(시험용 APK·개발 빌드는 보임)
    if (!open && AppConfig.storeRelease) return const SizedBox.shrink();
    final badge = !open
        ? '곧 출시'
        : s.testing
            ? '시험 중'
            : s.freeLeft > 0
                ? '첫 질문 무료'
                : s.price > 0
                    ? '질문 ${s.price}P'
                    : '무료';
    return SoftCard(
      key: const Key('home_ai'),
      gradient: AppColors.deepGradient,
      onTap: open ? () => context.push('/ai') : null,
      child: Row(
        children: [
          const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI 사주 상담',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                ),
                SizedBox(height: 2),
                Text('내 사주를 바탕으로 묻고 답해요', style: TextStyle(color: Colors.white70, fontSize: 12.5)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Text(
              badge,
              style: const TextStyle(color: AppColors.accentDeep, fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// 신년운세 바로가기. 11·12월에는 다음 해를, 그 밖에는 올해를 보여 준다.
class _NewYearCard extends StatelessWidget {
  const _NewYearCard();

  static int targetYear(DateTime today) => today.month >= 11 ? today.year + 1 : today.year;

  @override
  Widget build(BuildContext context) {
    final y = targetYear(todayKst());
    return _SmallCard(
      key: const Key('home_newyear'),
      icon: Icons.wb_sunny_outlined,
      title: '$y년 신년운세',
      subtitle: '한 해 흐름과 달별 운세',
      onTap: () => context.go('/fortune?period=year&date=$y-01-01'),
    );
  }
}

/// 토정비결 바로가기(신년운세와 같은 해)
class _TojeongCard extends StatelessWidget {
  const _TojeongCard();

  @override
  Widget build(BuildContext context) {
    final y = _NewYearCard.targetYear(todayKst());
    return _SmallCard(
      key: const Key('home_tojeong'),
      icon: Icons.menu_book_outlined,
      title: '$y년 토정비결',
      subtitle: '괘로 보는 계절별 흐름',
      onTap: () => context.push('/tojeong?year=$y'),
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
    final o = a?.ounwan;
    if (a != null && o != null && o.active) {
      // 오운완: 아직이면 오늘의 운세로 보내 도장을 받게
      return _WideCard(
        key: const Key('home_attendance'),
        icon: done ? Icons.verified : Icons.approval,
        title: done ? '오운완 완료! ${a.streak}일 연속' : '오늘의 운세 보고 오운완 도장 받기',
        subtitle: ounwanNextText(o),
        onTap: () => done ? context.push('/attendance') : context.go('/fortune'),
      );
    }
    return _WideCard(
      key: const Key('home_attendance'),
      icon: done ? Icons.verified : Icons.approval,
      title: done ? '오늘 출석 완료' : '오늘 출석 도장 찍기',
      subtitle: a == null || a.streak == 0 ? '매일 들러 도장을 모아 보세요' : '${a.streak}일 연속 출석 중',
      onTap: () => context.push('/attendance'),
    );
  }
}

/// 이번 주 운 좋은 띠 1위와 내 띠 순위. 누르면 순위 화면
class _WeeklyCard extends ConsumerWidget {
  const _WeeklyCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(zodiacWeeklyProvider(weekStart(todayKst()))).value;
    final p = ref.watch(selectedProfileProvider);
    final myTti = p == null ? null : ref.watch(sajuProvider(p.id)).value?.pillars.year.branch;
    final me = w?.tti.where((r) => r.key == myTti).firstOrNull;
    return _WideCard(
      key: const Key('home_ranking'),
      icon: Icons.emoji_events_outlined,
      iconColor: const Color(0xFFE0A21B),
      title: w == null ? '이번 주 운세 순위' : '이번 주 운 좋은 띠 1위 · ${w.tti.first.name}띠',
      subtitle: me == null ? '띠·별자리 순위가 매주 월요일에 바뀌어요' : '내 ${me.name}띠는 ${me.rank}위예요 · 가장 좋은 날 ${me.bestWeekday}요일',
      onTap: () => context.push('/ranking'),
    );
  }
}
