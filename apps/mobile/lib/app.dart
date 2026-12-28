import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/app_update.dart';
import 'core/config.dart';
import 'core/push.dart';
import 'core/social_login.dart';
import 'core/theme.dart';
import 'features/ai/ai_chat_screen.dart';
import 'features/attendance/attendance_screen.dart';
import 'features/compat/compat_screens.dart';
import 'features/dream/dream_screen.dart';
import 'features/fortune/fortune_screen.dart';
import 'features/fortune/lucky_week_screen.dart';
import 'features/life/life_screens.dart';
import 'features/saju/calendar_screen.dart';
import 'features/home/home_screen.dart';
import 'features/lifetime/lifetime_screen.dart';
import 'features/mbti/mbti_screen.dart';
import 'features/menu/menu_screen.dart';
import 'features/compat/simple_compat_screen.dart';
import 'features/destiny/destiny_screen.dart';
import 'features/diary/diary_screen.dart';
import 'features/family/family_screen.dart';
import 'features/taeil/taeil_screen.dart';
import 'features/wish/wish_screen.dart';
import 'features/psych/psych_screen.dart';
import 'features/zodiac/weekly_screen.dart';
import 'features/my/my_screens.dart';
import 'features/my/saved_screens.dart';
import 'features/my/support_screens.dart';
import 'features/points/points_screen.dart';
import 'features/profile/profile_form_screen.dart';
import 'features/saju/making_screen.dart';
import 'features/saju/saju_screens.dart';
import 'features/saju/topics.dart';
import 'features/saju/words_screen.dart';
import 'features/invite/invite_screen.dart';
import 'features/start/server_screen.dart';
import 'features/start/start_screens.dart';
import 'features/tarot/tarot_draw_screen.dart';
import 'features/tarot/tarot_more_screens.dart';
import 'features/tarot/tarot_screen.dart';
import 'features/tojeong/tojeong_screen.dart';
import 'features/zodiac/zodiac_screen.dart';
import 'models/models.dart' show Period;
import 'state/providers.dart';

final _rootKey = GlobalKey<NavigatorState>();

/// 앱 어디서든 배너·스낵바를 띄우는 열쇠(앱을 켜 둔 채 받은 알림 배너)
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

const _publicPaths = {'/welcome', '/login', '/signup'};

