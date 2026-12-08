import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ganji.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/saju_widgets.dart';
import '../home/profile_chips.dart';
import '../saju/saju_screens.dart' show NoProfile;
import 'period_math.dart';

/// 운세 탭: 위쪽 기간 탭(오늘·주간·월간·연간), 날짜 이동, 같은 카드 구조 재사용
class FortuneScreen extends ConsumerStatefulWidget {
  const FortuneScreen({super.key, this.field});
  final String? field; // 홈 바로가기에서 온 분야(강조)

  @override
  ConsumerState<FortuneScreen> createState() => _FortuneScreenState();
}

class _FortuneScreenState extends ConsumerState<FortuneScreen> {
  Period _period = Period.day;
  late DateTime _date = todayKst();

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
                    Text(periodLabel(_period, date),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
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
        AsyncData(:final value) => FortuneView(f: value, highlight: highlight),
        AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(fortuneProvider(q))),
        _ => const Loading(),
      };
}

/// 운세 결과 본문(머리말·주간 띠·분야 카드·고지). 보관함에서도 그대로 쓴다.
class FortuneView extends StatelessWidget {
  const FortuneView({super.key, required this.f, this.highlight});
  final Fortune f;
  final String? highlight;

  @override
  Widget build(BuildContext context) {
    final ordered = [
      ...f.sections.where((s) => s.field == highlight),
      ...f.sections.where((s) => s.field != highlight),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Header(f: f),
      if (f.days.isNotEmpty) ...[const SizedBox(height: 12), _WeekStrip(days: f.days)],
      const SizedBox(height: 12),
      for (final s in ordered)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ScoreCard(section: s, highlighted: s.field == highlight),
        ),
      const SizedBox(height: 6),
      DisclaimerBanner(text: f.disclaimer),
    ]);
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.f});
  final Fortune f;

  static const _what = {'day': '일진', 'month': '월운', 'year': '세운'};

  @override
  Widget build(BuildContext context) {
    final lines = <String>[
      if (f.ganzhi != null) '${_what[f.period] ?? ''} ${f.ganzhi}(${ganzhiHanja(f.ganzhi!)}) · 나에게 ${f.tenGod}',
      if (f.period == 'week') '이번 주 가장 좋은 날의 기운: ${f.tenGod}',
      for (final i in f.interactions)
        '내 ${pillarKo['${i['with']}'] ?? i['with']} ${i['branch']}${withParticle('${i['branch']}')} ${i['relation']}',
    ];
    if (lines.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final l in lines) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text(l)),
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
              border: Border.all(color: d.total == best ? AppColors.gold : const Color(0xFFE8E2D4)),
            ),
            child: Column(children: [
              Text(weekdayKo(d.date), style: const TextStyle(fontSize: 12, color: Colors.black54)),
              Text('${d.date.day}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('${d.total}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
              Text(d.ganzhi, style: const TextStyle(fontSize: 11, color: Colors.black54)),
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
