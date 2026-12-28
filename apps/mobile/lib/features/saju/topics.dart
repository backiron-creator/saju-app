// 사주 풀이 주제: 요약 화면(사주 탭)에서 고르고, 주제마다 색이 다른 화면으로 따로 연다.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ganji.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../models/reading.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'reading_view.dart';

enum SajuTopic {
  person('나는 어떤 사람', Icons.face_retouching_natural, Color(0xFF7C5CE0)),
  elements('다섯 기운의 균형', Icons.donut_large, Color(0xFF2F9E6B)),
  power('나에게 힘이 되는 기운', Icons.bolt, Color(0xFFD9772B)),
  talent('재능과 일', Icons.workspace_premium_outlined, Color(0xFF3B6FD4)),
  stages('인생 흐름', Icons.route_outlined, Color(0xFF1F8A99)),
  special('특별한 기운과 글자 사이', Icons.auto_awesome_outlined, Color(0xFFB1489B)),
  fun('잘 맞는 사람과 음식', Icons.restaurant_outlined, Color(0xFFC94F5C)),
  letters('여덟 글자 자세히', Icons.table_chart_outlined, Color(0xFF4A3F78));

  const SajuTopic(this.title, this.icon, this.color);
  final String title;
  final IconData icon;
  final Color color;

  bool available(SajuReading r) => switch (this) {
    SajuTopic.fun => r.fun != null,
    SajuTopic.letters => r.chart != null || r.positions.isNotEmpty,
    _ => true,
  };

  /// 요약 화면에 보이는 한 줄
  String summary(SajuReading r) => switch (this) {
    SajuTopic.person => r.fun?.name ?? '${r.dayMasterElement} 기운을 타고난 사람',
    SajuTopic.elements => [
      if (r.strongElements.isNotEmpty) '${r.strongElements.map((e) => e.title).join('·')} 많음',
      if (r.lackElements.isNotEmpty) '${r.lackElements.map((e) => e.title).join('·')} 부족' else '빠진 기운 없음',
    ].join(', '),
    SajuTopic.power => '${r.yongElement}(${r.yongHanja}) 기운 · ${r.gaeun['direction']} · ${r.gaeun['color']}',
    SajuTopic.talent => r.strongGroups.isEmpty
        ? '타고난 그릇과 재능'
        : '두드러진 힘: ${r.strongGroups.map((g) => (g.sub ?? g.title).split('·').first).join(', ')}',
    SajuTopic.stages => '초년 · 청년 · 중년 · 말년',
    SajuTopic.special => r.shinsal.isEmpty ? '치우침이 적은 담백한 사주' : '${r.shinsal.length}가지 기운이 있어요',
    SajuTopic.fun => '${r.fun?.goodAnimals.join(' · ')}와 잘 맞아요',
    SajuTopic.letters => '만세력 표와 자리마다의 뜻',
  };

  Widget body(SajuReading r, SajuResult s) => switch (this) {
    SajuTopic.person => PersonSection(r: r),
    SajuTopic.elements => ElementsSection(r: r, s: s),
    SajuTopic.power => PowerSection(r: r),
    SajuTopic.talent => TalentSection(r: r),
    SajuTopic.stages => StagesSection(r: r),
    SajuTopic.special => SpecialSection(r: r),
    SajuTopic.fun => FunCards(f: r.fun!),
    SajuTopic.letters => LettersSection(r: r),
  };
}

/// 요약 화면의 '자세히 보기' 목록
class TopicList extends StatelessWidget {
  const TopicList({super.key, required this.r});
  final SajuReading r;

  @override
  Widget build(BuildContext context) {
    final topics = SajuTopic.values.where((t) => t.available(r)).toList();
    return SoftCard(
      key: const Key('saju_topics'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(children: [
        for (final (i, t) in topics.indexed) ...[
          if (i > 0) const Divider(height: 1, indent: 68, endIndent: 16),
          ListTile(
            key: Key('topic_${t.name}'),
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: t.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(t.icon, color: t.color, size: 22),
            ),
            title: Text(t.title),
            subtitle: Text(t.summary(r), maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
            onTap: () => context.push('/saju/read/${t.name}'),
          ),
        ],
      ]),
    );
  }
}

/// 주제 하나를 한 화면으로. 위쪽 색과 그림이 주제마다 달라 화면이 바뀐 것이 바로 보인다.
class TopicScreen extends ConsumerWidget {
  const TopicScreen({super.key, required this.name});
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topic = SajuTopic.values.where((t) => t.name == name).firstOrNull ?? SajuTopic.person;
    final p = ref.watch(selectedProfileProvider);
    final saju = p == null ? null : ref.watch(sajuProvider(p.id));
    final reading = p == null ? null : ref.watch(readingProvider(p.id));
    final r = reading?.value, s = saju?.value;
    final error = reading?.error ?? saju?.error;
    return Scaffold(
      backgroundColor: Color.alphaBlend(topic.color.withValues(alpha: 0.06), Colors.white),
      appBar: AppBar(
        backgroundColor: topic.color,
        foregroundColor: Colors.white,
        shape: const Border(),
        title: Text(topic.title, style: const TextStyle(color: Colors.white)),
      ),
      body: r != null && s != null && topic.available(r)
          ? _body(context, topic, r, s, p!.nickname)
          : error != null
              ? ErrorView(error, onRetry: () {
                  ref.invalidate(sajuProvider(p!.id));
                  ref.invalidate(readingProvider(p.id));
                })
              : p == null || (r != null && s != null)
                  ? const Center(child: Text('보여 드릴 풀이가 없어요.'))
                  : const Loading(),
    );
  }

