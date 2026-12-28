import 'package:material_ui/material_ui.dart';

import '../../core/terms.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

/// 사주 용어 풀이: 찾기 + 묶음별 목록
class WordsScreen extends StatefulWidget {
  const WordsScreen({super.key});

  @override
  State<WordsScreen> createState() => _WordsScreenState();
}

class _WordsScreenState extends State<WordsScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.trim();
    final hits = sajuTerms.where((t) => q.isEmpty || t.name.contains(q) || t.easy.contains(q) || t.desc.contains(q));
    return Scaffold(
      appBar: AppBar(title: const Text('사주 용어 풀이')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 32), children: [
        TextField(
          key: const Key('words_search'),
          onChanged: (v) => setState(() => _q = v),
          decoration: const InputDecoration(hintText: '용어 찾기 (예: 용신, 대운)', prefixIcon: Icon(Icons.search)),
        ),
        if (hits.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Text('찾는 용어가 없어요.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
          ),
        for (final g in termGroups)
          if (hits.where((t) => t.group == g).toList() case final list when list.isNotEmpty) ...[
            SectionTitle(g),
            SoftCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, t) in list.indexed) ...[
                  if (i > 0) const Divider(height: 24),
                  Text(t.easy, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                  Text(t.hanja == null ? t.name : '${t.name} (${t.hanja})',
                      style: const TextStyle(fontSize: 13, color: AppColors.accentDeep, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(t.desc, style: const TextStyle(height: 1.55, fontSize: 14)),
                ],
              ]),
            ),
          ],
      ]),
    );
  }
}
