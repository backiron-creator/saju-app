import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_error.dart';
import '../../core/config.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// 고객센터: 자주 묻는 질문(분류별로 펼쳐 보기) + 1:1 문의로 가는 길
class SupportScreen extends ConsumerWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('고객센터')),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
          Card(
            color: AppColors.accent,
            child: ListTile(
              key: const Key('support_inquiries'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: const Icon(Icons.forum_outlined, color: Colors.white),
              title: const Text('1:1 문의', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              subtitle: const Text('궁금한 점이나 오류를 남기면 답변을 드려요', style: TextStyle(color: Colors.white70)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white70),
              onTap: () => context.push('/my/support/inquiries'),
            ),
          ),
          if (_supportEmail(ref) case final email?)
            ListTile(
              leading: const Icon(Icons.mail_outline),
              title: const Text('메일 문의'),
              subtitle: Text(email),
              onTap: () {
                Clipboard.setData(ClipboardData(text: email));
                showSnack(context, '메일 주소를 복사했어요.');
              },
            ),
          const SectionTitle('자주 묻는 질문'),
          switch (ref.watch(faqsProvider)) {
            AsyncData(:final value) when value.isEmpty =>
              const Text('아직 등록된 질문이 없어요.', style: TextStyle(color: AppColors.muted)),
            AsyncData(:final value) => _FaqList(faqs: value),
            AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(faqsProvider)),
            _ => const Loading(),
          },
        ]),
      );
}

/// 빌드 때 넣은 주소가 먼저, 없으면 운영자 웹 > 사업자 정보의 고객센터 이메일.
String? _supportEmail(WidgetRef ref) {
  if (AppConfig.supportEmail.isNotEmpty) return AppConfig.supportEmail;
  final email = ref.watch(businessInfoProvider).value?['email'] ?? '';
  return email.isEmpty ? null : email;
}

class _FaqList extends StatelessWidget {
  const _FaqList({required this.faqs});
  final List<Faq> faqs;

  @override
  Widget build(BuildContext context) {
    // 서버가 준 순서를 지키면서 분류별로 묶는다
    final groups = <String, List<Faq>>{};
    for (final f in faqs) {
      groups.putIfAbsent(f.category, () => []).add(f);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final g in groups.entries) ...[
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Text(g.key, style: const TextStyle(fontSize: 13, color: AppColors.muted, fontWeight: FontWeight.w700)),
        ),
        Card(
          child: Column(children: [
            for (final f in g.value)
              ExpansionTile(
                title: Text(f.question),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedAlignment: Alignment.centerLeft,
                children: [Text(f.answer, style: const TextStyle(height: 1.5))],
              ),
          ]),
        ),
      ],
    ]);
  }
}

/// 내 문의 목록
class InquiriesScreen extends ConsumerWidget {
  const InquiriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('1:1 문의')),
        floatingActionButton: FloatingActionButton.extended(
          key: const Key('inquiry_new'),
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          onPressed: () => context.push('/my/support/inquiries/new'),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('문의하기'),
        ),
        body: switch (ref.watch(inquiriesProvider)) {
          AsyncData(:final value) when value.isEmpty => const Center(
              child: Text('남긴 문의가 없어요.', style: TextStyle(color: AppColors.muted)),
            ),
          AsyncData(:final value) => RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(inquiriesProvider);
                await ref.read(inquiriesProvider.future);
              },
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
                for (final i in value)
                  Card(
                    child: ListTile(
                      title: Text(i.title),
                      subtitle: Text('${i.category} · ${DateFormat('yyyy.MM.dd').format(i.createdAt)}'),
                      trailing: _StatusBadge(answered: i.answered),
                      onTap: () => context.push('/my/support/inquiries/${i.id}'),
                    ),
                  ),
              ]),
            ),
          AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(inquiriesProvider)),
          _ => const Loading(),
        },
      );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.answered});
  final bool answered;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: answered ? const Color(0xFFDCF3E6) : AppColors.goldSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(answered ? '답변 완료' : '답변 대기',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: answered ? const Color(0xFF2E7D4F) : const Color(0xFF8A6A1F))),
      );
}

/// 문의 남기기
class InquiryFormScreen extends ConsumerStatefulWidget {
  const InquiryFormScreen({super.key});

  @override
  ConsumerState<InquiryFormScreen> createState() => _InquiryFormScreenState();
}

class _InquiryFormScreenState extends ConsumerState<InquiryFormScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _category = inquiryCategories.first;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final title = _title.text.trim(), body = _body.text.trim();
    if (title.isEmpty || body.isEmpty) {
      setState(() => _error = '제목과 내용을 입력해 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(apiProvider).createInquiry(_category, title, body);
      ref.invalidate(inquiriesProvider);
      if (!mounted) return;
      showSnack(context, '문의를 남겼어요. 답변이 오면 내 문의에서 볼 수 있어요.');
      context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('문의하기')),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
            const Text('분류', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final c in inquiryCategories)
                ChoiceChip(label: Text(c), selected: _category == c, onSelected: (_) => setState(() => _category = c)),
            ]),
            const SizedBox(height: 16),
            TextField(
              key: const Key('inquiry_title'),
              controller: _title,
              maxLength: 200,
              decoration: const InputDecoration(labelText: '제목', counterText: ''),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('inquiry_body'),
              controller: _body,
              maxLength: 3000,
              minLines: 6,
              maxLines: 12,
              decoration: const InputDecoration(labelText: '내용', alignLabelWithHint: true),
            ),
            const SizedBox(height: 4),
            const Text('주민등록번호, 계좌번호 같은 민감한 정보는 적지 말아 주세요.',
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.low)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('inquiry_send'),
              onPressed: _busy ? null : _send,
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('보내기'),
            ),
          ]),
        ),
      );
}

/// 문의 하나: 내가 쓴 내용과 답변
class InquiryDetailScreen extends ConsumerWidget {
  const InquiryDetailScreen({super.key, required this.id});
  final int id;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    if (!await confirm(context, '문의 삭제', '이 문의를 지울까요? 답변도 함께 지워져요.', ok: '삭제')) return;
    try {
      await ref.read(apiProvider).deleteInquiry(id);
      ref.invalidate(inquiriesProvider);
      if (context.mounted) context.pop();
    } catch (e) {
      if (context.mounted) showSnack(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('내 문의'), actions: [
          IconButton(tooltip: '삭제', icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context, ref)),
        ]),
        body: switch (ref.watch(inquiryProvider(id))) {
          AsyncData(:final value) => _body(value),
          AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(inquiryProvider(id))),
          _ => const Loading(),
        },
      );

  Widget _body(Inquiry i) {
    final fmt = DateFormat('yyyy.MM.dd HH:mm');
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
      Row(children: [
        Expanded(child: Text(i.category, style: const TextStyle(color: AppColors.muted))),
        _StatusBadge(answered: i.answered),
      ]),
      const SizedBox(height: 6),
      Text(i.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      Text(fmt.format(i.createdAt), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
      const SizedBox(height: 12),
      Text(i.body, style: const TextStyle(height: 1.5)),
      const Divider(height: 32),
      if (i.answered) ...[
        const Text('답변', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(12)),
          child: Text(i.answer!, style: const TextStyle(height: 1.5)),
        ),
        if (i.answeredAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(fmt.format(i.answeredAt!), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ),
      ] else
        const Text('아직 답변을 준비 중이에요. 답변이 오면 여기에 보여요.', style: TextStyle(color: AppColors.muted)),
    ]);
  }
}