/// 로그인 상태에 따라 갈 곳을 정한다.
String? authRedirect(AuthStatus status, String loc, {required bool onboardingSeen}) {
  // 약관과 서버 주소 화면은 로그인 전후 언제나 열 수 있다
  final isTerms = loc.startsWith('/terms') || loc == '/server';
  switch (status) {
    case AuthStatus.unknown:
      return loc == '/splash' ? null : '/splash';
    case AuthStatus.signedOut:
      if (_publicPaths.contains(loc) || isTerms) return null;
      return onboardingSeen ? '/login' : '/welcome';
    case AuthStatus.signedIn:
      if (loc == '/splash' || _publicPaths.contains(loc)) return '/gate';
      return null;
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<AuthStatus>(ref.read(authProvider));
  ref.listen(authProvider, (_, s) => refresh.value = s);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) =>
        authRedirect(ref.read(authProvider), state.matchedLocation, onboardingSeen: onboardingSeen(ref)),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/gate', builder: (_, _) => const GateScreen()),
      GoRoute(path: '/welcome', builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/signup', builder: (_, s) => SignupScreen(social: s.extra as SocialPending?)),
      if (AppConfig.showServerSetting) GoRoute(path: '/server', builder: (_, _) => const ServerAddressScreen()),
      GoRoute(path: '/terms/:kind', builder: (_, s) => TermsScreen(kind: s.pathParameters['kind']!)),
      GoRoute(
        path: '/profile/new',
        builder: (_, s) => ProfileFormScreen(
          first: s.uri.queryParameters['first'] == '1',
          relation: s.uri.queryParameters['relation'],
        ),
      ),
      GoRoute(path: '/making', builder: (_, _) => const MakingScreen()),
      GoRoute(path: '/dream', builder: (_, _) => const DreamScreen()),
      GoRoute(path: '/menu', builder: (_, _) => const MenuScreen()),
      GoRoute(path: '/simple-compat', builder: (_, _) => const SimpleCompatScreen()),
      GoRoute(path: '/destiny', builder: (_, _) => const DestinyScreen()),
      GoRoute(path: '/lucky-week', builder: (_, _) => const LuckyWeekScreen()),
      GoRoute(path: '/biorhythm', builder: (_, _) => const BiorhythmScreen()),
      GoRoute(path: '/worry-ball', builder: (_, _) => const WorryBallScreen()),
      GoRoute(path: '/career', builder: (_, _) => const CareerScreen()),
      GoRoute(path: '/psych', builder: (_, _) => const PsychListScreen()),
      GoRoute(path: '/psych/:id', builder: (_, s) => PsychTestScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/ai', builder: (_, _) => const AiChatScreen()),
      GoRoute(path: '/tarot', builder: (_, _) => const TarotScreen()),
      GoRoute(
        path: '/tarot/draw',
        builder: (_, st) => TarotDrawScreen(
          spread: st.uri.queryParameters['spread'] ?? 'three',
          topic: st.uri.queryParameters['topic'] ?? 'general',
          theme: st.uri.queryParameters['theme'],
        ),
      ),
      GoRoute(path: '/tarot/cards', builder: (_, _) => const TarotDictionaryScreen()),
      GoRoute(path: '/tarot/month', builder: (_, _) => const TarotMonthScreen()),
      GoRoute(path: '/tarot/history', builder: (_, _) => const TarotHistoryScreen()),
      GoRoute(
        path: '/zodiac',
        builder: (_, s) => ZodiacScreen(stars: s.uri.queryParameters['tab'] == 'star'),
      ),
      GoRoute(
        path: '/tojeong',
        builder: (_, s) => TojeongScreen(year: int.tryParse(s.uri.queryParameters['year'] ?? '')),
      ),
      GoRoute(path: '/attendance', builder: (_, _) => const AttendanceScreen()),
      GoRoute(path: '/lifetime', builder: (_, _) => const LifetimeScreen()),
      GoRoute(path: '/mbti', builder: (_, _) => const MbtiScreen()),
      GoRoute(path: '/family', builder: (_, _) => const FamilyScreen()),
      GoRoute(path: '/diary', builder: (_, _) => const DiaryScreen()),
      GoRoute(path: '/taeil', builder: (_, s) => TaeilScreen(purpose: s.uri.queryParameters['purpose'])),
      GoRoute(path: '/ranking', builder: (_, s) => WeeklyRankScreen(stars: s.uri.queryParameters['tab'] == 'star')),
      GoRoute(path: '/wish', builder: (_, _) => const WishScreen()),
      GoRoute(path: '/profile/:id/edit', builder: (_, s) => ProfileFormScreen(editId: s.pathParameters['id'])),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _TabShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/saju',
              builder: (_, s) => SajuScreen(welcome: s.uri.queryParameters['welcome'] == '1'),
              routes: [
                GoRoute(path: 'detail', parentNavigatorKey: _rootKey, builder: (_, _) => const SajuDetailScreen()),
                GoRoute(path: 'words', parentNavigatorKey: _rootKey, builder: (_, _) => const WordsScreen()),
                GoRoute(
                  path: 'read/:topic',
                  parentNavigatorKey: _rootKey,
                  // 주제를 바꿔 갈 때도 새 화면으로 넘어가고 맨 위부터 보이게
                  pageBuilder: (_, s) => MaterialPage(
                    key: ValueKey('read_${s.pathParameters['topic']}'),
                    child: TopicScreen(name: s.pathParameters['topic']!),
                  ),
                ),
                GoRoute(path: 'daeun', parentNavigatorKey: _rootKey, builder: (_, _) => const DaeunScreen()),
                GoRoute(path: 'calendar', parentNavigatorKey: _rootKey, builder: (_, _) => const CalendarScreen()),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/fortune',
              builder: (_, s) {
                final q = s.uri.queryParameters;
                return FortuneScreen(
                  key: ValueKey(s.uri.query),
                  field: q['field'],
                  period: q['period'] == 'year' ? Period.year : null,
                  date: DateTime.tryParse(q['date'] ?? ''),
                );
              },
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/compat',
              builder: (_, _) => const CompatScreen(),
              routes: [
                GoRoute(
                  path: ':id',
                  parentNavigatorKey: _rootKey,
                  builder: (_, s) => CompatResultScreen(id: s.pathParameters['id']!),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/my',
              builder: (_, _) => const MyScreen(),
              routes: [
                GoRoute(path: 'profiles', parentNavigatorKey: _rootKey, builder: (_, _) => const ProfilesScreen()),
                GoRoute(path: 'settings', parentNavigatorKey: _rootKey, builder: (_, _) => const SettingsScreen()),
                GoRoute(
                    path: 'notifications', parentNavigatorKey: _rootKey, builder: (_, _) => const NotificationScreen()),
                GoRoute(path: 'notices', parentNavigatorKey: _rootKey, builder: (_, _) => const NoticesScreen()),
                GoRoute(path: 'support', parentNavigatorKey: _rootKey, builder: (_, _) => const SupportScreen()),
                GoRoute(
                    path: 'support/inquiries', parentNavigatorKey: _rootKey, builder: (_, _) => const InquiriesScreen()),
                GoRoute(
                    path: 'support/inquiries/new',
                    parentNavigatorKey: _rootKey,
                    builder: (_, _) => const InquiryFormScreen()),
                GoRoute(
                  path: 'support/inquiries/:id',
                  parentNavigatorKey: _rootKey,
                  builder: (_, s) => InquiryDetailScreen(id: int.parse(s.pathParameters['id']!)),
                ),
                GoRoute(path: 'points', parentNavigatorKey: _rootKey, builder: (_, _) => const PointsScreen()),
                GoRoute(path: 'invite', parentNavigatorKey: _rootKey, builder: (_, _) => const InviteScreen()),
                GoRoute(path: 'saved', parentNavigatorKey: _rootKey, builder: (_, _) => const SavedListScreen()),
                GoRoute(
                  path: 'saved/:id',
                  parentNavigatorKey: _rootKey,
                  builder: (_, s) => SavedDetailScreen(id: s.pathParameters['id']!),
                ),
              ],
            ),
          ]),
        ],
      ),
    ],
  );
  // 알림을 눌러 앱이 앞으로 오면 그 화면(오늘의 운세)으로 간다. 로그인돼 있을 때만.
  final sub = ref.read(pushServiceProvider).onOpenRoute.listen((route) {
    if (ref.read(authProvider) == AuthStatus.signedIn) router.go(route);
  });
  ref.onDispose(sub.cancel);
  // 앱을 켜 둔 채 알림이 오면 화면 위에 배너로 보여 준다(안드로이드는 이때 알림창에 띄우지 않는다)
  final fg = ref.read(pushServiceProvider).onForeground.listen((p) {
    if (ref.read(authProvider) == AuthStatus.signedIn) showPushBanner(p, onOpen: router.go);
  });
  ref.onDispose(fg.cancel);
  return router;
});

