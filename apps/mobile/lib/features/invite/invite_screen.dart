import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../models/billing.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// 친구에게 보낼 글. 설치 주소는 플레이스토어(앱 ID).
String inviteMessage(InviteInfo i) =>
    '${AppConfig.appName}에서 오늘 운세랑 내 사주 같이 봐요 🌙\n'
    '가입하고 ${i.days}일 안에 초대 코드 ${i.code} 를 넣으면 ${i.inviteePoints}포인트를 받아요.\n'
    'https://play.google.com/store/apps/details?id=app.saju.saju_app';

/// 글 보내기. 테스트에서는 바꿔 끼운다.
final textSharerProvider = Provider<Future<void> Function(String)>(
    (ref) => (text) async => SharePlus.instance.share(ShareParams(text: text)));

/// 마이 > 친구 초대: 내 코드 보내기, 친구 코드 넣기
class InviteScreen extends ConsumerWidget {
  const InviteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('친구 초대')),
        body: switch (ref.watch(inviteProvider)) {
          AsyncData(:final value) => _Body(value),
          AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(inviteProvider)),
          _ => const Center(child: CircularProgressIndicator()),
        },
      );
}

class _Body extends ConsumerWidget {
  const _Body(this.i);
  final InviteInfo i;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListView(padding: const EdgeInsets.all(20), children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(20)),
          child: Column(children: [
            Text('친구가 내 코드로 시작하면\n나는 ${i.inviterPoints}P, 친구는 ${i.inviteePoints}P',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.45)),
            const SizedBox(height: 18),
            const Text('내 초대 코드', style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 6),
            SelectableText(i.code,
                key: const Key('invite_code'),
                style: const TextStyle(
                    fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 6, color: AppColors.accentDeep)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: i.code));
                    showSnack(context, '초대 코드를 복사했어요.');
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('복사'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  key: const Key('invite_share'),
                  onPressed: () => ref.read(textSharerProvider)(inviteMessage(i)),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: const Text('보내기'),
                ),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        SoftCard(
          child: Row(children: [
            Expanded(child: _Stat('초대한 친구', '${i.invitedCount}명')),
            Expanded(child: _Stat('받은 포인트', '${i.earnedPoints}P')),
          ]),
        ),
        if (i.canRedeem) ...[
          const SectionTitle('친구에게 초대받았나요?'),
          _RedeemBox(i),
        ] else if (i.redeemed)
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Text('친구 초대 코드를 이미 넣었어요.', style: TextStyle(color: AppColors.muted)),
          ),
        const SizedBox(height: 20),
        Text(
          '· 친구가 가입하고 ${i.days}일 안에 내 코드를 넣어야 해요. 코드는 한 사람에 한 번만 넣을 수 있어요.\n'
          '· 초대 포인트는 한 달에 ${i.monthlyCap}명까지 받을 수 있어요.\n'
          '· 초대로 받은 포인트는 무료 포인트라 환불되지 않아요.\n'
          '· 같은 사람이 여러 계정을 만드는 등 부정한 방법으로 받은 포인트는 회수할 수 있어요.',
          style: const TextStyle(fontSize: 13, color: AppColors.muted, height: 1.6),
        ),
      ]);
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      ]);
}

class _RedeemBox extends ConsumerStatefulWidget {
  const _RedeemBox(this.i);
  final InviteInfo i;
  @override
  ConsumerState<_RedeemBox> createState() => _RedeemBoxState();
}

class _RedeemBoxState extends ConsumerState<_RedeemBox> {
  final _code = TextEditingController();
  bool _busy = false;

  Future<void> _submit() async {
    if (_code.text.trim().length < 4) return showSnack(context, '초대 코드를 넣어 주세요.');
    setState(() => _busy = true);
    try {
      final msg = await ref.read(apiProvider).redeemInvite(_code.text.trim());
      ref.invalidate(inviteProvider);
      ref.invalidate(walletProvider);
      if (mounted) showSnack(context, msg);
    } catch (e) {
      if (mounted) showSnack(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: TextField(
            key: const Key('invite_input'),
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: '친구 초대 코드',
              helperText: widget.i.redeemUntil == null
                  ? null
                  : '${widget.i.redeemUntil!.month}월 ${widget.i.redeemUntil!.day}일까지 넣으면 ${widget.i.inviteePoints}P',
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 88, // 테마의 버튼은 가로를 꽉 채우므로 줄 안에서는 폭을 정한다
          child: FilledButton(
            key: const Key('invite_redeem'),
            onPressed: _busy ? null : _submit,
            child: const Text('받기'),
          ),
        ),
      ]);
}
