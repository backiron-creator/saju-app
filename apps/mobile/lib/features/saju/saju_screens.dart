import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ganji.dart';
import '../../core/terms.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../models/reading.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/saju_widgets.dart';
import '../../widgets/step_header.dart';
import '../../widgets/term_widgets.dart';
import '../home/profile_chips.dart';
import 'reading_view.dart';
import 'topics.dart';

String birthLine(Profile p) {
  final cal = p.calendarType == 'lunar' ? (p.isLeapMonth ? '음력(윤달)' : '음력') : '양력';
  final ds = p.birthDate.split('-');
  final time = p.birthTime ?? '시간 모름';
  return '$cal ${ds[0]}년 ${int.parse(ds[1])}월 ${int.parse(ds[2])}일 · $time · ${genderKo[p.gender]}';
}

/// 사주 탭: 한눈에 보는 요약. 긴 풀이는 주제를 눌러 따로 연다(topics.dart).
class SajuScreen extends ConsumerWidget {
  const SajuScreen({super.key, this.welcome = false});
  final bool welcome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(selectedProfileProvider);
    final profiles = ref.watch(profilesProvider);
    return Scaffold(
      appBar: welcome
          ? const StepAppBar(step: 3, title: '내 사주 결과')
          : AppBar(
              title: const Text('사주'),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  key: const Key('saju_words'),
                  tooltip: '용어 풀이',
                  icon: const Icon(Icons.menu_book_outlined),
                  onPressed: () => context.push('/saju/words'),
                ),
              ],
            ),
      body: profile == null
          ? (profiles.isLoading ? const Loading() : const NoProfile())
          : RefreshIndicator(
              onRefresh: () => ref.refresh(sajuProvider(profile.id).future),
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [
                if (welcome) ...[
                  const SizedBox(height: 20),
                  const Text('내 사주가 나왔어요',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.navy)),
                  const SizedBox(height: 4),
                ] else
                  const ProfileChips(),
                _SajuBody(profile: profile),
                if (welcome) ...[
                  const SizedBox(height: 24),
                  FilledButton(onPressed: () => context.go('/home'), child: const Text('홈으로')),
                ],
              ]),
            ),
    );
  }
}

class NoProfile extends StatelessWidget {
  const NoProfile({super.key});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('아직 등록한 출생정보가 없어요.'),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => context.go('/profile/new?first=1'), child: const Text('내 출생정보 입력')),
          ]),
        ),
      );
}

class _SajuBody extends ConsumerWidget {
  const _SajuBody({required this.profile});
  final Profile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saju = ref.watch(sajuProvider(profile.id));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 8),
      Text('${profile.nickname} · ${birthLine(profile)}', style: const TextStyle(color: AppColors.muted)),
      const SizedBox(height: 16),
      switch (saju) {
        AsyncData(:final value) => _SajuContent(r: value, profile: profile),
        AsyncError(:final error) =>
          ErrorView(error, onRetry: () => ref.invalidate(sajuProvider(profile.id))),
        _ => const Loading(),
      },
    ]);
  }
}

class _SajuContent extends ConsumerWidget {
  const _SajuContent({required this.r, required this.profile});
  final SajuResult r;
  final Profile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reading = ref.watch(readingProvider(profile.id));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (r.ambiguity != null) ...[AmbiguityCard(a: r.ambiguity!, shown: r.pillars), const SizedBox(height: 16)],
      SummaryHero(nickname: profile.nickname, s: r, r: reading.value),
      const SizedBox(height: 12),
      // 풀이를 못 받아도 여덟 글자 표는 그대로 보인다
      switch (reading) {
        AsyncData(:final value) => SummaryTiles(r: value),
        AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(readingProvider(profile.id))),
        _ => const Loading(),
      },
      const SectionTitle('내 여덟 글자', trailing: TermChip('사주팔자')),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
          child: PillarTable(pillars: r.pillars, highlightMonth: r.ambiguity != null),
        ),
      ),
      if (reading.value case final value?) ...[
        const SectionTitle('궁금한 것부터 자세히 보기'),
        TopicList(r: value),
      ],
      const SectionTitle('더 보기'),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('saju_daeun'),
            onPressed: () => context.push('/saju/daeun'),
            icon: const Icon(Icons.timeline),
            label: const Text('10년 흐름'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('saju_calendar'),
            onPressed: () => context.push('/saju/calendar'),
            icon: const Icon(Icons.calendar_month_outlined),
            label: const Text('운세 달력'),
          ),
        ),
      ]),
      for (final n in r.notes) Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TermText('· $n', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
      ),
      const SizedBox(height: 16),
      Text('계산 버전 ${r.calcVersion}', style: const TextStyle(fontSize: 11, color: Colors.black38)),
      const SizedBox(height: 8),
      const DisclaimerBanner(),
    ]);
  }
}

