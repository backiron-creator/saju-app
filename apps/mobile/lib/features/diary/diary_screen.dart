import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/engage.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../home/profile_chips.dart';
import '../saju/saju_screens.dart' show NoProfile;

/// 오늘의 운세 맨 아래: "오늘 운세 맞았나요?" 한 번 누르면 일기에 남는다.
class DiaryCheckCard extends ConsumerStatefulWidget {
  const DiaryCheckCard({super.key, required this.profileId});
  final String profileId;

  @override
  ConsumerState<DiaryCheckCard> createState() => _DiaryCheckCardState();
}

class _DiaryCheckCardState extends ConsumerState<DiaryCheckCard> {
  bool _busy = false;

  Future<void> _answer(String hit) async {
    setState(() => _busy = true);
    try {
      await ref.read(apiProvider).putDiary(widget.profileId, todayKst(), hit: hit);
      ref.invalidate(diaryProvider);
      if (mounted) showSnack(context, '운세 일기에 남겼어요. 한 줄 메모도 적어 보세요.');
    } catch (e) {
      if (mounted) showSnack(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(diaryProvider((profileId: widget.profileId, month: null))).value;
    final done = d?.todayEntry;
    return SoftCard(
      key: const Key('diary_check'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.edit_note_rounded, color: AppColors.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(done == null ? '오늘 운세, 맞았나요?' : '오늘의 운세 일기 ${diaryEmoji(done.hit)} ${done.hitKo}',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          ),
          if (d != null && d.streak > 0)
            Text('${d.streak}일째', style: const TextStyle(color: AppColors.accentDeep, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 4),
        Text(
          done == null ? '하루를 보내고 눌러 주세요. 쌓이면 나만의 적중률이 나와요.' : '바꾸고 싶으면 다시 고르거나, 일기에서 메모를 남겨 보세요.',
          style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
        ),
        const SizedBox(height: 10),
        Row(children: [
          for (final (id, label, emoji) in diaryHits)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: ChoiceChip(
                  key: Key('diary_hit_$id'),
                  showCheckmark: false,
                  selected: done?.hit == id,
                  label: SizedBox(
                    width: double.infinity,
                    child: Text('$emoji\n$label', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
                  ),
                  onSelected: _busy ? null : (_) => _answer(id),
                ),
              ),
            ),
        ]),
        TextButton(
          key: const Key('diary_open'),
          onPressed: () => context.push('/diary'),
          child: const Text('운세 일기 보기 ›'),
        ),
      ]),
    );
  }
}

/// 운세 일기: 달별 기록, 적중률, 메모 쓰기
class DiaryScreen extends ConsumerStatefulWidget {
  const DiaryScreen({super.key});

  @override
  ConsumerState<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends ConsumerState<DiaryScreen> {
  late DateTime _month = DateTime(todayKst().year, todayKst().month);

  String get _key => '${_month.year}-${_month.month.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(selectedProfileProvider);
    if (p == null) return Scaffold(appBar: AppBar(title: const Text('운세 일기')), body: const NoProfile());
    final q = (profileId: p.id, month: _key);
    final now = DateTime(todayKst().year, todayKst().month);
    return Scaffold(
      appBar: AppBar(title: const Text('운세 일기')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('diary_write'),
        onPressed: () => _write(context, p.id, todayKst(), null),
        icon: const Icon(Icons.edit_rounded),
        label: const Text('오늘 일기'),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 96), children: [
        const ProfileChips(),
        Row(children: [
          IconButton(
            tooltip: '이전 달',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
          ),
          Expanded(
            child: Text('${_month.year}년 ${_month.month}월',
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
          IconButton(
            tooltip: '다음 달',
            icon: const Icon(Icons.chevron_right),
            onPressed: _month == now ? null : () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
          ),
        ]),
        switch (ref.watch(diaryProvider(q))) {
          AsyncData(:final value) => _DiaryBody(d: value, onEdit: (day, e) => _write(context, p.id, day, e)),
          AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(diaryProvider(q))),
          _ => const Loading(),
        },
      ]),
    );
  }

  Future<void> _write(BuildContext context, String profileId, DateTime day, DiaryEntry? e) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DiaryEditor(profileId: profileId, day: day, entry: e),
    );
    if (saved == true) ref.invalidate(diaryProvider);
  }
}

