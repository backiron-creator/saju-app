import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saju_app/app.dart';
import 'package:saju_app/core/push.dart';
import 'package:saju_app/core/social_login.dart';
import 'package:saju_app/core/token_store.dart';
import 'package:saju_app/features/invite/invite_screen.dart';
import 'package:saju_app/features/share/share_card.dart';
import 'package:saju_app/models/models.dart';
import 'package:saju_app/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// 공유 시트 대신 보낸 내용을 모아 둔다
final shared = <(int, String)>[];

Future<FakeApi> pumpApp(WidgetTester tester,
    {FakeApi? api, bool signedIn = true, FakePush? push, SocialAuth? social}) async {
  shared.clear();
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'onboarding_seen': true});
  final prefs = await SharedPreferences.getInstance();
  final store = MemoryTokenStore();
  if (signedIn) await store.write(const Tokens('a', 'r'));
  final fake = api ?? FakeApi();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      tokenStoreProvider.overrideWithValue(store),
      apiProvider.overrideWithValue(fake),
      pushServiceProvider.overrideWithValue(push ?? FakePush()),
      purchaseServiceProvider.overrideWithValue(FakePurchase()),
      socialAuthProvider.overrideWithValue(social ?? SocialAuth()),
      textSharerProvider.overrideWithValue((text) async => shared.add((0, text))),
      imageSharerProvider.overrideWithValue((png, text) async => shared.add((png.length, text))),
    ],
    child: const SajuApp(),
  ));
  await tester.pumpAndSettle();
  return fake;
}

