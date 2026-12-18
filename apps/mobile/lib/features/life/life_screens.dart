// 바이오리듬·고민 구슬·취업운과 능력 평가 화면
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/life.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../home/profile_chips.dart';
import '../saju/saju_screens.dart' show NoProfile;

final biorhythmProvider = FutureProvider.family<Biorhythm, String>((ref, id) => ref.read(apiProvider).biorhythm(id));
final careerProvider = FutureProvider.family<CareerReading, String>((ref, id) => ref.read(apiProvider).career(id));

const _bioColors = {'physical': Color(0xFFE2574C), 'emotional': Color(0xFF2F9E6B), 'intellectual': Color(0xFF4A78D0)};

class _ProfileScaffold extends ConsumerWidget {
  const _ProfileScaffold({required this.title, required this.body});
  final String title;
  final Widget Function(String profileId) body;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(selectedProfileProvider);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: p == null
          ? const NoProfile()
          : ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [const ProfileChips(), body(p.id)]),
    );
  }
}

// ---------- 바이오리듬 ----------

class BiorhythmScreen extends ConsumerWidget {
  const BiorhythmScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => _ProfileScaffold(
        title: '바이오리듬',
        body: (id) => switch (ref.watch(biorhythmProvider(id))) {
          AsyncData(:final value) => _BioView(b: value),
          AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(biorhythmProvider(id))),
          _ => const Loading(),
        },
      );
}

class _BioView extends StatelessWidget {
  const _BioView({required this.b});
  final Biorhythm b;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('태어난 지 ${b.daysLived}일째', style: const TextStyle(fontSize: 12.5, color: AppColors.navyLight)),
            const SizedBox(height: 4),
            Text(b.headline, key: const Key('bio_headline'),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, height: 1.45)),
          ]),
        ),
        const SizedBox(height: 12),
        SoftCard(
          key: const Key('bio_chart'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: 190, child: CustomPaint(painter: _BioPainter(b.series))),
            const SizedBox(height: 8),
            Wrap(spacing: 14, children: [
              for (final t in b.today)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 14, height: 3, color: _bioColors[t.kind]),
                  const SizedBox(width: 4),
                  Text(t.label, style: const TextStyle(fontSize: 12)),
                ]),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        for (final t in b.today)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftCard(
              key: Key('bio_${t.kind}'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(t.label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: _bioColors[t.kind])),
                  const SizedBox(width: 8),
                  Text(t.turning ? '바뀌는 날' : t.state,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.muted)),
                  const Spacer(),
                  Text('${t.value > 0 ? '+' : ''}${t.value}',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: _bioColors[t.kind])),
                ]),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: (t.value + 100) / 200,
                    minHeight: 8,
                    color: _bioColors[t.kind],
                    backgroundColor: AppColors.track,
                  ),
                ),
                const SizedBox(height: 8),
                Text(t.text, style: const TextStyle(height: 1.55)),
              ]),
            ),
          ),
        Text(b.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
      ]);
}

class _BioPainter extends CustomPainter {
  _BioPainter(this.series);
  final List<BioPoint> series;
  @override
  void paint(Canvas canvas, Size size) {
    if (series.length < 2) return;
    final mid = size.height / 2;
    final dx = size.width / (series.length - 1);
    final grid = Paint()
      ..color = AppColors.line
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, mid), Offset(size.width, mid), grid);
    final ti = series.indexWhere((s) => s.offset == 0);
    final tx = ti * dx;
    canvas.drawLine(Offset(tx, 0), Offset(tx, size.height), Paint()..color = AppColors.accent.withValues(alpha: 0.4)..strokeWidth = 1.5);
    for (final e in _bioColors.entries) {
      final path = Path();
      for (var i = 0; i < series.length; i++) {
        final y = mid - (series[i].values[e.key]! / 100) * (mid - 8);
        i == 0 ? path.moveTo(0, y) : path.lineTo(i * dx, y);
      }
      canvas.drawPath(path, Paint()..color = e.value..style = PaintingStyle.stroke..strokeWidth = 2.2);
      final ty = mid - (series[ti].values[e.key]! / 100) * (mid - 8);
      canvas.drawCircle(Offset(tx, ty), 4.5, Paint()..color = e.value);
    }
    final tp = TextPainter(
      text: const TextSpan(text: '오늘', style: TextStyle(fontFamily: appFont, fontSize: 11, color: AppColors.accentDeep, fontWeight: FontWeight.w800)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(math.min(tx + 4, size.width - tp.width), 0));
  }

  @override
  bool shouldRepaint(covariant _BioPainter old) => old.series != series;
}

// ---------- 고민 구슬 ----------

class WorryBallScreen extends ConsumerStatefulWidget {
  const WorryBallScreen({super.key});
  @override
  ConsumerState<WorryBallScreen> createState() => _WorryBallScreenState();
}