/// 시간 모름 + 절입일: 두 후보를 함께 보여 준다(2026-12-04 결정).
class AmbiguityCard extends StatelessWidget {
  const AmbiguityCard({super.key, required this.a, required this.shown});
  final Ambiguity a;
  final Pillars shown;

  @override
  Widget build(BuildContext context) {
    final kst = a.termUtc.add(const Duration(hours: 9));
    final when = DateFormat('M월 d일 H시 m분').format(kst);
    final withYear = a.fields.contains('year');
    String label(Map<String, Pillar> c) => [
          if (withYear) '연주 ${c['year']!.ganzhi}(${ganzhiHanja(c['year']!.ganzhi)})',
          '월주 ${c['month']!.ganzhi}(${ganzhiHanja(c['month']!.ganzhi)})',
        ].join(' · ');
    final shownIsAfter = shown.month.ganzhi == a.after['month']?.ganzhi;
    Widget option(String title, Map<String, Pillar> c, bool isShown) => Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isShown ? AppColors.gold : AppColors.line, width: isShown ? 2 : 1),
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                const SizedBox(height: 2),
                Text(label(c), style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
            if (isShown)
              const Text('지금 표시', style: TextStyle(fontSize: 12, color: AppColors.mid, fontWeight: FontWeight.w700)),
          ]),
        );
    return Container(
      key: const Key('ambiguity_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.help_outline, color: AppColors.mid),
          const SizedBox(width: 6),
          Expanded(
            child: Text(withYear ? '태어난 해와 달의 글자가 두 가지예요' : '태어난 달의 글자가 두 가지예요',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
        ]),
        const SizedBox(height: 8),
        Text(
          '태어난 날에 ${a.termName} 절기가 시작돼요(절입 $when, 한국 표준시). '
          '태어난 시간을 모르면 어느 쪽인지 정할 수 없어 두 가지를 함께 보여 드려요.',
          style: const TextStyle(height: 1.45),
        ),
        const SizedBox(height: 12),
        option('${a.termName} 전에 태어났다면', a.before, !shownIsAfter),
        const SizedBox(height: 8),
        option('${a.termName} 뒤에 태어났다면', a.after, shownIsAfter),
        const SizedBox(height: 10),
        const Text(
          '아래 표는 낮 12시에 태어났다고 보고 계산한 값이에요. '
          '태어난 시간을 알게 되면 프로필에서 입력해 주세요. 절입 시각과 1시간 안쪽으로 가깝다면 특히 정확한 시간이 필요해요.',
          style: TextStyle(fontSize: 12, height: 1.45, color: AppColors.ink),
        ),
      ]),
    );
  }
}

/// 십성·지장간 상세
class SajuDetailScreen extends ConsumerWidget {
  const SajuDetailScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(selectedProfileProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('글자 속 숨은 기운'),
        actions: [
          IconButton(
            tooltip: '용어 풀이',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => context.push('/saju/words'),
          ),
        ],
      ),
      body: p == null
          ? const NoProfile()
          : ref.watch(sajuProvider(p.id)).when(
                loading: () => const Loading(),
                error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(sajuProvider(p.id))),
                data: (r) => ListView(padding: const EdgeInsets.all(20), children: [
                  for (final k in const ['hour', 'day', 'month', 'year']) _PillarDetail(k: k, r: r),
                  const SizedBox(height: 12),
                  const TermText('작은 칸은 아랫글자 속에 숨은 글자(지장간)예요. 숫자는 그 글자가 힘을 쓰는 날수예요.',
                      style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ]),
              ),
    );
  }
}

class _PillarDetail extends StatelessWidget {
  const _PillarDetail({required this.k, required this.r});
  final String k;
  final SajuResult r;

  @override
  Widget build(BuildContext context) {
    final p = switch (k) { 'hour' => r.pillars.hour, 'day' => r.pillars.day, 'month' => r.pillars.month, _ => r.pillars.year };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: p == null
              ? Text('태어난 시간을 몰라 비워 두었어요.', style: const TextStyle(color: AppColors.muted))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${easyOf(pillarKo[k]!)} · ${p.ganzhi}(${ganzhiHanja(p.ganzhi)})',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 10),
                  Row(children: [
                    GanjiCell(char: p.stem, isStem: true, size: 44),
                    const SizedBox(width: 10),
                    Flexible(child: _TenGodChip(k == 'day' ? '일간' : r.tenGods['${k}_stem'] ?? '')),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    GanjiCell(char: p.branch, isStem: false, size: 44),
                    const SizedBox(width: 10),
                    Flexible(child: _TenGodChip(r.tenGods['${k}_branch'] ?? '')),
                  ]),
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final h in r.hiddenStems[k] ?? const <HiddenStem>[])
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text('${h.stem}(${stemHanja[h.stem]}) ${easyOf(h.tenGod)} · ${h.days}일'),
                      ),
                  ]),
                ]),
        ),
      ),
    );
  }
}

