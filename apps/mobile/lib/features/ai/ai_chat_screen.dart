import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_error.dart';
import '../../core/theme.dart';
import '../../models/ai.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../home/profile_chips.dart';

/// AI 사주 상담: 고른 프로필의 사주(서버 엔진이 계산한 결과)를 바탕으로 묻고 답한다.
/// 질문 하나마다 포인트를 쓰고, AI 가 답하지 못하면 서버가 포인트를 돌려준다.
class AiChatScreen extends ConsumerStatefulWidget {
  const AiChatScreen({super.key});

  @override
  ConsumerState<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends ConsumerState<AiChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  String? _chatId;
  String? _profileId; // 지금 대화가 어떤 프로필의 대화인지
  final List<AiMessage> _messages = [];
  String? _pending; // 답을 기다리는 질문
  bool _loadingChat = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _newChat() => setState(() {
        _chatId = null;
        _profileId = null;
        _messages.clear();
        _pending = null;
      });

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        }
      });

  Future<void> _openChat(AiChatBrief c) async {
    setState(() => _loadingChat = true);
    try {
      final chat = await ref.read(apiProvider).aiChat(c.id);
      ref.read(selectedProfileIdProvider.notifier).select(chat.profileId);
      setState(() {
        _chatId = chat.id;
        _profileId = chat.profileId;
        _messages
          ..clear()
          ..addAll(chat.messages);
      });
      _toBottom();
    } catch (e) {
      if (mounted) showSnack(context, e);
    } finally {
      if (mounted) setState(() => _loadingChat = false);
    }
  }

  Future<void> _send(Profile p, AiStatus s, [String? preset]) async {
    final q = (preset ?? _input.text).trim();
    if (q.isEmpty || _pending != null) return;
    if (s.nextPrice > 0 && s.balance < s.nextPrice) {
      await _needPoints(s.price, s.balance);
      return;
    }
    // 다른 사람으로 바꿨으면 새 대화로
    if (_profileId != null && _profileId != p.id) _newChat();
    setState(() {
      _pending = q;
      _input.clear();
    });
    _toBottom();
    try {
      final r = await ref.read(apiProvider).aiAsk(profileId: p.id, chatId: _chatId, question: q);
      if (!mounted) return;
      setState(() {
        _chatId = r.chatId;
        _profileId = p.id;
        _messages.addAll([r.question, r.answer]);
        _pending = null;
      });
      ref.invalidate(aiStatusProvider);
      ref.invalidate(aiChatsProvider(p.id));
      ref.invalidate(walletProvider);
      _toBottom();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _pending = null;
        if (_input.text.isEmpty) _input.text = q; // 다시 보낼 수 있게 되돌려 놓기
      });
      if (e.code == 'NOT_ENOUGH_POINTS') {
        await _needPoints(s.price, s.balance);
      } else if (e.code == 'AI_BUSY') {
        await confirm(context, '오늘 상담이 마감됐어요', e.message, ok: '알겠어요');
      } else {
        showSnack(context, e);
      }
      ref.invalidate(aiStatusProvider);
    } catch (e) {
      if (!mounted) return;
      setState(() => _pending = null);
      showSnack(context, e);
    }
  }

  Future<void> _needPoints(int price, int balance) async {
    final go = await confirm(context, '포인트가 모자라요',
        '질문 하나에 ${price}P가 들어요. 지금 ${balance}P가 있어요.\n충전하러 갈까요?', ok: '충전하러 가기');
    if (go && mounted) {
      await context.push('/my/points');
      ref.invalidate(aiStatusProvider);
    }
  }

  Future<void> _agree() async {
    try {
      await ref.read(apiProvider).aiConsent();
      ref.invalidate(aiStatusProvider);
    } catch (e) {
      if (mounted) showSnack(context, e);
    }
  }

  void _showHistory(Profile p) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (c) => Consumer(builder: (c, ref, _) {
          final list = ref.watch(aiChatsProvider(p.id));
          return SafeArea(
            child: switch (list) {
              AsyncData(:final value) when value.isEmpty => const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('아직 나눈 대화가 없어요.', textAlign: TextAlign.center),
                ),
              AsyncData(:final value) => ListView(shrinkWrap: true, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Text('${p.nickname}님 사주로 나눈 대화',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  for (final ch in value)
                    ListTile(
                      leading: const Icon(Icons.chat_bubble_outline_rounded),
                      title: Text(ch.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${ch.updatedAt.month}월 ${ch.updatedAt.day}일',
                          style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                      trailing: IconButton(
                        tooltip: '지우기',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          if (!await confirm(c, '대화 지우기', '이 대화를 지울까요? 되돌릴 수 없어요.', ok: '지우기')) return;
                          await ref.read(apiProvider).deleteAiChat(ch.id);
                          ref.invalidate(aiChatsProvider(p.id));
                          if (ch.id == _chatId) _newChat();
                        },
                      ),
                      onTap: () {
                        Navigator.pop(c);
                        _openChat(ch);
                      },
                    ),
                ]),
              AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(aiChatsProvider(p.id))),
              _ => const Loading(),
            },
          );
        }),
      );

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(aiStatusProvider);
    final p = ref.watch(selectedProfileProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI 사주 상담'),
        actions: [
          if (p != null && status.value?.available == true) ...[
            IconButton(tooltip: '지난 대화', icon: const Icon(Icons.history), onPressed: () => _showHistory(p)),
            IconButton(tooltip: '새 대화', icon: const Icon(Icons.add_comment_outlined), onPressed: _newChat),
          ],
        ],
      ),
      body: switch (status) {
        AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(aiStatusProvider)),
        AsyncData(:final value) when !value.available || !value.ready => const _Closed(),
        AsyncData(:final value) when !value.consent => _Consent(onAgree: _agree),
        AsyncData(:final value) when p != null => _chat(p, value),
        _ => const Loading(),
      },
    );
  }

  Widget _chat(Profile p, AiStatus s) {
    final switched = _profileId != null && _profileId != p.id;
    final empty = _messages.isEmpty && _pending == null;
    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: const ProfileChips()),
      if (s.testing)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: AppColors.peach, borderRadius: BorderRadius.circular(10)),
          child: Text(s.mode == 'beta' ? '먼저 써 보는 시험 상담이에요. 편하게 써 보시고 느낀 점을 알려 주세요.'
              : '운영자 시험 중: 아직 일반 회원에게는 보이지 않아요.', style: const TextStyle(fontSize: 12)),
        ),
      if (switched)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Text('${p.nickname}님으로 바꿨어요. 다음 질문부터 새 대화로 시작해요.',
              style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        ),
      Expanded(
        child: _loadingChat
            ? const Loading()
            : ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), children: [
                _Bubble(
                  mine: false,
                  text: '${p.nickname}님, 반가워요. 저는 달빛 선생이에요.\n'
                      '${p.nickname}님의 사주 여덟 글자와 대운·올해 운을 바탕으로 궁금한 것을 풀어 드릴게요. '
                      '편하게 물어봐 주세요.',
                ),
                if (empty || switched) ...[
                  const SizedBox(height: 4),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final q in s.suggestions)
                      ActionChip(label: Text(q, style: const TextStyle(fontSize: 12.5)), onPressed: () => _send(p, s, q)),
                  ]),
                ],
                if (!switched)
                  for (final m in _messages) _Bubble(mine: m.mine, text: m.content, muted: m.status != 'ok'),
                if (_pending != null) ...[
                  _Bubble(mine: true, text: _pending!),
                  const _Thinking(),
                ],
                const SizedBox(height: 8),
                const Text(
                  'AI 답변은 사주 풀이를 바탕으로 한 참고용이에요. 건강·법률·투자처럼 중요한 결정은 꼭 전문가와 상의해 주세요.',
                  style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                ),
              ]),
      ),
      _InputBar(
        controller: _input,
        busy: _pending != null,
        hint: s.freeLeft > 0
            ? '첫 질문은 무료예요 · 궁금한 것을 적어 주세요'
            : s.price > 0
                ? '질문 하나에 ${s.price}P · 지금 ${s.balance}P'
                : '궁금한 것을 적어 주세요',
        limitText: s.dailyLimit > 0 ? '오늘 ${s.usedToday}/${s.dailyLimit}' : null,
        onSend: () => _send(p, s),
      ),
    ]);
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.mine, required this.text, this.muted = false});
  final bool mine, muted;
  final String text;

  @override
  Widget build(BuildContext context) => Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * (mine ? .78 : .9)),
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: mine ? AppColors.accent : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(mine ? 18 : 4),
              bottomRight: Radius.circular(mine ? 4 : 18),
            ),
            boxShadow: mine ? null : AppColors.softShadow,
          ),
          child: SelectableText(
            text,
            style: TextStyle(
              height: 1.6,
              fontSize: 14.5,
              color: mine ? Colors.white : (muted ? AppColors.muted : AppColors.ink),
            ),
          ),
        ),
      );
}

