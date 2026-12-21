import 'package:material_ui/material_ui.dart';

import '../core/config.dart';
import '../core/api_error.dart';
import '../core/theme.dart';
import 'lock_card.dart';

const disclaimerText = '운세는 참고용이며 전문 상담을 대신하지 않습니다.';
const helplineText = '마음이 많이 힘들 때는 자살예방 상담전화 109(24시간)로 전화해 주세요.';

/// 공통 고지 배너(계획서)
class DisclaimerBanner extends StatelessWidget {
  const DisclaimerBanner({super.key, this.text = disclaimerText, this.helpline = false});
  final String text;

  /// 위기상담 번호도 함께(홈 맨 아래에 늘 보임). 운세 이용 안내(server/app/legal/fortune_notice.md)와 같은 번호.
  final bool helpline;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: AppColors.accentSoft.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(Icons.info_outline, size: 16, color: AppColors.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(helpline ? '$text\n$helplineText' : text,
              style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.45)),
        ),
      ],
    ),
  );
}

class ErrorView extends StatelessWidget {
  const ErrorView(this.error, {super.key, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    // 유료 풀이가 잠겨 있으면 오류 대신 잠금 카드(포인트로 열기)를 보여 준다
    final e = error;
    if (e is ApiException && e.code == 'LOCKED' && e.lock != null) {
      return LockCard(lock: e.lock!, onUnlocked: onRetry);
    }
    return _errorBody();
  }

  Widget _errorBody() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 44, color: AppColors.lavender),
          const SizedBox(height: 12),
          Text(errorText(error), textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('다시 시도')),
          ],
        ],
      ),
    ),
  );
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              letterSpacing: -0.3,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

void showSnack(BuildContext context, Object messageOrError) {
  final text = messageOrError is String ? messageOrError : errorText(messageOrError);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirm(BuildContext context, String title, String body, {String ok = '확인'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(ok)),
        ],
      ),
    ) ??
    false;

/// 둥근 아이콘 타일 + 아래 이름(홈의 메뉴 격자 등)
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, required this.label, required this.onTap, this.color});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(18),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: AppColors.softShadow,
            ),
            child: Icon(icon, size: 26, color: color ?? AppColors.accent),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink),
          ),
        ],
      ),
    ),
  );
}

/// 흰 바탕 + 은은한 그림자의 둥근 상자
class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16), this.gradient});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: gradient == null ? Colors.white : null,
      gradient: gradient,
      borderRadius: BorderRadius.circular(20),
      boxShadow: AppColors.softShadow,
    ),
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// 점수 원형 게이지(가운데 숫자)
class ScoreRing extends StatelessWidget {
  const ScoreRing({super.key, required this.score, this.size = 88, this.color = AppColors.accent});
  final int score;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        SizedBox.expand(
          child: CircularProgressIndicator(
            value: score / 100,
            strokeWidth: size * 0.09,
            strokeCap: StrokeCap.round,
            color: color,
            backgroundColor: color.withValues(alpha: 0.15),
          ),
        ),
        Container(
          width: size * 0.78,
          height: size * 0.78,
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$score',
                  style: TextStyle(fontSize: size * 0.32, fontWeight: FontWeight.w800, color: AppColors.ink, height: 1),
                ),
                TextSpan(
                  text: '점',
                  style: TextStyle(fontSize: size * 0.13, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// 로그인·가입 화면 맨 위 로고
class AppLogoHeader extends StatelessWidget {
  const AppLogoHeader({super.key, this.subtitle});
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 28),
    child: Column(
      children: [
        // 앱 아이콘과 같은 그림(tool/app_icon/make_icons.py 가 만듦)
        Image.asset('assets/images/logo.png', width: 88, height: 88, semanticLabel: AppConfig.appName),
        if (subtitle != null) ...[
          const SizedBox(height: 14),
          Text(subtitle!, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ],
      ],
    ),
  );
}