/// 사주 탭 요약에서 주제 하나를 연다
Future<void> openTopic(WidgetTester tester, String name) async {
  final tile = find.byKey(Key('topic_$name'));
  await tester.dragUntilVisible(tile, find.byType(ListView).first, const Offset(0, -200));
  await tester.ensureVisible(tile);
  await tester.pumpAndSettle();
  await tester.tap(tile);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('로그인 상태: 홈 → 오늘의 운세 점수(문장 없으면 준비 중 안내)', (tester) async {
    await pumpApp(tester);
    expect(find.text('오늘의 운세'), findsOneWidget);
    expect(find.textContaining('자세한 풀이는 준비 중이에요'), findsOneWidget);
    await tester.dragUntilVisible(find.text('곧 출시'), find.byType(ListView).first, const Offset(0, -300)); // 홈 아래쪽
    await tester.pumpAndSettle();
    expect(find.text('곧 출시'), findsOneWidget);
    expect(find.textContaining('운세는 참고용이며'), findsOneWidget);
  });

  testWidgets('사주 탭: 원국 표, 절입일+시간 모름이면 두 후보 카드', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('사주').last);
    await tester.pumpAndSettle();
    expect(find.text('庚'), findsWidgets);
    expect(find.byKey(const Key('ambiguity_card')), findsNothing);

    await tester.tap(find.text('엄마').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ambiguity_card')), findsOneWidget);
    expect(find.text('태어난 달의 글자가 두 가지예요'), findsOneWidget);
    expect(find.textContaining('월주 경진'), findsOneWidget);
    expect(find.textContaining('월주 신사'), findsOneWidget);
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('태어난 시간을 몰라 그 칸은 비워 두었어요.'), 300, scrollable: list);
    await openTopic(tester, 'elements');
    expect(find.text('6글자 기준'), findsOneWidget);
  });

  testWidgets('만세력 깊게: 주제별 화면의 오각형·표·관계 선·힘의 세기·채우기 → 운세 달력 → 그날 운세', (tester) async {
    final api = await pumpApp(tester);
    await tester.tap(find.text('사주').last);
    await tester.pumpAndSettle();
    Finder list() => find.byType(Scrollable).last;
    Future<void> back() async {
      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
    }

    await openTopic(tester, 'elements');
    await tester.scrollUntilVisible(find.byKey(const Key('chart_rx')), 300, scrollable: list());
    expect(find.text('화 기운 채우기'), findsOneWidget);
    expect(find.text('목 기운 채우기'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('chart_elements')), 300, scrollable: list());
    expect(find.textContaining('금 3개 · 38%'), findsOneWidget);
    await back();
    await openTopic(tester, 'power');
    await tester.scrollUntilVisible(find.byKey(const Key('strength_gauge')), 300, scrollable: list());
    expect(find.text('아주 셈'), findsOneWidget);
    await back();
    await openTopic(tester, 'talent');
    await tester.scrollUntilVisible(find.byKey(const Key('chart_ten_gods')), 300, scrollable: list());
    await back();
    await openTopic(tester, 'special');
    await tester.scrollUntilVisible(find.text('사오미방합(화)'), 300, scrollable: list());
    expect(find.text('오미육합'), findsWidgets);
    await back();
    await openTopic(tester, 'letters');
    expect(find.byKey(const Key('chart_table')), findsOneWidget);
    expect(find.text('일간(나)'), findsWidgets);
    expect(find.text('장생'), findsWidgets);
    expect(find.text('반안살'), findsWidgets);
    await tester.tap(find.text('12운성')); // 줄 이름을 누르면 뜻
    await tester.pumpAndSettle();
    expect(find.text('기운의 열두 단계'), findsOneWidget);
    await tester.tapAt(const Offset(200, 60));
    await tester.pumpAndSettle();
    await back();

    final page = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.byKey(const Key('saju_calendar')), 300, scrollable: page);
    await tester.drag(page, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('saju_calendar')));
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('calendar:')), isNotEmpty);
    expect(find.byKey(const Key('cal_grid')), findsOneWidget);
    await tester.tap(find.byKey(const Key('cal_2026-12-18')));
    await tester.pumpAndSettle();
    expect(find.textContaining('2026년 12월 18일'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cal_open_day')));
    await tester.pumpAndSettle();
    expect(api.calls.any((c) => c.contains('2026-12-18')), isTrue);
  });

  testWidgets('사주 탭: 요약 먼저 → 주제를 눌러 자세히 → 다음 주제 → 요약으로 → 10년 흐름·해마다 흐름', (tester) async {
    final api = await pumpApp(tester);
    await tester.tap(find.text('사주').last);
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('reading:')), isNotEmpty);
    // 첫 화면은 요약만: 캐릭터, 네 칸. 긴 풀이는 없다
    expect(find.text('결단력 있는 용'), findsWidgets);
    expect(find.text('맺고 끊는 힘'), findsOneWidget);
    expect(find.byKey(const Key('tile_power')), findsOneWidget);
    expect(find.textContaining('맺고 끊는 결단력이 커요.'), findsNothing);

    await openTopic(tester, 'person');
    expect(find.textContaining('단단한 쇠와 바위 같은 기운이에요.'), findsOneWidget);
    final list = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(find.byKey(const Key('topic_next')), 300, scrollable: list);
    await tester.ensureVisible(find.byKey(const Key('topic_next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('topic_next')));
    await tester.pumpAndSettle();
    expect(find.text('강한 기운'), findsOneWidget); // 다음 주제가 맨 위부터
    expect(find.textContaining('맺고 끊는 결단력이 커요.'), findsOneWidget);
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('saju_topics')), findsOneWidget); // 요약으로

    await openTopic(tester, 'power');
    expect(find.text('화(火) 기운'), findsOneWidget);
    await tester.tap(find.byKey(const Key('term_용신')));
    await tester.pumpAndSettle();
    expect(find.textContaining('나에게 가장 필요한 기운이에요'), findsOneWidget);
    await tester.tap(find.byKey(const Key('term_all')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('words_search')), '역마');
    await tester.pumpAndSettle();
    expect(find.text('이동과 변화'), findsOneWidget);
    expect(find.text('나와 닮은 힘'), findsNothing);
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();

    await openTopic(tester, 'talent');
    expect(find.text('나의 타고난 그릇'), findsOneWidget);
    expect(find.text('편관격'), findsOneWidget);
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    await openTopic(tester, 'special');
    expect(find.text('도와주는 사람 복'), findsOneWidget);
    expect(find.text('천을귀인'), findsWidgets);
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    await openTopic(tester, 'fun');
    expect(find.text('원숭이띠 · 닭띠 · 쥐띠'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('오늘의 추천 메뉴'), 300, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    await openTopic(tester, 'letters');
    await tester.scrollUntilVisible(find.text('시간 계(癸) · 상관'), 300, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    await openTopic(tester, 'stages');
    expect(find.text('초년운'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('10년마다의 흐름 보기'), 300, scrollable: find.byType(Scrollable).last);
    await tester.ensureVisible(find.text('10년마다의 흐름 보기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10년마다의 흐름 보기'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('daeun_detail')), findsOneWidget);
    expect(find.text('27세 ~ 36세 · 갑신(甲申)'), findsOneWidget); // 지금 대운이 먼저 열림
    await tester.tap(find.text('37세'));
    await tester.pumpAndSettle();
    expect(find.text('37세 ~ 46세 · 을유(乙酉)'), findsOneWidget);
    expect(find.textContaining('화합하고 손잡는 기운'), findsOneWidget); // 진유합
    expect(find.textContaining('쉽게 말하면'), findsWidgets);
    final dl = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.byKey(const Key('daeun_easy')), 300, scrollable: dl);
    await tester.scrollUntilVisible(find.text('해마다의 흐름'), 300, scrollable: dl);
    await tester.scrollUntilVisible(find.byKey(const Key('year_more_2026')), 300, scrollable: dl);
    expect(find.byKey(const Key('months_2026')), findsNothing); // 한 줄만 먼저
    await tester.ensureVisible(find.byKey(const Key('year_more_2026')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('year_more_2026')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('months_2026'))); // 화면 위쪽으로 올려 탭 막대에 안 가리게
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('months_2026')));
    await tester.pumpAndSettle();
    expect(find.text('2027년 1월'), findsOneWidget); // 축월은 다음 해 1월
    expect(find.text('달별 풀이 접기'), findsOneWidget);
  });

  testWidgets('운세 탭: 주간으로 바꾸면 7일 띠와 같은 카드', (tester) async {
    final api = await pumpApp(tester);
    await tester.tap(find.text('운세').last);
    await tester.pumpAndSettle();
    expect(find.text('총운'), findsOneWidget);
    expect(find.text('오늘의 행운 · 목의 기운'), findsOneWidget); // 오늘만 행운 카드
    expect(find.text('작은 화분'), findsOneWidget);
    await tester.tap(find.text('주간'));
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('fortune:week')), isNotEmpty);
    expect(find.text('이번 주 가장 좋은 날의 기운: 배움과 보살핌(정인)'), findsOneWidget);
    expect(find.text('재물'), findsOneWidget);
    expect(find.byKey(const Key('lucky_card')), findsNothing);
  });

  testWidgets('홈 바로가기 → 해당 분야 카드를 맨 위에 강조', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('애정'));
    await tester.pumpAndSettle();
    final love = tester.getTopLeft(find.text('애정')).dy;
    final total = tester.getTopLeft(find.text('총운')).dy;
    expect(love, lessThan(total));
  });

  testWidgets('프로필이 없으면 첫 입력 → 시간 모름으로 저장 → "내 사주가 나왔어요"', (tester) async {
    final api = await pumpApp(tester, api: FakeApi(profiles: []));
    expect(find.text('내 출생정보'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('profile_nickname')), '나');
    await tester.tap(find.byKey(const Key('profile_time_unknown')));
    await tester.pumpAndSettle();
    expect(find.textContaining('글자가 두 가지일 수 있어'), findsOneWidget);
    expect(find.byKey(const Key('step_2')), findsOneWidget);
    expect(find.textContaining('지워진 게 아니라'), findsOneWidget); // 다시 입력하는 까닭
    await tester.scrollUntilVisible(find.byKey(const Key('profile_save')), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.byKey(const Key('profile_save')));
    await tester.tap(find.byKey(const Key('profile_save')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('사주를 세우고 있어요'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('step_3')), findsOneWidget);
    final create = api.calls.firstWhere((c) => c.startsWith('create:'));
    expect(create, contains('"birth_time":null'));
    expect(create, contains('"calendar_type":"solar"'));
    expect(find.text('내 사주가 나왔어요'), findsOneWidget);
  });

  testWidgets('로그아웃 상태: 로그인 화면', (tester) async {
    await pumpApp(tester, signedIn: false);
    expect(find.byKey(const Key('login_email')), findsOneWidget);
  });

  testWidgets('궁합 탭: 나·상대·관계 고르기 → 결과(잘 맞는 점, 맞춰 갈 점) → 최근 목록 → 삭제', (tester) async {
    final api = await pumpApp(tester);
    await tester.tap(find.text('궁합').last);
    await tester.pumpAndSettle();
    expect(find.text('아직 본 궁합이 없어요.'), findsOneWidget);
    await tester.tap(find.text('가족').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('compat_run')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('compat:f26d8a60-ba60-4960-99b6-104380d399fa:fbf09a02-518c-4a46-b677-266ee5cb4ed8:family'));
    expect(find.text('궁합 결과'), findsOneWidget);
    expect(find.text('46'), findsOneWidget);
    expect(find.text('잘 맞는 점'), findsOneWidget);
    expect(find.text('일간의 기운이 같아요'), findsOneWidget);
    await tester.ensureVisible(find.text('띠가 형이에요'));
    await tester.pumpAndSettle();
    expect(find.textContaining('6글자로 셌어요'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('46점 · 중'), findsOneWidget);
    await tester.tap(find.text('46점 · 중'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제').last);
    await tester.pumpAndSettle();
    expect(api.calls.last, startsWith('compat_delete:'));
    expect(find.text('아직 본 궁합이 없어요.'), findsOneWidget);
  });

  testWidgets('홈 궁합 바로가기 → 궁합 탭', (tester) async {
    await pumpApp(tester);
    await tester.dragUntilVisible(find.byKey(const Key('home_compat')), find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_compat')));
    await tester.pumpAndSettle();
    expect(find.text('최근 본 궁합'), findsOneWidget);
  });

  testWidgets('홈 신년운세 바로가기 → 한 해 주제와 1~12월 흐름', (tester) async {
    final api = await pumpApp(tester);
    await tester.dragUntilVisible(find.byKey(const Key('home_newyear')), find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_newyear')));
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('fortune:year:')), isNotEmpty);
    expect(find.byKey(const Key('year_theme')), findsOneWidget);
    expect(find.text('2026년, 도전과 책임의 해'), findsOneWidget);
    expect(find.textContaining('단련되는 해예요'), findsOneWidget);
    // 깊게 보기: 목차, 분야별 총평, 합·충, 신살·귀인, 달별 그래프·풀이
    expect(api.calls, contains('newyear:2027'));
    await tester.dragUntilVisible(find.byKey(const Key('ny_toc')), find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('ny_field_재물')));
    await tester.pumpAndSettle();
    expect(find.text('살림이 차분하게 굴러가는 한 해예요'), findsOneWidget);
    expect(find.text('이렇게 해 보세요'), findsNothing); // 눌러야 긴 풀이
    await tester.tap(find.byKey(const Key('ny_field_재물')));
    await tester.pumpAndSettle();
    expect(find.text('이렇게 해 보세요'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('ny_toc')));
    await tester.drag(find.byType(ListView).first, const Offset(0, 250)); // 위 기간 탭에 가리지 않게
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ny_toc_2')));
    await tester.pumpAndSettle();
    expect(find.text('12신살 · 장성살'), findsOneWidget);
    expect(find.text('12운성 · 목욕'), findsOneWidget);
    expect(find.text('윗글자끼리 어울림(천간합)'), findsOneWidget);
    expect(find.byKey(const Key('ny_field_학업·계약')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('ny_m_10')));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, 250)); // 위 기간 탭에 가리지 않게
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ny_m_10')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ny_detail_10')), findsOneWidget);
    expect(find.text('이달의 신살 · 화개살'), findsOneWidget);
    for (final f in ['재물', '직장', '애정', '건강']) {
      expect(find.descendant(of: find.byKey(const Key('ny_detail_10')), matching: find.text('$f운')), findsOneWidget);
    }
    expect(find.byKey(const Key('ny_chart')), findsOneWidget);
  });

  testWidgets('홈 토정비결 바로가기 → 괘·한 해 풀이·계절별 흐름, 해 바꾸기', (tester) async {
    final api = await pumpApp(tester);
    await tester.dragUntilVisible(find.byKey(const Key('home_tojeong')), find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_tojeong')));
    await tester.pumpAndSettle();
    final first = api.calls.lastWhere((c) => c.startsWith('tojeong:'));
    expect(find.byKey(const Key('tojeong_gua')), findsOneWidget);
    expect(find.textContaining('괘'), findsWidgets);
    expect(find.text('계절·달별 흐름'), findsOneWidget);
    expect(find.textContaining('봄 (1~3월)'), findsOneWidget);
    await tester.tap(find.byTooltip('다음 해'));
    await tester.pumpAndSettle();
    final next = api.calls.lastWhere((c) => c.startsWith('tojeong:'));
    expect(int.parse(next.split(':').last), int.parse(first.split(':').last) + 1);
    expect(find.byKey(const Key('tj_field_재물')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('tj_season_겨울')));
    await tester.pumpAndSettle();
    expect(find.text('음력 12월'), findsOneWidget);
    expect(find.textContaining('이렇게 해 보세요'), findsWidgets);
  });

  testWidgets('홈 띠 운세 → 내 띠(말띠)가 맨 위, 별자리로 바꾸면 황소자리가 맨 위', (tester) async {
    final api = await pumpApp(tester);
    await tester.dragUntilVisible(find.byKey(const Key('home_tti')), find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_tti')));
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('zodiac:')), isNotEmpty);
    expect(find.text('오늘은 정사일이에요'), findsOneWidget);
    final horse = tester.getTopLeft(find.byKey(const Key('zodiac_오'))).dy;
    final rat = tester.getTopLeft(find.byKey(const Key('zodiac_자'))).dy;
    expect(horse, lessThan(rat));
    expect(find.text('나'), findsOneWidget);
    await tester.tap(find.text('별자리 운세'));
    await tester.pumpAndSettle();
    expect(find.text('오늘 달은 사수자리에 있어요'), findsOneWidget);
    expect(find.byKey(const Key('zodiac_taurus')), findsOneWidget);
    final taurus = tester.getTopLeft(find.byKey(const Key('zodiac_taurus'))).dy;
    final aries = tester.getTopLeft(find.byKey(const Key('zodiac_aries'))).dy;
    expect(taurus, lessThan(aries));
  });

  testWidgets('홈 타로 → 오늘의 카드 뒤집기 → 주제·세 장 고르기 → 섞고 직접 골라 뒤집기 → 흐름·기록', (tester) async {
    final api = await pumpApp(tester);
    await tester.dragUntilVisible(find.byKey(const Key('home_tarot')), find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_tarot')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('tarot_today'));
    expect(find.text('카드를 눌러 뒤집어 보세요'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tarot_today_card')));
    await tester.pumpAndSettle();
    final today = TarotResult.fromJson(fixture('tarot_today')).cards.single;
    expect(find.text(today.title), findsWidgets); // 카드 앞면과 풀이 제목
    expect(find.text(today.text!), findsOneWidget);
    expect(find.text('#${today.keywords.first}'), findsOneWidget);

    // 주제 '연애' → 세 장
    await tester.scrollUntilVisible(find.byKey(const Key('tarot_topic_love')), 200,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.byKey(const Key('tarot_topic_love')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('tarot_spread_three')), 200,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.byKey(const Key('tarot_spread_three')));
    await tester.pumpAndSettle();
    expect(find.text('세 장 · 과거 현재 미래'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('tarot_question')), '요즘 일이 잘 풀릴까');
    await tester.tap(find.byKey(const Key('tarot_shuffle')));
    await tester.pumpAndSettle();
    expect(find.text('마음이 가는 카드를 3장 더 골라 주세요'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tarot_pick_0')));
    await tester.tap(find.byKey(const Key('tarot_pick_5')));
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('tarot_draw')), isEmpty);
    await tester.tap(find.byKey(const Key('tarot_pick_9')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('tarot_draw:three:love:요즘 일이 잘 풀릴까'));

    final three = TarotResult.fromJson(fixture('tarot_three'));
    await tester.tap(find.byKey(const Key('tarot_card_0')));
    await tester.pumpAndSettle();
    expect(find.text(three.cards.first.title), findsOneWidget);
    expect(find.textContaining('현재 · '), findsNothing);
    expect(find.byKey(const Key('tarot_summary')), findsNothing); // 다 뒤집어야 흐름이 나옴
    await tester.tap(find.byKey(const Key('tarot_open_all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tarot_summary')), findsOneWidget);
    expect(find.text(three.summary!.text), findsOneWidget);

    // 내 타로 기록에 남음
    GoRouter.of(tester.element(find.byType(Scaffold).last)).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tarot_history')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tarot_history_0')), findsOneWidget);
    await tester.tap(find.byKey(const Key('tarot_history_0')));
    await tester.pumpAndSettle();
    expect(find.text(three.summary!.text), findsOneWidget);
  });

  testWidgets('타로 예/아니오·두 갈래 선택: 답과 주제 풀이', (tester) async {
    final api = await pumpApp(tester);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.push('/tarot/draw?spread=yesno&topic=love');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tarot_shuffle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tarot_pick_3')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('tarot_draw:yesno:love'));
    await tester.tap(find.byKey(const Key('tarot_card_0')));
    await tester.pumpAndSettle();
    final yn = TarotResult.fromJson(fixture('tarot_yesno'));
    expect(find.byKey(const Key('tarot_answer')), findsOneWidget);
    expect(find.text(yn.answer!.label), findsOneWidget);
    expect(find.text(yn.cards.single.topicText!), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    router.push('/tarot/draw?spread=choice&topic=work');
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('tarot_option_a')), '남기');
    await tester.enterText(find.byKey(const Key('tarot_option_b')), '옮기기');
    await tester.tap(find.byKey(const Key('tarot_shuffle')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byKey(Key('tarot_pick_$i')));
      await tester.pumpAndSettle();
    }
    expect(api.calls, contains('tarot_draw:choice:work:A: 남기 / B: 옮기기'));
    expect(find.byKey(const Key('tarot_card_4')), findsOneWidget);
  });

  testWidgets('이달의 타로 세 장, 2027 주제별 타로 고르기 → 네 계절 카드', (tester) async {
    final api = await pumpApp(tester);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.push('/tarot');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('tarot_month_open')), 200,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.byKey(const Key('tarot_month_open')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('tarot_month'));
    expect(find.text('12월의 타로'), findsWidgets);
    router.pop();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('tarot_theme_y2027_year')), 200,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.byKey(const Key('tarot_theme_y2027_year')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tarot_theme_head')), findsOneWidget);
    await tester.tap(find.byKey(const Key('tarot_shuffle')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(Key('tarot_pick_$i')));
      await tester.pumpAndSettle();
    }
    expect(api.calls.any((c) => c.startsWith('tarot_draw:three:') && c.contains('theme=y2027_year')), isTrue);
    expect(find.byKey(const Key('tarot_card_3')), findsOneWidget);
  });

  testWidgets('켈틱 크로스: 잠겨 있으면 먼저 잠금 카드 → 포인트로 열고 열 장 뽑기', (tester) async {
    final api = await pumpApp(tester);
    api.tarotDeepLocked = true;
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.push('/tarot');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('tarot_spread_celtic')), 200,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    expect(find.text('20P'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tarot_spread_celtic')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lock_tarot_deep')), findsOneWidget);
    await tester.tap(find.byKey(const Key('lock_open')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('20P로 열기'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('unlock:tarot_deep'));
    expect(find.byKey(const Key('tarot_shuffle')), findsOneWidget);
    await tester.tap(find.byKey(const Key('tarot_shuffle')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 10; i++) {
      await tester.tap(find.byKey(Key('tarot_pick_$i')));
      await tester.pumpAndSettle();
    }
    expect(api.calls, contains('tarot_draw:celtic:general'));
    expect(find.byKey(const Key('tarot_card_9')), findsOneWidget);
  });

  testWidgets('타로 카드 사전: 묶음 고르기 → 카드 눌러 뜻 보기', (tester) async {
    final api = await pumpApp(tester);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.push('/tarot/cards');
    await tester.pumpAndSettle();
    expect(api.calls, contains('tarot_cards'));
    expect(find.byKey(const Key('dict_major00')), findsOneWidget);
    await tester.tap(find.byKey(const Key('dict_group_cups')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dict_major00')), findsNothing);
    await tester.tap(find.byKey(const Key('dict_cups01')));
    await tester.pumpAndSettle();
    final cup = (fixture('tarot_cards')['cards'] as List).firstWhere((c) => c['code'] == 'cups01');
    expect(find.text(cup['text_up'] as String), findsOneWidget);
    expect(find.text('#${(cup['keywords_rev'] as List).first}'), findsOneWidget);
  });

  testWidgets('홈 돋보기 → 전체 메뉴 → "이사" 찾기 → 좋은 날 고르기', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('home_menu')));
    await tester.pumpAndSettle();
    expect(find.text('전체 메뉴'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('menu_search')), '이사');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('menu_좋은 날 고르기')), findsOneWidget);
    expect(find.byKey(const Key('menu_타로')), findsNothing);
    await tester.enterText(find.byKey(const Key('menu_search')), '혈액형');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu_가볍게 보는 궁합')));
    await tester.pumpAndSettle();
    expect(find.text('가볍게 보는 궁합'), findsOneWidget);
  });

  Future<void> openMenu(WidgetTester tester, String q, String title) async {
    await tester.tap(find.byKey(const Key('home_menu')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('menu_search')), q);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('menu_$title')));
    await tester.pumpAndSettle();
  }

  testWidgets('전체 메뉴 → 바이오리듬: 세 리듬 그래프와 오늘 풀이', (tester) async {
    final api = await pumpApp(tester);
    await openMenu(tester, '컨디션', '바이오리듬');
    expect(api.calls, contains('biorhythm'));
    expect(find.text('세 리듬이 모두 위에 있어 기운이 넉넉한 날이에요.'), findsOneWidget);
    expect(find.byKey(const Key('bio_chart')), findsOneWidget);
    expect(find.byKey(const Key('bio_physical')), findsOneWidget);
  });

  testWidgets('전체 메뉴 → 고민 구슬: 고민 적고 흔들면 한마디', (tester) async {
    final api = await pumpApp(tester);
    await openMenu(tester, '고민', '고민 구슬');
    await tester.enterText(find.byKey(const Key('worry_input')), '이직해도 될까요?');
    await tester.tap(find.byKey(const Key('worry_ask')));
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pumpAndSettle();
    expect(api.calls, contains('worry:이직해도 될까요?'));
    expect(find.text('지금 마음이 끌리는 쪽이 정답에 가까워요.'), findsOneWidget);
  });

  testWidgets('전체 메뉴 → 취업운·능력 평가: 올해 취업운·능력 다섯 가지·어울리는 일', (tester) async {
    final api = await pumpApp(tester);
    await openMenu(tester, '이직', '취업운·능력 평가');
    expect(api.calls, contains('career'));
    expect(find.text('2027년 취업·이직운'), findsOneWidget);
    expect(find.byKey(const Key('career_abilities')), findsOneWidget);
    expect(find.textContaining('가장 돋보이는 힘은 추진력'), findsOneWidget);
  });

  testWidgets('궁합 탭 → 가볍게 보는 궁합 → 띠 골라 보기, 별자리로 바꾸기', (tester) async {
    final api = await pumpApp(tester);
    await tester.tap(find.text('궁합').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('compat_simple')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sc_run')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('simple:tti:0:4'));
    expect(find.text('96'), findsOneWidget);
    expect(find.text('같은 목표를 향해 손발이 척척 맞는 짝이에요.'), findsOneWidget);
    await tester.tap(find.text('별자리'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sc_result')), findsNothing);
    expect(find.text('별자리 궁합 보기'), findsOneWidget);
  });

  testWidgets('홈 타고난 운명 → 계절·탄생석·전생·복·살풀이·행운의 숫자', (tester) async {
    final api = await pumpApp(tester);
    await tester.dragUntilVisible(find.byKey(const Key('home_destiny')), find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_destiny')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('destiny'));
    expect(find.text('태어난 계절 · 초여름'), findsOneWidget);
    expect(find.text('탄생석 · 5월 에메랄드'), findsOneWidget);
    expect(find.byKey(const Key('destiny_past')), findsOneWidget);
    await tester.dragUntilVisible(find.byKey(const Key('destiny_numbers')), find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.textContaining('복권'), findsOneWidget);
  });

  testWidgets('홈 심리풀이 → 테스트 고르기 → 질문 6개 → 분석 중 → 결과·비율·다시 하기', (tester) async {
    final api = await pumpApp(tester);
    await tester.dragUntilVisible(find.byKey(const Key('home_psych')), find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_psych')));
    await tester.pumpAndSettle();
    expect(find.text('나의 갓생 루틴 유형'), findsOneWidget);
    await tester.tap(find.byKey(const Key('psych_routine')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      expect(find.text('${i + 1} / 6'), findsOneWidget);
      await tester.tap(find.byKey(const Key('psych_opt_0')));
      await tester.pump();
    }
    expect(find.byKey(const Key('psych_analyzing')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();
    expect(api.calls, contains('psych:routine:000000'));
    expect(find.text('아침형 설계자'), findsWidgets);
    expect(find.text('내 답 속 유형 비율'), findsOneWidget);
    await tester.dragUntilVisible(find.byKey(const Key('psych_again')), find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('psych_again')));
    await tester.pumpAndSettle();
    expect(find.text('1 / 6'), findsOneWidget);
  });

  testWidgets('홈 꿈해몽 → 검색 → 풀이 펼치기, 분류 고르기, 못 찾으면 안내', (tester) async {
    final api = await pumpApp(tester);
    await tester.dragUntilVisible(find.byKey(const Key('home_dream')), find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_dream')));
    await tester.pumpAndSettle();
    expect(find.text('돼지 꿈'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('dream_search')), '돼지');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(api.calls, contains('dreams:돼지:'));
    expect(find.text('이렇게 찾았어요: 돼지'), findsOneWidget);
    expect(find.text('용 꿈'), findsNothing);
    await tester.tap(find.text('돼지 꿈'));
    await tester.pumpAndSettle();
    expect(find.textContaining('재물과 복이 들어온다는'), findsOneWidget);
    await tester.tap(find.text('사람'));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'dreams::사람');
    expect(find.text('조상 꿈'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('dream_search')), '외계인');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.textContaining('찾지 못했어요'), findsOneWidget);
  });

  testWidgets('홈 MBTI × 사주 × 타로 → MBTI 고르기 → 견주기·오늘의 카드·한마디, 다시 열면 저장된 MBTI', (tester) async {
    final api = await pumpApp(tester);
    await tester.dragUntilVisible(find.byKey(const Key('home_mbti')), find.byType(ListView).first, const Offset(0, -200));
    await tester.drag(find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_mbti')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mbti_picker')), findsOneWidget);
    for (final l in ['I', 'N', 'F', 'P']) {
      await tester.tap(find.byKey(Key('mbti_$l')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('mbti_done')));
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('mbti:') && c.endsWith(':INFP')), isNotEmpty);
    expect(find.text('마음속 정원사'), findsOneWidget);
    expect(find.textContaining('사주로 본 MBTI는 INTP'), findsOneWidget);
    expect(find.text('살며 길러진 모습'), findsOneWidget);
    await tester.dragUntilVisible(find.byKey(const Key('mbti_summary')), find.byType(ListView).first, const Offset(0, -300));
    expect(find.byKey(const Key('mbti_tarot')), findsOneWidget);
    // 바꾸기 → 몰라요
    await tester.dragUntilVisible(find.byKey(const Key('mbti_change')), find.byType(ListView).first, const Offset(0, 300));
    await tester.tap(find.byKey(const Key('mbti_change')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('mbti_unknown')));
    await tester.pumpAndSettle();
    expect(api.calls.last, endsWith(':-'));
    expect(find.text('사주로 본 내 MBTI'), findsOneWidget);
  });

  testWidgets('홈 평생운세 → 성향·오행·분야별 흐름·대운(지금 대운 표시)', (tester) async {
    final api = await pumpApp(tester);
    await tester.dragUntilVisible(find.byKey(const Key('home_lifetime')), find.byType(ListView).first, const Offset(0, -200));
    await tester.drag(find.byType(ListView).first, const Offset(0, -200)); // 아래 탭 막대에 가리지 않게
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_lifetime')));
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('lifetime:')), isNotEmpty);
    expect(find.text('경(庚) 일간으로 태어난 사람'), findsOneWidget);
    expect(find.textContaining('금 기운이 많아요.'), findsOneWidget);
    expect(find.text('직장·사업'), findsOneWidget);
    await tester.dragUntilVisible(find.byKey(const Key('daeun_current')), find.byType(ListView).first, const Offset(0, -200));
    expect(find.text('27~36세'), findsOneWidget);
    expect(find.text('가장 힘이 실리는 때: 37세부터 10년'), findsOneWidget);
  });

  testWidgets('유료 잠금: 평생운세 잠금 카드 → 포인트로 열기 → 풀이', (tester) async {
    final api = FakeApi()..lifetimeLocked = true;
    await pumpApp(tester, api: api);
    await tester.dragUntilVisible(find.byKey(const Key('home_lifetime')), find.byType(ListView).first, const Offset(0, -200));
    await tester.drag(find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_lifetime')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lock_lifetime')), findsOneWidget);
    // 30P 로는 모자라 충전 버튼
    expect(find.byKey(const Key('lock_charge')), findsOneWidget);
    expect(find.text('포인트 충전하기 (20P 모자라요)'), findsOneWidget);

    // 운영자 시험 충전 → 돌아오면 열기 버튼
    api.canTest = true;
    await tester.tap(find.byKey(const Key('lock_charge')));
    await tester.pumpAndSettle();
    expect(find.text('30P'), findsWidgets);
    await tester.tap(find.byKey(const Key('test_points_220')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('test_purchase:points_220'));
    expect(find.textContaining('시험 충전 220P 완료'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lock_open')), findsOneWidget);
    await tester.tap(find.byKey(const Key('lock_open')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('50P로 열기'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('unlock:lifetime'));
    expect(find.text('경(庚) 일간으로 태어난 사람'), findsOneWidget);
    expect(find.byKey(const Key('lock_lifetime')), findsNothing);
  });

  testWidgets('마이 > 포인트: 잔액·상품·가격표·내역, 결제 준비 중 안내', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('마이').last);
    await tester.pumpAndSettle();
    expect(find.text('30P · 충전하기, 내역'), findsOneWidget);
    await tester.tap(find.byKey(const Key('my_points')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('points_balance')), findsOneWidget);
    expect(find.textContaining('지금은 모든 풀이를 포인트 없이'), findsOneWidget);
    expect(find.textContaining('결제 준비 중이에요'), findsOneWidget);
    expect(find.text('3,300원'), findsOneWidget);
    expect(find.byKey(const Key('test_points_30')), findsNothing); // 운영자가 아니면 시험 충전 없음
    await tester.scrollUntilVisible(find.text('가입 축하 포인트'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('+30P'), findsOneWidget);
  });

  testWidgets('홈 출석 카드 → 도장 찍기 → 달력에 도장, 연속 출석', (tester) async {
    final api = FakeApi()..attendanceDays.addAll(['2026-12-07', '2026-12-08']);
    await pumpApp(tester, api: api);
    expect(find.text('2일 연속 출석 중'), findsOneWidget);
    await tester.tap(find.byKey(const Key('home_attendance')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('stamp_8')), findsOneWidget);
    expect(find.byKey(const Key('stamp_9')), findsNothing);
    await tester.tap(find.byKey(const Key('check_in')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('check_in'));
    expect(find.text('출석 완료! 3일 연속이에요.'), findsOneWidget);
    expect(find.byKey(const Key('stamp_9')), findsOneWidget);
    expect(find.text('오늘 출석 완료'), findsOneWidget);
    await tester.tap(find.byTooltip('이전 달'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('attendance:2026-11'));
  });

  testWidgets('오운완: 홈 카드 → 오늘의 운세 → 도장 쾅, 출석 화면 보상표', (tester) async {
    final api = FakeApi()
      ..ounwanOn = true
      ..attendanceDays.addAll(['2026-12-07', '2026-12-08']);
    await pumpApp(tester, api: api);
    expect(find.text('오늘의 운세 보고 오운완 도장 받기'), findsOneWidget);
    expect(find.text('내일도 오면 3일 연속 보상 3P'), findsOneWidget);
    await tester.tap(find.byKey(const Key('home_attendance')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('check_in:fortune'));
    expect(find.byKey(const Key('ounwan_stamp')), findsOneWidget);
    expect(find.text('오운완! 도장 쾅'), findsOneWidget);
    expect(find.text('3일 연속 · +4P 받았어요'), findsOneWidget);

    // 다른 날 운세에는 도장 카드가 없다
    await tester.tap(find.byTooltip('다음'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ounwan_stamp')), findsNothing);
    await tester.tap(find.text('오늘로'));
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('check_in')).length, 1); // 하루 한 번만

    await tester.tap(find.byKey(const Key('ounwan_stamp')));
    await tester.pumpAndSettle();
    expect(find.text('오운완 챌린지'), findsOneWidget);
    expect(find.text('오늘 오운완 완료'), findsOneWidget);
    expect(find.byKey(const Key('ounwan_roadmap')), findsOneWidget);
    expect(find.text('7일 연속이면 7P · 4일 남았어요'), findsWidgets);
    expect(find.byKey(const Key('mission_card')), findsOneWidget); // 하루 세 번 미션도 출석 화면에
    await tester.scrollUntilVisible(find.byKey(const Key('stamp_9')), 300, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('stamp_9')), findsOneWidget);
  });

  testWidgets('운세 공유: 미리 보기 → 이미지로 보내기(PNG + 한 줄)', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('운세').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('공유하기'));
    await tester.pumpAndSettle();
    expect(find.byType(ShareCardView), findsOneWidget);
    expect(find.textContaining('님의 운세'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('share_send')));
      for (var i = 0; i < 20 && shared.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    expect(shared, hasLength(1));
    expect(shared.single.$1, greaterThan(1000)); // PNG 바이트
    expect(shared.single.$2, contains('총운'));
  });

  testWidgets('궁합·타로 공유 버튼 → 미리 보기', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('궁합').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('가족').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('compat_run')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('공유하기'));
    await tester.pumpAndSettle();
    expect(find.byType(ShareCardView), findsOneWidget);
    expect(find.text('궁합 점수'), findsOneWidget);
    await tester.tap(find.byType(BackButton).first);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('홈').last);
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.byKey(const Key('home_tarot')), find.byType(ListView).first, const Offset(0, -200));
    await tester.tap(find.byKey(const Key('home_tarot')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tarot_today_card')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tarot_share')));
    await tester.pumpAndSettle();
    expect(find.text('오늘의 타로'), findsOneWidget);
  });

  testWidgets('운세·궁합 화면의 책갈피 → 보관함 저장', (tester) async {
    final api = await pumpApp(tester);
    await tester.tap(find.text('운세').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('주간'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('보관함에 저장'));
    await tester.pumpAndSettle();
    expect(api.calls.last, startsWith('save_fortune:f26d8a60-ba60-4960-99b6-104380d399fa:week:'));
    expect(find.text('보관함에 저장했어요.'), findsOneWidget);

    await tester.tap(find.text('궁합').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('compat_run')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('보관함에 저장'));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'save_compat:6c0f3f0e-3b7a-4c55-9a0e-6f8e2f1d5a01');
  });

  testWidgets('마이 > 보관함: 목록 → 운세·궁합 다시 보기 → 밀어서 삭제', (tester) async {
    final api = await pumpApp(tester);
    await tester.tap(find.text('마이').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('my_saved')));
    await tester.pumpAndSettle();
    expect(find.text('나 · 주간 운세'), findsOneWidget);
    expect(find.text('나 · 엄마 궁합'), findsOneWidget);

    await tester.tap(find.text('나 · 주간 운세'));
    await tester.pumpAndSettle();
    expect(find.textContaining('에 저장한 결과예요'), findsOneWidget);
    expect(find.text('이번 주 가장 좋은 날의 기운: 배움과 보살핌(정인)'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text('나 · 엄마 궁합'));
    await tester.pumpAndSettle();
    expect(find.text('46'), findsOneWidget);
    expect(find.text('일간의 기운이 같아요'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.drag(find.text('나 · 주간 운세'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'saved_delete:5a1e0c55-0f01-4d0e-9b5f-2f6a3e0b7c11');
    expect(find.text('나 · 주간 운세'), findsNothing);
    expect(find.text('나 · 엄마 궁합'), findsOneWidget);
  });

  testWidgets('마이 > 고객센터: FAQ 펼쳐 보기 → 1:1 문의 남기기 → 답변 보기 → 삭제', (tester) async {
    final api = await pumpApp(tester);
    await tester.tap(find.text('마이').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('my_support')));
    await tester.pumpAndSettle();
    expect(find.text('사주·운세'), findsOneWidget); // 분류 제목
    expect(find.text('계정'), findsOneWidget);
    await tester.tap(find.text('태어난 시간을 몰라도 사주를 볼 수 있나요?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('시주(태어난 시간의 기둥)를 비워'), findsOneWidget);

    await tester.tap(find.byKey(const Key('support_inquiries')));
    await tester.pumpAndSettle();
    expect(find.text('답변 완료'), findsOneWidget);
    expect(find.text('답변 대기'), findsOneWidget);

    await tester.tap(find.byKey(const Key('inquiry_new')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inquiry_send')));
    await tester.pumpAndSettle();
    expect(find.text('제목과 내용을 입력해 주세요.'), findsOneWidget);
    await tester.tap(find.text('보관함'));
    await tester.enterText(find.byKey(const Key('inquiry_title')), '저장이 안 돼요');
    await tester.enterText(find.byKey(const Key('inquiry_body')), '책갈피를 눌러도 안 보여요');
    await tester.tap(find.byKey(const Key('inquiry_send')));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'inquiry:보관함:저장이 안 돼요:책갈피를 눌러도 안 보여요');
    expect(find.text('저장이 안 돼요'), findsOneWidget);
    expect(find.text('답변 대기'), findsNWidgets(2));

    await tester.tap(find.text('궁합 점수 기준이 궁금해요'));
    await tester.pumpAndSettle();
    expect(find.text('답변'), findsOneWidget);
    expect(find.textContaining("'이렇게 봤어요'를 참고해 주세요"), findsOneWidget);
    await tester.tap(find.byTooltip('삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제').last);
    await tester.pumpAndSettle();
    expect(api.calls.last, 'inquiry_delete:2');
    expect(find.text('궁합 점수 기준이 궁금해요'), findsNothing);
  });

  testWidgets('설정 > 오늘의 운세 알림: 켜면 휴대폰을 등록하고 오전·오후 시각을 바꾼다, 로그아웃하면 지운다', (tester) async {
    final api = await pumpApp(tester);
    expect(api.calls, contains('device+:tok-1')); // 로그인돼 있으면 앱을 켤 때 등록
    api.calls.clear();
    await tester.tap(find.text('마이').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notifications_tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('morning_push_switch')));
    await tester.pumpAndSettle();
    expect(api.calls, ['device+:tok-1', 'notif:true:8:false:15']);
    await tester.tap(find.byKey(const Key('push_hour')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('오전 7시').last);
    await tester.pumpAndSettle();
    expect(api.calls.last, 'notif:true:7:false:15');
    await tester.tap(find.byKey(const Key('afternoon_push_switch')));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'notif:true:7:true:15');
    await tester.tap(find.byKey(const Key('afternoon_hour')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('오후 5시').last);
    await tester.pumpAndSettle();
    expect(api.calls.last, 'notif:true:7:true:17');

    await tester.tap(find.byType(BackButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('로그아웃').last); // 확인 창
    await tester.pumpAndSettle();
    expect(api.calls, contains('device-:tok-1'));
  });

  testWidgets('앱을 다시 깔았을 때 아침 알림이 켜져 있으면 알림 허용을 다시 묻는다', (tester) async {
    final api = FakeApi();
    await api.putNotificationSettings(const NotificationSettings(morningPush: true, pushHour: 8));
    final push = FakePush();
    await pumpApp(tester, api: api, push: push);
    expect(api.calls, contains('device+:tok-1'));
    expect(push.permissionAsks, 1);

    final push2 = FakePush();
    await pumpApp(tester, push: push2); // 알림을 안 켰으면 묻지 않음
    expect(push2.permissionAsks, 0);
  });

  testWidgets('알림을 쓸 수 없는 빌드면 안내만 보여 준다', (tester) async {
    final api = await pumpApp(tester, push: FakePush(isAvailable: false));
    await tester.tap(find.text('마이').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notifications_tile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('push_unavailable')), findsOneWidget);
    expect(api.calls.where((c) => c.startsWith('device')), isEmpty);
  });

  testWidgets('로그인이 저절로 풀리면 로그인 화면에 까닭을 보여 준다', (tester) async {
    await pumpApp(tester, signedIn: false);
    final container = ProviderScope.containerOf(tester.element(find.byType(SajuApp)));
    container.read(authProvider.notifier).markSignedOut(reason: 'INVALID_TOKEN');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('signout_notice')), findsOneWidget);
    expect(find.textContaining('(INVALID_TOKEN)'), findsOneWidget);
  });

  testWidgets('마이 > 친구 초대: 내 코드 보내기, 친구 코드 넣기', (tester) async {
    final api = await pumpApp(tester);
    await tester.tap(find.text('마이').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('my_invite')));
    await tester.pumpAndSettle();
    expect(find.text('MOON42'), findsOneWidget);
    expect(find.text('2명'), findsOneWidget);
    await tester.tap(find.byKey(const Key('invite_share')));
    await tester.pumpAndSettle();
    expect(shared.last.$2, contains('MOON42'));
    await tester.enterText(find.byKey(const Key('invite_input')), 'NOPE11');
    await tester.tap(find.byKey(const Key('invite_redeem')));
    await tester.pumpAndSettle();
    expect(find.text('없는 초대 코드예요. 다시 확인해 주세요.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('invite_input')), 'STAR77');
    await tester.tap(find.byKey(const Key('invite_redeem')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('redeem:STAR77'));
    expect(find.text('친구 초대 코드를 이미 넣었어요.'), findsOneWidget);
  });

  testWidgets('앱을 켜 둔 채 알림이 오면 위에 배너, 보기를 누르면 그 화면으로', (tester) async {
    final push = FakePush();
    await pumpApp(tester, push: push);
    push.foreground.add(const ForegroundPush('새벽님의 오늘 운세', '83점, 차근차근 해 나가기 좋은 날', '/fortune'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('push_banner')), findsOneWidget);
    expect(find.text('새벽님의 오늘 운세'), findsOneWidget);
    await tester.tap(find.text('보기'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('push_banner')), findsNothing);
    expect(find.text('총운'), findsWidgets); // 운세 탭

    // 아무것도 안 누르면 8초 뒤 저절로 닫힌다
    push.foreground.add(const ForegroundPush('알림', '내용', null));
    await tester.pumpAndSettle();
    expect(find.text('보기'), findsNothing); // 갈 화면이 없으면 '보기' 없음
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('push_banner')), findsNothing);
  });

  testWidgets('키 없는 빌드에는 간편 로그인 버튼이 없다', (tester) async {
    await pumpApp(tester, signedIn: false);
    expect(find.byKey(const Key('social_kakao')), findsNothing);
    expect(find.text('또는 이메일로'), findsNothing);
  });

  testWidgets('카카오로 처음 시작: 생년월일·약관 동의만 받고 가입 → 첫 프로필 입력', (tester) async {
    final api = FakeApi(profiles: []);
    await pumpApp(tester, api: api, signedIn: false, social: _FakeSocial());
    expect(find.byKey(const Key('social_google')), findsOneWidget);
    await tester.tap(find.byKey(const Key('social_kakao')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('social:kakao:kakao-token:-:falsefalse'));
    expect(find.text('간편 가입'), findsOneWidget);
    expect(find.byKey(const Key('signup_email')), findsNothing);
    await tester.enterText(find.byKey(const Key('signup_birth')), '19900515');
    await tester.enterText(find.byKey(const Key('signup_invite')), 'STAR77');
    await tester.tap(find.text('모두 동의'));
    await tester.ensureVisible(find.text('동의하고 시작하기'));
    await tester.tap(find.text('동의하고 시작하기'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('social:kakao:kakao-token:1990-05-15:truetrue'));
    expect(api.calls, contains('redeem:STAR77'));
    expect(find.text('내 출생정보'), findsOneWidget);
  });

  testWidgets('간편 로그인을 취소하면 아무 일도 없다', (tester) async {
    final api = FakeApi();
    await pumpApp(tester, api: api, signedIn: false, social: _FakeSocial(cancel: true));
    await tester.tap(find.byKey(const Key('social_google')));
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('social:')), isEmpty);
    expect(find.text('로그인'), findsWidgets);
  });

  testWidgets('회원가입: 생년월일은 숫자 8자리만 넣으면 된다', (tester) async {
    await pumpApp(tester, signedIn: false);
    await tester.tap(find.textContaining('회원가입').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('signup_birth')), '19900515');
    await tester.pump();
    expect(find.text('1990.05.15'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('signup_birth')), '19900231');
    await tester.scrollUntilVisible(find.byKey(const Key('signup_submit')), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('signup_submit')));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.text('없는 날짜예요. 다시 확인해 주세요.'), findsOneWidget);
  });

  testWidgets('홈 AI 상담(운영자 시험) → 국외 이전 동의 → 추천 질문 → 답, 포인트 차감', (tester) async {
    final api = FakeApi()..aiOpen = true;
    await pumpApp(tester, api: api);
    await tester.dragUntilVisible(find.byKey(const Key('home_ai')), find.byType(ListView).first, const Offset(0, -200));
    await tester.drag(find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.text('시험 중'), findsOneWidget);
    await tester.tap(find.byKey(const Key('home_ai')));
    await tester.pumpAndSettle();
    expect(find.text('AI 상담을 시작하기 전에'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ai_agree')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('ai-consent'));
    expect(find.textContaining('운영자 시험 중'), findsOneWidget);
    final before = api.points;
    await tester.tap(find.text('지금 대운은 어떤 시기인가요?'));
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('ai-ask:') && c.endsWith(':new:지금 대운은 어떤 시기인가요?')), isNotEmpty);
    expect(find.textContaining('정재 운이 들어와'), findsOneWidget);
    expect(api.points, before - 10);

    await tester.enterText(find.byKey(const Key('ai_input')), '그럼 내년은요?');
    await tester.tap(find.byKey(const Key('ai_send')));
    await tester.pumpAndSettle();
    expect(api.calls.last, endsWith(':chat-1:그럼 내년은요?'));
    expect(find.textContaining('정재 운이 들어와'), findsNWidgets(2));
  });

  // ---------- 앱 활성화 ----------

  Future<void> openFromHome(WidgetTester tester, String key) async {
    await tester.dragUntilVisible(find.byKey(Key(key)), find.byType(ListView).first, const Offset(0, -200));
    await tester.ensureVisible(find.byKey(Key(key))); // 화면 위쪽으로(아래 탭 막대에 가리지 않게)
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('홈: 오늘의 행운 한 줄, 이번 주 1위 띠와 내 띠 순위', (tester) async {
    await pumpApp(tester);
    expect(find.text('🍀 행운의 색 연두 · 행운템 작은 화분'), findsOneWidget);
    await tester.dragUntilVisible(find.byKey(const Key('home_ranking')), find.byType(ListView).first, const Offset(0, -200));
    expect(find.text('이번 주 운 좋은 띠 1위 · 쥐띠'), findsOneWidget);
    expect(find.textContaining('내 말띠는 7위예요'), findsOneWidget);
  });

  testWidgets('운세: 행운템 쇼핑 버튼, "오늘 운세 맞았나요?" 누르면 일기에 남고 일기 화면에서 메모', (tester) async {
    final api = await pumpApp(tester);
    await tester.tap(find.text('운세').last);
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.byKey(const Key('lucky_tip')), find.byType(ListView).first, const Offset(0, -200));
    expect(find.text('작은 화분 찾기'), findsOneWidget);
    expect(find.text('연두 소품 보기'), findsOneWidget);
    await tester.dragUntilVisible(find.byKey(const Key('diary_hit_yes')), find.byType(ListView).first, const Offset(0, -300));
    await tester.drag(find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('diary_hit_yes')));
    await tester.pumpAndSettle();
    expect(api.calls, contains(startsWith('diary+:')));
    expect(find.textContaining('오늘의 운세 일기 🎯 잘 맞았어요'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5)); // 안내 스낵바가 사라지게
    await tester.ensureVisible(find.byKey(const Key('diary_open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('diary_open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('diary_stats')), findsOneWidget);
    expect(find.text('점심에 좋은 소식'), findsOneWidget);
    await tester.tap(find.byKey(const Key('diary_write')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('editor_hit_some')));
    await tester.enterText(find.byKey(const Key('editor_memo')), '면접 잘 봤다');
    await tester.tap(find.byKey(const Key('editor_save')));
    await tester.pumpAndSettle();
    expect(api.calls.last, startsWith('diary'));
    expect(api.calls, contains(endsWith(':some:-:면접 잘 봤다')));
  });

  testWidgets('하루 세 번 운세 미션: 오늘의 운세를 보면 지금 시간대 완료, 출석 화면에도 보임', (tester) async {
    final api = await pumpApp(tester);
    await tester.tap(find.text('운세').last);
    await tester.pumpAndSettle();
    expect(api.calls, contains('mission:morning'));
    expect(find.byKey(const Key('mission_card')), findsOneWidget);
    expect(find.text('오전 운세 미션 완료! 1P를 드렸어요.'), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);
  });

  testWidgets('일주일 행운: 오늘의 운세 행운 카드에서 열고 요일 고르기', (tester) async {
    final api = await pumpApp(tester);
    await tester.tap(find.text('운세').last);
    await tester.pumpAndSettle();
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.byKey(const Key('lucky_week_open')), 300, scrollable: list);
    tester.widget<ButtonStyleButton>(find.byKey(const Key('lucky_week_open'))).onPressed!(); // 아래 탭 막대에 가려도 열리게
    await tester.pumpAndSettle();
    expect(api.calls, contains('lucky_week'));
    expect(find.textContaining('12월 18일 금요일'), findsOneWidget);
    await tester.tap(find.byKey(const Key('lw_day_2')));
    await tester.pumpAndSettle();
    expect(find.textContaining('12월 20일 일요일'), findsOneWidget);
    expect(find.byKey(const Key('lw_money')), findsOneWidget);
    expect(find.byKey(const Key('lw_hobby')), findsOneWidget);
  });

  testWidgets('가족 운세: 점수 순서·1등 안내, 공유하면 이미지와 글', (tester) async {
    final api = await pumpApp(tester);
    await openFromHome(tester, 'home_family');
    expect(api.calls, contains('family'));
    expect(find.byKey(const Key('family_headline')), findsOneWidget);
    expect(find.textContaining('오늘은 엄마님 운이 가장 좋아요'), findsOneWidget);
    expect(find.byKey(const Key('family_1')), findsOneWidget);
    expect(find.text('🥇'), findsOneWidget);
    await tester.tap(find.byKey(const Key('family_field_wealth')));
    await tester.pumpAndSettle();
    expect(find.textContaining('달님님 재물운이 가장 좋아요'), findsOneWidget);
    expect(find.text('93'), findsOneWidget);
    await tester.tap(find.byKey(const Key('family_share')));
    await tester.pumpAndSettle();
    expect(find.byType(ShareCardView), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('share_send')));
      for (var i = 0; i < 20 && shared.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    expect(shared.single.$2, startsWith('[갓생사주] 12월 16일 우리 운세'));
  });

  testWidgets('좋은 날 고르기: 이사 좋은 날 다섯, 면접은 잠겨 있으면 포인트로 열기', (tester) async {
    final api = await pumpApp(tester);
    await openFromHome(tester, 'home_taeil');
    expect(api.calls, contains('taeil:move'));
    expect(find.byKey(const Key('taeil_best_1')), findsOneWidget);
    expect(find.textContaining('손 없는 날'), findsWidgets);
    await tester.tap(find.byKey(const Key('taeil_interview')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lock_taeil')), findsOneWidget);
    expect(find.textContaining('가장 좋은 날 다섯'), findsOneWidget);
  });

  testWidgets('이번 주 순위: 내 띠 칸, 별자리로 바꾸기', (tester) async {
    await pumpApp(tester);
    await openFromHome(tester, 'home_ranking');
    expect(find.byKey(const Key('weekly_mine')), findsOneWidget);
    expect(find.text('내 띠 말띠'), findsOneWidget);
    expect(find.text('쥐띠'), findsOneWidget);
    await tester.tap(find.text('별자리 순위'));
    await tester.pumpAndSettle();
    expect(find.textContaining('내 별자리'), findsOneWidget);
  });

  testWidgets('소원 빌기: 시즌 안내, 부적 고르고 소원 적어 빌면 부적이 나오고 내 소원에 쌓임', (tester) async {
    final api = await pumpApp(tester);
    await openFromHome(tester, 'home_wish');
    expect(find.text('새해 소원 빌기'), findsWidgets);
    expect(find.byKey(const Key('charm_newyear')), findsOneWidget);
    await tester.tap(find.byKey(const Key('charm_newyear')));
    await tester.tap(find.byKey(const Key('color_red')));
    await tester.pump();
    await tester.dragUntilVisible(find.byKey(const Key('wish_text')), find.byType(ListView).first, const Offset(0, -200));
    await tester.tap(find.byKey(const Key('wishcat_health')));
    await tester.enterText(find.byKey(const Key('wish_text')), '가족 모두 건강하기');
    await tester.pump();
    await tester.dragUntilVisible(find.byKey(const Key('wish_submit')), find.byType(ListView).first, const Offset(0, -200));
    await tester.tap(find.byKey(const Key('wish_submit')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('wish+:health:가족 모두 건강하기:newyear:red'));
    expect(find.byKey(const Key('wish_done')), findsOneWidget);
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('가족 모두 건강하기'), find.byType(ListView).first, const Offset(0, -200));
    expect(find.text('가족 모두 건강하기'), findsOneWidget);
  });
}

class _FakeSocial extends SocialAuth {
  _FakeSocial({this.cancel = false});
  final bool cancel;
  @override
  bool get kakaoEnabled => true;
  @override
  bool get googleEnabled => true;
  @override
  Future<String?> token(SocialProvider p) async => cancel ? null : '${p.name}-token';
  @override
  Future<void> signOut() async {}
}
