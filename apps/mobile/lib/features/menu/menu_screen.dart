import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';

/// 전체 메뉴: 앱의 모든 운세·재미 메뉴를 묶음별로 보여 주고, 이름·비슷한 말로 찾는다.
class MenuItem {
  const MenuItem(this.group, this.title, this.route, this.icon, {this.keywords = '', this.tab = false});
  final String group, title, route, keywords;
  final IconData icon;
  final bool tab; // 아래 탭 화면이면 go, 아니면 push
}

const menuItems = [
  MenuItem('오늘·기간 운세', '오늘의 운세', '/fortune', Icons.wb_sunny_outlined, keywords: '하루 점수 한줄 시간대 오전 오후 밤 학업', tab: true),
  MenuItem('오늘·기간 운세', '내일의 운세', '/fortune?date=tomorrow', Icons.wb_twilight, keywords: '내일 다음날', tab: true),
  MenuItem('오늘·기간 운세', '주간·월간 운세', '/fortune', Icons.date_range_outlined, keywords: '이번 주 이번 달', tab: true),
  MenuItem('오늘·기간 운세', '일주일 행운', '/lucky-week', Icons.date_range, keywords: '행운 코디 음식 요리 재테크 부동산 골프 취미 요일 일주일'),
  MenuItem('오늘·기간 운세', '띠 운세', '/zodiac', Icons.pets, keywords: '열두 띠 쥐 소 호랑이'),
  MenuItem('오늘·기간 운세', '별자리 운세', '/zodiac?tab=star', Icons.auto_awesome, keywords: '별 자리'),
  MenuItem('오늘·기간 운세', '이번 주 순위', '/ranking', Icons.leaderboard_outlined, keywords: '랭킹 1위'),
  MenuItem('한 해 운세', '신년운세', '/fortune?period=year', Icons.celebration_outlined, keywords: '새해 올해 내년 한눈에 조언', tab: true),
  MenuItem('한 해 운세', '토정비결', '/tojeong', Icons.menu_book_outlined, keywords: '괘 새해'),
  MenuItem('사주', '내 사주(만세력)', '/saju', Icons.grid_view_rounded, keywords: '사주팔자 명식 만세력 오행 십성 정통사주', tab: true),
  MenuItem('사주', '사주 용어 풀이', '/saju/words', Icons.menu_book_outlined, keywords: '용어 뜻 사전 용신 십성 대운 신살 일간'),
  MenuItem('사주', '일진 달력', '/saju/calendar', Icons.calendar_month_outlined, keywords: '달력 일진 간지 음력 날짜 택일'),
  MenuItem('사주', '평생운세', '/lifetime', Icons.timeline, keywords: '대운 일생 평생'),
  MenuItem('사주', '타고난 운명', '/destiny', Icons.diamond_outlined, keywords: '계절 탄생석 전생 복 살풀이 행운의 번호 숫자 천생복덕'),
  MenuItem('사주', 'AI 사주 상담', '/ai', Icons.forum_outlined, keywords: '상담 질문 인공지능'),
  MenuItem('궁합', '사주 궁합', '/compat', Icons.favorite_outline, keywords: '정통궁합 연인 부부 친구', tab: true),
  MenuItem('궁합', '가볍게 보는 궁합', '/simple-compat', Icons.favorite_border, keywords: '띠 궁합 별자리 궁합 혈액형 궁합'),
  MenuItem('궁합', '가족 운세', '/family', Icons.family_restroom, keywords: '가족 함께 비교'),
  MenuItem('재미', '바이오리듬', '/biorhythm', Icons.show_chart, keywords: '신체 감성 지성 리듬 컨디션'),
  MenuItem('재미', '고민 구슬', '/worry-ball', Icons.bubble_chart_outlined, keywords: '고민 상담 마음쉼터 질문 답'),
  MenuItem('사주', '취업운·능력 평가', '/career', Icons.work_outline, keywords: '취업 이직 직업 진로 능력 적성 성향분석'),
  MenuItem('재미', '심리풀이', '/psych', Icons.psychology_outlined, keywords: '심리테스트 테스트 성격 유형'),
  MenuItem('재미', '타로', '/tarot', Icons.style, keywords: '카드 오늘의 카드 켈틱'),
  MenuItem('재미', '꿈해몽', '/dream', Icons.nights_stay_outlined, keywords: '꿈 해몽 돼지꿈'),
  MenuItem('재미', 'MBTI × 사주 × 타로', '/mbti', Icons.psychology_alt_outlined, keywords: 'MBTI 엠비티아이 성향'),
  MenuItem('생활', '좋은 날 고르기', '/taeil', Icons.event_available_outlined, keywords: '택일 이사 이사택일 결혼 계약 면접'),
  MenuItem('생활', '소원 빌기·부적', '/wish', Icons.auto_fix_high_outlined, keywords: '부적 소원 행운의 부적'),
  MenuItem('생활', '운세 일기', '/diary', Icons.edit_note_outlined, keywords: '기록 맞았나요'),
  MenuItem('생활', '오운완 출석', '/attendance', Icons.verified_outlined, keywords: '출석 도장 포인트'),
];

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  String _q = '';

  static String _norm(String s) => s.replaceAll(' ', '').toLowerCase();

  void _open(MenuItem m) {
    var route = m.route;
    if (route.contains('date=tomorrow')) {
      final t = DateTime.now().toUtc().add(const Duration(hours: 9)).add(const Duration(days: 1));
      route = '/fortune?date=${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
    } else if (route == '/fortune?period=year') {
      route = '/fortune?period=year&date=${DateTime.now().year}-01-01';
    }
    m.tab ? context.go(route) : context.push(route);
  }

  @override
  Widget build(BuildContext context) {
    final q = _norm(_q);
    final hits = menuItems.where((m) => q.isEmpty || _norm('${m.title} ${m.keywords} ${m.group}').contains(q)).toList();
    final groups = <String>{for (final m in hits) m.group}.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('전체 메뉴')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
        TextField(
          key: const Key('menu_search'),
          autofocus: false,
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: '메뉴 찾기 (예: 이사, 혈액형, 심리테스트)'),
          onChanged: (v) => setState(() => _q = v),
        ),
        if (hits.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 40),
            child: Text('찾는 메뉴가 없어요. 다른 말로 찾아보세요.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
          ),
        for (final g in groups) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 20, 0, 6),
            child: Text(g, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.accentDeep)),
          ),
          Card(
            child: Column(children: [
              for (final m in hits.where((m) => m.group == g))
                ListTile(
                  key: Key('menu_${m.title}'),
                  leading: Icon(m.icon, color: AppColors.accent),
                  title: Text(m.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
                  onTap: () => _open(m),
                ),
            ]),
          ),
        ],
      ]),
    );
  }
}
