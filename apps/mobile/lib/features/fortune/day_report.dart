import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/saju_widgets.dart';

/// 오늘의 운세 한 장 보고서(2026-12-18): 한줄 운세 → 분야 한눈에(차트) → 그제~모레 → 밀/쉴/피할 것 → 시간대.
class DayReport extends StatelessWidget {
  const DayReport({super.key, required this.f, required this.isToday});
  final Fortune f;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final total = f.section('total');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (f.line != null || total != null) _LineCard(line: f.line, total: total),
      if (f.sections.length >= 3) ...[const SizedBox(height: 12), _RadarCard(sections: f.sections)],
      if (f.around.length == 5) ...[const SizedBox(height: 12), _AroundCard(days: f.around, isToday: isToday)],
      if (f.acts.any((a) => a.text != null)) ...[const SizedBox(height: 12), _ActsCard(acts: f.acts)],
      if (f.times.isNotEmpty) ...[const SizedBox(height: 12), _TimesCard(times: f.times)],
    ]);
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({this.line, this.total});
  final String? line;
  final FortuneSection? total;

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('day_line'),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(gradient: AppColors.deepGradient, borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          if (total != null) ...[
            SizedBox(
              width: 72,
              height: 72,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: total!.score / 100,
                    strokeWidth: 7,
                    color: AppColors.onDeepAccent,
                    backgroundColor: Colors.white24,
                  ),
                ),
                Text('${total!.score}',
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
              ]),
            ),
            const SizedBox(width: 16),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('한줄 운세',
                  style: TextStyle(color: AppColors.onDeepAccent, fontWeight: FontWeight.w800, fontSize: 13)),
              const SizedBox(height: 6),
              Text(line ?? '오늘의 한줄 운세를 준비하고 있어요.',
                  style: const TextStyle(color: Colors.white, height: 1.5, fontSize: 15.5, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
      );
}

/// 분야 점수를 거미줄 모양으로 한눈에
class _RadarCard extends StatelessWidget {
  const _RadarCard({required this.sections});
  final List<FortuneSection> sections;

