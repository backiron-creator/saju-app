import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// 출석하기: 하루 한 번 도장을 찍고, 달력에서 찍은 날과 연속 출석을 본다.
class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  String? _month; // null = 이번 달
  bool _busy = false;

  Future<void> _checkIn() async {
    setState(() => _busy = true);
    try {
      final r = await ref.read(apiProvider).checkIn();
      ref.invalidate(attendanceProvider);
      if (mounted && r.message != null) showSnack(context, r.message!);
    } catch (e) {
      if (mounted) showSnack(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _shift(String month, int by) {
    final p = month.split('-').map(int.parse).toList();
    final d = DateTime(p[0], p[1] + by);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(attendanceProvider(_month));
    return Scaffold(
      appBar: AppBar(title: const Text('출석하기')),
      body: switch (async) {
        AsyncData(:final value) => ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
            _Summary(a: value),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('check_in'),
              onPressed: value.checkedToday || _busy ? null : _checkIn,
              icon: Icon(value.checkedToday ? Icons.check_circle : Icons.approval),
              label: Text(value.checkedToday ? '오늘 출석 완료' : '오늘 출석 도장 찍기'),
            ),
            const SizedBox(height: 16),
            Row(children: [
              IconButton(
                  tooltip: '이전 달',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(() => _month = _shift(value.month, -1))),
              Expanded(
                child: Text('${value.month.replaceFirst('-', '년 ')}월',
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ),
              IconButton(
                  tooltip: '다음 달',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => setState(() => _month = _shift(value.month, 1))),
            ]),
            _Calendar(a: value),
          ]),
        AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(attendanceProvider(_month))),
        _ => const Loading(),
      },
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.a});
  final Attendance a;

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, String value) => Expanded(
          child: Column(children: [
            Text(value, style: const TextStyle(color: AppColors.onDeepAccent, fontSize: 22, fontWeight: FontWeight.w800)),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
        );
    return Container(
      key: const Key('attendance_summary'),
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(gradient: AppColors.deepGradient, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        stat('연속 출석', '${a.streak}일'),
        stat('최고 기록', '${a.bestStreak}일'),
        stat('모두', '${a.total}일'),
      ]),
    );
  }
}

class _Calendar extends StatelessWidget {
  const _Calendar({required this.a});
  final Attendance a;

  @override
  Widget build(BuildContext context) {
    final p = a.month.split('-').map(int.parse).toList();
    final first = DateTime(p[0], p[1]);
    final daysInMonth = DateTime(p[0], p[1] + 1, 0).day;
    final lead = first.weekday % 7; // 일요일 시작
    const week = ['일', '월', '화', '수', '목', '금', '토'];
    return Column(children: [
      Row(children: [
        for (final w in week)
          Expanded(
              child: Text(w, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: AppColors.muted))),
      ]),
      const SizedBox(height: 6),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < lead; i++) const SizedBox.shrink(),
          for (var d = 1; d <= daysInMonth; d++) _DayCell(day: DateTime(p[0], p[1], d), a: a),
        ],
      ),
    ]);
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.a});
  final DateTime day;
  final Attendance a;

  @override
  Widget build(BuildContext context) {
    final stamped = a.days.contains(day);
    final isToday = day == a.today;
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Container(
        key: stamped ? Key('stamp_${day.day}') : null,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: stamped ? AppColors.goldSoft : null,
          border: isToday ? Border.all(color: AppColors.navy, width: 1.5) : null,
        ),
        alignment: Alignment.center,
        child: stamped
            ? const Icon(Icons.verified, color: AppColors.gold, size: 22)
            : Text('${day.day}', style: const TextStyle(color: AppColors.muted)),
      ),
    );
  }
}
