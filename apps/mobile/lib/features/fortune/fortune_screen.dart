import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ganji.dart';
import '../../core/terms.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/saju_widgets.dart';
import '../../widgets/term_widgets.dart';
import '../attendance/ounwan_widgets.dart';
import '../diary/diary_screen.dart' show DiaryCheckCard;
import '../home/profile_chips.dart';
import '../saju/saju_screens.dart' show NoProfile;
import '../share/share_card.dart';
import 'day_report.dart';
import 'newyear_view.dart';
import 'period_math.dart';
import 'rest_card.dart';

/// 운세 탭: 위쪽 기간 탭(오늘·주간·월간·신년), 날짜 이동, 같은 카드 구조 재사용
class FortuneScreen extends ConsumerStatefulWidget {
  const FortuneScreen({super.key, this.field, this.period, this.date});
  final String? field; // 홈 바로가기에서 온 분야(강조)
  final Period? period; // 홈 바로가기에서 정한 기간(예: 신년운세)
  final DateTime? date;

  @override
  ConsumerState<FortuneScreen> createState() => _FortuneScreenState();
}

class _FortuneScreenState extends ConsumerState<FortuneScreen> {
  late Period _period = widget.period ?? Period.day;
  late DateTime _date = widget.date ?? todayKst();

  Future<void> _save(String profileId, DateTime date) async {
    try {
      await ref.read(apiProvider).saveFortune(profileId, _period, date);
      ref.invalidate(savedListProvider);
      if (mounted) showSnack(context, '보관함에 저장했어요.');
    } catch (e) {
      if (mounted) showSnack(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(selectedProfileProvider);
    final today = todayKst();
    final date = normalize(_period, _date, today);
    return Scaffold(
      appBar: AppBar(
        title: const Text('운세'),
        automaticallyImplyLeading: false,
        actions: [
          if (p != null)
            IconButton(
              tooltip: '공유하기',
              icon: const Icon(Icons.ios_share),
              onPressed: () {
                final f = ref.read(fortuneProvider((profileId: p.id, period: _period, date: date))).value;
                if (f == null) return;
                final label = periodLabel(_period, date);
                SharePreviewScreen.open(
                    context, ShareContent.fortune(f, p.nickname, _period == Period.year ? '$label 신년운세' : '$label 운세'));
              },
            ),
          if (p != null)
            IconButton(
              tooltip: '보관함에 저장',
              icon: const Icon(Icons.bookmark_add_outlined),
              onPressed: () => _save(p.id, date),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SegmentedButton<Period>(
              showSelectedIcon: false,
              segments: [for (final v in Period.values) ButtonSegment(value: v, label: Text(v.label))],
              selected: {_period},
              onSelectionChanged: (s) => setState(() => _period = s.first),
            ),
          ),
        ),
      ),
      body: p == null
          ? const NoProfile()
          : ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [
              const ProfileChips(),
              Row(children: [
                IconButton(
                  tooltip: '이전',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(() => _date = shiftPeriod(_period, date, -1)),
                ),
                Expanded(
                  child: Column(children: [
                    InkWell(
                      key: const Key('fortune_pick_date'),
                      borderRadius: BorderRadius.circular(8),
                      onTap: _period != Period.day
                          ? null
                          : () async {
                              final d = await showDatePicker(
                                context: context,
                                initialDate: date,
                                firstDate: DateTime(today.year - 1),
                                lastDate: DateTime(today.year + 2, 12, 31),
                                helpText: '운세를 볼 날짜를 골라요',
                              );
                              if (d != null) setState(() => _date = d);
                            },
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(
                          child: Text(
                              _period == Period.year ? '${periodLabel(_period, date)} 신년운세' : periodLabel(_period, date),
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        ),
                        if (_period == Period.day) ...[
                          const SizedBox(width: 4),
                          const Icon(Icons.calendar_month_outlined, size: 18, color: AppColors.muted),
                        ],
                      ]),
                    ),
                    if (!isCurrentPeriod(_period, date, today))
                      TextButton(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => setState(() => _date = today),
                        child: const Text('오늘로'),
                      ),
                  ]),
                ),
                IconButton(
                  tooltip: '다음',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => setState(() => _date = shiftPeriod(_period, date, 1)),
                ),
              ]),
              _FortuneBody(
                q: (profileId: p.id, period: _period, date: date),
                highlight: widget.field,
              ),
            ]),
    );
  }
}

