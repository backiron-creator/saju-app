import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/ganji.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/lock_card.dart';
import '../saju/saju_screens.dart' show NoProfile;
import '../share/share_card.dart';

/// 궁합 탭: 나·상대·관계를 고르고 결과를 본다. 아래에는 최근 본 궁합.
class CompatScreen extends ConsumerStatefulWidget {
  const CompatScreen({super.key});

  @override
  ConsumerState<CompatScreen> createState() => _CompatScreenState();
}

class _CompatScreenState extends ConsumerState<CompatScreen> {
  String? _meId, _partnerId;
  String _relation = 'lover';
  bool _busy = false;

  Future<void> _addPartner() async {
    final id = await context.push<String>('/profile/new?relation=partner');
    if (id != null && mounted) setState(() => _partnerId = id);
  }

  Future<void> _run(String me, String partner) async {
    setState(() => _busy = true);
    try {
      final r = await ref.read(apiProvider).createCompatibility(me, partner, _relation);
      ref.invalidate(compatListProvider);
      ref.invalidate(compatProvider(r.id));
      if (mounted) await context.push('/compat/${r.id}');
    } catch (e) {
      if (mounted) showSnack(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profiles = ref.watch(profilesProvider);
    final list = profiles.value ?? const <Profile>[];
    return Scaffold(
      appBar: AppBar(title: const Text('궁합'), automaticallyImplyLeading: false),
      body: switch (profiles) {
        AsyncError(:final error) when list.isEmpty =>
          ErrorView(error, onRetry: () => ref.invalidate(profilesProvider)),
        _ when list.isEmpty => profiles.isLoading ? const Loading() : const NoProfile(),
        _ => _body(list),
      },
    );
  }

  Widget _body(List<Profile> list) {
    final me = list.where((p) => p.id == _meId).firstOrNull ??
        list.where((p) => p.relation == 'self').firstOrNull ??
        list.first;
    final others = list.where((p) => p.id != me.id).toList();
    final partner = others.where((p) => p.id == _partnerId).firstOrNull ?? others.firstOrNull;
    final canAdd = list.length < AppConfig.maxProfiles;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(compatListProvider);
        await ref.read(compatListProvider.future);
      },
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
        SoftCard(
          key: const Key('compat_simple'),
          onTap: () => context.push('/simple-compat'),
          child: const Row(children: [
            Icon(Icons.favorite_border, color: AppColors.accent),
            SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('가볍게 보는 궁합', style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(height: 2),
                Text('띠·별자리·혈액형만 골라 바로 보기', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
              ]),
            ),
            Icon(Icons.chevron_right, color: AppColors.muted),
          ]),
        ),
        const SizedBox(height: 14),
        const _Label('나'),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final p in list)
            ChoiceChip(
              label: Text(p.nickname),
              selected: p.id == me.id,
              onSelected: (_) => setState(() {
                _meId = p.id;
                if (_partnerId == p.id) _partnerId = null;
              }),
            ),
        ]),
        const _Label('상대'),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final p in others)
            ChoiceChip(
              label: Text(p.nickname),
              selected: p.id == partner?.id,
              onSelected: (_) => setState(() => _partnerId = p.id),
            ),
          if (canAdd)
            ActionChip(
              key: const Key('compat_add_partner'),
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('상대 추가'),
              onPressed: _addPartner,
            ),
        ]),
        if (others.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('궁합을 보려면 상대의 출생정보를 먼저 추가해 주세요.', style: TextStyle(color: AppColors.muted)),
          ),
        const _Label('관계'),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final r in compatRelationKo.entries)
            ChoiceChip(
              label: Text(r.value),
              selected: _relation == r.key,
              onSelected: (_) => setState(() => _relation = r.key),
            ),
        ]),
        const SizedBox(height: 20),
        FilledButton(
          key: const Key('compat_run'),
          onPressed: partner == null || _busy ? null : () => _run(me.id, partner.id),
          child: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(partner == null ? '궁합 보기' : '${me.nickname} · ${partner.nickname} 궁합 보기'),
        ),
        const SectionTitle('최근 본 궁합'),
        const _RecentList(),
        const SizedBox(height: 20),
        const DisclaimerBanner(),
      ]),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
      );
}

class _RecentList extends ConsumerWidget {
  const _RecentList();

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(compatListProvider)) {
        AsyncData(:final value) when value.isEmpty =>
          const Text('아직 본 궁합이 없어요.', style: TextStyle(color: AppColors.muted)),
        AsyncData(:final value) => Column(children: [
            for (final c in value)
              Card(
                child: ListTile(
                  title: Text(c.nicknames.join(' · ')),
                  subtitle: Text(c.relationLabel),
                  trailing: Text('${c.score}점 · ${c.grade}',
                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                  onTap: () => context.push('/compat/${c.id}'),
                ),
              ),
          ]),
        AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(compatListProvider)),
        _ => const Loading(),
      };
}

