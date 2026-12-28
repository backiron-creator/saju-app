import 'package:material_ui/material_ui.dart';

import '../../core/ganji.dart';
import '../../core/terms.dart';
import '../../core/theme.dart';
import 'chart_view.dart';
import '../../models/models.dart' show SajuResult;
import '../../models/reading.dart';
import '../../widgets/common.dart';
import '../../widgets/saju_widgets.dart';
import '../../widgets/term_widgets.dart';

/// 문장이 아직 검수·게시 전일 때
const _pending = '이 풀이 문장은 검수 중이에요. 곧 보여 드릴게요.';

const _elKey = {'목': 'wood', '화': 'fire', '토': 'earth', '금': 'metal', '수': 'water'};

class _Para extends StatelessWidget {
  const _Para(this.text, {this.muted = false});
  final String? text;
  final bool muted;
  @override
  Widget build(BuildContext context) => TermText(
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

Widget _lead(String text) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: TermText(text, style: const TextStyle(fontSize: 13, color: AppColors.muted, height: 1.5)),
);

/// 자세한 풀이를 주제별로 나눈 본문. 사주 탭 요약에서 주제를 누르면 한 화면씩 보여 준다(topic_screen.dart).

/// 나는 어떤 사람: 일주 캐릭터·일간·일지 풀이, 두드러진 힘
class PersonSection extends StatelessWidget {
  const PersonSection({super.key, required this.r});
  final SajuReading r;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (r.fun != null) ...[CharacterCard(f: r.fun!), const SizedBox(height: 12)],
      SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: '나를 나타내는 글자는 '),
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
          ],
        ),
      ),
      const SectionTitle('속마음과 가까운 관계', trailing: TermChip('일주')),
      SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '태어난 날의 두 글자 ${r.dayPillar}(${ganzhiHanja(r.dayPillar)})',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 6),
            _Para(r.dayBranchText),
          ],
        ),
      ),
    ],
  );
}

/// 다섯 기운의 균형: 분포 막대·강한/부족한 기운·흐름·채우기
class ElementsSection extends StatelessWidget {
  const ElementsSection({super.key, required this.r, required this.s});
  final SajuReading r;
  final SajuResult s;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _lead('내 여덟 글자를 나무·불·흙·쇠·물 다섯 기운(오행)으로 세어 본 결과예요.'),
      SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ElementBars(counts: s.elements),
            const SizedBox(height: 4),
            Text(
              s.hourUnknown ? '6글자 기준' : '8글자 기준',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
      ),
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
      if (r.chart != null && r.chart!.prescription.isNotEmpty) ...[
        const SectionTitle('부족한 기운 채우기'),
        PrescriptionCard(c: r.chart!),
      ],
      if (r.chart != null) ...[
        const SectionTitle('다섯 기운이 흐르는 모습', trailing: TermChip('상생')),
        ChartElementsCard(c: r.chart!),
      ],
    ],
  );
}

/// 나에게 힘이 되는 기운: 신강·신약, 용신
class PowerSection extends StatelessWidget {
  const PowerSection({super.key, required this.r});
  final SajuReading r;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _YongCard(r: r),
      SectionTitle('내 힘의 세기', trailing: TermChip(r.strengthLabel)),
      _StrengthCard(r: r),
    ],
  );
}

/// 재능과 일: 격국, 십성 무리
class TalentSection extends StatelessWidget {
  const TalentSection({super.key, required this.r});
  final SajuReading r;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SoftCard(
        key: const Key('reading_gyeok'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('나의 타고난 그릇', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                ),
                TermChip(r.gyeokName),
              ],
            ),
            const SizedBox(height: 4),
            _Para(r.gyeokText),
            const SizedBox(height: 8),
            TermText('이렇게 봤어요: ${r.gyeokBasis}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
        ),
      ),
      const SectionTitle('나를 이루는 다섯 가지 힘', trailing: TermChip('십성')),
      SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _GroupBars(counts: r.groupCounts),
            const SizedBox(height: 16),
            for (final g in r.strongGroups)
              _NoteBlock(badge: '두드러진 힘', title: g.sub ?? g.title, sub: g.sub == null ? null : g.title, text: g.text),
            for (final g in r.lackGroups)
              _NoteBlock(
                badge: '채우면 좋은 힘',
                title: g.sub ?? g.title,
                sub: g.sub == null ? null : g.title,
                text: g.text,
                badgeColor: AppColors.low,
              ),
          ],
        ),
      ),
      if (r.chart != null) ...[
        const SectionTitle('열 가지로 더 나눠 보면'),
        SoftCard(child: ChartTenGodBars(c: r.chart!)),
      ],
    ],
  );
}