class _DiaryBody extends StatelessWidget {
  const _DiaryBody({required this.d, required this.onEdit});
  final Diary d;
  final void Function(DateTime day, DiaryEntry? e) onEdit;

  @override
  Widget build(BuildContext context) {
    final s = d.stats;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        key: const Key('diary_stats'),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('이달의 적중률', style: TextStyle(color: AppColors.accentDeep, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(s.hitRate == null ? '-' : '${s.hitRate}%',
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: AppColors.ink)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${s.count}일 기록', style: const TextStyle(fontWeight: FontWeight.w700)),
              if (d.streak > 0) Text('${d.streak}일 연속', style: const TextStyle(color: AppColors.accentDeep)),
              if (d.allStats.hitRate != null)
                Text('전체 ${d.allStats.hitRate}%', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            ]),
          ]),
          const SizedBox(height: 8),
          Text('🎯 ${s.yes}  🙂 ${s.some}  🤔 ${s.no}', style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 6),
          Text(s.comment, style: const TextStyle(height: 1.45)),
        ]),
      ),
      const SizedBox(height: 12),
      if (d.entries.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Text('아직 이달의 기록이 없어요.\n오늘의 운세 아래에서 "맞았나요?"를 눌러 보세요.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, height: 1.5)),
        ),
      for (final e in d.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SoftCard(
            key: Key('diary_${e.day}'),
            onTap: () => onEdit(DateTime.parse(e.day), e),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(diaryEmoji(e.hit), style: const TextStyle(fontSize: 26)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${_md(e.day)} · 총운 ${e.score}점',
                      style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  const SizedBox(height: 2),
                  Text(e.hitKo + (e.mood == null ? '' : ' · ${_moodKo(e.mood!)}'),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (e.memo.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(e.memo, style: const TextStyle(height: 1.4)),
                  ],
                ]),
              ),
            ]),
          ),
        ),
    ]);
  }

  static String _md(String ymd) {
    final d = DateTime.parse(ymd);
    const wd = ['월', '화', '수', '목', '금', '토', '일'];
    return '${d.month}월 ${d.day}일 ${wd[d.weekday - 1]}';
  }

  static String _moodKo(String m) => diaryMoods.firstWhere((x) => x.$1 == m, orElse: () => diaryMoods[1]).$2;
}

/// 일기 쓰기·고치기(아래에서 올라오는 판)
class DiaryEditor extends ConsumerStatefulWidget {
  const DiaryEditor({super.key, required this.profileId, required this.day, this.entry});
  final String profileId;
  final DateTime day;
  final DiaryEntry? entry;

  @override
  ConsumerState<DiaryEditor> createState() => _DiaryEditorState();
}

class _DiaryEditorState extends ConsumerState<DiaryEditor> {
  late String? _hit = widget.entry?.hit;
  late String? _mood = widget.entry?.mood;
  late final _memo = TextEditingController(text: widget.entry?.memo ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _memo.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await ref.read(apiProvider).putDiary(widget.profileId, widget.day, hit: _hit!, mood: _mood, memo: _memo.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showSnack(context, e);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    await ref.read(apiProvider).deleteDiary(widget.profileId, widget.day);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${widget.day.month}월 ${widget.day.day}일 운세 일기',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          const Text('운세가 맞았나요?', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (final (id, label, emoji) in diaryHits)
              ChoiceChip(
                key: Key('editor_hit_$id'),
                label: Text('$emoji $label'),
                selected: _hit == id,
                onSelected: (_) => setState(() => _hit = id),
              ),
          ]),
          const SizedBox(height: 12),
          const Text('오늘 기분은요? (고르지 않아도 돼요)', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (final (id, label, emoji) in diaryMoods)
              ChoiceChip(
                label: Text('$emoji $label'),
                selected: _mood == id,
                onSelected: (on) => setState(() => _mood = on ? id : null),
              ),
          ]),
          const SizedBox(height: 12),
          TextField(
            key: const Key('editor_memo'),
            controller: _memo,
            maxLength: 300,
            maxLines: 3,
            decoration: const InputDecoration(hintText: '오늘 있었던 일을 한 줄 남겨 보세요', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('editor_save'),
            onPressed: _hit == null || _busy ? null : _save,
            child: const Text('저장'),
          ),
          if (widget.entry != null)
            TextButton(onPressed: _busy ? null : _delete, child: const Text('이날 기록 지우기')),
        ]),
      );
}