class _Thinking extends StatelessWidget {
  const _Thinking();
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 10),
          Expanded(
            child: Text('사주를 살펴보며 답을 쓰고 있어요. 조금만 기다려 주세요…',
                style: TextStyle(fontSize: 13, color: AppColors.muted)),
          ),
        ]),
      );
}

class _InputBar extends StatelessWidget {
  const _InputBar({required this.controller, required this.busy, required this.hint, required this.onSend,
      this.limitText});
  final TextEditingController controller;
  final bool busy;
  final String hint;
  final String? limitText;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.line))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: TextField(
                key: const Key('ai_input'),
                controller: controller,
                enabled: !busy,
                minLines: 1,
                maxLines: 4,
                maxLength: 500,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: hint,
                  counterText: limitText ?? '',
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filled(
              key: const Key('ai_send'),
              tooltip: '보내기',
              onPressed: busy ? null : onSend,
              icon: const Icon(Icons.send_rounded),
            ),
          ]),
        ),
      );
}

class _Closed extends StatelessWidget {
  const _Closed();
  @override
  Widget build(BuildContext context) => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.chat_bubble_outline_rounded, size: 48, color: AppColors.accent),
            SizedBox(height: 12),
            Text('AI 사주 상담을 준비하고 있어요', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            SizedBox(height: 6),
            Text('곧 내 사주를 바탕으로 무엇이든 물어볼 수 있게 열어 드릴게요.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
          ]),
        ),
      );
}

