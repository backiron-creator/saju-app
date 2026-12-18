import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_error.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/lock_card.dart';
import '../share/share_card.dart';
import 'tarot_history.dart';
import 'tarot_screen.dart';

enum _Stage { ask, shuffling, picking, drawing, result }

/// 뽑기: 질문 적기 → 카드 섞기 → 펼친 카드에서 직접 고르기 → 한 장씩 뒤집으며 풀이 → 전체 흐름·점수
class TarotDrawScreen extends ConsumerStatefulWidget {
  const TarotDrawScreen({super.key, required this.spread, required this.topic, this.theme});
  final String spread, topic;
  final String? theme; // 2027 주제별 타로 코드: 주면 질문·주제·뽑는 장수는 주제 것으로

  @override
  ConsumerState<TarotDrawScreen> createState() => _TarotDrawScreenState();
}

class _TarotDrawScreenState extends ConsumerState<TarotDrawScreen> with SingleTickerProviderStateMixin {
  static const _deckSize = 22;

  late final AnimationController _shuffle =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed && mounted) setState(() => _stage = _Stage.picking);
        });
  final _question = TextEditingController();
  final _optionA = TextEditingController();
  final _optionB = TextEditingController();

  _Stage _stage = _Stage.ask;
  late String _topic = widget.topic;
  final _picked = <int>[];
  TarotResult? _result;
  final _opened = <int>{};
  LockInfo? _lock;
  bool _checkingLock = false;

  TarotTheme? get _theme => widget.theme == null
      ? null
      : ref.read(tarotThemesProvider).value?.where((t) => t.code == widget.theme).firstOrNull;

  TarotSpread get _spread {
    final th = _theme;
    if (th != null) return th.asSpread;
    final list = ref.read(tarotSpreadsProvider).value?.spreads ?? TarotSpread.defaults;
    return list.firstWhere((s) => s.code == widget.spread, orElse: () => TarotSpread.defaults.first);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkLock());
  }

  @override
  void dispose() {
    _shuffle.dispose();
    _question.dispose();
    _optionA.dispose();
    _optionB.dispose();
    super.dispose();
  }

  /// 포인트로 여는 뽑기(켈틱 크로스)는 시작 전에 잠겨 있는지 먼저 본다. 잠겨 있으면 잠금 카드.
  Future<void> _checkLock() async {
    final spreads = await ref.read(tarotSpreadsProvider.future);
    final s = spreads.spreads.where((x) => x.code == widget.spread).firstOrNull;
    if (s == null || !s.paid || !mounted) return;
    setState(() => _checkingLock = true);
    try {
      await ref.read(apiProvider).tarotDraw(spread: widget.spread, topic: _topic);
      if (mounted) setState(() => _lock = null);
    } on ApiException catch (e) {
      if (mounted && e.code == 'LOCKED' && e.lock != null) setState(() => _lock = e.lock);
    } catch (_) {
      // 그 밖의 오류는 뽑을 때 다시 알려 준다
    } finally {
      if (mounted) setState(() => _checkingLock = false);
    }
  }

  void _onUnlocked() {
    ref.invalidate(tarotSpreadsProvider);
    setState(() => _lock = null);
    _checkLock();
  }

  String? get _questionText {
    final q = _question.text.trim();
    if (widget.spread != 'choice') return q.isEmpty ? null : q;
    final a = _optionA.text.trim(), b = _optionB.text.trim();
    final opts = [if (a.isNotEmpty) 'A: $a', if (b.isNotEmpty) 'B: $b'].join(' / ');
    final all = [if (q.isNotEmpty) q, if (opts.isNotEmpty) opts].join(' · ');
    return all.isEmpty ? null : all;
  }

  void _startShuffle() {
    FocusScope.of(context).unfocus();
    setState(() {
      _stage = _Stage.shuffling;
      _picked.clear();
    });
    _shuffle.forward(from: 0);
  }

  Future<void> _pick(int i) async {
    if (_picked.contains(i) || _stage != _Stage.picking) return;
    setState(() => _picked.add(i));
    if (_picked.length < _spread.count) return;
    setState(() => _stage = _Stage.drawing);
    try {
      final r = await ref
          .read(apiProvider)
          .tarotDraw(spread: widget.theme == null ? widget.spread : 'three', topic: _topic, question: _questionText, theme: widget.theme);
      ref.read(tarotHistoryProvider.notifier).add(r);
      if (!mounted) return;
      setState(() {
        _result = r;
        _opened.clear();
        _stage = _Stage.result;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'LOCKED' && e.lock != null) {
        setState(() {
          _lock = e.lock;
          _stage = _Stage.ask;
        });
      } else {
        showSnack(context, e);
        setState(() {
          _stage = _Stage.picking;
          _picked.clear();
        });
      }
    } catch (e) {
      if (!mounted) return;
      showSnack(context, e);
      setState(() {
        _stage = _Stage.picking;
        _picked.clear();
      });
    }
  }

  void _again() => setState(() {
        _result = null;
        _opened.clear();
        _picked.clear();
        _stage = _Stage.ask;
      });

  @override
  Widget build(BuildContext context) {
    final spread = _spread;
    return Scaffold(
      appBar: AppBar(title: Text(spread.short)),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
        if (_lock != null)
          LockCard(lock: _lock!, onUnlocked: _onUnlocked)
        else if (_checkingLock)
          const Padding(padding: EdgeInsets.all(40), child: Loading())
        else
          ...switch (_stage) {
            _Stage.ask => _ask(spread),
            _Stage.shuffling => [_shuffling()],
            _Stage.picking || _Stage.drawing => _picking(spread),
            _Stage.result => _resultView(_result!),
          },
      ]),
    );
  }

  // ---------- 1. 질문 ----------

  List<Widget> _ask(TarotSpread spread) {
    final topics = ref.read(tarotSpreadsProvider).value?.topics ?? tarotTopics;
    final th = _theme;
    if (th != null) {
      return [
        SoftCard(
          key: const Key('tarot_theme_head'),
          gradient: AppColors.heroGradient,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(th.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.4)),
            const SizedBox(height: 6),
            Text('${th.spreadLabel} · ${th.tags.join(' ')}', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          ]),
        ),
        const SizedBox(height: 16),
        const Text('새해의 나를 떠올리며 천천히 카드를 섞어 주세요.',
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const Key('tarot_shuffle'),
          onPressed: _startShuffle,
          icon: const Icon(Icons.shuffle_rounded),
          label: const Text('카드 섞기'),
        ),
      ];
    }
    return [
      SoftCard(
        gradient: AppColors.heroGradient,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(spread.label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(spread.desc, style: const TextStyle(height: 1.5)),
          if (spread.positions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('카드 자리: ${spread.positions.join(' · ')}',
                style: const TextStyle(color: AppColors.muted, fontSize: 13, height: 1.4)),
          ],
        ]),
      ),
      const SectionTitle('주제'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (code, label) in topics)
          ChoiceChip(
            key: Key('draw_topic_$code'),
            label: Text(label),
            selected: _topic == code,
            onSelected: (_) => setState(() => _topic = code),
          ),
      ]),
      const SectionTitle('마음속 질문 (적지 않아도 돼요)'),
      TextField(
        key: const Key('tarot_question'),
        controller: _question,
        maxLength: 80,
        decoration: InputDecoration(
          hintText: switch (widget.spread) {
            'yesno' => '예: 이번 주에 먼저 연락해도 될까?',
            'choice' => '예: 어느 회사로 가면 좋을까?',
            _ => '예: 요즘 일이 잘 풀릴까?',
          },
        ),
      ),
      if (widget.spread == 'choice') ...[
        TextField(
          key: const Key('tarot_option_a'),
          controller: _optionA,
          maxLength: 20,
          decoration: const InputDecoration(labelText: 'A 선택지', hintText: '예: 지금 회사에 남기'),
        ),
        TextField(
          key: const Key('tarot_option_b'),
          controller: _optionB,
          maxLength: 20,
          decoration: const InputDecoration(labelText: 'B 선택지', hintText: '예: 새 회사로 옮기기'),
        ),
      ],
      const SizedBox(height: 8),
      const Text('질문을 마음속으로 천천히 떠올린 뒤 카드를 섞어 주세요.',
          textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
      const SizedBox(height: 12),
      FilledButton.icon(
        key: const Key('tarot_shuffle'),
        onPressed: _startShuffle,
        icon: const Icon(Icons.shuffle_rounded),
        label: const Text('카드 섞기'),
      ),
    ];
  }

  // ---------- 2. 섞기 ----------

  Widget _shuffling() => SizedBox(
        height: 300,
        child: AnimatedBuilder(
          animation: _shuffle,
          builder: (_, _) {
            final t = _shuffle.value;
            return Stack(alignment: Alignment.center, children: [
              for (var i = 0; i < 7; i++)
                Transform.translate(
                  offset: Offset(math.sin((t * 4 + i / 7) * math.pi * 2) * 60 * (1 - t * 0.6), (i - 3) * 2.0),
                  child: Transform.rotate(
                    angle: math.sin((t * 3 + i / 5) * math.pi * 2) * 0.18 * (1 - t),
                    child: const TarotBack(width: 96),
                  ),
                ),
              const Positioned(
                bottom: 0,
                child: Text('카드를 섞고 있어요…', style: TextStyle(color: AppColors.muted)),
              ),
            ]);
          },
        ),
      );

  // ---------- 3. 고르기 ----------

  List<Widget> _picking(TarotSpread spread) {
    final left = spread.count - _picked.length;
    return [
      const SizedBox(height: 4),
      Text(
        _stage == _Stage.drawing ? '카드를 펼치고 있어요…' : '마음이 가는 카드를 $left장 더 골라 주세요',
        key: const Key('tarot_pick_hint'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
      const SizedBox(height: 4),
      Text('${_picked.length} / ${spread.count}',
          textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
      const SizedBox(height: 14),
      Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 8, children: [
        for (var i = 0; i < _deckSize; i++)
          GestureDetector(
            key: Key('tarot_pick_$i'),
            onTap: () => _pick(i),
            child: AnimatedSlide(
              offset: _picked.contains(i) ? const Offset(0, -0.12) : Offset.zero,
              duration: const Duration(milliseconds: 200),
              child: AnimatedOpacity(
                opacity: _stage == _Stage.drawing && !_picked.contains(i) ? 0.35 : 1,
                duration: const Duration(milliseconds: 300),
                child: TarotBack(width: 46, glow: _picked.contains(i)),
              ),
            ),
          ),
      ]),
      if (_stage == _Stage.drawing) const Padding(padding: EdgeInsets.all(20), child: Loading()),
    ];
  }

  // ---------- 4. 결과 ----------

  List<Widget> _resultView(TarotResult r) => [
        TarotResultView(
          result: r,
          opened: _opened,
          onOpen: (i) => setState(() => _opened.add(i)),
          onOpenAll: () => setState(() => _opened.addAll(List.generate(r.cards.length, (i) => i))),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('tarot_result_share'),
              onPressed: _opened.length == r.cards.length
                  ? () => SharePreviewScreen.open(context, ShareContent.tarotSpread(r))
                  : null,
              icon: const Icon(Icons.ios_share, size: 18),
              label: const Text('공유하기'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              key: const Key('tarot_again'),
              onPressed: _again,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('다시 뽑기'),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        const Text('뽑은 결과는 \'내 타로 기록\'에 저장돼요.',
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12)),
        const SizedBox(height: 12),
        Text(r.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        const SizedBox(height: 8),
        DisclaimerBanner(text: r.disclaimer),
      ];
}

/// 뽑은 결과: 카드 배치(눌러 뒤집기) → 다 뒤집으면 전체 흐름·점수(·예/아니오 답) → 카드별 풀이.
/// 기록 화면에서는 모두 뒤집힌 채로 다시 쓴다.
class TarotResultView extends StatelessWidget {
  const TarotResultView({super.key, required this.result, required this.opened, this.onOpen, this.onOpenAll});
  final TarotResult result;
  final Set<int> opened;
  final void Function(int)? onOpen;
  final VoidCallback? onOpenAll;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final n = r.cards.length;
    final width = n == 1 ? 150.0 : n <= 3 ? 96.0 : 58.0;
    final allOpen = opened.length == n;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        [r.spreadLabel ?? '타로', r.topicLabel].join(' · '),
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600),
      ),
      if (r.question != null) ...[
        const SizedBox(height: 4),
        Text('“${r.question}”',
            textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
      ],
      const SizedBox(height: 14),
      Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 12, children: [
        for (var i = 0; i < n; i++)
          SizedBox(
            width: width + 4,
            child: Column(children: [
              GestureDetector(
                key: Key('tarot_card_$i'),
                onTap: onOpen == null ? null : () => onOpen!(i),
                child: FlipCard(open: opened.contains(i), card: r.cards[i], width: width),
              ),
              const SizedBox(height: 4),
              Text(r.cards[i].positionLabel ?? '',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(fontSize: n > 3 ? 11 : 13, fontWeight: FontWeight.w700)),
            ]),
          ),
      ]),
      const SizedBox(height: 10),
      if (!allOpen) ...[
        const TarotHint('카드를 하나씩 눌러 뒤집어 보세요'),
        if (n > 1 && onOpenAll != null)
          TextButton(key: const Key('tarot_open_all'), onPressed: onOpenAll, child: const Text('한꺼번에 뒤집기')),
      ],
      if (allOpen && r.answer != null) _AnswerCard(answer: r.answer!),
      if (allOpen && r.summary != null) _SummaryCard(summary: r.summary!, single: n == 1),
      const SizedBox(height: 4),
      for (var i = 0; i < n; i++)
        if (opened.contains(i)) TarotReading(card: r.cards[i], topicLabel: r.topic == 'general' ? null : r.topicLabel),
    ]);
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.answer});
  final TarotAnswer answer;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SoftCard(
          gradient: AppColors.heroGradient,
          child: Column(children: [
            const Text('카드의 답', style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 4),
            Text(answer.label,
                key: const Key('tarot_answer'),
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.accentDeep)),
            const SizedBox(height: 6),
            Text(answer.text, textAlign: TextAlign.center, style: const TextStyle(height: 1.5)),
          ]),
        ),
      );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary, required this.single});
  final TarotSummary summary;
  final bool single;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SoftCard(
          key: const Key('tarot_summary'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ScoreRing(score: summary.score, size: 72),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(single ? '카드의 기운' : '전체 흐름',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 2),
                  Text(summary.grade, style: const TextStyle(color: AppColors.accentDeep, fontWeight: FontWeight.w700)),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            Text(summary.text, style: const TextStyle(height: 1.6)),
          ]),
        ),
      );
}
