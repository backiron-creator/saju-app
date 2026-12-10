import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/saju_widgets.dart';
import '../home/profile_chips.dart';
import '../saju/saju_screens.dart' show NoProfile;

/// 토정비결: 프로필·해를 골라 괘와 풀이(한 해 바탕·마무리, 계절별 흐름)를 본다.
class TojeongScreen extends ConsumerStatefulWidget {
  const TojeongScreen({super.key, this.year});
  final int? year;

  @override
  ConsumerState<TojeongScreen> createState() => _TojeongScreenState();
}

class _TojeongScreenState extends ConsumerState<TojeongScreen> {
  late int _year = widget.year ?? todayKst().year;

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(selectedProfileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('토정비결')),
      body: p == null
          ? const NoProfile()
          : ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [
              const ProfileChips(),
              Row(children: [
                IconButton(
                    tooltip: '이전 해',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => setState(() => _year--)),
                Expanded(
                  child: Text('$_year년',
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                ),
                IconButton(
                    tooltip: '다음 해',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => setState(() => _year++)),
              ]),
              switch (ref.watch(tojeongProvider((profileId: p.id, year: _year)))) {
                AsyncData(:final value) => TojeongView(t: value),
                AsyncError(:final error) => ErrorView(error,
                    onRetry: () => ref.invalidate(tojeongProvider((profileId: p.id, year: _year)))),
                _ => const Loading(),
              },
            ]),
    );
  }
}

class TojeongView extends StatelessWidget {
  const TojeongView({super.key, required this.t});
  final Tojeong t;

  @override
  Widget build(BuildContext context) {
    final digits = t.gua.split('').join(' · ');
    final summary = t.summary.whereType<String>().join(' ');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        key: const Key('tojeong_gua'),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(gradient: AppColors.deepGradient, borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${t.year}년 · ${t.age}세', style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 4),
          Text('$digits 괘',
              style: const TextStyle(color: AppColors.onDeepAccent, fontSize: 24, fontWeight: FontWeight.w800)),
          Text('상괘 ${t.trigramName}(${t.trigramImage})', style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 12),
          Text(summary.isEmpty ? '이 괘의 풀이는 준비 중이에요.' : summary,
              style: const TextStyle(color: Colors.white, height: 1.55)),
        ]),
      ),
      if (t.fields.isNotEmpty) ...[
        const SectionTitle('분야별 풀이'),
        for (final f in t.fields)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftCard(
              key: Key('tj_field_${f.field}'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${f.field}운',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.accentDeep)),
                const SizedBox(height: 6),
                _text(f.text),
              ]),
            ),
          ),
      ],
      const SectionTitle('계절·달별 흐름'),
      for (final s in t.seasons)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SoftCard(
            key: Key('tj_season_${s.label}'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${s.label} (${s.months})',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.accentDeep)),
              const SizedBox(height: 8),
              _text(s.text),
              if (s.relText != null) ...[const SizedBox(height: 8), _text(s.relText)],
              for (final m in s.monthList) ...[
                const Divider(height: 24, color: AppColors.line),
                Row(children: [
                  Expanded(
                    child: Text('음력 ${m.month}월', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  ),
                  Text('${m.score}점', style: TextStyle(fontWeight: FontWeight.w800, color: gradeColor(m.grade))),
                  const SizedBox(width: 6),
                  GradeBadge(m.grade),
                ]),
                const SizedBox(height: 4),
                _text(m.text),
              ],
              if (s.tipText != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
                  child: Text('이렇게 해 보세요 · ${s.tipText}', style: const TextStyle(height: 1.5)),
                ),
              ],
            ]),
          ),
        ),
      const SizedBox(height: 8),
      ExpansionTile(
        key: const Key('tojeong_basis'),
        tilePadding: EdgeInsets.zero,
        title: const Text('괘를 뽑은 방법', style: TextStyle(fontSize: 14)),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              [
                '음력 생일 ${t.basis['lunar_birth']}${t.basis['leap'] == true ? ' (윤달)' : ''}',
                '상괘: ${t.age}세 + 태세 ${t.basis['taese']} ${t.basis['taese_su']}',
                '중괘: 생월 ${t.basis['month_days']}일 + 월건 ${t.basis['wolgeon']} ${t.basis['wolgeon_su']}',
                '하괘: 생일 + 일진 ${t.basis['iljin']} ${t.basis['iljin_su']}',
                ...t.notes,
                t.notice,
              ].join('\n'),
              style: const TextStyle(fontSize: 13, color: AppColors.muted, height: 1.5),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      DisclaimerBanner(text: t.disclaimer),
    ]);
  }
}

Widget _text(String? t) => Text(t ?? '풀이는 준비 중이에요.',
    style: TextStyle(height: 1.5, color: t == null ? AppColors.muted : AppColors.ink));