class _FortuneBody extends ConsumerWidget {
  const _FortuneBody({required this.q, this.highlight});
  final FortuneQuery q;
  final String? highlight;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(fortuneProvider(q))) {
        AsyncData(:final value) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // 오늘의 운세를 다 불러왔으면 오운완 도장
            if (q.period == Period.day && isCurrentPeriod(Period.day, q.date, todayKst())) ...[
              OunwanStampCard(today: todayKst()),
              const MissionCard(stamp: true),
            ],
            FortuneView(
              f: value,
              highlight: highlight,
              yearDeep: q.period == Period.year ? NewYearDeepSection(profileId: q.profileId, year: q.date.year) : null,
            ),
            // 하루를 보내고 "오늘 운세 맞았나요?" → 운세 일기
            if (q.period == Period.day && isCurrentPeriod(Period.day, q.date, todayKst())) ...[
              const SizedBox(height: 12),
              DiaryCheckCard(profileId: q.profileId),
            ],
          ]),
        AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(fortuneProvider(q))),
        _ => const Loading(),
      };
}

/// 운세 결과 본문(머리말·주간 띠·분야 카드·고지). 보관함에서도 그대로 쓴다.
class FortuneView extends StatelessWidget {
  const FortuneView({super.key, required this.f, this.highlight, this.yearDeep});
  final Fortune f;
  final String? highlight;
  final Widget? yearDeep; // 신년운세 깊게 보기(있으면 달별 흐름 대신)

  @override
  Widget build(BuildContext context) {
    final ordered = [
      ...f.sections.where((s) => s.field == highlight),
      ...f.sections.where((s) => s.field != highlight),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (f.period == 'day' && (f.line != null || f.times.isNotEmpty)) ...[
        DayReport(f: f, isToday: f.periodKey == _iso(todayKst())),
        const SizedBox(height: 12),
      ],
      if (f.theme != null) ...[_ThemeCard(f: f), const SizedBox(height: 12)],
      _Header(f: f),
      if (f.days.isNotEmpty) ...[const SizedBox(height: 12), _WeekStrip(days: f.days)],
      if (f.lucky != null) ...[const SizedBox(height: 12), _LuckyCard(l: f.lucky!)],
      const SizedBox(height: 12),
      for (final s in yearDeep == null ? ordered : const <FortuneSection>[]) // 신년은 깊게 보기 분야별 총평이 대신
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ScoreCard(section: s, highlighted: s.field == highlight),
        ),
      if (yearDeep != null)
        yearDeep!
      else if (f.months.isNotEmpty) ...[
        const SectionTitle('달별 흐름'),
        _MonthList(months: f.months),
      ],
      if (f.rest != null) ...[const SizedBox(height: 12), RestCard(r: f.rest!)],
      const SizedBox(height: 6),
      DisclaimerBanner(text: f.disclaimer),
    ]);
  }
}

String _iso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class _Header extends StatelessWidget {
  const _Header({required this.f});
  final Fortune f;

  static const _what = {'day': '오늘의 글자', 'month': '이달의 글자', 'year': '올해의 글자'};

  @override
  Widget build(BuildContext context) {
    final lines = <String>[
      if (f.ganzhi != null) '${_what[f.period] ?? ''} ${f.ganzhi}(${ganzhiHanja(f.ganzhi!)}) · 나에게 ${easyWith(f.tenGod)}',
      if (f.period == 'week') '이번 주 가장 좋은 날의 기운: ${easyWith(f.tenGod)}',
      for (final i in f.interactions)
        '${easyOf(pillarKo['${i['with']}'] ?? '${i['with']}')}의 글자 ${i['branch']}${withParticle('${i['branch']}')} ${easyWith('${i['relation']}')}',
    ];
    if (lines.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final l in lines) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: TermText(l)),
      ]),
    );
  }
}

/// 오늘의 행운: 색·숫자·방향·물건·음식·코디
class _LuckyCard extends StatelessWidget {
  const _LuckyCard({required this.l});
  final Lucky l;