  Widget _body(BuildContext context, SajuTopic topic, SajuReading r, SajuResult s, String nickname) {
    final topics = SajuTopic.values.where((t) => t.available(r)).toList();
    final i = topics.indexOf(topic);
    final next = i + 1 < topics.length ? topics[i + 1] : null;
    return ListView(padding: EdgeInsets.zero, children: [
      Container(
        color: topic.color,
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$nickname님', style: const TextStyle(color: Colors.white, fontSize: 13)),
              const SizedBox(height: 2),
              Text(topic.summary(r),
                  key: const Key('topic_summary'),
                  style: const TextStyle(color: Colors.white, fontSize: 19, height: 1.35, fontWeight: FontWeight.w800)),
            ]),
          ),
          const SizedBox(width: 12),
          Icon(topic.icon, color: Colors.white.withValues(alpha: 0.85), size: 40),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          topic.body(r, s),
          if (topic == SajuTopic.stages) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () => context.push('/saju/daeun'),
              icon: const Icon(Icons.timeline),
              label: const Text('10년마다의 흐름 보기'),
            ),
          ],
          if (topic == SajuTopic.letters) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => context.push('/saju/detail'),
              icon: const Icon(Icons.search),
              label: const Text('글자 속 숨은 기운 보기'),
            ),
          ],
          const SizedBox(height: 20),
          if (next != null)
            FilledButton(
              key: const Key('topic_next'),
              style: FilledButton.styleFrom(backgroundColor: next.color),
              onPressed: () => context.pushReplacement('/saju/read/${next.name}'),
              child: Text('다음: ${next.title}'),
            ),
          TextButton(
            key: const Key('topic_back'),
            onPressed: () => context.canPop() ? context.pop() : context.go('/saju'),
            child: const Text('요약으로 돌아가기'),
          ),
          const SizedBox(height: 8),
          Text(r.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.5)),
        ]),
      ),
    ]);
  }
}

/// 요약 맨 위: 나를 닮은 캐릭터와 한 줄
class SummaryHero extends StatelessWidget {
  const SummaryHero({super.key, required this.nickname, required this.s, this.r});
  final String nickname;
  final SajuResult s;
  final SajuReading? r;

  @override
  Widget build(BuildContext context) {
    // '큰 나무(甲木). 곧게 위로 …' → 한자를 뺀 짧은 비유
    final blurb = (dayMasterBlurb[s.dayMasterStem] ?? '').replaceAll(RegExp(r'\([^)]*\)'), '');
    final dot = blurb.indexOf('. ');
    final image = dot < 0 ? blurb : blurb.substring(0, dot);
    final line = dot < 0 ? '' : blurb.substring(dot + 2).replaceAll('기운을 상징해요', '기운을 타고났어요');
    return SoftCard(
      key: const Key('saju_hero'),
      gradient: AppColors.heroGradient,
      padding: const EdgeInsets.all(20),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$nickname님은', style: const TextStyle(fontSize: 13.5, color: AppColors.navyLight)),
            const SizedBox(height: 4),
            Text(r?.fun?.name ?? image,
                style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, height: 1.25)),
            const SizedBox(height: 8),
            Text(r?.fun == null ? line : '$image 같은 사람이에요. $line',
                style: const TextStyle(fontSize: 14, height: 1.5)),
          ]),
        ),
      ]),
    );
  }
}

/// 요약 네 칸: 강한 기운 · 채울 기운 · 힘이 되는 기운 · 지금 10년
class SummaryTiles extends StatelessWidget {
  const SummaryTiles({super.key, required this.r});
  final SajuReading r;

  @override
  Widget build(BuildContext context) {
    final now = r.daeun.where((d) => d.current).firstOrNull;
    final strong = r.strongElements.map((e) => e.title).toList();
    final lack = r.lackElements.map((e) => e.title).toList();
    String power(List<String> e) => e.length == 1 ? elementPower[e.first] ?? '' : '여러 기운이 함께 있어요';
    Widget tile(String key, String label, String value, String sub, Color color, String to) => Expanded(
      child: SoftCard(
        key: Key('tile_$key'),
        padding: const EdgeInsets.all(14),
        onTap: () => context.push(to),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(height: 4),
          Text(sub, style: const TextStyle(fontSize: 12.5, height: 1.4)),
        ]),
      ),
    );
    Widget pair(Widget a, Widget b) => IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(width: 12), b]),
    );
    return Column(children: [
      pair(
        tile('strong', '가장 강한 기운', strong.join('·'), power(strong), AppColors.ink,
            '/saju/read/elements'),
        tile('lack', '채우면 좋은 기운', lack.isEmpty ? '고루 있어요' : lack.join('·'),
            lack.isEmpty ? '빠진 기운이 없어요' : power(lack), AppColors.ink, '/saju/read/elements'),
      ),
      const SizedBox(height: 12),
      pair(
        tile('power', '나에게 힘이 되는 기운', '${r.yongElement}(${r.yongHanja})', elementPower[r.yongElement] ?? '',
            SajuTopic.power.color, '/saju/read/power'),
        tile(
          'now',
          '지금 지나는 10년',
          now == null ? '흐름 보기' : '${now.age}~${(now.age ?? 0) + 9}세',
          switch (now?.luck) { 'good' => '힘이 되는 때예요', 'bad' => '쉬어 가며 다지는 때예요', _ => '고르게 흘러가는 때예요' },
          SajuTopic.stages.color,
          '/saju/daeun',
        ),
      ),
    ]);
  }
}
