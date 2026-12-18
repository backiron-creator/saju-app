// 일진 달력: 달마다 날짜·그날 간지·음력·총운 점수 색. 날짜를 누르면 그날 정보와 '그날 운세 보기'.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ganji.dart';
import '../../core/theme.dart';
import '../../models/chart.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../home/profile_chips.dart';
import 'saju_screens.dart' show NoProfile;

typedef _CalKey = ({String id, int year, int month});
final calendarProvider = FutureProvider.family<SajuCalendar, _CalKey>(
  (ref, k) => ref.read(apiProvider).calendar(k.id, k.year, k.month),
);

String _iso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});
  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime month = DateTime(DateTime.now().year, DateTime.now().month);

  void _move(int d) =>
      setState(() => month = DateTime(month.year, month.month + d));

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(selectedProfileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('일진 달력')),
      body: p == null
          ? const NoProfile()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              children: [
                const ProfileChips(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      key: const Key('cal_prev'),
                      onPressed: () => _move(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text(
                      '${month.year}년 ${month.month}월',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    IconButton(
                      key: const Key('cal_next'),
                      onPressed: () => _move(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                switch (ref.watch(
                  calendarProvider((
                    id: p.id,
                    year: month.year,
                    month: month.month,
                  )),
                )) {
                  AsyncData(:final value) => _MonthGrid(cal: value),
                  AsyncError(:final error) => ErrorView(
                    error,
                    onRetry: () => ref.invalidate(
                      calendarProvider((
                        id: p.id,
                        year: month.year,
                        month: month.month,
                      )),
                    ),
                  ),
                  _ => const Padding(
                    padding: EdgeInsets.only(top: 60),
                    child: Loading(),
                  ),
                },
              ],
            ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.cal});
  final SajuCalendar cal;

  @override
  Widget build(BuildContext context) {
    const names = ['일', '월', '화', '수', '목', '금', '토'];
    // 일요일부터 시작: weekday(0=월) → 칸 (weekday+1)%7
    final lead = (cal.days.first.weekday + 1) % 7;
    final cells = <Widget>[
      for (var i = 0; i < lead; i++) const SizedBox(),
      for (final d in cal.days)
        _DayCell(d: d, today: _iso(d.date) == cal.today),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoftCard(
          padding: const EdgeInsets.fromLTRB(6, 12, 6, 12),
          child: Column(
            children: [
              Row(
                children: [
                  for (final (i, n) in names.indexed)
                    Expanded(
                      child: Center(
                        child: Text(
                          n,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: i == 0
                                ? AppColors.low
                                : i == 6
                                ? const Color(0xFF4A78D0)
                                : AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              GridView.count(
                key: const Key('cal_grid'),
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 0.62,
                children: cells,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          children: [
            for (final g in ['상', '중', '하'])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: gradeColor(g),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    {'상': '좋은 날', '중': '무난한 날', '하': '쉬어 갈 날'}[g]!,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          cal.notice,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.muted,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.d, required this.today});
  final CalendarDay d;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final sun = d.weekday == 6, sat = d.weekday == 5;
    return InkWell(
      key: Key('cal_${_iso(d.date)}'),
      borderRadius: BorderRadius.circular(10),
      onTap: () => _sheet(context),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: today ? AppColors.accentSoft : null,
          borderRadius: BorderRadius.circular(10),
          border: today ? Border.all(color: AppColors.accent) : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${d.date.day}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: sun
                    ? AppColors.low
                    : sat
                    ? const Color(0xFF4A78D0)
                    : AppColors.ink,
              ),
            ),
            Text(d.ganzhi, style: const TextStyle(fontSize: 11, height: 1.2)),
            Text(
              d.lunar,
              style: const TextStyle(
                fontSize: 9.5,
                color: AppColors.muted,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 3),
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: gradeColor(d.grade),
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _sheet(BuildContext context) {
    const wd = ['월', '화', '수', '목', '금', '토', '일'];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${d.date.year}년 ${d.date.month}월 ${d.date.day}일 (${wd[d.weekday]})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              '음력 ${d.lunar} · ${d.ganzhi}(${ganzhiHanja(d.ganzhi)})일',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  '${d.score}점',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: gradeColor(d.grade),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '이날은 나에게 ${d.tenGod}의 기운이 들어오는 날이에요.',
                    style: const TextStyle(fontSize: 14, height: 1.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('cal_open_day'),
              onPressed: () {
                Navigator.pop(ctx);
                context.go('/fortune?date=${_iso(d.date)}');
              },
              child: const Text('이날 운세 자세히 보기'),
            ),
          ],
        ),
      ),
    );
  }
}
