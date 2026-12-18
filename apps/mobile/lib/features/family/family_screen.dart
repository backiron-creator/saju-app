import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/engage.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../share/share_card.dart';

/// 친구·가족 운세 함께 보기: 등록한 사람들의 오늘 운세를 점수 순서로 한눈에, 카톡으로 공유
class FamilyScreen extends ConsumerWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(familyProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('우리 가족 오늘 운세'),
        actions: [
          if (f.value != null && f.value!.members.isNotEmpty)
            IconButton(
              key: const Key('family_share'),
              tooltip: '공유하기',
              icon: const Icon(Icons.ios_share),
              onPressed: () => SharePreviewScreen.open(context, familyShare(f.value!)),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(familyProvider.future),
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
          switch (f) {
            AsyncData(:final value) => _Body(f: value),
            AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(familyProvider)),
            _ => const Loading(),
          },
        ]),
      ),
    );
  }
}

ShareContent familyShare(FamilyToday f) {
  final d = DateTime.parse(f.date);
  return ShareContent(
    title: '${d.month}월 ${d.day}일 우리 운세',
    subtitle: f.members.length >= 2 ? '오늘 운이 가장 좋은 사람은?' : '오늘의 운세',
    big: f.members.first.nickname,
    bigCaption: '오늘의 1등 · ${f.members.first.total}점',
    lines: [
      for (final m in f.members.take(6))
        ShareLine('${m.rank}위 ${m.nickname}', m.grade, '${m.total}점 · 행운색 ${m.luckyColor ?? '-'}'),
    ],
    shareText: f.shareText,
  );
}

const familyFields = [('total', '총운'), ('wealth', '재물'), ('love', '애정'), ('health', '건강'), ('career', '직장'), ('study', '학업')];

class _Body extends StatefulWidget {
  const _Body({required this.f});
  final FamilyToday f;
  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  String field = 'total';

  @override
  Widget build(BuildContext context) {
    final f = widget.f;
    final label = familyFields.firstWhere((x) => x.$1 == field).$2;
    final members = [...f.members]..sort((a, b) {
        final c = b.scoreOf(field).compareTo(a.scoreOf(field));
        return c != 0 ? c : a.nickname.compareTo(b.nickname);
      });
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (f.headline != null)
          Container(
            key: const Key('family_headline'),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(20)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(f.headline!, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.5)),
              if (f.cheer != null) ...[
                const SizedBox(height: 8),
                Text(f.cheer!, style: const TextStyle(color: AppColors.accentDeep, height: 1.45)),
              ],
            ]),
          ),
        const SizedBox(height: 12),
        if (f.members.length >= 2) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final (k, l) in familyFields)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    key: Key('family_field_$k'),
                    label: Text(l),
                    selected: field == k,
                    onSelected: (_) => setState(() => field = k),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 4),
          Text(field == 'total' ? '오늘 총운 순위예요.' : '오늘 $label운 순위예요. ${members.first.nickname}님 $label운이 가장 좋아요.',
              key: const Key('family_field_note'),
              style: const TextStyle(fontSize: 13, color: AppColors.muted)),
          const SizedBox(height: 10),
        ],
        for (final (i, m) in members.indexed)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: _MemberCard(m: m, rank: i + 1, field: field, label: label)),
        if (f.canAdd)
          OutlinedButton.icon(
            key: const Key('family_add'),
            onPressed: () => context.push('/profile/new?relation=family'),
            icon: const Icon(Icons.person_add_alt_1_outlined),
            label: const Text('가족·친구 더하기'),
          ),
        const SizedBox(height: 16),
        Text(f.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4)),
      ]);
  }
}

class _MemberCard extends ConsumerWidget {
  const _MemberCard({required this.m, required this.rank, required this.field, required this.label});
  final FamilyMember m;
  final int rank;
  final String field, label;

  static const _medal = {1: '🥇', 2: '🥈', 3: '🥉'};

  @override
  Widget build(BuildContext context, WidgetRef ref) => SoftCard(
        key: Key('family_$rank'),
        onTap: () {
          ref.read(selectedProfileIdProvider.notifier).select(m.profileId);
          context.go('/fortune');
        },
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 40,
            child: Text(_medal[rank] ?? '$rank', textAlign: TextAlign.center,
                style: TextStyle(fontSize: _medal.containsKey(rank) ? 26 : 18, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(m.nickname,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                ),
                const SizedBox(width: 6),
                Text(m.relationKo, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              ]),
              const SizedBox(height: 4),
              Text(m.line ?? '${m.bestLabel}운이 가장 좋은 날이에요.', style: const TextStyle(height: 1.4)),
              const SizedBox(height: 6),
              Text('${m.bestLabel} ${m.bestScore}점이 가장 높아요 · 행운색 ${m.luckyColor ?? '-'}',
                  style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ]),
          ),
          const SizedBox(width: 8),
          Column(children: [
            Text('${m.scoreOf(field)}',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: gradeColor(m.gradeOf(field)))),
            Text(label, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
          ]),
        ]),
      );
}
