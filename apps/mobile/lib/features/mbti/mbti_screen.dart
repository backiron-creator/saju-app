import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/mbti.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../home/profile_chips.dart';
import '../saju/saju_screens.dart' show NoProfile;

/// MBTI × 사주 × 타로 함께 보기.
/// MBTI 는 프로필마다 기기에 저장하고, 모르면 사주로 본 MBTI 로 풀이한다.
class MbtiScreen extends ConsumerStatefulWidget {
  const MbtiScreen({super.key});

  @override
  ConsumerState<MbtiScreen> createState() => _MbtiScreenState();
}

class _MbtiScreenState extends ConsumerState<MbtiScreen> {
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(selectedProfileProvider);
    if (p == null) {
      return Scaffold(appBar: AppBar(title: const Text('MBTI × 사주 × 타로')), body: const NoProfile());
    }
    final saved = savedMbti(ref, p.id);
    final picking = saved == null || _editing;
    final type = (saved == null || saved.isEmpty) ? null : saved;
    final q = (profileId: p.id, type: type);
    return Scaffold(
      appBar: AppBar(title: const Text('MBTI × 사주 × 타로')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          const ProfileChips(),
          if (picking)
            MbtiPicker(
              key: ValueKey('picker_${p.id}'),
              initial: type,
              onDone: (t) async {
                await saveMbti(ref, p.id, t ?? '');
                setState(() => _editing = false);
              },
            )
          else
            switch (ref.watch(mbtiProvider(q))) {
              AsyncData(:final value) => MbtiView(r: value, onChange: () => setState(() => _editing = true)),
              AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(mbtiProvider(q))),
              _ => const Loading(),
            },
        ],
      ),
    );
  }
}

/// 네 축을 하나씩 고르는 MBTI 고르기. 모르면 "몰라요"(null).
class MbtiPicker extends StatefulWidget {
  const MbtiPicker({super.key, this.initial, required this.onDone});
  final String? initial;
  final ValueChanged<String?> onDone;

  @override
  State<MbtiPicker> createState() => _MbtiPickerState();
}

class _MbtiPickerState extends State<MbtiPicker> {
  static const _axes = [
    ('E', '외향', 'I', '내향'),
    ('S', '감각', 'N', '직관'),
    ('T', '사고', 'F', '감정'),
    ('J', '계획', 'P', '유연'),
  ];
  late final List<String?> _pick = widget.initial == null ? [null, null, null, null] : widget.initial!.split('');

  @override
  Widget build(BuildContext context) {
    final done = _pick.every((c) => c != null);
    return SoftCard(
      key: const Key('mbti_picker'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('내 MBTI를 골라 주세요', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('사주로 본 성향과 견주고, 오늘의 타로 한 장을 더해 함께 풀어 드려요.',
            style: TextStyle(color: AppColors.muted, height: 1.4)),
        const SizedBox(height: 12),
        for (var i = 0; i < 4; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              for (final (letter, ko) in [(_axes[i].$1, _axes[i].$2), (_axes[i].$3, _axes[i].$4)])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      key: Key('mbti_$letter'),
                      showCheckmark: false,
                      label: SizedBox(width: double.infinity, child: Text('$letter $ko', textAlign: TextAlign.center)),
                      selected: _pick[i] == letter,
                      onSelected: (_) => setState(() => _pick[i] = letter),
                    ),
                  ),
                ),
            ]),
          ),
        const SizedBox(height: 6),
        FilledButton(
          key: const Key('mbti_done'),
          onPressed: done ? () => widget.onDone(_pick.join()) : null,
          child: Text(done ? '${_pick.join()}(으)로 보기' : '네 칸을 모두 골라 주세요'),
        ),
        TextButton(
          key: const Key('mbti_unknown'),
          onPressed: () => widget.onDone(null),
          child: const Text('MBTI를 몰라요 (사주로 본 MBTI로 볼게요)'),
        ),
      ]),
    );
  }
}

class MbtiView extends StatelessWidget {
  const MbtiView({super.key, required this.r, required this.onChange});
  final MbtiReading r;
  final VoidCallback onChange;

  static const _relLabel = {
    'good': '내게 필요한 기운을 가져온 카드',
    'mid': '잔잔하게 곁을 지키는 카드',
    'care': '조금 낯선 기운의 카드',
  };

