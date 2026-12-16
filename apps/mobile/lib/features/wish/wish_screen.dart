import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/engage.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../share/share_card.dart';

/// 소원 빌기·부적 꾸미기. 시즌(새해·설날·정월대보름·수능·추석)마다 제목과 한정 부적이 바뀐다.
class WishScreen extends ConsumerWidget {
  const WishScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = ref.watch(wishBoardProvider);
    return Scaffold(
      appBar: AppBar(title: Text(b.value?.season.title ?? '소원 빌기')),
      body: switch (b) {
        AsyncData(:final value) => _Board(b: value),
        AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(wishBoardProvider)),
        _ => const Loading(),
      },
    );
  }
}

class _Board extends ConsumerStatefulWidget {
  const _Board({required this.b});
  final WishBoard b;

  @override
  ConsumerState<_Board> createState() => _BoardState();
}

class _BoardState extends ConsumerState<_Board> {
  late String _category = widget.b.season.category;
  late String _design = widget.b.designs.first.id;
  late String _color = widget.b.colors.first.id;
  final _text = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  CharmDesign get _des => widget.b.designs.firstWhere((d) => d.id == _design, orElse: () => widget.b.designs.first);
  CharmColor get _col => widget.b.colors.firstWhere((c) => c.id == _color, orElse: () => widget.b.colors.first);

  Future<void> _wish() async {
    final d = _des;
    if (d.price > 0) {
      final ok = await confirm(context, '${d.label}로 소원 빌기',
          '${d.price}포인트를 써서 ${d.label}에 소원을 담을까요?\n(지금 ${widget.b.balance}P)', ok: '${d.price}P로 빌기');
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      final w = await ref.read(apiProvider).makeWish(category: _category, text: _text.text, design: _design, color: _color);
      _text.clear();
      ref.invalidate(wishBoardProvider);
      ref.invalidate(walletProvider);
      if (mounted) await _showCharm(context, w);
    } catch (e) {
      if (mounted) showSnack(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.b;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
      Container(
        key: const Key('wish_season'),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(gradient: AppColors.deepGradient, borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(b.season.title,
              style: const TextStyle(color: AppColors.onDeepAccent, fontWeight: FontWeight.w800, fontSize: 18)),
          const SizedBox(height: 6),
          Text(b.season.banner, style: const TextStyle(color: Colors.white, height: 1.5)),
          const SizedBox(height: 10),
          Text('오늘 ${b.todayCount}명이 소원을 빌었어요 · 이루어진 소원 ${b.fulfilledCount}개',
              style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
        ]),
      ),
      const SectionTitle('부적 꾸미기'),
      Center(
        child: CharmView(
          symbol: _des.symbol,
          color: Color(_col.argb),
          title: _des.label,
          text: _text.text.isEmpty ? '여기에 소원이 담겨요' : _text.text,
          width: 170,
        ),
      ),
      const SizedBox(height: 14),
      SizedBox(
        height: 92,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final d in b.designs)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: Key('charm_${d.id}'),
                showCheckmark: false,
                selected: _design == d.id,
                onSelected: (_) => setState(() => _design = d.id),
                label: SizedBox(
                  width: 74,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(d.symbol,
                        style: TextStyle(
                            fontSize: 22,
                            color: _design == d.id ? Colors.white : Color(_col.argb),
                            fontWeight: FontWeight.w900)),
                    Text(d.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                    Text(d.price == 0 ? (d.seasonal ? '시즌 무료' : '무료') : '${d.price}P',
                        style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: _design == d.id
                                ? Colors.white
                                : d.price == 0
                                    ? AppColors.high
                                    : AppColors.accentDeep)),
                  ]),
                ),
              ),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(_des.desc, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
      ),
      const SizedBox(height: 12),
      Row(children: [
        const Text('색', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(width: 12),
        for (final c in b.colors)
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: InkResponse(
              key: Key('color_${c.id}'),
              onTap: () => setState(() => _color = c.id),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: Color(c.argb),
                  shape: BoxShape.circle,
                  border: Border.all(color: _color == c.id ? AppColors.ink : Colors.white, width: 3),
                  boxShadow: AppColors.softShadow,
                ),
              ),
            ),
          ),
      ]),
      const SectionTitle('어떤 소원인가요?'),
      Wrap(spacing: 8, runSpacing: 6, children: [
        for (final (id, label) in b.categories)
          ChoiceChip(
            key: Key('wishcat_$id'),
            label: Text(label),
            selected: _category == id,
            onSelected: (_) => setState(() => _category = id),
          ),
      ]),
      const SizedBox(height: 12),
      TextField(
        key: const Key('wish_text'),
        controller: _text,
        maxLength: b.maxText,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(hintText: '예) 올해는 꼭 내 집 마련하기', border: OutlineInputBorder()),
      ),
      FilledButton.icon(
        key: const Key('wish_submit'),
        onPressed: _busy || b.todayLeft == 0 || _text.text.trim().isEmpty ? null : _wish,
        icon: const Icon(Icons.auto_awesome),
        label: Text(b.todayLeft == 0
            ? '오늘은 다 빌었어요. 내일 또 빌어 주세요'
            : _des.price > 0
                ? '${_des.price}P로 소원 빌기 (오늘 ${b.todayLeft}번 남음)'
                : '소원 빌기 (오늘 ${b.todayLeft}번 남음)'),
      ),
      if (b.mine.isNotEmpty) ...[
        const SectionTitle('내 소원'),
        for (final w in b.mine) _MyWish(w: w),
      ],
      const SizedBox(height: 12),
      Text(b.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4)),
    ]);
  }
}