  @override
  Widget build(BuildContext context) {
    Widget cell(String label, String value) => Expanded(
          child: Column(children: [
            Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
            const SizedBox(height: 4),
            Text(value, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        );
    return Card(
      key: const Key('lucky_card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('오늘의 행운 · ${l.elementKo}의 기운',
              style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            cell('색', l.color),
            cell('숫자', '${l.number}'),
            cell('방향', l.direction),
            cell('물건', l.item),
          ]),
          if (l.food != null || l.outfit != null) ...[
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (l.food != null) cell('행운 음식', l.food!),
              if (l.outfit != null) cell('행운 코디', l.outfit!),
            ]),
          ],
          if (l.tip != null) ...[
            const SizedBox(height: 12),
            Text(l.tip!, key: const Key('lucky_tip'), style: const TextStyle(height: 1.45, fontWeight: FontWeight.w600)),
          ],
          if (l.shop.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final s in l.shop)
                OutlinedButton.icon(
                  key: Key('lucky_shop_${l.shop.indexOf(s)}'),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    foregroundColor: AppColors.accentDeep,
                    side: const BorderSide(color: AppColors.lavender),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                  icon: const Icon(Icons.shopping_bag_outlined, size: 16),
                  label: Text(s.sponsored ? '${s.label} · 제휴' : s.label),
                  onPressed: () => openOutside(context, s.url),
                ),
            ]),
            if (l.shop.any((s) => s.sponsored))
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('제휴 링크예요. 구매하시면 앱이 수수료를 받을 수 있고, 가격은 똑같아요.',
                    style: TextStyle(fontSize: 11, color: AppColors.muted)),
              ),
          ],
          const SizedBox(height: 10),
          Text(l.reason, style: const TextStyle(fontSize: 12, color: Colors.black54, height: 1.4)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const Key('lucky_week_open'),
              onPressed: () => context.push('/lucky-week'),
              icon: const Icon(Icons.date_range, size: 18),
              label: const Text('일주일 행운 보기'),
            ),
          ),
        ]),
      ),
    );
  }
}

/// 신년운세 맨 위: 그해 기운(십성)으로 본 한 해 주제
class _ThemeCard extends StatelessWidget {
  const _ThemeCard({required this.f});
  final Fortune f;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('year_theme'),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(gradient: AppColors.deepGradient, borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${f.periodKey}년, ${easyOf(f.tenGod)}의 해',
              style: const TextStyle(color: AppColors.onDeepAccent, fontWeight: FontWeight.w800, fontSize: 18)),
          const SizedBox(height: 8),
          Text(f.theme!, style: const TextStyle(color: Colors.white, height: 1.5)),
        ]),
      );
}

/// 신년운세 1~12월. 가장 좋은 달은 금색으로 표시
class _MonthList extends StatelessWidget {
  const _MonthList({required this.months});
  final List<FortuneMonth> months;

  @override
  Widget build(BuildContext context) {
    final best = months.map((m) => m.total).reduce((a, b) => a > b ? a : b);
    return Card(
      child: Column(children: [
        for (final m in months)
          Container(
            key: Key('month_${m.month}'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: m.total == best ? AppColors.goldSoft : null,
              border: m.month == 12 ? null : const Border(bottom: BorderSide(color: AppColors.track)),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 52,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${m.month}월', style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(m.ganzhi, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                ]),
              ),
              Expanded(
                child: Text(m.text ?? fallbackLine(m.grade),
                    style: TextStyle(height: 1.4, color: m.text == null ? AppColors.muted : AppColors.ink)),
              ),
              const SizedBox(width: 8),
              Column(children: [
                Text('${m.total}', style: TextStyle(fontWeight: FontWeight.w800, color: gradeColor(m.grade))),
                GradeBadge(m.grade),
              ]),
            ]),
          ),
      ]),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.days});
  final List<FortuneDay> days;

  @override
  Widget build(BuildContext context) {
    final best = days.map((d) => d.total).reduce((a, b) => a > b ? a : b);
    return Row(children: [
      for (final d in days)
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: d.total == best ? AppColors.goldSoft : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: d.total == best ? AppColors.gold : AppColors.line),
            ),
            child: Column(children: [
              Text(weekdayKo(d.date), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              Text('${d.date.day}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('${d.total}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
              Text(d.ganzhi, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
            ]),
          ),
        ),
    ]);
  }
}

/// 받침 있으면 '과', 없으면 '와'
String withParticle(String word) {
  if (word.isEmpty) return '와';
  final c = word.codeUnitAt(word.length - 1);
  if (c < 0xAC00 || c > 0xD7A3) return '와';
  return (c - 0xAC00) % 28 == 0 ? '와' : '과';
}
