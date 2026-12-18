import 'package:material_ui/material_ui.dart';

import '../../core/ganji.dart';
import '../../core/theme.dart';
import 'chart_view.dart';
import '../../models/reading.dart';
import '../../widgets/common.dart';

/// 문장이 아직 검수·게시 전일 때
const _pending = '이 풀이 문장은 검수 중이에요. 곧 보여 드릴게요.';

const _elKey = {'목': 'wood', '화': 'fire', '토': 'earth', '금': 'metal', '수': 'water'};

class _Para extends StatelessWidget {
  const _Para(this.text, {this.muted = false});
  final String? text;
  final bool muted;
  @override
  Widget build(BuildContext context) => Text(
    text ?? _pending,
    style: TextStyle(height: 1.6, fontSize: 14.5, color: muted || text == null ? AppColors.muted : AppColors.ink),
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.label, {this.color = AppColors.accent, this.filled = false});
  final String label;
  final Color color;
  final bool filled;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: filled ? color : color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: filled ? Colors.white : color),
    ),
  );
}

class _ElementDot extends StatelessWidget {
  const _ElementDot(this.ko, {this.size = 34});
  final String ko;
  final double size;
  @override
  Widget build(BuildContext context) {
    final e = _elKey[ko] ?? 'earth';
    final s = elementStyle(e);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: s.background,
        shape: BoxShape.circle,
        border: Border.all(color: s.border),
      ),
      child: Text(
        elementHanja[e]!,
        style: TextStyle(color: s.foreground, fontWeight: FontWeight.w800, fontSize: size * 0.45),
      ),
    );
  }
}

/// 제목 + 뱃지 + 문장 한 덩어리
class _NoteBlock extends StatelessWidget {
  const _NoteBlock({required this.badge, required this.title, this.sub, this.text, this.badgeColor});
  final String badge, title;
  final String? sub, text;
  final Color? badgeColor;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _Badge(badge, color: badgeColor ?? AppColors.accent),
            if (title.isNotEmpty) Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            if (sub != null) Text(sub!, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
        ),
        const SizedBox(height: 6),
        _Para(text),
      ],
    ),
  );
}

