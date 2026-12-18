import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../models/billing.dart';
import '../state/providers.dart';
import 'common.dart';

/// 잠긴 유료 풀이 자리에 보이는 카드. 포인트가 넉넉하면 바로 열고, 모자라면 충전 화면으로 간다.
/// onUnlocked: 연 뒤(또는 충전하고 돌아온 뒤) 풀이를 다시 불러온다.
class LockCard extends ConsumerStatefulWidget {
  const LockCard({super.key, required this.lock, this.onUnlocked});
  final LockInfo lock;
  final VoidCallback? onUnlocked;

  @override
  ConsumerState<LockCard> createState() => _LockCardState();
}

class _LockCardState extends ConsumerState<LockCard> {
  bool _busy = false;

  Future<void> _open() async {
    final l = widget.lock;
    final ok = await confirm(context, '${l.title} 열기',
        '${l.label}\n\n${l.price}포인트를 써서 열까요? 한 번 열면 다시 볼 때는 포인트가 들지 않아요.\n\n연 풀이에 쓴 포인트는 디지털 콘텐츠 특성상 환불되지 않아요.\n(지금 ${l.balance}P)',
        ok: '${l.price}P로 열기');
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final done = await ref.read(billingControllerProvider).unlock(l);
    if (!mounted) return;
    setState(() => _busy = false);
    final notice = ref.read(billingNoticeProvider);
    if (notice != null) showSnack(context, notice.text);
    if (done) widget.onUnlocked?.call();
  }

  Future<void> _charge() async {
    await context.push('/my/points');
    widget.onUnlocked?.call(); // 충전하고 돌아오면 잔액이 바뀌었으니 다시 불러온다
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.lock;
    return Container(
      key: Key('lock_${l.item}'),
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.lock_outline_rounded, color: AppColors.accentDeep),
          const SizedBox(width: 8),
          Expanded(
            child: Text(l.title,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink)),
          ),
          Text('${l.price}P',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.accentDeep)),
        ]),
        const SizedBox(height: 8),
        Text(l.label, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text(
          '${_pitch[l.item] ?? '더 깊은 풀이를 담았어요.'}\n'
          '${l.per} 한 번 열면, 다시 볼 때는 포인트가 들지 않아요.',
          style: const TextStyle(color: AppColors.ink, height: 1.5),
        ),
        const SizedBox(height: 14),
        Text('내 포인트 ${l.balance}P', style: const TextStyle(color: AppColors.muted)),
        const SizedBox(height: 8),
        if (l.affordable)
          FilledButton(
            key: const Key('lock_open'),
            onPressed: _busy ? null : _open,
            child: Text(_busy ? '여는 중…' : '${l.price}P로 열어 보기'),
          )
        else
          FilledButton(
            key: const Key('lock_charge'),
            onPressed: _charge,
            child: Text('포인트 충전하기 (${l.price - l.balance}P 모자라요)'),
          ),
      ]),
    );
  }
}

const _pitch = {
  'newyear': '올해 내 사주와 만나는 합·충, 신살과 귀인, 분야별 총평과 열두 달 흐름을 자세히 풀어 드려요.',
  'tojeong': '한 해의 바탕과 마무리, 계절마다 달라지는 흐름을 토정비결 괘로 차근차근 풀어 드려요.',
  'reading': '타고난 기질과 오행, 용신·격국·십성·신살, 인생 흐름과 대운까지 자세히 풀어 드려요.',
  'lifetime': '타고난 성향과 재물·애정·직장·건강의 평생 경향, 10년마다 바뀌는 큰 흐름을 풀어 드려요.',
  'compat': '두 사람이 잘 맞는 점과 맞춰 가면 좋은 점을 하나하나 자세히 풀어 드려요.',
  'taeil': '앞으로 두 달 가운데 이 일에 가장 좋은 날 다섯과 피하면 좋은 날, 날짜별 점수를 골라 드려요.',
  'tarot_deep': '열 장의 카드로 지금 상황, 가로막는 것, 속마음, 주변과 결과까지 깊게 풀어 드려요. 오늘 하루는 몇 번이든 다시 뽑을 수 있어요.',
};