class _Consent extends StatelessWidget {
  const _Consent({required this.onAgree});
  final VoidCallback onAgree;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(24), children: [
        const Icon(Icons.verified_user_outlined, size: 44, color: AppColors.accent),
        const SizedBox(height: 12),
        const Text('AI 상담을 시작하기 전에', textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        const SoftCard(
          child: Text(
            '답을 만들기 위해 질문과 사주 정보(성별, 만 나이, 사주 여덟 글자와 오행·대운 같은 풀이 자료)를 '
            'AI 회사 Anthropic(미국)의 서버로 보내요. 이름·생년월일·이메일은 보내지 않아요.\n\n'
            '• 보내는 곳: Anthropic, PBC (미국)\n'
            '• 쓰는 곳: AI 사주 상담 답변 만들기 (AI 학습에는 쓰지 않아요)\n'
            '• Anthropic 보관: 받은 날부터 30일 안에 지워요 (정책 위반 확인·법적 의무가 있으면 예외)\n'
            '• 대화 기록은 이 앱 서버에 남고, 대화를 지우거나 탈퇴하면 함께 지워져요.\n\n'
            '동의하지 않아도 다른 기능은 그대로 쓸 수 있어요.',
            style: TextStyle(height: 1.6),
          ),
        ),
        const SizedBox(height: 12),
        TextButton(onPressed: () => context.push('/terms/ai_transfer'), child: const Text('개인정보 국외 이전 안내 보기')),
        const SizedBox(height: 8),
        FilledButton(key: const Key('ai_agree'), onPressed: onAgree, child: const Text('동의하고 시작하기')),
      ]);
}
