import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../models/billing.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

final _won = NumberFormat('#,###', 'ko_KR');
final _when = DateFormat('M월 d일 HH:mm', 'ko_KR');

/// 마이 > 포인트: 잔액, 충전(구글 결제), 유료 풀이 가격표, 공짜 포인트, 내역
class PointsScreen extends ConsumerStatefulWidget {
  const PointsScreen({super.key});

  @override
  ConsumerState<PointsScreen> createState() => _PointsScreenState();
}

class _PointsScreenState extends ConsumerState<PointsScreen> {
  @override
  void initState() {
    super.initState();
    ref.read(billingControllerProvider).start();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(billingNoticeProvider, (_, n) {
      if (n != null) showSnack(context, n.text);
    });
    final catalog = ref.watch(catalogProvider);
    final wallet = ref.watch(walletProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('포인트')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(walletProvider);
          ref.invalidate(catalogProvider);
          await ref.read(walletProvider.future);
        },
        child: switch ((catalog, wallet)) {
          (AsyncData(value: final c), AsyncData(value: final w)) => _Body(c: c, w: w),
          (AsyncError(:final error), _) || (_, AsyncError(:final error)) => ErrorView(error, onRetry: () {
              ref.invalidate(walletProvider);
              ref.invalidate(catalogProvider);
            }),
          _ => const Loading(),
        },
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.c, required this.w});
  final Catalog c;
  final Wallet w;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prices = ref.watch(storePricesProvider).value ?? const {};
    final billing = ref.read(billingControllerProvider);
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
      Container(
        key: const Key('points_balance'),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(gradient: AppColors.deepGradient, borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('내 포인트', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 4),
          Text('${_won.format(w.balance)}P',
              style: const TextStyle(color: AppColors.onDeepAccent, fontSize: 30, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('충전한 포인트 ${w.paid}P · 받은 포인트 ${w.bonus}P',
              style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ]),
      ),
      if (!c.paywall) ...[
        const SizedBox(height: 12),
        const _Info('지금은 모든 풀이를 포인트 없이 볼 수 있어요. 유료 풀이가 시작되면 모아 둔 포인트로 열 수 있어요.'),
      ],
      const SectionTitle('충전하기'),
      if (!c.googleReady)
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: _Info('결제 준비 중이에요. 곧 충전할 수 있게 열어 드릴게요.'),
        ),
      for (final p in c.products)
        Card(
          key: Key('product_${p.id}'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(p.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    if (p.badge != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.peach, borderRadius: BorderRadius.circular(8)),
                        child: Text(p.badge!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ]),
                  if (c.canTest && AppConfig.showTestCharge)
                    TextButton(
                      key: Key('test_${p.id}'),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32)),
                      onPressed: () => billing.testBuy(p),
                      child: const Text('운영자 시험 충전(돈 안 나감)'),
                    ),
                ]),
              ),
              SizedBox(
                width: 110,
                child: FilledButton(
                  onPressed: c.googleReady ? () => billing.buy(p) : null,
                  child: Text(prices[p.id] ?? '${_won.format(p.priceKrw)}원'),
                ),
              ),
            ]),
          ),
        ),
      const SectionTitle('포인트로 여는 풀이'),
      for (final it in c.items)
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(it.label, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(it.per),
          trailing: Text('${it.price}P', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.accentDeep)),
        ),
      const SizedBox(height: 4),
      const _Info('오늘·주간·월간 운세, 신년 총운, 띠·별자리, 타로, 꿈해몽, 궁합 점수는 언제나 무료예요.'),
      const SectionTitle('포인트 받는 법'),
      _Info([
        if ((c.bonus['welcome'] ?? 0) > 0) '처음 오신 분께 ${c.bonus['welcome']}P를 드려요.',
        if ((c.bonus['attendance'] ?? 0) > 0) '출석하면 하루 ${c.bonus['attendance']}P를 드려요.',
        if ((c.bonus['streak_every'] ?? 0) > 0 && (c.bonus['streak_bonus'] ?? 0) > 0)
          '${c.bonus['streak_every']}일 연속 출석할 때마다 ${c.bonus['streak_bonus']}P를 더 드려요.',
        if ((c.bonus['invite_inviter'] ?? 0) > 0)
          '친구가 내 초대 코드로 시작하면 ${c.bonus['invite_inviter']}P를 드려요(마이 > 친구 초대).',
      ].join('\n')),
      if (w.unlocks.isNotEmpty) ...[
        const SectionTitle('열어 본 풀이'),
        for (final u in w.unlocks)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: const Icon(Icons.lock_open_rounded, color: AppColors.accent),
            title: Text(u.label),
            subtitle: Text(_when.format(u.at)),
          ),
      ],
      const SectionTitle('포인트 내역'),
      if (w.history.isEmpty)
        const Text('아직 내역이 없어요.', style: TextStyle(color: AppColors.muted))
      else
        for (final h in w.history)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(h.memo.isEmpty ? h.kind : h.memo),
            subtitle: Text(_when.format(h.at)),
            trailing: Text('${h.points > 0 ? '+' : ''}${h.points}P',
                style: TextStyle(fontWeight: FontWeight.w700, color: h.points >= 0 ? AppColors.high : AppColors.ink)),
          ),
      const SizedBox(height: 16),
      const Text(
        '충전한 포인트는 결제 후 7일 안에, 쓰지 않은 만큼 고객센터로 환불을 요청할 수 있어요. '
        '연 풀이에 쓴 포인트와 출석·가입으로 받은 포인트는 환불되지 않아요. 결제는 구글 플레이로 처리돼요.',
        style: TextStyle(fontSize: 12, color: AppColors.muted, height: 1.5),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          key: const Key('refund_policy'),
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: () => context.push('/terms/refund'),
          child: const Text('유료 서비스·환불 정책 보기'),
        ),
      ),
    ]);
  }
}

class _Info extends StatelessWidget {
  const _Info(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: const TextStyle(height: 1.5)),
      );
}
