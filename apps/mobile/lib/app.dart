import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/config.dart';
import 'core/theme.dart';
import 'features/ai/ai_chat_screen.dart';
import 'features/attendance/attendance_screen.dart';
import 'features/compat/compat_screens.dart';
import 'features/dream/dream_screen.dart';
import 'features/fortune/fortune_screen.dart';
import 'features/home/home_screen.dart';
import 'features/lifetime/lifetime_screen.dart';
import 'features/my/my_screens.dart';
import 'features/my/saved_screens.dart';
import 'features/my/support_screens.dart';
import 'features/points/points_screen.dart';
import 'features/profile/profile_form_screen.dart';
import 'features/saju/saju_screens.dart';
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
      GoRoute(path: '/signup', builder: (_, _) => const SignupScreen()),
      GoRoute(path: '/server', builder: (_, _) => const ServerAddressScreen()),
      GoRoute(path: '/terms/:kind', builder: (_, s) => TermsScreen(kind: s.pathParameters['kind']!)),
      GoRoute(
        path: '/profile/new',
        builder: (_, s) => ProfileFormScreen(
          first: s.uri.queryParameters['first'] == '1',
          relation: s.uri.queryParameters['relation'],
        ),
      ),
      GoRoute(path: '/dream', builder: (_, _) => const DreamScreen()),
      GoRoute(path: '/ai', builder: (_, _) => const AiChatScreen()),
      GoRoute(path: '/tarot', builder: (_, _) => const TarotScreen()),
      GoRoute(
        path: '/tarot/draw',
        builder: (_, st) => TarotDrawScreen(
          spread: st.uri.queryParameters['spread'] ?? 'three',
          topic: st.uri.queryParameters['topic'] ?? 'general',
        ),
      ),
      GoRoute(path: '/tarot/cards', builder: (_, _) => const TarotDictionaryScreen()),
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
                GoRoute(path: 'daeun', parentNavigatorKey: _rootKey, builder: (_, _) => const DaeunScreen()),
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
  return router;
});

class _TabShell extends StatelessWidget {
  const _TabShell({required this.shell});
  final StatefulNavigationShell shell;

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
