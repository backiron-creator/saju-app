import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// 서버 services/simple_compat.py KINDS 와 같은 순서
const simpleCompatOptions = {
  'tti': ['쥐', '소', '호랑이', '토끼', '용', '뱀', '말', '양', '원숭이', '닭', '개', '돼지'],
  'star': ['양자리', '황소자리', '쌍둥이자리', '게자리', '사자자리', '처녀자리', '천칭자리', '전갈자리', '사수자리', '염소자리', '물병자리', '물고기자리'],
  'blood': ['A', 'B', 'O', 'AB'],
};
const _kindKo = {'tti': '띠', 'star': '별자리', 'blood': '혈액형'};

class SimpleCompat {
  const SimpleCompat(this.label, this.category, this.score, this.grade, this.text, this.notice);
  final String label, category, grade, notice;
  final int score;
  final String? text;
  factory SimpleCompat.fromJson(Map<String, dynamic> j) => SimpleCompat(j['label'] as String, j['category'] as String,
      (j['score'] as num).toInt(), j['grade'] as String, j['text'] as String?, j['notice'] as String? ?? '');
}

/// 가볍게 보는 궁합: 띠·별자리·혈액형 두 개만 고르면 바로
class SimpleCompatScreen extends ConsumerStatefulWidget {
  const SimpleCompatScreen({super.key});

  @override
  ConsumerState<SimpleCompatScreen> createState() => _SimpleCompatScreenState();
}

class _SimpleCompatScreenState extends ConsumerState<SimpleCompatScreen> {
  String _kind = 'tti';
  int _a = 0, _b = 4;
  SimpleCompat? _result;
  bool _busy = false;

  String _name(int i) {
    final n = simpleCompatOptions[_kind]![i];
    return _kind == 'tti' ? '$n띠' : _kind == 'blood' ? '$n형' : n;
  }

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      final r = await ref.read(apiProvider).simpleCompat(_kind, _a, _b);
      if (mounted) setState(() => _result = SimpleCompat.fromJson(r));
    } catch (e) {
      if (mounted) showSnack(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _picker(String label, int value, void Function(int) onChanged, Key key) => Expanded(
        child: DropdownButtonFormField<int>(
          key: key,
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [
            for (var i = 0; i < simpleCompatOptions[_kind]!.length; i++) DropdownMenuItem(value: i, child: Text(_name(i))),
          ],
          onChanged: (v) => v == null ? null : setState(() {
            onChanged(v);
            _result = null;
          }),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('가볍게 보는 궁합')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [for (final k in _kindKo.keys) ButtonSegment(value: k, label: Text(_kindKo[k]!))],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() {
              _kind = s.first;
              _a = 0;
              _b = _kind == 'blood' ? 2 : 4;
              _result = null;
            }),
          ),
          const SizedBox(height: 18),
          Row(key: ValueKey(_kind), children: [
            _picker('나', _a, (v) => _a = v, const Key('sc_a')),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Icon(Icons.favorite, color: AppColors.accent)),
            _picker('상대', _b, (v) => _b = v, const Key('sc_b')),
          ]),
          const SizedBox(height: 18),
          FilledButton(
            key: const Key('sc_run'),
            onPressed: _busy ? null : _run,
            child: Text('${_kindKo[_kind]} 궁합 보기'),
          ),
          if (_result != null) ...[
            const SizedBox(height: 18),
            Container(
              key: const Key('sc_result'),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(gradient: AppColors.deepGradient, borderRadius: BorderRadius.circular(20)),
              child: Column(children: [
                Text(_result!.label, style: const TextStyle(color: AppColors.onDeepAccent, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text('${_result!.score}',
                    style: const TextStyle(color: Colors.white, fontSize: 52, fontWeight: FontWeight.w800, height: 1.1)),
                const SizedBox(height: 4),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(_result!.category, style: const TextStyle(color: Colors.white70)),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10)),
                    child: Text('등급 ${_result!.grade}',
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ]),
            ),
            const SizedBox(height: 12),
            SoftCard(
              child: Text(_result!.text ?? '풀이는 준비 중이에요.',
                  style: TextStyle(height: 1.6, color: _result!.text == null ? AppColors.muted : AppColors.ink)),
            ),
            const SizedBox(height: 10),
            Text(_result!.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4)),
          ],
        ]),
      );
}
