import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../models/models.dart';

/// 오늘의 운세 맨 아래 '오늘의 쉼표': 오늘 기분에 맞춘 맛집·여행·항공권·운동·독서·영화.
/// 버튼은 서버가 준 주소를 바깥 앱(브라우저·지도·예약 앱)으로 연다. 제휴 링크면 '제휴' 표시.
class RestCard extends StatelessWidget {
  const RestCard({super.key, required this.r, this.open = openOutside});
  final RestPick r;
  final Future<void> Function(BuildContext, String url) open;

  static const _icons = {
    'food': Icons.restaurant,
    'trip': Icons.landscape_outlined,
    'flight': Icons.flight_takeoff,
    'exercise': Icons.directions_run,
    'book': Icons.menu_book_outlined,
    'movie': Icons.movie_outlined,
  };

  @override
  Widget build(BuildContext context) => Column(
        key: const Key('rest_card'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [AppColors.peach, AppColors.pink]),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('오늘의 쉼표',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accentDeep)),
              const SizedBox(height: 4),
              Text(r.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink)),
              const SizedBox(height: 8),
              Text(r.headline, style: const TextStyle(height: 1.55, color: AppColors.ink)),
            ]),
          ),
          const SizedBox(height: 10),
          for (final it in r.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                key: Key('rest_${it.kind}'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: AppColors.softShadow,
                ),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(12)),
                    child: Icon(_icons[it.kind] ?? Icons.spa_outlined, size: 22, color: AppColors.accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(it.title, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                      const SizedBox(height: 2),
                      Text(it.pick, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      const SizedBox(height: 4),
                      Text(it.why, style: const TextStyle(height: 1.45, fontSize: 13, color: AppColors.ink)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 6, children: [
                        for (final l in it.links)
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              foregroundColor: AppColors.accentDeep,
                              side: const BorderSide(color: AppColors.lavender),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            ),
                            onPressed: () => open(context, l.url),
                            icon: const Icon(Icons.open_in_new, size: 14),
                            label: Text(l.sponsored ? '${l.label} · 제휴' : l.label,
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          ),
                      ]),
                    ]),
                  ),
                ]),
              ),
            ),
          if (r.sponsoredNote != null)
            Text(r.sponsoredNote!, style: const TextStyle(fontSize: 11.5, color: AppColors.muted, height: 1.4)),
        ],
      );
}

Future<void> openOutside(BuildContext context, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('링크를 열 수 없어요. 잠시 뒤 다시 눌러 주세요.')));
  }
}
