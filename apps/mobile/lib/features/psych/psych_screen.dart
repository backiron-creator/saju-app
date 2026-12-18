import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/psych.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../share/share_card.dart';

final psychListProvider = FutureProvider<List<PsychTestInfo>>((ref) => ref.read(apiProvider).psychTests());
final psychTestProvider = FutureProvider.family<PsychTest, String>((ref, id) => ref.read(apiProvider).psychTest(id));

const _icons = {
  'routine': Icons.event_available_outlined,
  'love': Icons.favorite_border,
  'money': Icons.savings_outlined,
  'stress': Icons.spa_outlined,
  'work': Icons.work_outline,
  'animal': Icons.pets,
  'friend': Icons.groups_outlined,
  'resolution': Icons.flag_outlined,
};

/// 심리풀이 목록: 2열 카드
class PsychListScreen extends ConsumerWidget {
  const PsychListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('심리풀이')),
        body: switch (ref.watch(psychListProvider)) {
          AsyncData(:final value) => GridView.count(
              padding: const EdgeInsets.all(20),
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.95,
              children: [
                for (final t in value)
                  SoftCard(
                    key: Key('psych_${t.id}'),
                    onTap: () => context.push('/psych/${t.id}'),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(_icons[t.icon] ?? Icons.psychology_outlined, color: AppColors.accent, size: 30),
                      const Spacer(),
                      Text(t.title, style: const TextStyle(fontWeight: FontWeight.w800, height: 1.3)),
                      const SizedBox(height: 4),
                      Text(t.subtitle, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.3)),
                      const SizedBox(height: 6),
                      Text('질문 ${t.count}개', style: const TextStyle(fontSize: 11.5, color: AppColors.accentDeep)),
                    ]),
                  ),
              ],
            ),
          AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(psychListProvider)),
          _ => const Loading(),
        },
      );
}

/// 테스트 하나: 질문 → (분석 중) → 결과
class PsychTestScreen extends ConsumerStatefulWidget {
  const PsychTestScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<PsychTestScreen> createState() => _PsychTestScreenState();
}

class _PsychTestScreenState extends ConsumerState<PsychTestScreen> {
  final _answers = <int>[];
  PsychResult? _result;
  bool _analyzing = false;
  Object? _error;

  Future<void> _answer(PsychTest t, int i) async {
    setState(() => _answers.add(i));
    if (_answers.length < t.questions.length) return;
    setState(() => _analyzing = true);
    try {
      final r = ref.read(apiProvider).psychResult(widget.id, List.of(_answers));
      // 잠깐 분석하는 듯 보여 준다(결과는 서버가 바로 준다)
      await Future.wait([r, Future<void>.delayed(const Duration(milliseconds: 1200))]);
      final res = await r;
      if (mounted) setState(() => _result = res);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  void _restart() => setState(() {
        _answers.clear();
        _result = null;
        _error = null;
      });

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(psychTestProvider(widget.id));
    final t = async.value;
    return Scaffold(
      appBar: AppBar(
        title: Text(t?.info.title ?? '심리풀이'),
        actions: [
          if (_result != null)
            IconButton(
              tooltip: '공유하기',
              icon: const Icon(Icons.ios_share),
              onPressed: () => SharePreviewScreen.open(
                context,
                ShareContent(
                  title: _result!.title,
                  subtitle: '나의 결과',
                  big: _result!.name,
                  lines: [ShareLine('이런 사람이에요', null, _result!.summary), ShareLine('한마디', null, _result!.tip)],
                  shareText: '${_result!.title}: 나는 "${_result!.name}" 이래요. 갓생사주에서 해 보세요!',
                ),
              ),
            ),
        ],
      ),
      body: switch (async) {
        AsyncData(:final value) => _error != null
            ? ErrorView(_error!, onRetry: _restart)
            : _analyzing
                ? const _Analyzing()
                : _result != null
                    ? _ResultView(r: _result!, onRestart: _restart)
                    : _QuestionView(t: value, index: _answers.length, onAnswer: (i) => _answer(value, i)),
        AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(psychTestProvider(widget.id))),
        _ => const Loading(),
      },
    );
  }
}

