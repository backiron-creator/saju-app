import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/common.dart';
import '../../widgets/saju_widgets.dart';

/// 공유 이미지에 담을 내용. 운세·궁합·타로 결과에서 만든다.
class ShareContent {
  const ShareContent({
    required this.title,
    required this.subtitle,
    required this.big,
    this.bigCaption,
    this.grade,
    this.lines = const [],
    required this.shareText,
  });
  final String title, subtitle, big, shareText;
  final String? bigCaption, grade;
  final List<ShareLine> lines;

  factory ShareContent.fortune(Fortune f, String nickname, String periodLabel) {
    final total = f.section('total');
    return ShareContent(
      title: periodLabel,
      subtitle: '$nickname님의 운세',
      big: '${total?.score ?? '-'}',
      bigCaption: '총운',
      grade: total?.grade,
      lines: [
        // 공유 카드는 한 장에 맞춰 분야 4개만(학업은 화면에서만)
        for (final s in f.sections)
          if (s.field != 'total' && s.field != 'study') ShareLine(s.label, s.grade, s.text ?? fallbackLine(s.grade)),
        if (f.line != null)
          ShareLine('한줄 운세', null, f.line!)
        else if (total?.text != null)
          ShareLine('한마디', null, total!.text!),
      ],
      shareText: '$nickname님의 $periodLabel 총운 ${total?.score ?? '-'}점',
    );
  }

  factory ShareContent.compat(Compatibility c) {
    final names = c.people.map((p) => p.nickname).join(' ♥ ');
    return ShareContent(
      title: '${c.relationLabel} 궁합',
      subtitle: names,
      big: '${c.score}',
      bigCaption: '궁합 점수',
      grade: c.grade,
      lines: [
        ShareLine('한마디', null, c.summary),
        for (final i in c.strengths.take(2)) ShareLine('잘 맞는 점', null, i.title),
        for (final i in c.cautions.take(1)) ShareLine('맞춰 갈 점', null, i.title),
      ],
      shareText: '$names ${c.relationLabel} 궁합 ${c.score}점',
    );
  }

  factory ShareContent.tarot(TarotCard card) => ShareContent(
        title: '오늘의 타로',
        subtitle: card.reversed ? '역방향' : '정방향',
        big: card.name,
        lines: [ShareLine('풀이', null, card.text ?? '이 카드의 풀이는 준비 중이에요.')],
        shareText: '오늘의 타로: ${card.name}${card.reversed ? ' (역방향)' : ''}',
      );

  /// 뽑기 결과(세 장·예/아니오·두 갈래 선택·켈틱 크로스)
  factory ShareContent.tarotSpread(TarotResult r) {
    final s = r.summary;
    return ShareContent(
      title: '${r.spreadLabel ?? '타로'} · ${r.topicLabel}',
      subtitle: r.question ?? '마음속 질문',
      big: r.answer?.label ?? '${s?.score ?? '-'}',
      bigCaption: r.answer != null ? '카드의 답' : '타로 점수',
      grade: r.answer == null ? s?.grade : null,
      lines: [
        for (final c in r.cards.take(5))
          ShareLine(c.positionLabel ?? '카드', null, '${c.name}${c.reversed ? ' (역방향)' : ''} · ${c.keywords.take(2).join(', ')}'),
        if (r.cards.length > 5) ShareLine('그 밖에', null, r.cards.skip(5).map((c) => c.name).join(', ')),
      ],
      shareText: '타로 ${r.spreadLabel ?? ''} ${r.topicLabel}: ${r.cards.map((c) => c.name).join(', ')}',
    );
  }
}

class ShareLine {
  const ShareLine(this.label, this.grade, this.text);
  final String label, text;
  final String? grade;
}

/// 이미지 보내기. 테스트에서는 바꿔 끼워 보낸 내용을 확인한다.
typedef ImageSharer = Future<void> Function(Uint8List png, String text);

final imageSharerProvider = Provider<ImageSharer>((ref) => (png, text) async {
      await SharePlus.instance.share(ShareParams(
        text: text,
        files: [XFile.fromData(png, mimeType: 'image/png', name: 'saju_${DateTime.now().millisecondsSinceEpoch}.png')],
      ));
    });

/// 공유할 그림 미리 보기 → '이미지로 보내기'
class SharePreviewScreen extends ConsumerStatefulWidget {
  const SharePreviewScreen({super.key, required this.content});
  final ShareContent content;

  static Future<void> open(BuildContext context, ShareContent c) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => SharePreviewScreen(content: c)));

  @override
  ConsumerState<SharePreviewScreen> createState() => _SharePreviewScreenState();
}

class _SharePreviewScreenState extends ConsumerState<SharePreviewScreen> {
  final _boundary = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final r = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await r.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await ref.read(imageSharerProvider)(data!.buffer.asUint8List(), widget.content.shareText);
    } catch (e) {
      if (mounted) showSnack(context, '이미지를 만들지 못했어요. 다시 시도해 주세요.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('공유하기')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Center(child: RepaintBoundary(key: _boundary, child: ShareCardView(c: widget.content))),
        ]),
        // 카드가 길어도 보내기 버튼은 늘 보이게 아래에 고정
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FilledButton.icon(
                key: const Key('share_send'),
                onPressed: _busy ? null : _share,
                icon: const Icon(Icons.ios_share),
                label: const Text('이미지로 보내기'),
              ),
              const SizedBox(height: 8),
              const Text('카카오톡, 문자, 인스타그램 등 원하는 곳을 고를 수 있어요. 생년월일은 그림에 들어가지 않아요.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ]),
          ),
        ),
      );
}

/// 공유 그림(가로 360 기준, 3배로 저장 → 1080px)
class ShareCardView extends StatelessWidget {
  const ShareCardView({super.key, required this.c});
  final ShareContent c;

  @override
  Widget build(BuildContext context) => Container(
        width: 360,
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 18),
        decoration: BoxDecoration(
          gradient: AppColors.deepGradient,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(c.title, style: const TextStyle(color: AppColors.onDeepAccent, fontWeight: FontWeight.w800, fontSize: 18)),
          const SizedBox(height: 2),
          Text(c.subtitle, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 18),
          Center(
            child: Text(c.big,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w800, fontSize: c.big.length > 4 ? 30 : 56, height: 1.1)),
          ),
          if (c.bigCaption != null || c.grade != null)
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (c.bigCaption != null) Text(c.bigCaption!, style: const TextStyle(color: Colors.white70)),
              if (c.grade != null) ...[const SizedBox(width: 6), GradeBadge(c.grade!)],
            ]),
          const SizedBox(height: 16),
          for (final l in c.lines)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(l.label, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                  const Spacer(),
                  if (l.grade != null) GradeBadge(l.grade!),
                ]),
                const SizedBox(height: 4),
                Text(l.text, style: const TextStyle(height: 1.4, fontSize: 13)),
              ]),
            ),
          const SizedBox(height: 6),
          const Text('${AppConfig.appName} · 참고용 운세', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 11)),
        ]),
      );
}
