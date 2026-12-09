import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// 꿈해몽: 키워드 검색과 분류별 목록. 항목을 누르면 풀이가 펼쳐진다.
class DreamScreen extends ConsumerStatefulWidget {
  const DreamScreen({super.key});

  @override
  ConsumerState<DreamScreen> createState() => _DreamScreenState();
}

class _DreamScreenState extends ConsumerState<DreamScreen> {
  final _ctrl = TextEditingController();
  String _q = '';
  String? _category;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _search() => setState(() {
    _q = _ctrl.text.trim();
    if (_q.isNotEmpty) _category = null;
  });

  @override
  Widget build(BuildContext context) {
    final query = (q: _q, category: _category);
    final res = ref.watch(dreamsProvider(query));
    final cats = res.value?.categories ?? const ['동물', '사람', '자연', '물건', '행동', '장소'];
    return Scaffold(
      appBar: AppBar(title: const Text('꿈해몽')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          TextField(
            key: const Key('dream_search'),
            controller: _ctrl,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              hintText: '꿈에 나온 것을 적어 보세요 (예: 돼지, 물, 이빨)',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(tooltip: '찾기', icon: const Icon(Icons.arrow_forward), onPressed: _search),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in cats)
                ChoiceChip(
                  label: Text(c),
                  selected: _category == c,
                  onSelected: (on) => setState(() {
                    _category = on ? c : null;
                    _q = '';
                    _ctrl.clear();
                  }),
                ),
            ],
          ),
          const SizedBox(height: 10),
          switch (res) {
            AsyncData(:final value) =>
              value.items.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        _q.isEmpty ? '아직 준비된 꿈풀이가 없어요.' : "'$_q' 꿈풀이를 찾지 못했어요. 다른 낱말로 찾아보세요.",
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final d in value.items)
                          Card(
                            child: ExpansionTile(
                              key: Key('dream_${d.keyword}'),
                              title: Text('${d.keyword} 꿈', style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text(d.category, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                              expandedAlignment: Alignment.centerLeft,
                              children: [Text(d.text, style: const TextStyle(height: 1.5))],
                            ),
                          ),
                        const SizedBox(height: 8),
                        Text(value.disclaimer, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                      ],
                    ),
            AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(dreamsProvider(query))),
            _ => const Loading(),
          },
          const SizedBox(height: 4),
          Icon(Icons.nights_stay_outlined, color: AppColors.gold.withValues(alpha: .5)),
        ],
      ),
    );
  }
}