/// 사주 탭 아래에 붙는 자세한 풀이 묶음
class ReadingSections extends StatelessWidget {
  const ReadingSections({super.key, required this.r});
  final SajuReading r;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('reading_sections'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 오행 풀이(막대 바로 아래에 붙음)
        const SizedBox(height: 12),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final e in r.strongElements)
                _NoteBlock(badge: '강한 기운', title: '${e.title}(${elementHanja[_elKey[e.title]]})', text: e.text),
              for (final e in r.lackElements)
                _NoteBlock(
                  badge: '부족한 기운',
                  title: '${e.title}(${elementHanja[_elKey[e.title]]})',
                  text: e.text,
                  badgeColor: AppColors.low,
                ),
              if (r.lackElements.isEmpty) _NoteBlock(badge: '균형', title: '다섯 기운이 모두 있어요', text: r.balancedText),
            ],
          ),
        ),

        if (r.chart != null) ...[
          const SectionTitle('오행의 흐름'),
          ChartElementsCard(c: r.chart!),
        ],

        const SectionTitle('기본 풀이'),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: '나를 나타내는 글자(일간)는 '),
                    TextSpan(
                      text: '${r.dayMaster}(${stemHanja[r.dayMaster]}) · ${r.yinYang}의 ${r.dayMasterElement}',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.accentDeep),
                    ),
                    const TextSpan(text: ' 기운이에요.'),
                  ],
                ),
                style: const TextStyle(height: 1.6, fontSize: 14.5),
              ),
              const SizedBox(height: 8),
              _Para(r.dayMasterText),
              const SizedBox(height: 14),
              Text(
                '일주 ${r.dayPillar}(${ganzhiHanja(r.dayPillar)})',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              const SizedBox(height: 6),
              _Para(r.dayBranchText),
            ],
          ),
        ),

        if (r.chart != null) ...[
          const SectionTitle('만세력 자세히'),
          const Text(
            '네 기둥마다 십성(나와의 관계), 지장간(지지 속 천간), 12운성(일간이 그 자리에서 갖는 힘), 신살을 한 표에 모았어요.',
            style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.5),
          ),
          const SizedBox(height: 10),
          ChartTableCard(c: r.chart!),
          Padding(padding: const EdgeInsets.only(top: 6, left: 4), child: Stage12Notes(c: r.chart!)),
          const SectionTitle('사주 속 관계'),
          const Text(
            '네 기둥의 글자끼리 손잡거나(합) 부딪히는(충·형·파·해) 사이를 선으로 이었어요. 위는 천간, 아래는 지지끼리예요.',
            style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.5),
          ),
          const SizedBox(height: 10),
          ChartLinksCard(c: r.chart!),
        ],
        if (r.positions.isNotEmpty) ...[
          const SectionTitle('여덟 글자 자리별 풀이'),
          const Text(
            '일간(나)을 뺀 일곱 글자가 내 삶의 어느 자리에서 어떤 기운으로 작용하는지 풀었어요. 지지는 그 속 정기의 십성으로 봐요.',
            style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.5),
          ),
          const SizedBox(height: 10),
          SoftCard(
            key: const Key('reading_positions'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final p in r.positions) _PositionBlock(p: p)],
            ),
          ),
        ],
        const SectionTitle('타고난 힘의 균형과 용신'),
        _StrengthCard(r: r),
        const SizedBox(height: 12),
        _YongCard(r: r),
        if (r.chart != null && r.chart!.prescription.isNotEmpty) ...[
          const SectionTitle('부족한 기운 채우기'),
          PrescriptionCard(c: r.chart!),
        ],
        const SizedBox(height: 12),
        SoftCard(
          key: const Key('reading_gyeok'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const _Badge('격국'),
                  Text(r.gyeokName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                ],
              ),
              const SizedBox(height: 4),
              Text(r.gyeokBasis, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              const SizedBox(height: 8),
              _Para(r.gyeokText),
            ],
          ),
        ),

        const SectionTitle('십성 분석'),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _GroupBars(counts: r.groupCounts),
              if (r.chart != null) ...[
                const SizedBox(height: 16),
                const Text('십성 열 가지 비율', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                ChartTenGodBars(c: r.chart!),
              ],
              const SizedBox(height: 16),
              for (final g in r.strongGroups) _NoteBlock(badge: '발달', title: g.title, sub: g.sub, text: g.text),
              for (final g in r.lackGroups)
                _NoteBlock(badge: '부족', title: g.title, sub: g.sub, text: g.text, badgeColor: AppColors.low),
            ],
          ),
        ),

        const SectionTitle('신살'),
        SoftCard(
          key: const Key('reading_shinsal'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (r.shinsal.isEmpty)
                const _Para('대표 신살에 해당하는 글자가 없어요. 신살의 영향이 적은 담백한 사주예요.')
              else
                for (final s in r.shinsal) _NoteBlock(badge: s.title, title: '', sub: s.sub, text: s.text),
              Text('공망: ${r.gongmang.join('·')} (일주 기준)', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ],
          ),
        ),

        const SectionTitle('인생 흐름'),
        const Text(
          '연주는 뿌리(초년), 월주는 싹(청년), 일주는 꽃(중년), 시주는 열매(말년)로 보아 큰 흐름을 읽어요.',
          style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.5),
        ),
        const SizedBox(height: 10),
        for (final s in r.stages) ...[_StageCard(s: s), const SizedBox(height: 10)],
        if (r.fun != null) ...[const SectionTitle('재미로 보는 내 사주'), FunCards(f: r.fun!)],
        const SizedBox(height: 6),
        Text(r.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.5)),
      ],
    );
  }
}

class _PositionBlock extends StatelessWidget {
  const _PositionBlock({required this.p});
  final ReadingPosition p;
  @override
  Widget build(BuildContext context) {
    final c = p.char;
    final hanja = c == null
        ? ''
        : (stemHanja[c] != null && p.label.endsWith('간') ? stemHanja[c] : branchHanja[c]) ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Badge(p.label),
              if (c != null)
                Text('$c($hanja) · ${p.tenGod}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              Text(p.meaning, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ],
          ),
          const SizedBox(height: 6),
          if (c == null) const _Para('태어난 시간을 입력하면 이 자리도 볼 수 있어요.', muted: true) else _Para(p.text),
        ],
      ),
    );
  }
}

