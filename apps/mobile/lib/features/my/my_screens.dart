import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/ganji.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../saju/saju_screens.dart' show birthLine;

class MyScreen extends ConsumerWidget {
  const MyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('마이'), automaticallyImplyLeading: false),
        body: ListView(children: [
          ListTile(
            leading: const Icon(Icons.people_outline),
            title: const Text('프로필 관리'),
            subtitle: Text('${ref.watch(profilesProvider).value?.length ?? 0} / ${AppConfig.maxProfiles}명'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/my/profiles'),
          ),
          ListTile(
            key: const Key('my_saved'),
            leading: const Icon(Icons.bookmarks_outlined),
            title: const Text('보관함'),
            subtitle: const Text('저장한 운세·궁합 결과'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/my/saved'),
          ),
          ListTile(
            leading: const Icon(Icons.campaign_outlined),
            title: const Text('공지사항'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/my/notices'),
          ),
          ListTile(
            key: const Key('my_support'),
            leading: const Icon(Icons.support_agent),
            title: const Text('고객센터'),
            subtitle: const Text('자주 묻는 질문, 1:1 문의'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/my/support'),
          ),
          ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('설정'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/my/settings'),
          ),
        ]),
      );
}

class ProfilesScreen extends ConsumerWidget {
  const ProfilesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(profilesProvider);
    final count = list.value?.length ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('프로필 관리')),
      floatingActionButton: count < AppConfig.maxProfiles
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
              onPressed: () => context.push('/profile/new'),
              icon: const Icon(Icons.add),
              label: const Text('추가'),
            )
          : null,
      body: list.when(
        loading: () => const Loading(),
        error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(profilesProvider)),
        data: (ps) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
          Text('최대 ${AppConfig.maxProfiles}명까지 등록할 수 있어요. ($count/${AppConfig.maxProfiles})',
              style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 8),
          for (final p in ps)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  title: Text('${p.nickname} · ${relationKo[p.relation] ?? p.relation}'),
                  subtitle: Text(birthLine(p)),
                  onTap: () => context.push('/profile/${p.id}/edit'),
                  trailing: IconButton(
                    tooltip: '삭제',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (!await confirm(context, '프로필 삭제', '${p.nickname} 프로필과 사주 결과를 지울까요?', ok: '삭제')) {
                        return;
                      }
                      try {
                        await ref.read(profilesProvider.notifier).remove(p.id);
                      } catch (e) {
                        if (context.mounted) showSnack(context, e);
                      }
                    },
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('설정')),
        body: ListView(children: [
          const ListTile(
            key: Key('app_build'),
            leading: Icon(Icons.info_outline),
            title: Text('앱 버전'),
            subtitle: Text('시험판 #${AppConfig.appBuild}'),
          ),
          const ListTile(
            leading: Icon(Icons.notifications_none),
            title: Text('알림'),
            subtitle: Text('2차에 추가돼요'),
            enabled: false,
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('이용약관'),
            onTap: () => context.push('/terms/terms'),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('개인정보 처리방침'),
            onTap: () => context.push('/terms/privacy'),
          ),
          ListTile(
            leading: const Icon(Icons.dns_outlined),
            title: const Text('서버 주소 (시험용)'),
            subtitle: Text(ref.watch(apiBaseUrlProvider)),
            onTap: () => context.push('/server'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('로그아웃'),
            onTap: () async {
              if (await confirm(context, '로그아웃', '로그아웃할까요?', ok: '로그아웃')) {
                await ref.read(authProvider.notifier).logout();
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.person_remove_outlined, color: AppColors.low),
            title: const Text('회원 탈퇴', style: TextStyle(color: AppColors.low)),
            onTap: () async {
              if (!await confirm(context, '회원 탈퇴',
                  '탈퇴하면 바로 로그인할 수 없고, 30일 뒤 계정과 프로필·사주 결과가 모두 지워져요. 탈퇴할까요?',
                  ok: '탈퇴')) {
                return;
              }
              try {
                await ref.read(authProvider.notifier).withdraw();
              } catch (e) {
                if (context.mounted) showSnack(context, e);
              }
            },
          ),
        ]),
      );
}

class NoticesScreen extends ConsumerWidget {
  const NoticesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('공지사항')),
        body: ref.watch(noticesProvider).when(
              loading: () => const Loading(),
              error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(noticesProvider)),
              data: (ns) => ns.isEmpty
                  ? const Center(child: Text('아직 공지가 없어요.'))
                  : ListView(children: [
                      for (final n in ns)
                        ExpansionTile(
                          leading: n.pinned ? const Icon(Icons.push_pin, color: AppColors.gold, size: 18) : null,
                          title: Text(n.title),
                          subtitle: Text(DateFormat('yyyy.MM.dd').format(n.createdAt.toLocal())),
                          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          expandedAlignment: Alignment.centerLeft,
                          children: [Text(n.body, style: const TextStyle(height: 1.5))],
                        ),
                    ]),
            ),
      );
}