/// 인생 흐름: 초년·청년·중년·말년
class StagesSection extends StatelessWidget {
  const StagesSection({super.key, required this.r});
  final SajuReading r;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _lead('태어난 해는 뿌리(초년), 달은 싹(청년), 날은 꽃(중년), 시는 열매(말년)로 보아 큰 흐름을 읽어요.'),
      for (final s in r.stages) ...[_StageCard(s: s), const SizedBox(height: 10)],
    ],
  );
}

/// 특별한 기운(신살)과 글자 사이(합·충)
class SpecialSection extends StatelessWidget {
  const SpecialSection({super.key, required this.r});
  final SajuReading r;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _lead('여덟 글자의 짝에 따라 붙는 별명 같은 거예요(신살). 이름이 무서워도 나쁜 뜻이 아니라 특징으로 읽어요.'),
      SoftCard(
        key: const Key('reading_shinsal'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (r.shinsal.isEmpty)
              const _Para('두드러진 특별한 기운이 없어요. 치우침이 적은 담백한 사주예요.')
            else
              for (final s in r.shinsal)
                _NoteBlock(
                  badge: s.title,
                  title: termOf(s.title)?.easy ?? '',
                  sub: s.sub?.split(' · ').map(easyOf).join(' · '),
                  text: s.text,
                ),
            TermText(
              '비어 있는 자리(공망): ${r.gongmang.join('·')}',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
      ),
      if (r.chart != null) ...[
        const SectionTitle('내 글자끼리의 사이', trailing: TermChip('합')),
        _lead('네 기둥의 글자끼리 어울리거나 부딪히는 사이를 선으로 이었어요. 위는 윗글자, 아래는 아랫글자끼리예요.'),
        ChartLinksCard(c: r.chart!),
      ],
    ],
  );
}