class _StrengthCard extends StatelessWidget {
  const _StrengthCard({required this.r});
  final SajuReading r;
  @override
  Widget build(BuildContext context) {
    final p = r.strengthPercent.clamp(0, 100);
    return SoftCard(
      key: const Key('reading_strength'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _Badge(r.strengthLabel, filled: true),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '나를 돕는 힘 $p% · 밖으로 쓰는 힘 ${100 - p}%',
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (r.chart != null)
            StrengthGauge(c: r.chart!)
          else ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: p / 100,
              minHeight: 12,
              color: AppColors.accent,
              backgroundColor: AppColors.peach,
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('← 신약', style: TextStyle(fontSize: 11, color: AppColors.muted)),
                Text('신강 →', style: TextStyle(fontSize: 11, color: AppColors.muted)),
              ],
            ),
          ),
          ],
          const SizedBox(height: 10),
          _Para(r.strengthText),
        ],
      ),
    );
  }
}

class _YongCard extends StatelessWidget {
  const _YongCard({required this.r});
  final SajuReading r;
  @override
  Widget build(BuildContext context) {
    final g = r.gaeun;
    return SoftCard(
      key: const Key('reading_yong'),
      gradient: AppColors.heroGradient,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _ElementDot(r.yongElement, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '용신 · ${r.yongElement}(${r.yongHanja})',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                    Text(
                      '나에게 필요한 기운 · 일간 기준 ${r.yongGroup}',
                      style: const TextStyle(fontSize: 12, color: AppColors.navyLight),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(r.yongWhy, style: const TextStyle(height: 1.55, fontSize: 14)),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final x in r.gods)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: x.role == 'yong' ? 1 : 0.7),
                      borderRadius: BorderRadius.circular(12),
                      border: x.role == 'yong' ? Border.all(color: AppColors.accent, width: 1.5) : null,
                    ),
                    child: Column(
                      children: [
                        Text(x.label, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                        const SizedBox(height: 4),
                        _ElementDot(x.elementKo, size: 26),
                        const SizedBox(height: 2),
                        Text(x.elementKo, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _Para(r.yongText),
          const SizedBox(height: 10),
          Text(
            '가까이하면 좋은 것 · 방향 ${g['direction']} · 색 ${g['color']} · 숫자 ${g['number']}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.navyLight),
          ),
          if (r.johuText != null) ...[
            const SizedBox(height: 10),
            Text(
              '계절 참고(조후) · ${r.johuText} '
              '${r.johuAgrees ? '용신과 방향이 같아 더 뚜렷해요.' : '용신과 함께 ${r.johuElement} 기운도 챙겨 보세요.'}',
              style: const TextStyle(fontSize: 12.5, height: 1.5, color: AppColors.ink),
            ),
          ],
          const SizedBox(height: 8),
          const Text(
            '용신·희신 기운이 드는 대운과 해는 순조롭고, 기신·구신 기운이 드는 때는 조금 조심하면 좋다고 봐요.',
            style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _GroupBars extends StatelessWidget {
  const _GroupBars({required this.counts});
  final Map<String, int> counts;
  static const _desc = {'비겁': '나·동료', '식상': '표현·재능', '재성': '재물·현실', '관성': '명예·책임', '인성': '배움·생각'};
  @override
  Widget build(BuildContext context) {
    final max = counts.values.fold<int>(1, (a, b) => b > a ? b : a);
    return Column(
      children: [
        for (final e in _desc.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 104,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: e.key,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(
                          text: ' ${e.value}',
                          style: const TextStyle(fontSize: 11, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Stack(
                      children: [
                        Container(height: 12, color: AppColors.track),
                        FractionallySizedBox(
                          widthFactor: (counts[e.key] ?? 0) / max,
                          child: Container(height: 12, color: AppColors.lavender),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(width: 34, child: Text('${counts[e.key] ?? 0}개', textAlign: TextAlign.right)),
              ],
            ),
          ),
      ],
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({required this.s});
  final ReadingStage s;
  @override
  Widget build(BuildContext context) => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(s.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${s.span} · ${s.pillar}',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (s.ganzhi != null) Text('${s.ganzhi}(${ganzhiHanja(s.ganzhi!)})', style: const TextStyle(fontSize: 12)),
          ],
        ),
        const SizedBox(height: 6),
        if (s.ganzhi == null)
          const _Para('태어난 시간을 입력하면 말년운을 볼 수 있어요.', muted: true)
        else
          _Para(s.text == null ? null : [s.text, s.extra].whereType<String>().join(' ')),
      ],
    ),
  );
}

/// 대운·세운 한 칸의 자세한 풀이. 세운은 달별 풀이를 펼쳐 볼 수 있다.
class FlowDetail extends StatefulWidget {
  const FlowDetail({super.key, required this.f, required this.isYear});
  final ReadingFlow f;
  final bool isYear;

  @override
  State<FlowDetail> createState() => _FlowDetailState();
}

class _FlowDetailState extends State<FlowDetail> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final f = widget.f;
    final isYear = widget.isYear;
    final span = isYear ? '${f.year}년' : '${f.age}세 ~ ${(f.age ?? 0) + 9}세';
    return SoftCard(
      key: Key(isYear ? 'year_detail_${f.year}' : 'daeun_detail'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '$span · ${f.ganzhi}(${ganzhiHanja(f.ganzhi)})',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
              if (f.current) _Badge(isYear ? '올해' : '지금 지나는 중', filled: true),
              if (f.luck != null) LuckTag(f.luck!),
            ],
          ),
          if (f.easyText != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(
                      text: '쉽게 말하면  ',
                      style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.accentDeep),
                    ),
                    TextSpan(text: f.easyText),
                  ],
                ),
                style: const TextStyle(height: 1.55, fontSize: 14),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(spacing: 6, children: [_Badge('천간 ${f.stemTenGod}'), _Badge('지지 ${f.branchTenGod}')]),
          const SizedBox(height: 8),
          _Para(f.text),
          if (f.baseDesc != null) ...[
            const SizedBox(height: 6),
            Text(
              '이 ${isYear ? '해' : '10년'}의 바탕에는 ${f.baseDesc}의 기운이 깔려 있어요.',
              style: const TextStyle(height: 1.55, fontSize: 13.5, color: AppColors.navyLight),
            ),
          ],
          for (final c in f.chips) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ToneBadge(c),
                const SizedBox(width: 8),
                Expanded(child: _Para(c.text)),
              ],
            ),
          ],
          if (f.months.isNotEmpty) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              key: Key('months_${f.year}'),
              onPressed: () => setState(() => _open = !_open),
              icon: Icon(_open ? Icons.expand_less : Icons.expand_more),
              label: Text(_open ? '달별 풀이 접기' : '${f.year}년 달별 풀이 보기 (12달)'),
            ),
            if (_open) ...[
              const Text(
                '절기 기준 달이라 각 달은 그달 초순(입춘·경칩 같은 절기)부터 시작해요.',
                style: TextStyle(fontSize: 12, color: AppColors.muted, height: 1.5),
              ),
              const SizedBox(height: 8),
              for (final m in f.months) _MonthRow(m: m, year: f.year ?? 0),
            ],
          ],
        ],
      ),
    );
  }
}

