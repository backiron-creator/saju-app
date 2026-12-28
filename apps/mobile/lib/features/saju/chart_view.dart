// 만세력 깊게 보기: 원국 표(십성·지장간·12운성·신살 줄), 네 기둥 관계 선, 오행 오각형, 십성 열 가지 비율,
// 신강·신약 다섯 구간 게이지, 부족한 기운 채우기(오행 처방). 계산은 서버(chart), 앱은 그리기만.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/ganji.dart';
import '../../core/terms.dart';
import '../../core/theme.dart';
import '../../models/chart.dart';
import '../../widgets/common.dart';
import '../../widgets/saju_widgets.dart';
import '../../widgets/term_widgets.dart';

const _elKeyOf = {
  '목': 'wood',
  '화': 'fire',
  '토': 'earth',
  '금': 'metal',
  '수': 'water',
};
Color _elColor(String ko) {
  final st = elementStyle(_elKeyOf[ko] ?? 'earth');
  return ko == '금' ? const Color(0xFFB9B2CF) : st.background;
}

const _good = Color(0xFF2F9E6B);
const _warn = Color(0xFFE0774F);

TextStyle get _small =>
    const TextStyle(fontSize: 11.5, color: AppColors.muted, height: 1.3);

/// 원국 표: 시·일·월·연 네 기둥 × 여러 줄
class ChartTableCard extends StatelessWidget {
  const ChartTableCard({super.key, required this.c});
  final SajuChart c;

  @override
  Widget build(BuildContext context) {
    final cols = c.columns;
    Widget cell(Widget w, {Color? bg}) => Container(
      color: bg,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
      alignment: Alignment.center,
      child: w,
    );
    Widget txt(
      String t, {
      bool bold = false,
      double size = 12.5,
      Color? color,
    }) => Text(
      t,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: size,
        fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
        color: color,
        height: 1.3,
      ),
    );
    TableRow row(
      String label,
      Widget Function(ChartColumn) f, {
      required String term,
      bool shade = false,
    }) => TableRow(
      decoration: BoxDecoration(color: shade ? AppColors.paper : null),
      children: [
        InkWell(
          onTap: () => showTerm(context, term),
          child: cell(txt(label, size: 11.5, color: AppColors.accentDeep)),
        ),
        for (final col in cols)
          cell(col.empty ? txt('-', color: AppColors.muted) : f(col)),
      ],
    );
    return SoftCard(
      key: const Key('chart_table'),
      child: Table(
        columnWidths: const {0: FixedColumnWidth(62)},
        border: const TableBorder(
          horizontalInside: BorderSide(color: AppColors.line),
        ),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            children: [
              cell(const SizedBox()),
              for (final col in cols)
                cell(
                  txt(
                    col.label,
                    bold: true,
                    color: col.pillar == 'day' ? AppColors.accentDeep : null,
                  ),
                ),
            ],
          ),
          row(
            '천간 십성',
            term: '십성',
            (x) => txt(
              x.stemTenGod,
              bold: x.pillar == 'day',
              color: x.pillar == 'day' ? AppColors.accentDeep : null,
            ),
          ),
          row('천간', term: '천간', (x) => GanjiCell(char: x.stem, isStem: true, size: 46)),
          row('지지', term: '지지', (x) => GanjiCell(char: x.branch, isStem: false, size: 46)),
          row('지지 십성', term: '십성', (x) => txt(x.branchTenGod)),
          row(
            '지장간',
            term: '지장간',
            (x) => txt(x.hidden.map((h) => h['stem']).join(' '), size: 12),
            shade: true,
          ),
          row(
            '12운성',
            term: '12운성',
            (x) => Tooltip(
              message: x.stage12Desc,
              child: txt(x.stage12, bold: true),
            ),
          ),
          row('12신살', term: '12신살', (x) => txt(x.sal12, size: 12), shade: true),
          row(
            '신살',
            term: '신살',
            (x) => txt(
              x.shinsal.isEmpty ? '-' : x.shinsal.join('\n'),
              size: 11.5,
              color: x.shinsal.isEmpty ? AppColors.muted : AppColors.accentDeep,
            ),
          ),
        ],
      ),
    );
  }
}

/// 12운성 뜻(표 아래 접어서)
class Stage12Notes extends StatelessWidget {
  const Stage12Notes({super.key, required this.c});
  final SajuChart c;
  @override
  Widget build(BuildContext context) {
    final seen = <String>{};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final col in c.columns)
          if (!col.empty && seen.add(col.stage12))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '· ${col.stage12}: ${col.stage12Desc}',
                style: _small,
              ),
            ),
      ],
    );
  }
}

