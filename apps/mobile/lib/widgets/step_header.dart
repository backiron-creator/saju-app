import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// 가입 → 출생정보 → 사주 결과 세 단계 머리띠. 단계마다 바탕색이 달라 화면이 넘어간 것이 보인다.
class StepAppBar extends StatelessWidget implements PreferredSizeWidget {
  const StepAppBar({super.key, required this.step, required this.title});
  final int step;
  final String title;

  static const labels = ['가입', '출생정보', '사주 결과'];
  static const _colors = [Colors.white, AppColors.accent, AppColors.navyLight];

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 40);

  @override
  Widget build(BuildContext context) {
    final light = step == 1;
    final fg = light ? AppColors.ink : Colors.white;
    return AppBar(
      automaticallyImplyLeading: light,
      backgroundColor: _colors[step - 1],
      foregroundColor: fg,
      title: Text(title, style: TextStyle(color: fg)),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(40),
        child: Semantics(
          label: '3단계 중 $step단계, ${labels[step - 1]}',
          excludeSemantics: true,
          child: Padding(
            key: Key('step_$step'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final (i, l) in labels.indexed) ...[
                if (i > 0)
                  Container(
                      width: 18, height: 2, margin: const EdgeInsets.symmetric(horizontal: 8),
                      color: fg.withValues(alpha: i < step ? 0.8 : 0.25)),
                if (i + 1 < step)
                  Icon(Icons.check_circle, size: 18, color: fg)
                else
                  Container(
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i + 1 == step ? (light ? AppColors.accent : Colors.white) : fg.withValues(alpha: 0.15),
                    ),
                    child: Text('${i + 1}',
                        style: TextStyle(
                            fontSize: 11,
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                            color: i + 1 == step ? (light ? Colors.white : _colors[step - 1]) : fg)),
                  ),
                const SizedBox(width: 5),
                Text(l,
                    style: TextStyle(
                        fontSize: 12.5,
                        color: fg.withValues(alpha: i + 1 == step ? 1 : 0.7),
                        fontWeight: i + 1 == step ? FontWeight.w800 : FontWeight.w500)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
