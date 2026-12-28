import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ganji.dart';
import '../../core/terms.dart';
import '../../core/theme.dart';
import '../../models/newyear.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/saju_widgets.dart';
import '../../widgets/term_widgets.dart';

/// 신년운세 깊게 보기: 목차 → 합·충 → 신살·운성·귀인 → 학업·계약 → 달별 점수 그래프 → 달별 풀이
class NewYearDeepSection extends ConsumerWidget {
  const NewYearDeepSection({super.key, required this.profileId, required this.year});
  final String profileId;
  final int year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = (profileId: profileId, year: year);
    return switch (ref.watch(newyearProvider(q))) {
      AsyncData(:final value) => NewYearDeepView(d: value),
      AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(newyearProvider(q))),
      _ => const Loading(),
    };
  }
}

class NewYearDeepView extends StatefulWidget {
  const NewYearDeepView({super.key, required this.d});
  final NewYearDeep d;

  @override
  State<NewYearDeepView> createState() => _NewYearDeepViewState();
}

class _NewYearDeepViewState extends State<NewYearDeepView> {
  static const _toc = ['분야별 총평', '내 사주와의 사이', '특별한 기운', '달별 점수', '달별 풀이'];
  final _keys = List.generate(_toc.length, (_) => GlobalKey());
  late int _month = _firstMonth();

  int _firstMonth() {
    final t = todayKst();
    return t.year == widget.d.year ? t.month : 1;
  }

  void _jump(int i) {
    final c = _keys[i].currentContext;
    if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 300), alignment: 0.05);
  }

  void _pickMonth(int m) {
    setState(() => _month = m);
    _jump(4);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final m = d.months.where((x) => x.month == _month).firstOrNull ?? d.months.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        if (d.best != null && d.caution != null) ...[
          _SummaryCard(d: d, onMonth: _pickMonth),
          const SizedBox(height: 12),
        ],
        _Toc(labels: _toc, onTap: _jump),
        SectionTitle('${d.year}년 분야별 총평', key: _keys[0]),
        for (final f in d.fields.isEmpty ? [d.study] : d.fields)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _FieldCard(s: f),
          ),
        SectionTitle('올해와 내 사주의 사이', key: _keys[1], trailing: const TermChip('합')),
        _RelationsCard(d: d),
        SectionTitle('올해의 특별한 기운', key: _keys[2], trailing: const TermChip('신살')),
        _SalCard(d: d),
        SectionTitle('달별 점수', key: _keys[3]),
        _MonthChart(months: d.months, selected: _month, onPick: _pickMonth),
        SectionTitle('달별 풀이', key: _keys[4]),
        _MonthPicker(months: d.months, selected: _month, onPick: (v) => setState(() => _month = v)),
        const SizedBox(height: 10),
        _MonthDetail(m: m),
        const SizedBox(height: 10),
        Text(d.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4)),
      ],
    );
  }
}

/// 한눈에: 가장 좋은 것·주의할 것·올해의 조언
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.d, required this.onMonth});
  final NewYearDeep d;
  final void Function(int) onMonth;

  @override
  Widget build(BuildContext context) {
    Widget block(Key key, IconData icon, Color color, String title, NyPick p, String monthWord) => Column(
          key: key,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Icon(icon, color: color, size: 20),
              Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: color)),
              Text('${p.label} ${p.score}점', style: const TextStyle(fontWeight: FontWeight.w700)),
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: Text('$monthWord ${p.month}월'),
                onPressed: () => onMonth(p.month),
              ),
            ]),
            const SizedBox(height: 4),
            _para(p.text),
          ],
        );
    return SoftCard(
      key: const Key('ny_summary'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${d.year}년 한눈에', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.ink)),
        const SizedBox(height: 12),
        block(const Key('ny_best'), Icons.auto_awesome, AppColors.high, '가장 좋은 것', d.best!, '빛나는 달'),
        const SizedBox(height: 14),
        block(const Key('ny_caution'), Icons.health_and_safety_outlined, AppColors.low, '주의할 것', d.caution!, '쉬어 갈 달'),
        const SizedBox(height: 14),
        Row(children: const [
          Icon(Icons.lightbulb_outline, color: AppColors.accentDeep, size: 20),
          SizedBox(width: 6),
          Text('올해의 조언', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.accentDeep)),
        ]),
        const SizedBox(height: 4),
        _para(d.advice),
      ]),
    );
  }
}

