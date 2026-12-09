import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../compat/compat_screens.dart' show CompatView;
import '../fortune/fortune_screen.dart' show FortuneView;

/// 보관함: 저장한 운세·궁합 결과 목록. 밀어서 지운다.
class SavedListScreen extends ConsumerStatefulWidget {
  const SavedListScreen({super.key});

  @override
  ConsumerState<SavedListScreen> createState() => _SavedListScreenState();
}

class _SavedListScreenState extends ConsumerState<SavedListScreen> {
  // 밀어서 지운 항목은 서버 응답을 기다리지 않고 바로 목록에서 뺀다(Dismissible 규칙)
  final _removed = <String>{};

  Future<void> _delete(SavedBrief s) async {
    setState(() => _removed.add(s.id));
    try {
      await ref.read(apiProvider).deleteSaved(s.id);
      if (mounted) showSnack(context, '보관함에서 지웠어요.');
    } catch (e) {
      if (mounted) {
        setState(() => _removed.remove(s.id));
        showSnack(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('보관함')),
    body: switch (ref.watch(savedListProvider).whenData((l) => l.where((s) => !_removed.contains(s.id)).toList())) {
      AsyncData(:final value) when value.isEmpty => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            '저장한 결과가 없어요.\n운세나 궁합 화면 위쪽의 책갈피 버튼을 누르면 여기에 모여요.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, height: 1.5),
          ),
        ),
      ),
      AsyncData(:final value) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(savedListProvider);
          await ref.read(savedListProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            const Text('왼쪽으로 밀면 지울 수 있어요.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
            const SizedBox(height: 8),
            for (final s in value)
              Dismissible(
                key: ValueKey(s.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  color: const Color(0xFFB4532A),
                  child: const Icon(Icons.delete_outline, color: Colors.white),
                ),
                onDismissed: (_) => _delete(s),
                child: Card(
                  child: ListTile(
                    leading: Icon(
                      s.kind == 'compat' ? Icons.favorite_border : Icons.wb_sunny_outlined,
                      color: AppColors.navy,
                    ),
                    title: Text(s.title),
                    subtitle: Text('${s.subtitle} · ${DateFormat('M월 d일 저장').format(s.createdAt)}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/my/saved/${s.id}'),
                  ),
                ),
              ),
          ],
        ),
      ),
      AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(savedListProvider)),
      _ => const Loading(),
    },
  );
}

/// 저장한 결과 다시 보기. 저장 당시 모습 그대로 보여 준다.
class SavedDetailScreen extends ConsumerWidget {
  const SavedDetailScreen({super.key, required this.id});
  final String id;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    if (!await confirm(context, '보관함에서 삭제', '저장한 결과를 지울까요?', ok: '삭제')) return;
    try {
      await ref.read(apiProvider).deleteSaved(id);
      ref.invalidate(savedListProvider);
      if (context.mounted) context.pop();
    } catch (e) {
      if (context.mounted) showSnack(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(savedProvider(id));
    return Scaffold(
      appBar: AppBar(
        title: Text(item.value?.brief.title ?? '보관함'),
        actions: [
          IconButton(tooltip: '삭제', icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context, ref)),
        ],
      ),
      body: switch (item) {
        AsyncData(:final value) => _body(value),
        AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(savedProvider(id))),
        _ => const Loading(),
      },
    );
  }

  Widget _body(SavedItem s) {
    final saved = Container(
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(10)),
      child: Text('${s.brief.subtitle} · ${DateFormat('yyyy년 M월 d일').format(s.brief.createdAt)}에 저장한 결과예요.'),
    );
    if (s.compat != null) {
      return Column(
        children: [
          saved,
          Expanded(child: CompatView(c: s.compat!)),
        ],
      );
    }
    return ListView(
      children: [
        saved,
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: FortuneView(f: s.fortune!),
        ),
      ],
    );
  }
}