class _QuestionView extends StatelessWidget {
  const _QuestionView({required this.t, required this.index, required this.onAnswer});
  final PsychTest t;
  final int index;
  final void Function(int) onAnswer;

  @override
  Widget build(BuildContext context) {
    final q = t.questions[index];
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (index + 1) / t.questions.length,
            minHeight: 8,
            color: AppColors.accent,
            backgroundColor: AppColors.track,
          ),
        ),
        const SizedBox(height: 8),
        Text('${index + 1} / ${t.questions.length}', textAlign: TextAlign.right, style: const TextStyle(color: AppColors.muted)),
        const SizedBox(height: 28),
        Text('Q${index + 1}.', style: const TextStyle(color: AppColors.accentDeep, fontWeight: FontWeight.w800, fontSize: 18)),
        const SizedBox(height: 8),
        Text(q.text, key: const Key('psych_q'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.4)),
        const SizedBox(height: 28),
        for (var i = 0; i < q.options.length; i++) ...[
          OutlinedButton(
            key: Key('psych_opt_$i'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(64),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              foregroundColor: AppColors.ink,
              side: const BorderSide(color: AppColors.lavender, width: 1.5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: () => onAnswer(i),
            child: Text(q.options[i], textAlign: TextAlign.center, style: const TextStyle(fontSize: 15.5, height: 1.4)),
          ),
          const SizedBox(height: 12),
        ],
      ]),
    );
  }
}

class _Analyzing extends StatelessWidget {
  const _Analyzing();

  @override
  Widget build(BuildContext context) => const Center(
        key: Key('psych_analyzing'),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 56, height: 56, child: CircularProgressIndicator(strokeWidth: 5)),
          SizedBox(height: 18),
          Text('당신의 마음을 살펴보고 있어요', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          SizedBox(height: 6),
          Text('고른 답에 숨은 성향을 모으는 중이에요', style: TextStyle(color: AppColors.muted)),
        ]),
      );
}

class _ResultView extends StatelessWidget {
  const _ResultView({required this.r, required this.onRestart});
  final PsychResult r;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
        Container(
          key: const Key('psych_result'),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(gradient: AppColors.deepGradient, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('나의 유형', style: TextStyle(color: AppColors.onDeepAccent, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(r.name, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(r.summary, style: const TextStyle(color: Colors.white, height: 1.4)),
          ]),
        ),
        const SizedBox(height: 14),
        SoftCard(child: Text(r.body, style: const TextStyle(height: 1.6))),
        const SizedBox(height: 12),
        SoftCard(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.tips_and_updates_outlined, color: AppColors.accentDeep),
            const SizedBox(width: 10),
            Expanded(child: Text(r.tip, style: const TextStyle(height: 1.5, fontWeight: FontWeight.w600))),
          ]),
        ),
        const SectionTitle('내 답 속 유형 비율'),
        SoftCard(
          child: Column(children: [
            for (final s in r.share)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  SizedBox(width: 110, child: Text(s.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: s.percent / 100,
                        minHeight: 8,
                        color: s.name == r.name ? AppColors.accent : AppColors.lavender,
                        backgroundColor: AppColors.track,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(width: 36, child: Text('${s.percent}%', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12))),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('psych_fortune'),
          onPressed: () => context.go('/fortune'),
          icon: const Icon(Icons.wb_sunny_outlined),
          label: const Text('내 사주로 오늘의 운세 보기'),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: OutlinedButton(key: const Key('psych_again'), onPressed: onRestart, child: const Text('다시 하기'))),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              key: const Key('psych_others'),
              onPressed: () => context.canPop() ? context.pop() : context.go('/psych'),
              child: const Text('다른 테스트'),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Text(r.notice, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
      ]);
}