class _Toc extends StatelessWidget {
  const _Toc({required this.labels, required this.onTap});
  final List<String> labels;
  final void Function(int) onTap;

  @override
  Widget build(BuildContext context) => SoftCard(
    key: const Key('ny_toc'),
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '깊게 보기 목차',
          style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < labels.length; i++)
              ActionChip(key: Key('ny_toc_$i'), label: Text('${i + 1}. ${labels[i]}'), onPressed: () => onTap(i)),
          ],
        ),
      ],
    ),
  );
}

Widget _para(String? text, {String fallback = '풀이는 준비 중이에요.'}) =>
    TermText(text ?? fallback, style: TextStyle(height: 1.5, color: text == null ? AppColors.muted : AppColors.ink));

class _RelationsCard extends StatelessWidget {
  const _RelationsCard({required this.d});
  final NewYearDeep d;

  static Color _tone(String r) => switch (r) {
    '천간합' || '육합' => AppColors.high,
    '천간충' || '충' => AppColors.low,
    _ => AppColors.mid,
  };

  @override
  Widget build(BuildContext context) => SoftCard(
    key: const Key('ny_relations'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${d.year}년 ${d.ganzhi}(${ganzhiHanja(d.ganzhi)})이 내 여덟 글자와 만나는 방식이에요.',
          style: const TextStyle(fontSize: 13, color: AppColors.muted),
        ),
        const SizedBox(height: 10),
        if (d.relations.isEmpty) _para(d.relationsNoneText, fallback: '올해 기운과 크게 부딪히거나 묶이는 글자가 없어요.'),
        for (final (i, r) in d.relations.indexed) ...[
          if (i > 0) const Divider(height: 22, color: AppColors.line),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _tone(r.relation).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  easyWith(r.relation),
                  style: TextStyle(fontWeight: FontWeight.w800, color: _tone(r.relation), fontSize: 13),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${r.withKo.join(', ')} · ${r.chars.join(', ')}',
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _para(r.text),
        ],
      ],
    ),
  );
}

class _SalCard extends StatelessWidget {
  const _SalCard({required this.d});
  final NewYearDeep d;

  @override
  Widget build(BuildContext context) {
    Widget row(String tag, NyNote n) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$tag · ${n.name}',
            style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.accentDeep),
          ),
          const SizedBox(height: 4),
          _para(n.text),
        ],
      ),
    );
    return SoftCard(
      key: const Key('ny_sal'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row('12신살', d.sal12),
          row('12운성', d.stage12),
          if (d.guin.isEmpty)
            const Text(
              '귀인 · 올해는 따로 드는 귀인이 없어요. 스스로 쌓은 인연이 힘이 돼요.',
              style: TextStyle(color: AppColors.muted, height: 1.5),
            )
          else
            for (final g in d.guin) row('귀인', g),
        ],
      ),
    );
  }
}

/// 한 해 분야 하나: 점수·머리말·기본 풀이·합충 영향·이렇게 해 보세요.
/// 점수와 한 줄만 먼저 보이고, 누르면 긴 풀이가 펼쳐진다.
class _FieldCard extends StatefulWidget {
  const _FieldCard({required this.s});
  final NyScore s;

  @override
  State<_FieldCard> createState() => _FieldCardState();
}