/// 여덟 글자 자세히: 만세력 표, 자리별 풀이
class LettersSection extends StatelessWidget {
  const LettersSection({super.key, required this.r});
  final SajuReading r;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (r.chart != null) ...[
        _lead('전문 용어가 그대로 나오는 표예요. 왼쪽 줄 이름을 누르면 뜻을 볼 수 있어요.'),
        ChartTableCard(c: r.chart!),
        Padding(padding: const EdgeInsets.only(top: 6, left: 4), child: Stage12Notes(c: r.chart!)),
      ],
      if (r.positions.isNotEmpty) ...[
        const SectionTitle('자리마다 읽는 내 모습'),
        _lead('나를 나타내는 글자를 뺀 일곱 글자가 내 삶의 어느 자리에서 어떤 힘으로 작용하는지 풀었어요.'),
        SoftCard(
          key: const Key('reading_positions'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final p in r.positions) _PositionBlock(p: p)],
          ),
        ),
      ],
    ],
  );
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
              Text(p.meaning, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              if (p.tenGod != null) _Badge(easyOf(p.tenGod!)),
              if (c != null)
                Text('${p.label} $c($hanja) · ${p.tenGod}',
                    style: const TextStyle(fontSize: 12, color: AppColors.muted)),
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
              _Badge(easyOf(r.strengthLabel), filled: true),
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
                Text('← 여림', style: TextStyle(fontSize: 11, color: AppColors.muted)),
                Text('셈 →', style: TextStyle(fontSize: 11, color: AppColors.muted)),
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

/// 다섯 기운이 나에게 하는 역할(좁은 칸이라 짧게)
const _godEasy = {'yong': '힘이 됨', 'hee': '거들어 줌', 'gi': '부담됨', 'gu': '조금 부담', 'han': '무난함'};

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
                    const Text(
                      '나에게 힘이 되는 기운',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.navyLight),
                    ),
                    Text(
                      '${r.yongElement}(${r.yongHanja}) 기운',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                  ],
                ),
              ),
              const TermChip('용신'),
            ],
          ),
          const SizedBox(height: 10),
          _Para(r.yongText),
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
                        Text(_godEasy[x.role] ?? x.label,
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.navyLight)),
                        const SizedBox(height: 4),
                        _ElementDot(x.elementKo, size: 26),
                        const SizedBox(height: 2),
                        Text(x.elementKo, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        Text(x.label, style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '가까이하면 좋은 것 · 방향 ${g['direction']} · 색 ${g['color']} · 숫자 ${g['number']}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.navyLight),
          ),
          if (r.johuText != null) ...[
            const SizedBox(height: 10),
            TermText(
              '계절도 살폈어요(조후) · ${r.johuText} '
              '${r.johuAgrees ? '힘이 되는 기운과 방향이 같아 더 뚜렷해요.' : '힘이 되는 기운과 함께 ${r.johuElement} 기운도 챙겨 보세요.'}',
              style: const TextStyle(fontSize: 12.5, height: 1.5, color: AppColors.ink),
            ),
          ],
          const SizedBox(height: 8),
          TermText('왜 이 기운일까요? ${r.yongWhy}', style: const TextStyle(height: 1.5, fontSize: 12.5)),
          const SizedBox(height: 8),
          const Text(
            '힘이 되고 거들어 주는 기운이 드는 때는 순조롭고, 부담되는 기운이 드는 때는 조금 쉬어 가면 좋다고 봐요.',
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
                          text: e.value,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(
                          text: ' ${e.key}',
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
                s.span,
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
  bool _open = false; // 달별 풀이
  late bool _more = !widget.isYear || widget.f.easyText == null; // 해마다 흐름은 쉬운 한마디만 먼저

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
          if (_more) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            _TermBadge('겉으로는', f.stemTenGod),
            _TermBadge('속으로는', f.branchTenGod),
          ]),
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
          ] else
            TextButton.icon(
              key: Key('year_more_${f.year}'),
              onPressed: () => setState(() => _more = true),
              icon: const Icon(Icons.expand_more),
              label: const Text('자세히 보기'),
            ),
          if (_more && f.months.isNotEmpty) ...[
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

/// '겉으로는 꾸준한 재물(정재)' 뱃지. 누르면 용어 뜻
class _TermBadge extends StatelessWidget {
  const _TermBadge(this.lead, this.name);
  final String lead, name;
  @override
  Widget build(BuildContext context) =>
      GestureDetector(onTap: () => showTerm(context, name), child: _Badge('$lead ${easyWith(name)}'));
}

class _ToneBadge extends StatelessWidget {
  const _ToneBadge(this.c);
  final ReadingChip c;
  static const _easy = {
    '합': '어울림', '삼합': '뜻이 모임', '충': '변화', '원진': '서운함 주의',
    '도화': '인기', '역마': '이동', '화개': '배움·예술', //
  };
  @override
  Widget build(BuildContext context) => _Badge(
    _easy[c.tag] ?? c.tag,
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
                '${m.ganzhi}(${ganzhiHanja(m.ganzhi)}) · ${easyOf(m.stemTenGod)}',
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
      luck == 'good' ? const _Badge('힘이 되는 때', color: AppColors.high) : const _Badge('쉬어 가는 때', color: AppColors.low);
}

/// 일주 캐릭터
class CharacterCard extends StatelessWidget {
  const CharacterCard({super.key, required this.f});
  final ReadingFun f;

  @override
  Widget build(BuildContext context) => SoftCard(
    gradient: AppColors.heroGradient,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('나를 닮은 캐릭터', style: TextStyle(fontSize: 12, color: AppColors.navyLight)),
        const SizedBox(height: 4),
        Text(f.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        Text(
          '태어난 날 ${f.dayPillar}(${ganzhiHanja(f.dayPillar)})',
          style: const TextStyle(fontSize: 12, color: AppColors.navyLight),
        ),
        const SizedBox(height: 10),
        _Para(f.characterText),
      ],
    ),
  );
}

/// 잘 맞는 띠·조심할 띠, 기운을 채우는 음식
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Badge('잘 맞는 사람', color: AppColors.high),
              const SizedBox(height: 8),
              Text(f.goodAnimals.join(' · '), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const _Para('내 글자와 잘 어울리는 띠예요. 만나면 손발이 잘 맞고 편안해요.'),
              const SizedBox(height: 4),
              _Para(f.goodPerson),
              const SizedBox(height: 14),
              const _Badge('조금 신경 쓰면 좋은 사람', color: AppColors.low),
              const SizedBox(height: 8),
              Text(f.badAnimals.join(' · '), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const _Para('부딪히거나 괜한 서운함이 생기기 쉬운 띠예요. 피하라는 뜻이 아니라 말과 마음을 조금 더 챙기면 좋아요.'),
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