  @override
  Widget build(BuildContext context) {
    final known = r.mbti != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        key: const Key('mbti_head'),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(gradient: AppColors.deepGradient, borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(known ? '내 MBTI' : '사주로 본 내 MBTI', style: const TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 2),
              Text(r.type,
                  style: const TextStyle(
                      color: AppColors.onDeepAccent, fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 1)),
              Text(r.nickname, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(
                known
                    ? '사주로 본 MBTI는 ${r.sajuType} ${r.sajuNickname}\n네 갈래 중 ${r.matches}개가 같아요'
                    : 'MBTI를 고르면 사주와 견줘 볼 수 있어요',
                style: const TextStyle(color: Colors.white, height: 1.45, fontSize: 13),
              ),
            ]),
          ),
          Column(children: [
            ScoreRing(score: r.score, size: 84, color: AppColors.onDeepAccent),
            const SizedBox(height: 4),
            const Text('오늘 함께 보기', style: TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
        ]),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          key: const Key('mbti_change'),
          onPressed: onChange,
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: const Text('MBTI 바꾸기'),
        ),
      ),
      if (r.typeText != null) _Para(r.typeText!),
      const SectionTitle('사주와 MBTI 견주기'),
      for (final a in r.axes) _AxisCard(a: a, known: known),
      SectionTitle('${r.dayStem} 일간 × ${r.temperament} 기질'),
      _Para(r.dayText ?? '타고난 ${r.dayElementKo} 기운과 ${r.temperament} 기질을 함께 본 풀이는 준비 중이에요.'),
      const SectionTitle('오늘의 타로 한 장'),
      SoftCard(
        key: const Key('mbti_tarot'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.style, color: AppColors.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text('${r.tarot.name}${r.tarot.reversed ? ' (역방향)' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            _Chip('${r.tarot.elementKo} 기운'),
          ]),
          const SizedBox(height: 6),
          Text(
            '${_relLabel[r.tarot.relation] ?? ''} · 내 사주가 반기는 기운은 ${r.yongElementKo}',
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          if (r.tarot.text != null) ...[
            const SizedBox(height: 10),
            Text(r.tarot.text!, style: const TextStyle(height: 1.55)),
          ],
          if (r.tarot.advice != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(12)),
              child: Text('${r.temperament} 기질에게 오늘은 · ${r.tarot.advice!}', style: const TextStyle(height: 1.5)),
            ),
          ],
        ]),
      ),
      const SectionTitle('세 가지를 함께 본 한마디'),
      _Para(r.summary ?? '사주가 반기는 ${r.yongElementKo} 기운을 오늘 하루 조금 더 곁에 두어 보세요.',
          key: const Key('mbti_summary')),
      const SizedBox(height: 12),
      Text(r.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4)),
      const SizedBox(height: 8),
      DisclaimerBanner(text: r.disclaimer),
    ]);
  }
}

class _AxisCard extends StatelessWidget {
  const _AxisCard({required this.a, required this.known});
  final MbtiAxis a;
  final bool known;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SoftCard(
          key: Key('mbti_axis_${a.axis}'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(a.label, style: const TextStyle(fontWeight: FontWeight.w800)),
              const Spacer(),
              if (known) _Chip(a.same ? '타고난 그대로' : '살며 길러진 모습', strong: a.same),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: Text('사주 ${a.sajuLetter} ${a.sajuLetterKo} ${a.sajuPct}%')),
              if (known) Text('MBTI ${a.myLetter} ${a.myLetterKo}', style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: a.sajuPct / 100,
                minHeight: 8,
                color: AppColors.accent,
                backgroundColor: AppColors.track,
              ),
            ),
            if (a.text != null) ...[
              const SizedBox(height: 10),
              Text(a.text!, style: const TextStyle(height: 1.55)),
            ],
          ]),
        ),
      );
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, {this.strong = true});
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            color: strong ? AppColors.accentSoft : AppColors.peach, borderRadius: BorderRadius.circular(20)),
        child: Text(text,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: strong ? AppColors.accentDeep : AppColors.ink)),
      );
}

class _Para extends StatelessWidget {
  const _Para(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => SoftCard(child: Text(text, style: const TextStyle(height: 1.6)));
}
