import 'package:flutter/gestures.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/terms.dart';
import '../core/theme.dart';

/// 용어 뜻을 아래에서 올라오는 창으로 보여 준다.
void showTerm(BuildContext context, String name) {
  final t = termOf(name);
  if (t == null) return;
  final router = GoRouter.of(context);
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        key: const Key('term_sheet'),
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(t.hanja == null ? t.name : '${t.name} (${t.hanja})',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.accentDeep)),
          const SizedBox(height: 4),
          Text(t.easy, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Text(t.desc, style: const TextStyle(fontSize: 15.5, height: 1.6)),
          const SizedBox(height: 16),
          TextButton.icon(
            key: const Key('term_all'),
            onPressed: () {
              Navigator.pop(c);
              router.push('/saju/words');
            },
            icon: const Icon(Icons.menu_book_outlined, size: 18),
            label: const Text('다른 용어도 보기'),
          ),
        ]),
      ),
    ),
  );
}

/// 문장 속 사주 용어에 점선 밑줄을 긋고, 누르면 뜻을 보여 준다. 용어가 없으면 보통 글과 같다.
class TermText extends StatefulWidget {
  const TermText(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  State<TermText> createState() => _TermTextState();
}

class _TermTextState extends State<TermText> {
  final _taps = <TapGestureRecognizer>[];
  late List<InlineSpan> _spans = _build();

  @override
  void didUpdateWidget(covariant TermText old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) {
      _clear();
      _spans = _build();
    }
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  void _clear() {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
  }

  List<InlineSpan> _build() {
    final out = <InlineSpan>[];
    var at = 0;
    for (final (s, e, term) in findTerms(widget.text)) {
      if (s > at) out.add(TextSpan(text: widget.text.substring(at, s)));
      final tap = TapGestureRecognizer()..onTap = () => showTerm(context, term.name);
      _taps.add(tap);
      out.add(TextSpan(
        text: widget.text.substring(s, e),
        recognizer: tap,
        style: const TextStyle(
          color: AppColors.accentDeep,
          decoration: TextDecoration.underline,
          decorationStyle: TextDecorationStyle.dotted,
          decorationColor: AppColors.accent,
        ),
      ));
      at = e;
    }
    if (at < widget.text.length) out.add(TextSpan(text: widget.text.substring(at)));
    return out;
  }

  @override
  Widget build(BuildContext context) => Text.rich(TextSpan(children: _spans), style: widget.style);
}

/// 제목 옆에 붙는 작은 '용신이란?' 단추
class TermChip extends StatelessWidget {
  const TermChip(this.name, {super.key});
  final String name;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: InkWell(
          key: Key('term_$name'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => showTerm(context, name),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.accentDeep)),
              const SizedBox(width: 3),
              const Icon(Icons.help_outline, size: 15, color: AppColors.accent),
            ]),
          ),
        ),
      );
}