Future<void> _showCharm(BuildContext context, Wish w) => showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        key: const Key('wish_done'),
        title: const Text('소원을 빌었어요', textAlign: TextAlign.center),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          CharmView(symbol: w.symbol, color: Color(w.argb), title: w.designLabel, text: w.text, width: 150),
          const SizedBox(height: 12),
          Text('${w.blessing} 🙏', textAlign: TextAlign.center, style: const TextStyle(height: 1.5)),
        ]),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(c);
              SharePreviewScreen.open(context, wishShare(w));
            },
            child: const Text('부적 공유하기'),
          ),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('닫기')),
        ],
      ),
    );

ShareContent wishShare(Wish w) => ShareContent(
      title: '나의 ${w.designLabel}',
      subtitle: w.categoryLabel,
      big: w.symbol,
      bigCaption: w.designLabel,
      lines: [ShareLine('소원', null, w.text), ShareLine('응원', null, w.blessing)],
      shareText: '[갓생사주] ${w.designLabel}에 소원을 담았어요. 함께 빌어 주세요! 🙏',
    );

class _MyWish extends ConsumerWidget {
  const _MyWish({required this.w});
  final Wish w;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SoftCard(
          key: Key('mywish_${w.id}'),
          onTap: () => _showCharm(context, w),
          child: Row(children: [
            CharmView(symbol: w.symbol, color: Color(w.argb), title: '', text: '', width: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${w.categoryLabel} · ${w.createdAt.month}/${w.createdAt.day}',
                    style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                Text(w.text,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        decoration: w.fulfilled ? TextDecoration.lineThrough : null)),
                if (w.fulfilled)
                  const Text('이루어졌어요! 🎉', style: TextStyle(fontSize: 12, color: AppColors.high)),
              ]),
            ),
            PopupMenuButton<String>(
              key: Key('mywish_menu_${w.id}'),
              onSelected: (v) async {
                final api = ref.read(apiProvider);
                try {
                  if (v == 'done') {
                    await api.toggleWishFulfilled(w.id);
                  } else if (await confirm(context, '소원 지우기', '이 소원을 지울까요? 쓴 포인트는 돌아오지 않아요.', ok: '지우기')) {
                    await api.deleteWish(w.id);
                  }
                  ref.invalidate(wishBoardProvider);
                } catch (e) {
                  if (context.mounted) showSnack(context, e);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'done', child: Text(w.fulfilled ? '이루어짐 취소' : '이루어졌어요')),
                const PopupMenuItem(value: 'delete', child: Text('지우기')),
              ],
            ),
          ]),
        ),
      );
}

/// 부적 그림: 누런 종이 바탕에 고른 색 테두리, 가운데 큰 한자, 아래 소원 한 줄
class CharmView extends StatelessWidget {
  const CharmView({super.key, required this.symbol, required this.color, required this.title, required this.text,
      this.width = 160});
  final String symbol, title, text;
  final Color color;
  final double width;

  @override
  Widget build(BuildContext context) {
    final small = width < 80;
    return Container(
      width: width,
      height: width * 1.6,
      padding: EdgeInsets.all(small ? 3 : 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF6E7B4),
        borderRadius: BorderRadius.circular(small ? 4 : 8),
        boxShadow: AppColors.softShadow,
      ),
      child: Container(
        decoration: BoxDecoration(border: Border.all(color: color, width: small ? 1.5 : 3)),
        padding: EdgeInsets.all(small ? 2 : 8),
        child: Column(children: [
          if (!small) Text(title, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
          Expanded(
            child: FittedBox(
              child: Text(symbol, style: TextStyle(color: color, fontWeight: FontWeight.w900, height: 1.1)),
            ),
          ),
          if (!small)
            Text(text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(color: color.withValues(alpha: 0.9), fontSize: 11.5, height: 1.3)),
        ]),
      ),
    );
  }
}