/// 네 기둥 사이 합·충 등을 선으로 잇는 그림 + 설명
class ChartLinksCard extends StatelessWidget {
  const ChartLinksCard({super.key, required this.c});
  final SajuChart c;

  @override
  Widget build(BuildContext context) {
    final stems = c.links.where((l) => l.part == 'stem').toList();
    final branches = c.links.where((l) => l.part == 'branch').toList();
    final h =
        34.0 +
        18.0 * stems.length +
        98 +
        (branches.isEmpty ? 0 : 14.0 + 18.0 * branches.length) +
        6;
    return SoftCard(
      key: const Key('chart_links'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: h,
            child: CustomPaint(
              painter: _LinksPainter(c.columns, stems, branches),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              _legend(_good, '서로 어울리는 사이'),
              _legend(_warn, '부딪히거나 서운한 사이'),
            ],
          ),
          const SizedBox(height: 12),
          if (c.links.isEmpty)
            const Text(
              '네 기둥 사이에 두드러진 합이나 충이 없어 기운이 조용히 흐르는 편이에요.',
              style: TextStyle(fontSize: 14, height: 1.6),
            )
          else
            for (final l in c.links)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: (l.good ? _good : _warn).withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            l.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: l.good ? _good : _warn,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Text(l.pillarsKo.join(' · '), style: _small),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l.desc,
                      style: const TextStyle(fontSize: 13.5, height: 1.55),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _legend(Color c, String t) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 14, height: 3, color: c),
      const SizedBox(width: 4),
      Text(t, style: _small),
    ],
  );
}

class _LinksPainter extends CustomPainter {
  _LinksPainter(this.cols, this.stems, this.branches);
  final List<ChartColumn> cols;
  final List<ChartLink> stems, branches;

  @override
  void paint(Canvas canvas, Size size) {
    final n = cols.length;
    final w = size.width / n;
    double x(String pillar) =>
        w * (cols.indexWhere((c) => c.pillar == pillar) + 0.5);
    final top = 18.0 * stems.length + 34;
    const box = 40.0;
    final stemY = top;
    final branchY = top + box + 18;
    // 글자 칸
    for (var i = 0; i < n; i++) {
      final col = cols[i];
      final cx = w * (i + 0.5);
      _label(canvas, col.label, Offset(cx, 8), 11, AppColors.muted);
      if (col.empty) continue;
      _charBox(
        canvas,
        Offset(cx, stemY + box / 2),
        col.stem,
        stemElement(col.stem),
        stemHanja[col.stem] ?? col.stem,
      );
      _charBox(
        canvas,
        Offset(cx, branchY + box / 2),
        col.branch,
        branchElement(col.branch),
        branchHanja[col.branch] ?? col.branch,
      );
    }
    // 천간 관계: 위로 둥근 선
    for (var i = 0; i < stems.length; i++) {
      final l = stems[i];
      final y0 = stemY - 2;
      final lift = 14.0 + 18.0 * i;
      _arc(
        canvas,
        x(l.pillars.first),
        x(l.pillars.last),
        y0,
        -lift,
        l,
        Offset.zero,
      );
    }
    // 지지 관계: 아래로 둥근 선(셋이면 가운데 글자도 거침)
    for (var i = 0; i < branches.length; i++) {
      final l = branches[i];
      final y0 = branchY + box + 2;
      final drop = 14.0 + 18.0 * i;
      final xs = l.pillars.map(x).toList()..sort();
      _arc(canvas, xs.first, xs.last, y0, drop, l, Offset.zero);
      if (xs.length == 3) {
        final p = Paint()..color = (l.good ? _good : _warn);
        canvas.drawCircle(Offset(xs[1], y0 + drop), 3.5, p);
        canvas.drawLine(
          Offset(xs[1], y0),
          Offset(xs[1], y0 + drop),
          p..strokeWidth = 1.5,
        );
      }
    }
  }