class _ToneBadge extends StatelessWidget {
  const _ToneBadge(this.c);
  final ReadingChip c;
  @override
  Widget build(BuildContext context) => _Badge(
    c.tag,
    color: c.tone == 'good'
        ? AppColors.high
        : c.tone == 'warn'
        ? AppColors.low
        : AppColors.mid,
  );
}

class _MonthRow extends StatelessWidget {
  const _MonthRow({required this.m, required this.year});
  final ReadingFlow m;
  final int year;
  @override
  Widget build(BuildContext context) {
    final extra = [
      if (m.baseDesc != null) '바탕에는 ${m.baseDesc}의 기운이 함께해요.',
      if (m.chips.isNotEmpty && m.chips.first.text != null) m.chips.first.text!,
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${m.nextYear ? '${year + 1}년 ' : ''}${m.month}월',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              Text(
                '${m.ganzhi}(${ganzhiHanja(m.ganzhi)}) · ${m.stemTenGod}',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              if (m.luck != null) LuckTag(m.luck!),
              for (final c in m.chips.take(2)) _ToneBadge(c),
            ],
          ),
          const SizedBox(height: 6),
          _Para(m.text == null ? null : [m.text!, ...extra].join(' ')),
        ],
      ),
    );
  }
}

/// 대운 10개를 쉬운 말로 한눈에
class DaeunEasyList extends StatelessWidget {
  const DaeunEasyList({super.key, required this.items, required this.onTap});
  final List<ReadingFlow> items;
  final void Function(int index) onTap;
  @override
  Widget build(BuildContext context) => SoftCard(
    key: const Key('daeun_easy'),
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
    child: Column(
      children: [
        for (final (i, f) in items.indexed)
          InkWell(
            onTap: () => onTap(i),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: f.current ? AppColors.accentSoft : null,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 74,
                    child: Text(
                      '${f.age}~${(f.age ?? 0) + 9}세',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.accentDeep),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      [f.easyText ?? _pending, if (f.current) '(지금 시기)'].join(' '),
                      style: TextStyle(
                        height: 1.5,
                        fontSize: 13.5,
                        color: f.easyText == null ? AppColors.muted : AppColors.ink,
                        fontWeight: f.current ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

class LuckTag extends StatelessWidget {
  const LuckTag(this.luck, {super.key});
  final String luck;
  @override
  Widget build(BuildContext context) =>
      luck == 'good' ? const _Badge('용신운', color: AppColors.high) : const _Badge('기신운', color: AppColors.low);
}

/// 일주 캐릭터, 잘 맞는 띠·조심할 띠, 기운을 채우는 음식
class FunCards extends StatelessWidget {
  const FunCards({super.key, required this.f, this.today});
  final ReadingFun f;
  final DateTime? today;

  Widget _tags(List items) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final t in items)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.paper,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.line),
          ),
          child: Text('$t', style: const TextStyle(fontSize: 13)),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final d = today ?? DateTime.now();
    final menus = [...(f.yongFood['menu'] as List), ...(f.heeFood['menu'] as List)];
    final menu = menus[(d.year * 372 + d.month * 31 + d.day) % menus.length];
    String food(Map<String, dynamic> x) =>
        '${x['element_ko']}(${elementHanja[_elKey[x['element_ko']]]}) · ${x['taste']}·${x['tone']} 음식';
    return Column(
      key: const Key('reading_fun'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoftCard(
          gradient: AppColors.heroGradient,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('나의 일주 캐릭터', style: TextStyle(fontSize: 12, color: AppColors.navyLight)),
              const SizedBox(height: 4),
              Text(f.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              Text(
                '${f.dayPillar}(${ganzhiHanja(f.dayPillar)}) 일주',
                style: const TextStyle(fontSize: 12, color: AppColors.navyLight),
              ),
              const SizedBox(height: 10),
              _Para(f.characterText),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Badge('잘 맞는 사람', color: AppColors.high),
              const SizedBox(height: 8),
              Text(f.goodAnimals.join(' · '), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const _Para('내 일지와 어울리는(합·삼합) 띠예요. 만나면 손발이 잘 맞고 편안해요.'),
              const SizedBox(height: 4),
              _Para(f.goodPerson),
              const SizedBox(height: 14),
              const _Badge('조금 신경 쓰면 좋은 사람', color: AppColors.low),
              const SizedBox(height: 8),
              Text(f.badAnimals.join(' · '), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const _Para('부딪히거나(충) 괜한 서운함(원진)이 생기기 쉬운 띠예요. 피하라는 뜻이 아니라 말과 마음을 조금 더 챙기면 좋아요.'),
              const SizedBox(height: 4),
              _Para(f.badPerson),
              const SizedBox(height: 8),
              const Text(
                '띠 궁합은 참고예요. 두 사람을 제대로 보려면 궁합 탭에서 함께 보세요.',
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Badge('기운을 채워 주는 음식'),
              const SizedBox(height: 8),
              Text(food(f.yongFood), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 4),
              _Para(f.yongFood['plain'] as String),
              const SizedBox(height: 8),
              _tags(f.yongFood['foods'] as List),
              const SizedBox(height: 12),
              Text('함께하면 좋은 ${food(f.heeFood)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              const SizedBox(height: 8),
              _tags(f.heeFood['foods'] as List),
              const SizedBox(height: 12),
              _Para('${food(f.giFood)}은 지금 나에게 덜 필요한 기운이라 몰아서 먹기보다 적당히 즐기면 좋아요.'),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
                child: Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: '오늘의 추천 메뉴  ',
                        style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.accentDeep),
                      ),
                      TextSpan(text: '$menu 어때요? 날마다 바뀌어요.'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(f.foodNote, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.5)),
            ],
          ),
        ),
      ],
    );
  }
}