Timer? _bannerTimer;

/// 알림 배너. 8초 뒤 저절로 닫힌다. '보기'를 누르면 알림이 가리키는 화면으로.
void showPushBanner(ForegroundPush p, {required void Function(String) onOpen}) {
  final m = rootMessengerKey.currentState;
  if (m == null) return;
  _bannerTimer?.cancel();
  m.hideCurrentMaterialBanner();
  m.showMaterialBanner(MaterialBanner(
    key: const Key('push_banner'),
    backgroundColor: AppColors.accentSoft,
    leading: const Icon(Icons.notifications_active_rounded, color: AppColors.accentDeep),
    content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (p.title.isNotEmpty) Text(p.title, style: const TextStyle(fontWeight: FontWeight.w800)),
      if (p.body.isNotEmpty) Text(p.body, maxLines: 3, overflow: TextOverflow.ellipsis),
    ]),
    actions: [
      TextButton(onPressed: m.hideCurrentMaterialBanner, child: const Text('닫기')),
      if (p.route != null)
        TextButton(
          onPressed: () {
            m.hideCurrentMaterialBanner();
            onOpen(p.route!);
          },
          child: const Text('보기'),
        ),
    ],
  ));
  _bannerTimer = Timer(const Duration(seconds: 8), () => rootMessengerKey.currentState?.hideCurrentMaterialBanner());
}

class _TabShell extends StatefulWidget {
  const _TabShell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  State<_TabShell> createState() => _TabShellState();
}

/// 앱을 켤 때 한 번 새 버전이 있는지 본다(시험용 APK 만, lib/core/app_update.dart)
bool _updateChecked = false;

class _TabShellState extends State<_TabShell> {
  StatefulNavigationShell get shell => widget.shell;

  @override
  void initState() {
    super.initState();
    if (!_updateChecked && selfUpdateEnabled) {
      _updateChecked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final info = await checkForUpdate();
        if (info != null && mounted) await showUpdateDialog(context, info);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: shell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: '홈'),
            NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view), label: '사주'),
            NavigationDestination(icon: Icon(Icons.wb_sunny_outlined), selectedIcon: Icon(Icons.wb_sunny), label: '운세'),
            NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: '궁합'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: '마이'),
          ],
        ),
      );
}

class SajuApp extends ConsumerWidget {
  const SajuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
        title: AppConfig.appName,
        scaffoldMessengerKey: rootMessengerKey,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        routerConfig: ref.watch(routerProvider),
        locale: const Locale('ko', 'KR'),
        supportedLocales: const [Locale('ko', 'KR')],
        localizationsDelegates: const [
          ...GlobalMaterialLocalizations.delegates,
          GlobalCupertinoLocalizations.delegate,
        ],
      );
}