/// 궁합 결과: 점수·등급·요약, 두 사람 요약, 잘 맞는 점·맞춰 갈 점, 산출 기준
class CompatResultScreen extends ConsumerWidget {
  const CompatResultScreen({super.key, required this.id});
  final String id;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    if (!await confirm(context, '궁합 결과 삭제', '이 궁합 결과를 지울까요?', ok: '삭제')) return;
    try {
      await ref.read(apiProvider).deleteCompatibility(id);
      ref.invalidate(compatListProvider);
      if (context.mounted) context.pop();
    } catch (e) {
      if (context.mounted) showSnack(context, e);
    }
  }

  Future<void> _save(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(apiProvider).saveCompatibility(id);
      ref.invalidate(savedListProvider);
      if (context.mounted) showSnack(context, '보관함에 저장했어요.');
    } catch (e) {
      if (context.mounted) showSnack(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(compatProvider(id));
    return Scaffold(
      appBar: AppBar(title: const Text('궁합 결과'), actions: [
        IconButton(
            tooltip: '공유하기',
            icon: const Icon(Icons.ios_share),
            onPressed: () {
              final v = c.value;
              if (v != null) SharePreviewScreen.open(context, ShareContent.compat(v));
            }),
        IconButton(
            tooltip: '보관함에 저장', icon: const Icon(Icons.bookmark_add_outlined), onPressed: () => _save(context, ref)),
        IconButton(tooltip: '삭제', icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context, ref)),
      ]),
      body: switch (c) {
        AsyncData(:final value) => CompatView(c: value, onUnlocked: () => ref.invalidate(compatProvider(id))),
        AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(compatProvider(id))),
        _ => const Loading(),
      },
    );
  }
}

/// 궁합 결과 본문. 보관함에서도 그대로 쓴다.
class CompatView extends StatelessWidget {
  const CompatView({super.key, required this.c, this.onUnlocked});
  final Compatibility c;
  final VoidCallback? onUnlocked;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
        _ScoreHeader(c: c),
        const SizedBox(height: 12),
        Row(children: [
          for (final (i, p) in c.people.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: _PersonCard(p: p)),
          ],
        ]),
        if (c.lock != null) ...[
          const SizedBox(height: 12),
          LockCard(lock: c.lock!, onUnlocked: onUnlocked),
        ] else ...[
          const SectionTitle('잘 맞는 점'),
          if (c.strengths.isEmpty)
            const Text('눈에 띄게 끌어 주는 부분은 적지만, 서로 노력하면 충분히 채울 수 있어요.',
                style: TextStyle(color: AppColors.muted))
          else
            for (final it in c.strengths) _ItemCard(it: it),
          const SectionTitle('맞춰 가면 좋은 점'),
          if (c.cautions.isEmpty)
            const Text('크게 부딪치는 부분이 보이지 않아요.', style: TextStyle(color: AppColors.muted))
          else
            for (final it in c.cautions) _ItemCard(it: it),
          if (c.notes.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final n in c.notes)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(10)),
                child: Text(n),
              ),
          ],
        ],
        const SectionTitle('이렇게 봤어요'),
        Text(c.basis, style: const TextStyle(color: AppColors.ink, height: 1.5)),
        const SizedBox(height: 20),
        DisclaimerBanner(text: c.disclaimer),
      ]);
}

class _ScoreHeader extends StatelessWidget {
  const _ScoreHeader({required this.c});
  final Compatibility c;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: AppColors.deepGradient,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(c.people.map((p) => p.nickname).join(' · '),
                  style: const TextStyle(color: AppColors.onDeepAccent, fontWeight: FontWeight.w700)),
            ),
            Text(c.relationLabel, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${c.score}',
                style: const TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w800, height: 1)),
            const Padding(
              padding: EdgeInsets.only(bottom: 4, left: 2),
              child: Text('점', style: TextStyle(color: Colors.white70)),
            ),
            const SizedBox(width: 10),
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
              child: Text('등급 ${c.grade}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 10),
          Text(c.summary, style: const TextStyle(color: Colors.white, height: 1.4)),
        ]),
      );
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({required this.p});
  final CompatPerson p;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.nickname, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 6),
            Text('일간 ${p.dayStem}(${elementKo[p.dayElement] ?? p.dayElement})'),
            Text('${p.animal}띠'),
          ]),
        ),
      );
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.it});
  final CompatItem it;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(it.good ? Icons.check_circle_outline : Icons.error_outline,
                  size: 18, color: it.good ? const Color(0xFF2E7D4F) : const Color(0xFFB4532A)),
              const SizedBox(width: 6),
              Expanded(child: Text(it.title, style: const TextStyle(fontWeight: FontWeight.w700))),
              Text(it.category, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ]),
            const SizedBox(height: 6),
            Text(it.text, style: const TextStyle(height: 1.45)),
          ]),
        ),
      );
}