class _WorryBallScreenState extends ConsumerState<WorryBallScreen> with SingleTickerProviderStateMixin {
  final _q = TextEditingController();
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  String? answer, notice;
  bool busy = false;

  @override
  void dispose() {
    _q.dispose();
    _shake.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    final q = _q.text.trim();
    if (q.isEmpty || busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      answer = null;
    });
    _shake.forward(from: 0);
    try {
      final r = await ref.read(apiProvider).worryBall(q);
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      setState(() {
        answer = r['answer'] as String;
        notice = r['notice'] as String?;
      });
    } catch (e) {
      if (mounted) showSnack(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('고민 구슬')),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
          const Text('마음속 고민을 적고 구슬을 흔들어 보세요. 구슬이 한마디를 건네요.',
              style: TextStyle(color: AppColors.muted, height: 1.5)),
          const SizedBox(height: 18),
          Center(
            child: AnimatedBuilder(
              animation: _shake,
              builder: (_, child) => Transform.rotate(
                angle: math.sin(_shake.value * math.pi * 8) * 0.12 * (1 - _shake.value),
                child: child,
              ),
              child: Container(
                key: const Key('worry_ball'),
                width: 200,
                height: 200,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(28),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: Alignment(-0.35, -0.4),
                    colors: [Color(0xFFF4EFFF), Color(0xFFB9A6F5), Color(0xFF5B3FC4)],
                    stops: [0, 0.55, 1],
                  ),
                  boxShadow: AppColors.softShadow,
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  child: Text(
                    answer ?? (busy ? '...' : '?'),
                    key: ValueKey(answer ?? (busy ? 'busy' : 'idle')),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: answer == null ? 44 : 14.5,
                      height: 1.45,
                      shadows: const [Shadow(color: Color(0x665B3FC4), blurRadius: 6)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          TextField(
            key: const Key('worry_input'),
            controller: _q,
            maxLength: 200,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(hintText: '예: 이직을 해도 괜찮을까요?'),
            onSubmitted: (_) => _ask(),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('worry_ask'),
            onPressed: busy ? null : _ask,
            icon: const Icon(Icons.auto_awesome),
            label: const Text('구슬 흔들기'),
          ),
          if (answer != null && notice != null) ...[
            const SizedBox(height: 14),
            Text(notice!, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.45)),
          ],
        ]),
      );
}

// ---------- 취업운·능력 평가 ----------

class CareerScreen extends ConsumerWidget {
  const CareerScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => _ProfileScaffold(
        title: '취업운·능력 평가',
        body: (id) => switch (ref.watch(careerProvider(id))) {
          AsyncData(:final value) => _CareerView(c: value),
          AsyncError(:final error) => ErrorView(error, onRetry: () => ref.invalidate(careerProvider(id))),
          _ => const Loading(),
        },
      );
}

class _CareerView extends StatelessWidget {
  const _CareerView({required this.c});
  final CareerReading c;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 4),
        Container(
          key: const Key('career_year'),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(gradient: AppColors.deepGradient, borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${c.year}년 취업·이직운', style: const TextStyle(color: AppColors.onDeepAccent, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(c.yearText, style: const TextStyle(color: Colors.white, height: 1.5, fontWeight: FontWeight.w600)),
              ]),
            ),
            const SizedBox(width: 12),
            Column(children: [
              Text('${c.yearScore}', style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
              Text(c.yearGrade, style: const TextStyle(color: AppColors.onDeepAccent, fontWeight: FontWeight.w800)),
            ]),
          ]),
        ),
        const SectionTitle('타고난 능력 다섯 가지'),
        SoftCard(
          key: const Key('career_abilities'),
          child: Column(children: [
            for (final a in c.abilities)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(a.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(width: 6),
                    Expanded(child: Text(a.desc, style: const TextStyle(fontSize: 12, color: AppColors.muted))),
                    Text('${a.score}',
                        style: TextStyle(
                            fontWeight: FontWeight.w900, color: a.name == c.best.name ? AppColors.accentDeep : AppColors.ink)),
                  ]),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (a.score - 50) / 50,
                      minHeight: 9,
                      color: a.name == c.best.name ? AppColors.accent : AppColors.lavender,
                      backgroundColor: AppColors.track,
                    ),
                  ),
                ]),
              ),
            const SizedBox(height: 6),
            Text('가장 돋보이는 힘은 ${c.best.name}이에요. ${c.best.desc}이 좋아요.',
                key: const Key('career_best'), style: const TextStyle(height: 1.5, fontWeight: FontWeight.w600)),
          ]),
        ),
        SectionTitle('어울리는 일 · ${c.jobTitle}'),
        SoftCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.jobText, style: const TextStyle(height: 1.55)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final j in c.jobs)
                Chip(label: Text(j), visualDensity: VisualDensity.compact, side: const BorderSide(color: AppColors.lavender)),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        Text(c.notice, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.45)),
      ]);
}