class _TenGodChip extends StatelessWidget {
  const _TenGodChip(this.name);
  final String name;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => showTerm(context, name),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(16)),
          child: Text(easyWith(name), style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      );
}

/// 대운: 10년 단위 가로 스크롤, 지금 대운 강조
class DaeunScreen extends ConsumerWidget {
  const DaeunScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(selectedProfileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('10년마다의 흐름')),
      body: p == null
          ? const NoProfile()
          : ref.watch(sajuProvider(p.id)).when(
                loading: () => const Loading(),
                error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(sajuProvider(p.id))),
                data: (r) => r.daeun == null
                    ? const Center(child: Text('흐름 정보가 없어요.'))
                    : _DaeunBody(d: r.daeun!, reading: ref.watch(readingProvider(p.id)).value),
              ),
    );
  }
}

class _DaeunBody extends StatefulWidget {
  const _DaeunBody({required this.d, this.reading});
  final Daeun d;
  final SajuReading? reading;
  @override
  State<_DaeunBody> createState() => _DaeunBodyState();
}

class _DaeunBodyState extends State<_DaeunBody> {
  static const _w = 92.0;
  late final DaeunItem? _cur = widget.d.currentAt(DateTime.now().toUtc());
  late int _sel = _cur?.order ?? 1;
  final _outer = ScrollController();
  late final ScrollController _sc =
      ScrollController(initialScrollOffset: _cur == null ? 0 : ((_cur.order - 2) * (_w + 10)).clamp(0, 9999).toDouble());

  @override
  void dispose() {
    _sc.dispose();
    _outer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    return ListView(controller: _outer, padding: const EdgeInsets.all(20), children: [
      TermText('인생의 큰 흐름(대운)이 ${d.startAge}세부터 10년마다 바뀌어요.',
          style: const TextStyle(color: AppColors.muted)),
      const SizedBox(height: 16),
      SizedBox(
        height: 190,
        child: ListView.separated(
          controller: _sc,
          scrollDirection: Axis.horizontal,
          itemCount: d.items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (c, i) {
            final it = d.items[i];
            final now = it.order == _cur?.order;
            final sel = it.order == _sel;
            final luck = _flow(it.order)?.luck;
            return GestureDetector(
              onTap: () => setState(() => _sel = it.order),
              child: Container(
                width: _w,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: now ? AppColors.goldSoft : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: sel ? AppColors.gold : AppColors.line, width: sel ? 2 : 1),
                ),
                child: Column(children: [
                  Text('${it.age}세', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  const SizedBox(height: 4),
                  GanjiCell(char: it.pillar.stem, isStem: true, size: 52),
                  const SizedBox(height: 6),
                  GanjiCell(char: it.pillar.branch, isStem: false, size: 52),
                  if (now)
                    const Text('지금', style: TextStyle(fontSize: 12, color: AppColors.mid, fontWeight: FontWeight.w800))
                  else if (luck != null)
                    Text(luck == 'good' ? '힘이 되는 때' : '쉬어 가는 때',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                            color: luck == 'good' ? AppColors.high : AppColors.low)),
                ]),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 8),
      const Text('나이는 만 나이예요. 칸을 누르면 그 10년의 풀이를 볼 수 있어요.',
          style: TextStyle(fontSize: 12, color: AppColors.muted)),
      const SizedBox(height: 16),
      if (widget.reading == null)
        const Loading()
      else ...[
        if (_flow(_sel) != null) FlowDetail(key: ValueKey('daeun_$_sel'), f: _flow(_sel)!, isYear: false),
        const SectionTitle('10년씩 한눈에 보기', trailing: TermChip('대운')),
        DaeunEasyList(items: widget.reading!.daeun, onTap: (i) {
          setState(() => _sel = i + 1);
          _outer.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
        }),
        const SectionTitle('해마다의 흐름', trailing: TermChip('세운')),
        const Text('한 줄로 먼저 보고, 자세히 보기를 누르면 그해 풀이와 12달 풀이가 열려요.',
            style: TextStyle(fontSize: 12, color: AppColors.muted)),
        const SizedBox(height: 10),
        for (final y in widget.reading!.years) ...[FlowDetail(f: y, isYear: true), const SizedBox(height: 10)],
        const SizedBox(height: 6),
        Text(widget.reading!.disclaimer, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
      ],
    ]);
  }

  ReadingFlow? _flow(int order) {
    final list = widget.reading?.daeun ?? const <ReadingFlow>[];
    return order - 1 < list.length && order >= 1 ? list[order - 1] : null;
  }
}