class _FieldCardState extends State<_FieldCard> {
  late bool _open = widget.s.headText == null; // 한 줄 문장이 없으면 처음부터 펼침

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return SoftCard(
    key: Key('ny_field_${s.label}'),
    onTap: () => setState(() => _open = !_open),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${s.label}운'.replaceAll('운운', '운'),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.accentDeep),
              ),
            ),
            Text(
              '${s.score}점',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: gradeColor(s.grade)),
            ),
            const SizedBox(width: 6),
            GradeBadge(s.grade),
          ],
        ),
        if (s.headText != null) ...[
          const SizedBox(height: 6),
          Text(
            s.headText!,
            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
          ),
        ],
        if (_open) ...[
          const SizedBox(height: 10),
          _para(s.text, fallback: fallbackLine(s.grade)),
          if (s.relText != null) ...[const SizedBox(height: 10), _para(s.relText)],
          if (s.tipText != null) ...[const SizedBox(height: 12), _Tip(text: s.tipText!)],
        ],
        const SizedBox(height: 8),
        Row(children: [
          Text(_open ? '접기' : '자세히 보기',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.accentDeep)),
          Icon(_open ? Icons.expand_less : Icons.expand_more, size: 18, color: AppColors.accentDeep),
        ]),
      ],
    ),
    );
  }
}

/// 이렇게 해 보세요(연한 띠)
class _Tip extends StatelessWidget {
  const _Tip({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '이렇게 해 보세요',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.accentDeep),
        ),
        const SizedBox(height: 4),
        Text(text, style: const TextStyle(height: 1.5, color: AppColors.ink)),
      ],
    ),
  );
}

/// 1~12월 총점 꺾은선. 점을 누르면 그달 풀이로 이동
class _MonthChart extends StatelessWidget {
  const _MonthChart({required this.months, required this.selected, required this.onPick});
  final List<NyMonth> months;
  final int selected;
  final void Function(int) onPick;

  @override
  Widget build(BuildContext context) {
    final best = months.reduce((a, b) => b.total > a.total ? b : a);
    final worst = months.reduce((a, b) => b.total < a.total ? b : a);
    return SoftCard(
      key: const Key('ny_chart'),
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '가장 좋은 달 ${best.month}월(${best.total}점) · 조심할 달 ${worst.month}월(${worst.total}점)',
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth;
              final step = w / months.length;
              return GestureDetector(
                onTapUp: (e) => onPick(months[(e.localPosition.dx / step).floor().clamp(0, months.length - 1)].month),
                child: CustomPaint(
                  size: Size(w, 150),
                  painter: _ChartPainter(months, selected, best.month, worst.month),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.months, this.selected, this.best, this.worst);
  final List<NyMonth> months;
  final int selected, best, worst;

  @override
  void paint(Canvas canvas, Size size) {
    const top = 18.0, bottom = 22.0;
    final h = size.height - top - bottom;
    final totals = months.map((m) => m.total).toList();
    final lo = (totals.reduce((a, b) => a < b ? a : b) - 8).clamp(0, 100).toDouble();
    final hi = (totals.reduce((a, b) => a > b ? a : b) + 8).clamp(0, 100).toDouble();
    final step = size.width / months.length;
    Offset at(int i) => Offset(step * (i + 0.5), top + h * (1 - (totals[i] - lo) / (hi - lo == 0 ? 1 : hi - lo)));

    // 50점 기준선
    if (lo < 50 && hi > 50) {
      final y = top + h * (1 - (50 - lo) / (hi - lo));
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = AppColors.track
          ..strokeWidth = 1,
      );
    }
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < months.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.accent
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );

    for (var i = 0; i < months.length; i++) {
      final m = months[i];
      final p = at(i);
      // 양옆보다 낮은 점은 숫자를 아래에 써서 선과 겹치지 않게
      final low =
          (i == 0 || totals[i - 1] > totals[i]) && (i == months.length - 1 || totals[i + 1] > totals[i]) && i > 0;
      final color = m.month == best ? AppColors.high : (m.month == worst ? AppColors.low : AppColors.accent);
      if (m.month == selected) {
        canvas.drawRect(
          Rect.fromLTWH(step * i + 2, 0, step - 4, size.height),
          Paint()..color = AppColors.accentSoft.withValues(alpha: 0.7),
        );
      }
      canvas.drawCircle(p, m.month == selected ? 6 : 4.5, Paint()..color = Colors.white);
      canvas.drawCircle(
        p,
        m.month == selected ? 6 : 4.5,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
      _text(
        canvas,
        '${m.total}',
        Offset(p.dx, low ? p.dy + 9 : p.dy - 16),
        10,
        m.month == selected ? AppColors.ink : AppColors.muted,
        bold: m.month == selected || m.month == best || m.month == worst,
      );
      _text(
        canvas,
        '${m.month}',
        Offset(p.dx, size.height - 16),
        11,
        m.month == selected ? AppColors.accentDeep : AppColors.muted,
        bold: m.month == selected,
      );
    }
  }

  void _text(Canvas canvas, String s, Offset center, double size, Color color, {bool bold = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: appFont,
          fontSize: size,
          color: color,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, 0));
  }

  @override
  bool shouldRepaint(_ChartPainter old) => old.selected != selected || old.months != months;
}

class _MonthPicker extends StatelessWidget {
  const _MonthPicker({required this.months, required this.selected, required this.onPick});
  final List<NyMonth> months;
  final int selected;
  final void Function(int) onPick;