  @override
  Widget build(BuildContext context) => Card(
        key: const Key('day_radar'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('분야별 한눈에', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
            SizedBox(
              height: 210,
              child: CustomPaint(
                painter: _RadarPainter([for (final s in sections) (s.label.split('·').first, s.score)]),
                size: Size.infinite,
              ),
            ),
          ]),
        ),
      );
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.items);
  final List<(String, int)> items;

  static const _min = 50.0; // 점수는 60~99라 50을 가운데로 두면 차이가 잘 보인다

  @override
  void paint(Canvas canvas, Size size) {
    final n = items.length;
    final c = Offset(size.width / 2, size.height / 2 + 4);
    final r = math.min(size.width, size.height) / 2 - 26;
    Offset at(int i, double ratio) {
      final a = -math.pi / 2 + 2 * math.pi * i / n;
      return c + Offset(math.cos(a), math.sin(a)) * r * ratio;
    }

    final grid = Paint()
      ..color = AppColors.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final ratio in [0.25, 0.5, 0.75, 1.0]) {
      canvas.drawPath(Path()..addPolygon([for (var i = 0; i < n; i++) at(i, ratio)], true), grid);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(c, at(i, 1), grid);
    }
    final pts = [for (var i = 0; i < n; i++) at(i, ((items[i].$2 - _min) / (100 - _min)).clamp(0.05, 1.0))];
    canvas.drawPath(Path()..addPolygon(pts, true), Paint()..color = AppColors.accent.withValues(alpha: 0.22));
    canvas.drawPath(
        Path()..addPolygon(pts, true),
        Paint()
          ..color = AppColors.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    for (var i = 0; i < n; i++) {
      canvas.drawCircle(pts[i], 3.5, Paint()..color = AppColors.accentDeep);
      final tp = TextPainter(
        text: TextSpan(children: [
          TextSpan(text: items[i].$1, style: const TextStyle(fontFamily: appFont, color: AppColors.ink, fontSize: 12, fontWeight: FontWeight.w700)),
          TextSpan(text: ' ${items[i].$2}', style: const TextStyle(fontFamily: appFont, color: AppColors.accentDeep, fontSize: 12, fontWeight: FontWeight.w800)),
        ]),
        textDirection: TextDirection.ltr,
      )..layout();
      final p = at(i, 1.18);
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => old.items != items;
}

/// 그제~모레 5일 총운 막대
class _AroundCard extends StatelessWidget {
  const _AroundCard({required this.days, required this.isToday});
  final List<FortuneAround> days;
  final bool isToday;

  static const _todayLabels = ['그제', '어제', '오늘', '내일', '모레'];

  @override
  Widget build(BuildContext context) {
    final best = days.map((d) => d.total).reduce(math.max);
    return Card(
      key: const Key('day_around'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('앞뒤 닷새 흐름', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
          const SizedBox(height: 12),
          SizedBox(
            height: 120,
            child: CustomPaint(
              size: Size.infinite,
              painter: _CurvePainter([for (final d in days) d.total], days.indexWhere((d) => d.offset == 0)),
            ),
          ),
          const SizedBox(height: 6),
          Row(children: [
            for (final d in days)
              Expanded(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: d.offset == 0
                        ? BoxDecoration(border: Border.all(color: AppColors.accent), borderRadius: BorderRadius.circular(10))
                        : null,
                    child: Text(isToday ? _todayLabels[d.offset + 2] : '${d.date.month}/${d.date.day}',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: d.offset == 0 ? FontWeight.w800 : FontWeight.w500,
                            color: d.offset == 0 ? AppColors.accentDeep : d.total == best ? AppColors.high : AppColors.muted)),
                  ),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}

/// 앞뒤 닷새 점수를 부드러운 곡선으로(아래는 옅게 채움, 오늘은 큰 점)
class _CurvePainter extends CustomPainter {
  _CurvePainter(this.scores, this.todayIndex);
  final List<int> scores;
  final int todayIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (scores.isEmpty) return;
    final lo = scores.reduce(math.min) - 6, hi = scores.reduce(math.max) + 4;
    final w = size.width / scores.length;
    const top = 22.0;
    final h = size.height - top - 6;
    final pts = [
      for (var i = 0; i < scores.length; i++)
        Offset(w * (i + 0.5), top + h * (1 - (scores[i] - lo) / math.max(1, hi - lo))),
    ];
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      final mx = (a.dx + b.dx) / 2;
      path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }
    final fill = Path.from(path)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.accent.withValues(alpha: 0.28), AppColors.accent.withValues(alpha: 0.02)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    for (var i = 0; i < pts.length; i++) {
      final today = i == todayIndex;
      canvas.drawCircle(pts[i], today ? 7 : 4, Paint()..color = Colors.white);
      canvas.drawCircle(
        pts[i],
        today ? 7 : 4,
        Paint()
          ..color = today ? AppColors.accentDeep : AppColors.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = today ? 3 : 2,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: '${scores[i]}',
          style: TextStyle(
            fontFamily: appFont,
            fontSize: today ? 14 : 11.5,
            fontWeight: today ? FontWeight.w800 : FontWeight.w600,
            color: today ? AppColors.accentDeep : AppColors.muted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pts[i] - Offset(tp.width / 2, tp.height + 9));
    }
  }

  @override
  bool shouldRepaint(covariant _CurvePainter old) => old.scores != scores || old.todayIndex != todayIndex;
}

/// 오늘 밀어 볼 것·쉬어 갈 것·피할 것
class _ActsCard extends StatelessWidget {
  const _ActsCard({required this.acts});
  final List<FortuneAct> acts;

  static const _icon = {'push': Icons.rocket_launch_outlined, 'rest': Icons.self_improvement, 'avoid': Icons.do_not_disturb_on_outlined};
  static const _color = {'push': AppColors.high, 'rest': AppColors.mid, 'avoid': AppColors.low};

  @override
  Widget build(BuildContext context) => Card(
        key: const Key('day_acts'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('오늘의 갓생 가이드', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
            for (final a in acts.where((a) => a.text != null)) ...[
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(_icon[a.kind] ?? Icons.circle_outlined, color: _color[a.kind], size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(a.label, style: TextStyle(fontWeight: FontWeight.w800, color: _color[a.kind])),
                    const SizedBox(height: 3),
                    Text(a.text!, style: const TextStyle(height: 1.45)),
                  ]),
                ),
              ]),
            ],
          ]),
        ),
      );
}

/// 오전·오후·밤 흐름
class _TimesCard extends StatelessWidget {
  const _TimesCard({required this.times});
  final List<FortuneTime> times;

  static const _icon = {'morning': Icons.wb_twilight, 'afternoon': Icons.wb_sunny_outlined, 'night': Icons.nightlight_outlined};

  @override
  Widget build(BuildContext context) => Card(
        key: const Key('day_times'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('시간대별 흐름', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
            for (final t in times) ...[
              const SizedBox(height: 12),
              Row(children: [
                Icon(_icon[t.slot] ?? Icons.schedule, size: 20, color: AppColors.accentDeep),
                const SizedBox(width: 8),
                Text(t.label, style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(width: 6),
                Text(t.hours, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                const Spacer(),
                Text('${t.score}', style: TextStyle(fontWeight: FontWeight.w800, color: gradeColor(t.grade))),
                const SizedBox(width: 6),
                GradeBadge(t.grade),
              ]),
              const SizedBox(height: 4),
              Text(t.text ?? fallbackLine(t.grade), style: const TextStyle(height: 1.45)),
            ],
          ]),
        ),
      );
}
