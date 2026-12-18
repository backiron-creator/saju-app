import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api.dart' show ymd;
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';

/// 다음 보상 한 줄. 예: "7일 연속이면 7P · 4일 남았어요"
String ounwanNextText(Ounwan o) {
  final n = o.next;
  if (n == null) return '보상표를 모두 채웠어요. 대단해요!';
  return n.left == 1 ? '내일도 오면 ${n.days}일 연속 보상 ${n.points}P' : '${n.days}일 연속이면 ${n.points}P · ${n.left}일 남았어요';
}

/// 오늘의 운세 화면 맨 위: 운세를 다 보면 도장이 쾅. 이벤트가 꺼져 있거나 문제가 있으면 아무것도 안 그린다.
class OunwanStampCard extends ConsumerWidget {
  const OunwanStampCard({super.key, required this.today});
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(ounwanStampProvider(ymd(today))).value;
    final o = a?.ounwan;
    if (a == null || o == null) return const SizedBox.shrink();
    final fresh = a.message?.startsWith('오운완!') ?? false; // 방금 찍은 도장
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        key: const Key('ounwan_stamp'),
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(gradient: AppColors.deepGradient),
          child: InkWell(
            onTap: () => context.push('/attendance'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Row(children: [
                _Stamp(animate: fresh),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(fresh ? '오운완! 도장 쾅' : '오늘 오운완 완료',
                        style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(
                      '${a.streak}일 연속${fresh && a.points > 0 ? ' · +${a.points}P 받았어요' : ''}',
                      style: const TextStyle(color: AppColors.onDeepAccent, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(ounwanNextText(o), style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: Colors.white70),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// 도장 모양. 방금 찍었으면 크게 내려앉는 움직임.
class _Stamp extends StatelessWidget {
  const _Stamp({required this.animate});
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final stamp = Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.onDeepAccent,
        border: Border.all(color: Colors.white, width: 2),
      ),
      alignment: Alignment.center,
      child: const Text('오운완',
          style: TextStyle(color: AppColors.accentDeep, fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
    );
    if (!animate) return stamp;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1.8, end: 1),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutBack,
      builder: (_, s, child) => Transform.rotate(angle: (s - 1) * 0.3, child: Transform.scale(scale: s, child: child)),
      child: stamp,
    );
  }
}

/// 출석 화면: 연속 보상표(지나온 단계는 채워짐)와 이달 목표
class OunwanRoadmap extends StatelessWidget {
  const OunwanRoadmap({super.key, required this.a});
  final Attendance a;

  @override
  Widget build(BuildContext context) {
    final o = a.ounwan!;
    final cycle = o.cycle;
    // 다시 도는 보상표면 이번 바퀴 안에서의 위치
    final pos = cycle == 0 || !o.repeat || a.streak <= cycle ? a.streak : (a.streak - 1) % cycle + 1;
    return Container(
      key: const Key('ounwan_roadmap'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('연속 보상', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(ounwanNextText(o), style: const TextStyle(color: AppColors.muted, fontSize: 13)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in o.milestones)
            _Step(days: m.days, points: m.points, done: pos >= m.days),
        ]),
        if (o.repeat && cycle > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('$cycle일을 넘기면 보상표를 처음부터 다시 받아요.',
                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ),
        if (o.monthGoalDays > 0 && o.monthGoalPoints > 0) ...[
          const Divider(height: 28),
          Row(children: [
            const Text('이달 목표', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const Spacer(),
            Text(
              o.monthGoalDone ? '달성! +${o.monthGoalPoints}P' : '${o.monthDays} / ${o.monthGoalDays}일',
              key: const Key('ounwan_month'),
              style: TextStyle(fontWeight: FontWeight.w700, color: o.monthGoalDone ? AppColors.high : AppColors.ink),
            ),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (o.monthDays / o.monthGoalDays).clamp(0, 1).toDouble(),
              minHeight: 10,
              backgroundColor: AppColors.track,
              color: AppColors.accent,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            o.monthGoalDone
                ? '이번 달 목표를 채웠어요. 다음 달에도 도전해 보세요.'
                : '이번 달에 ${o.monthGoalDays}일 도장을 모으면 ${o.monthGoalPoints}P를 더 드려요.',
            style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
          ),
        ],
        if (o.end != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('이벤트 기간: ${o.end!.month}월 ${o.end!.day}일까지',
                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ),
      ]),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.days, required this.points, required this.done});
  final int days, points;
  final bool done;

  @override
  Widget build(BuildContext context) => Container(
        width: 64,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: done ? AppColors.accent : AppColors.accentSoft,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(children: [
          Icon(done ? Icons.verified : Icons.redeem, size: 20, color: done ? Colors.white : AppColors.accent),
          const SizedBox(height: 4),
          Text('$days일', style: TextStyle(fontWeight: FontWeight.w800, color: done ? Colors.white : AppColors.ink)),
          Text('${points}P', style: TextStyle(fontSize: 12, color: done ? Colors.white70 : AppColors.muted)),
        ]),
      );
}

/// 하루 세 번 운세 미션 카드: 오전·오후·밤 칸에 완료 표시. [stamp] 이면 지금 시간대를 완료로 보낸다(운세 화면).
class MissionCard extends ConsumerWidget {
  const MissionCard({super.key, this.stamp = false});
  final bool stamp;

  static String stampKey(DateTime now) {
    final h = now.hour;
    final slot = h >= 18 ? 'n' : h >= 12 ? 'a' : h >= 7 ? 'm' : 'x';
    return '${ymd(now)}-$slot';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = stamp ? ref.watch(missionStampProvider(stampKey(DateTime.now()))).value : ref.watch(missionsProvider).value;
    if (m == null || !m.enabled || m.slots.isEmpty) return const SizedBox.shrink();
    final fresh = stamp && m.got > 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        key: const Key('mission_card'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.lavender),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.flag_outlined, size: 18, color: AppColors.accentDeep),
            const SizedBox(width: 6),
            const Expanded(
              child: Text('하루 세 번 운세 미션', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
            ),
            Text('${m.done}/3', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.accentDeep)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            for (final s in m.slots)
              Expanded(
                child: Container(
                  key: Key('mission_${s.slot}'),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: switch (s.state) {
                      'done' => AppColors.accent,
                      'open' => AppColors.accentSoft,
                      _ => AppColors.track,
                    },
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(children: [
                    Icon(
                      switch (s.state) {
                        'done' => Icons.check_circle,
                        'missed' => Icons.remove_circle_outline,
                        'open' => Icons.radio_button_unchecked,
                        _ => Icons.lock_clock,
                      },
                      size: 20,
                      color: s.state == 'done' ? Colors.white : AppColors.muted,
                    ),
                    const SizedBox(height: 2),
                    Text(s.label,
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                            color: s.state == 'done' ? Colors.white : AppColors.ink)),
                    Text(s.hours.replaceAll(' ', ''),
                        style: TextStyle(fontSize: 10, color: s.state == 'done' ? Colors.white70 : AppColors.muted)),
                    Text('+${s.points}P',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: s.state == 'done' ? Colors.white : AppColors.accentDeep)),
                  ]),
                ),
              ),
          ]),
          const SizedBox(height: 8),
          Text(
            fresh
                ? m.message ?? ''
                : m.done == 3
                    ? '오늘 세 번 모두 봤어요. 내일 또 만나요!'
                    : '시간대마다 운세를 한 번씩 보면 포인트를 드려요. 세 번 모두 보면 덤 ${m.allBonus}P!',
            key: const Key('mission_note'),
            style: TextStyle(
                fontSize: 12.5, height: 1.4, color: fresh ? AppColors.accentDeep : AppColors.muted,
                fontWeight: fresh ? FontWeight.w700 : FontWeight.w500),
          ),
        ]),
      ),
    );
  }
}