  @override
  Widget build(BuildContext context) {
    Widget cell(NyMonth m) {
      final on = m.month == selected;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Material(
            color: on ? AppColors.accent : AppColors.accentSoft,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              key: Key('ny_m_${m.month}'),
              borderRadius: BorderRadius.circular(10),
              onTap: () => onPick(m.month),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    Text(
                      '${m.month}월',
                      style: TextStyle(fontWeight: FontWeight.w700, color: on ? Colors.white : AppColors.ink),
                    ),
                    Text('${m.total}', style: TextStyle(fontSize: 11, color: on ? Colors.white : gradeColor(m.grade))),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (var r = 0; r < months.length; r += 6) Row(children: [for (final m in months.skip(r).take(6)) cell(m)]),
      ],
    );
  }
}

class _MonthDetail extends StatelessWidget {
  const _MonthDetail({required this.m});
  final NyMonth m;

  @override
  Widget build(BuildContext context) => SoftCard(
    key: Key('ny_detail_${m.month}'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${m.month}월 · ${m.ganzhi}(${ganzhiHanja(m.ganzhi)})',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '나에게 ${easyOf(m.tenGod)}의 달${m.relations.isEmpty ? '' : ' · 내 사주와 ${m.relations.map(easyOf).join(', ')}'}',
                    style: const TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            Column(
              children: [
                Text(
                  '${m.total}',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: gradeColor(m.grade)),
                ),
                GradeBadge(m.grade),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        _para(m.text, fallback: fallbackLine(m.grade)),
        if (m.relText != null) ...[const SizedBox(height: 8), _para(m.relText)],
        for (final f in m.fields) ...[
          const Divider(height: 26, color: AppColors.line),
          Row(
            children: [
              Expanded(
                child: Text('${f.label}운', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              ),
              Text(
                '${f.score}점',
                style: TextStyle(fontWeight: FontWeight.w800, color: gradeColor(f.grade)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _para(f.text, fallback: fallbackLine(f.grade)),
          if (f.tipText != null) ...[
            const SizedBox(height: 6),
            Text('· ${f.tipText}', style: const TextStyle(fontSize: 13, height: 1.5, color: AppColors.muted)),
          ],
        ],
        const Divider(height: 18, color: AppColors.line),
        Text(
          '이달의 신살 · ${m.sal12.name}',
          style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.accentDeep),
        ),
        const SizedBox(height: 4),
        _para(m.sal12.text),
        for (final g in m.guin) ...[
          const SizedBox(height: 10),
          Text(
            '이달의 귀인 · ${g.name}',
            style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.high),
          ),
          const SizedBox(height: 4),
          _para(g.text),
        ],
      ],
    ),
  );
}