  void _arc(
    Canvas canvas,
    double x1,
    double x2,
    double y0,
    double d,
    ChartLink l,
    Offset _,
  ) {
    final color = l.good ? _good : _warn;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()
      ..moveTo(x1, y0)
      ..lineTo(x1, y0 + d)
      ..lineTo(x2, y0 + d)
      ..lineTo(x2, y0);
    canvas.drawPath(path, paint);
    final tp = TextPainter(
      text: TextSpan(
        text: l.name,
        style: TextStyle(
          fontFamily: appFont,
          fontSize: 10.5,
          color: color,
          fontWeight: FontWeight.w700,
          backgroundColor: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset((x1 + x2) / 2 - tp.width / 2, y0 + d - tp.height / 2),
    );
  }

  void _charBox(Canvas canvas, Offset c, String ko, String el, String hanja) {
    final st = elementStyle(el);
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c, width: 40, height: 40),
      const Radius.circular(10),
    );
    canvas.drawRRect(r, Paint()..color = st.background);
    canvas.drawRRect(
      r,
      Paint()
        ..color = st.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    _label(canvas, hanja, c.translate(0, -6), 16, st.foreground, bold: true);
    _label(canvas, ko, c.translate(0, 11), 9.5, st.foreground);
  }

  void _label(
    Canvas canvas,
    String t,
    Offset center,
    double size,
    Color color, {
    bool bold = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: TextStyle(
          fontFamily: appFont,
          fontSize: size,
          color: color,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _LinksPainter old) =>
      old.cols != cols || old.stems != stems || old.branches != branches;
}

/// 오행 오각형: 상생은 바깥 화살표, 상극은 안쪽 별 모양 점선
class ChartElementsCard extends StatelessWidget {
  const ChartElementsCard({super.key, required this.c});
  final SajuChart c;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      key: const Key('chart_elements'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1.15,
            child: CustomPaint(painter: _PentagonPainter(c.elements)),
          ),
          const SizedBox(height: 6),
          Text('→ ${c.generate}', style: _small),
          Text('┈ ${c.control}', style: _small),
          const SizedBox(height: 14),
          for (final e in c.elements)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _elColor(e.ko),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      e.hanja,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: e.ko == '토' || e.ko == '금'
                            ? AppColors.ink
                            : Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${e.ko} ${e.count}개 · ${e.percent}%',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            _StateBadge(e.state),
                            Text(
                              e.isMe ? '나와 같은 기운' : easyOf(e.group),
                              style: _small,
                            ),
                          ],
                        ),
                        Text(
                          e.stateDesc,
                          style: const TextStyle(fontSize: 13, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _StateBadge extends StatelessWidget {
  const _StateBadge(this.state);
  final String state;
  @override
  Widget build(BuildContext context) {
    final color = switch (state) {
      '부족' => AppColors.low,
      '많음' => const Color(0xFFE09A2F),
      '알맞음' => AppColors.high,
      _ => AppColors.mid,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        state,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _PentagonPainter extends CustomPainter {
  _PentagonPainter(this.items);
  final List<ChartElement> items; // 목 화 토 금 수

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 + 4);
    final rad = math.min(size.width, size.height) * 0.36;
    Offset at(int i) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      return center + Offset(math.cos(a), math.sin(a)) * rad;
    }

    final nodeR = [for (final e in items) 20.0 + e.percent * 0.42];
    // 상극: 별 모양 점선(i → i+2)
    final ctrl = Paint()
      ..color = const Color(0xFFCFC8E6)
      ..strokeWidth = 1.4;
    for (var i = 0; i < 5; i++) {
      _dashed(canvas, at(i), at((i + 2) % 5), ctrl);
    }
    // 상생: 바깥 화살표(i → i+1)
    final gen = Paint()
      ..color = AppColors.accent.withValues(alpha: 0.55)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 5; i++) {
      final a = at(i), b = at((i + 1) % 5);
      final dir = (b - a) / (b - a).distance;
      final s = a + dir * (nodeR[i] + 4),
          e = b - dir * (nodeR[(i + 1) % 5] + 6);
      canvas.drawLine(s, e, gen);
      final left = Offset(-dir.dy, dir.dx);
      final head = Path()
        ..moveTo(e.dx, e.dy)
        ..lineTo((e - dir * 9 + left * 5).dx, (e - dir * 9 + left * 5).dy)
        ..lineTo((e - dir * 9 - left * 5).dx, (e - dir * 9 - left * 5).dy)
        ..close();
      canvas.drawPath(head, Paint()..color = gen.color);
    }
    for (var i = 0; i < items.length; i++) {
      final e = items[i];
      final p = at(i);
      final fill = Paint()
        ..color = _elColor(e.ko).withValues(alpha: e.count == 0 ? 0.25 : 1);
      canvas.drawCircle(p, nodeR[i], fill);
      if (e.isMe) {
        canvas.drawCircle(
          p,
          nodeR[i] + 4,
          Paint()
            ..color = AppColors.accentDeep
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      final dark = e.ko == '토' || e.ko == '금' || e.count == 0;
      _text(
        canvas,
        '${e.hanja} ${e.ko}',
        p.translate(0, -8),
        13,
        dark ? AppColors.ink : Colors.white,
        bold: true,
      );
      _text(
        canvas,
        '${e.percent}%',
        p.translate(0, 9),
        12,
        dark ? AppColors.ink : Colors.white,
      );
    }
  }

  void _dashed(Canvas canvas, Offset a, Offset b, Paint p) {
    final d = (b - a).distance;
    final dir = (b - a) / d;
    for (double t = 0; t < d; t += 9) {
      canvas.drawLine(a + dir * t, a + dir * math.min(t + 5, d), p);
    }
  }

  void _text(
    Canvas canvas,
    String t,
    Offset c,
    double size,
    Color color, {
    bool bold = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: TextStyle(
          fontFamily: appFont,
          fontSize: size,
          color: color,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _PentagonPainter old) => old.items != items;
}

/// 십성 열 가지 비율
class ChartTenGodBars extends StatelessWidget {
  const ChartTenGodBars({super.key, required this.c});
  final SajuChart c;
  @override
  Widget build(BuildContext context) {
    final mx = c.tenGods.fold<int>(1, (m, t) => math.max(m, t.percent));
    return Column(
      key: const Key('chart_ten_gods'),
      children: [
        for (final t in c.tenGods)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                InkWell(
                  onTap: () => showTerm(context, t.name),
                  child: SizedBox(
                    width: 150,
                    child: Text.rich(
                      TextSpan(
                        text: easyOf(t.name),
                        children: [TextSpan(text: ' ${t.name}', style: _small)],
                      ),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: t.percent / mx,
                      minHeight: 10,
                      color: t.count == 0 ? AppColors.track : AppColors.accent,
                      backgroundColor: AppColors.track,
                    ),
                  ),
                ),
                SizedBox(
                  width: 64,
                  child: Text(
                    t.count == 0 ? '없음' : '${t.count}개 ${t.percent}%',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 신강·신약 다섯 구간 게이지
class StrengthGauge extends StatelessWidget {
  const StrengthGauge({super.key, required this.c});
  final SajuChart c;
  @override
  Widget build(BuildContext context) {
    final p = c.strengthPercent.clamp(0, 100).toDouble();
    const colors = [
      Color(0xFFBFD7F5),
      Color(0xFFD7E6F9),
      Color(0xFFE6E1F7),
      Color(0xFFF9E0D2),
      Color(0xFFF5C8B2),
    ];
    return Column(
      key: const Key('strength_gauge'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            return SizedBox(
              height: 58,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: 18,
                    left: 0,
                    right: 0,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Row(
                        children: [
                          for (var i = 0; i < c.bands.length; i++)
                            Expanded(
                              flex: ((c.bands[i].to - c.bands[i].from) * 10)
                                  .round(),
                              child: Container(
                                height: 16,
                                color: c.bands[i].label == c.strengthLabel
                                    ? AppColors.accent
                                    : colors[i % colors.length],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: (w * p / 100 - 22).clamp(0, w - 44),
                    top: 0,
                    child: SizedBox(
                      width: 44,
                      child: Column(
                        children: [
                          Text(
                            '${p.round()}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppColors.accentDeep,
                            ),
                          ),
                          const Icon(
                            Icons.arrow_drop_down,
                            size: 18,
                            color: AppColors.accentDeep,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 38,
                    left: 0,
                    right: 0,
                    child: Row(
                      children: [
                        for (final b in c.bands)
                          Expanded(
                            flex: ((b.to - b.from) * 10).round(),
                            child: Text(
                              const {'극신약': '많이 여림', '신약': '여림', '중화': '균형', '신강': '셈', '극신강': '아주 셈'}[b.label] ??
                                  b.label,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: b.label == c.strengthLabel
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: b.label == c.strengthLabel
                                    ? AppColors.accentDeep
                                    : AppColors.muted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Text(
          c.strengthDesc,
          style: const TextStyle(fontSize: 13.5, height: 1.55),
        ),
      ],
    );
  }
}

/// 부족한 기운 채우기(오행 처방)
class PrescriptionCard extends StatelessWidget {
  const PrescriptionCard({super.key, required this.c});
  final SajuChart c;
  @override
  Widget build(BuildContext context) {
    const rows = [
      ('color', '색', Icons.palette_outlined),
      ('food', '음식', Icons.restaurant_outlined),
      ('place', '장소', Icons.park_outlined),
      ('habit', '습관', Icons.self_improvement),
      ('direction', '방향', Icons.explore_outlined),
      ('number', '숫자', Icons.tag),
    ];
    return SoftCard(
      key: const Key('chart_rx'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, rx) in c.prescription.indexed) ...[
            if (i > 0) const Divider(height: 28),
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _elColor(rx.element),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    rx.hanja,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: rx.element == '토' || rx.element == '금'
                          ? AppColors.ink
                          : Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${rx.element} 기운 채우기',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(rx.why, style: _small),
            const SizedBox(height: 8),
            for (final (k, label, icon) in rows)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: 17, color: AppColors.accent),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 34,
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        rx[k],
                        style: const TextStyle(fontSize: 13.5, height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
