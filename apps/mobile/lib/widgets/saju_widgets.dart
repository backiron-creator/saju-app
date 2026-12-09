import 'package:material_ui/material_ui.dart';

import '../core/ganji.dart';
import '../core/theme.dart';
import '../models/models.dart';

/// 한 글자 칸: 한자 크게 + 한글·오행 라벨 (색만으로 구분하지 않음)
class GanjiCell extends StatelessWidget {
  const GanjiCell({super.key, required this.char, required this.isStem, this.size = 64});
  final String char;
  final bool isStem;
  final double size;

  @override
  Widget build(BuildContext context) {
    final el = isStem ? stemElement(char) : branchElement(char);
    final st = elementStyle(el);
    final hanja = (isStem ? stemHanja[char] : branchHanja[char]) ?? char;
    return Semantics(
      label: '$char ${elementKo[el]}',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: st.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: st.border, width: 1.2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              hanja,
              style: TextStyle(fontSize: size * 0.42, height: 1.1, color: st.foreground, fontWeight: FontWeight.w700),
            ),
            Text(
              '$char·${elementKo[el]}',
              style: TextStyle(fontSize: size * 0.17, color: st.foreground),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnknownCell extends StatelessWidget {
  const _UnknownCell({this.size = 64});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: AppColors.accentSoft,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.lavender),
    ),
    alignment: Alignment.center,
    child: Text(
      '?',
      style: TextStyle(fontSize: size * 0.4, color: AppColors.muted),
    ),
  );
}

/// 4주 8자 표. 시주 · 일주 · 월주 · 연주 순(만세력 관례).
class PillarTable extends StatelessWidget {
  const PillarTable({super.key, required this.pillars, this.tenGods, this.highlightMonth = false});
  final Pillars pillars;
  final Map<String, String>? tenGods;
  final bool highlightMonth; // 월주가 두 후보일 때 표시

  @override
  Widget build(BuildContext context) {
    const keys = ['hour', 'day', 'month', 'year'];
    final ps = {'hour': pillars.hour, 'day': pillars.day, 'month': pillars.month, 'year': pillars.year};
    return LayoutBuilder(
      builder: (context, c) {
        final size = ((c.maxWidth - 3 * 10) / 4).clamp(48.0, 76.0);
        Widget label(String t, {Color? color}) => SizedBox(
          width: size,
          child: Text(
            t,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: color ?? AppColors.muted),
          ),
        );
        Widget row(List<Widget> cells) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: cells);
        return Column(
          children: [
            row([
              for (final k in keys)
                label(
                  k == 'month' && highlightMonth ? '${pillarKo[k]} *' : pillarKo[k]!,
                  color: k == 'day' ? AppColors.navy : null,
                ),
            ]),
            const SizedBox(height: 6),
            if (tenGods != null)
              row([for (final k in keys) label(k == 'day' ? '일간(나)' : (tenGods!['${k}_stem'] ?? ''))]),
            const SizedBox(height: 4),
            row([
              for (final k in keys)
                ps[k] == null ? _UnknownCell(size: size) : GanjiCell(char: ps[k]!.stem, isStem: true, size: size),
            ]),
            const SizedBox(height: 8),
            row([
              for (final k in keys)
                ps[k] == null ? _UnknownCell(size: size) : GanjiCell(char: ps[k]!.branch, isStem: false, size: size),
            ]),
            const SizedBox(height: 4),
            if (tenGods != null) row([for (final k in keys) label(tenGods!['${k}_branch'] ?? '')]),
            if (pillars.hour == null) ...[
              const SizedBox(height: 8),
              const Text('태어난 시간을 몰라 시주는 비워 두었어요.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ],
          ],
        );
      },
    );
  }
}

/// 오행 분포 막대
class ElementBars extends StatelessWidget {
  const ElementBars({super.key, required this.counts});
  final Map<String, int> counts;

  @override
  Widget build(BuildContext context) {
    final max = counts.values.fold<int>(1, (a, b) => b > a ? b : a);
    return Column(
      children: [
        for (final e in elementOrder)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(
                    '${elementHanja[e]} ${elementKo[e]}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: Stack(
                      children: [
                        Container(height: 14, color: AppColors.track),
                        FractionallySizedBox(
                          widthFactor: (counts[e] ?? 0) / max,
                          child: Container(
                            height: 14,
                            decoration: BoxDecoration(
                              color: elementStyle(e).background,
                              border: Border.all(color: elementStyle(e).border),
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(width: 36, child: Text('${counts[e] ?? 0}개', textAlign: TextAlign.right)),
              ],
            ),
          ),
      ],
    );
  }
}

/// 운세 점수 카드: 분야 · 점수 · 등급 · 문장(없으면 준비 중 안내)
class ScoreCard extends StatelessWidget {
  const ScoreCard({super.key, required this.section, this.highlighted = false});
  final FortuneSection section;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final c = gradeColor(section.grade);
    return Card(
      shape: highlighted
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: AppColors.accent, width: 2),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(section.label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const Spacer(),
                Text(
                  '${section.score}',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c),
                ),
                const Text('점', style: TextStyle(color: AppColors.muted)),
                const SizedBox(width: 8),
                GradeBadge(section.grade),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: section.score / 100,
                minHeight: 8,
                color: c,
                backgroundColor: AppColors.track,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              section.text ?? fallbackLine(section.grade),
              style: TextStyle(color: section.text == null ? AppColors.muted : AppColors.ink, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}

/// 검수 문장이 아직 없을 때 쓰는 임시 한 줄(가정: 등급만 풀어 말함). 문장이 들어오면 자동으로 바뀐다.
String fallbackLine(String grade) => switch (grade) {
  '상' => '기운이 좋은 편이에요. 자세한 풀이는 준비 중이에요.',
  '하' => '조금 조심하면 좋은 흐름이에요. 자세한 풀이는 준비 중이에요.',
  _ => '무난한 흐름이에요. 자세한 풀이는 준비 중이에요.',
};

class GradeBadge extends StatelessWidget {
  const GradeBadge(this.grade, {super.key});
  final String grade;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: gradeColor(grade).withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      grade,
      style: TextStyle(color: gradeColor(grade), fontWeight: FontWeight.w700),
    ),
  );
}
