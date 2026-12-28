import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../state/providers.dart';

/// 첫 출생정보를 저장한 뒤 사주 결과로 넘어가기 전 잠깐 보이는 화면.
/// 입력 화면이 끝나고 결과로 넘어간다는 것을 알려 준다. 그동안 결과를 미리 불러온다.
class MakingScreen extends ConsumerStatefulWidget {
  const MakingScreen({super.key});

  @override
  ConsumerState<MakingScreen> createState() => _MakingScreenState();
}

class _MakingScreenState extends ConsumerState<MakingScreen> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) context.go('/saju?welcome=1');
    })
    ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(selectedProfileProvider);
    if (p != null) {
      ref.watch(sajuProvider(p.id));
      ref.watch(readingProvider(p.id));
    }
    const words = ['해', '달', '날', '시'];
    return Scaffold(
      key: const Key('making'),
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.deepGradient),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final (i, w) in words.indexed)
                Opacity(
                  opacity: ((_c.value * 5) - i).clamp(0.2, 1.0),
                  child: Container(
                    width: 56,
                    height: 72,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                    child: Text(w,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.accentDeep)),
                  ),
                ),
            ]),
            const SizedBox(height: 28),
            Text(p == null ? '사주를 세우고 있어요' : '${p.nickname}님의 사주를 세우고 있어요',
                style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text('출생정보는 잘 저장했어요. 곧 결과를 보여 드릴게요.', style: TextStyle(color: Colors.white)),
          ]),
        ),
      ),
    );
  }
}
