import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_update.dart';
import '../../core/config.dart';
import '../../core/ganji.dart';
import '../../core/theme.dart';
import '../../models/models.dart' show NotificationSettings;
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../saju/saju_screens.dart' show birthLine;

class MyScreen extends ConsumerWidget {
  const MyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('마이'), automaticallyImplyLeading: false),
        body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          const _MyHeader(),
          ListTile(
            leading: const Icon(Icons.people_outline),
            title: const Text('프로필 관리'),
            subtitle: Text('${ref.watch(profilesProvider).value?.length ?? 0} / ${AppConfig.maxProfiles}명'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/my/profiles'),
          ),
          ListTile(
            key: const Key('my_points'),
            leading: const Icon(Icons.toll_outlined),
            title: const Text('포인트'),
            subtitle: Text(switch (ref.watch(walletProvider)) {
              AsyncData(:final value) => '${value.balance}P · 충전하기, 내역',
              _ => '충전하기, 내역',
            }),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/my/points'),
          ),
          ListTile(
            key: const Key('my_invite'),
            leading: const Icon(Icons.card_giftcard_outlined),
            title: const Text('친구 초대'),
            subtitle: const Text('친구와 함께 포인트 받기'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/my/invite'),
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
              backgroundColor: AppColors.accent,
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
              style: const TextStyle(color: AppColors.muted)),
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
          ListTile(
            key: const Key('app_build'),
            leading: const Icon(Icons.info_outline),
            title: const Text('앱 버전'),
            subtitle: const Text('시험판 #${AppConfig.appBuild}'),
            trailing: selfUpdateEnabled ? const Text('업데이트 확인') : null,
            onTap: selfUpdateEnabled
                ? () async {
                    final info = await checkForUpdate();
                    if (!context.mounted) return;
                    if (info != null) {
                      await showUpdateDialog(context, info);
                    } else {
                      showSnack(context, '지금 쓰는 앱이 최신 버전이에요');
                    }
                  }
                : null,
          ),
          ListTile(
            key: const Key('notifications_tile'),
            leading: const Icon(Icons.notifications_none),
            title: const Text('오늘의 운세 알림'),
            onTap: () => context.push('/my/notifications'),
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
            leading: const Icon(Icons.receipt_long_outlined),
            title: const Text('유료 서비스·환불 정책'),
            onTap: () => context.push('/terms/refund'),
          ),
          ListTile(
            leading: const Icon(Icons.auto_awesome_outlined),
            title: const Text('운세 이용 안내'),
            onTap: () => context.push('/terms/fortune_notice'),
          ),
          ListTile(
            key: const Key('business_info'),
            leading: const Icon(Icons.storefront_outlined),
            title: const Text('사업자 정보'),
            onTap: () => context.push('/terms/business'),
          ),
          if (AppConfig.showServerSetting)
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

/// 오늘의 운세 알림(오전·오후) 켜기·시각 고르기.
class NotificationScreen extends ConsumerStatefulWidget {
  const NotificationScreen({super.key});

  @override
  ConsumerState<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends ConsumerState<NotificationScreen> {
  static const hours = [5, 6, 7, 8, 9, 10, 11, 12];
  static const pmHours = [12, 13, 14, 15, 16, 17, 18, 19, 20, 21];
  bool _busy = false;

  Future<void> _save(NotificationSettings next) async {
    setState(() => _busy = true);
    try {
      if (next.anyOn) {
        final push = ref.read(pushServiceProvider);
        if (!await push.requestPermission()) {
          if (mounted) showSnack(context, '휴대폰 설정에서 이 앱의 알림을 허용해 주세요.');
          return;
        }
        await ref.read(pushControllerProvider).syncDevice();
      }
      await ref.read(apiProvider).putNotificationSettings(next);
      ref.invalidate(notificationSettingsProvider);
    } catch (e) {
      if (mounted) showSnack(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final available = ref.watch(pushAvailableProvider);
    final settings = ref.watch(notificationSettingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('오늘의 운세 알림')),
      body: available.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(pushAvailableProvider)),
        data: (ok) => !ok
            ? const Padding(
                key: Key('push_unavailable'),
                padding: EdgeInsets.all(24),
                child: Text('이 앱 버전에서는 알림을 쓸 수 없어요. 새 시험판을 설치하면 켤 수 있어요.'),
              )
            : settings.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(notificationSettingsProvider)),
                data: (s) => ListView(
                  children: [
                    SwitchListTile(
                      key: const Key('morning_push_switch'),
                      title: const Text('오전 알림'),
                      subtitle: const Text('하루를 여는 한마디와 오늘의 운세를 보내 드려요.'),
                      value: s.morningPush,
                      onChanged: _busy ? null : (v) => _save(s.copyWith(morningPush: v)),
                    ),
                    ListTile(
                      title: const Text('받을 시각'),
                      enabled: s.morningPush && !_busy,
                      trailing: DropdownButton<int>(
                        key: const Key('push_hour'),
                        value: hours.contains(s.pushHour) ? s.pushHour : null,
                        hint: Text('${s.pushHour}시'),
                        items: [
                          for (final h in hours) DropdownMenuItem(value: h, child: Text(h < 12 ? '오전 $h시' : '낮 12시')),
                        ],
                        onChanged: s.morningPush && !_busy ? (h) => _save(s.copyWith(pushHour: h)) : null,
                      ),
                    ),
                    const Divider(height: 24),
                    SwitchListTile(
                      key: const Key('afternoon_push_switch'),
                      title: const Text('오후 알림'),
                      subtitle: const Text('오후에 가장 좋은 분야의 운세로 한 번 더 챙겨 드려요.'),
                      value: s.afternoonPush,
                      onChanged: _busy ? null : (v) => _save(s.copyWith(afternoonPush: v)),
                    ),
                    ListTile(
                      title: const Text('받을 시각'),
                      enabled: s.afternoonPush && !_busy,
                      trailing: DropdownButton<int>(
                        key: const Key('afternoon_hour'),
                        value: pmHours.contains(s.afternoonHour) ? s.afternoonHour : null,
                        hint: Text('${s.afternoonHour}시'),
                        items: [
                          for (final h in pmHours)
                            DropdownMenuItem(value: h, child: Text(h == 12 ? '낮 12시' : '오후 ${h - 12}시')),
                        ],
                        onChanged:
                            s.afternoonPush && !_busy ? (h) => _save(s.copyWith(afternoonHour: h)) : null,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: Text('한국 시각 기준이에요. 정한 시각부터 몇 분 안에 와요. 점수는 알림 맨 아래에 있어요.', style: TextStyle(color: AppColors.muted)),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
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

/// 마이 맨 위: 지금 고른 프로필 요약
class _MyHeader extends ConsumerWidget {
  const _MyHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(selectedProfileProvider);
    if (p == null) return const SizedBox(height: 8);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: SoftCard(
        gradient: AppColors.heroGradient,
        padding: const EdgeInsets.all(18),
        onTap: () => context.push('/profile/${p.id}/edit'),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(p.nickname.characters.first,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.accent)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p.nickname}님', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(birthLine(p),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: AppColors.muted)),
            ]),
          ),
          const Icon(Icons.edit_outlined, size: 20, color: AppColors.accentDeep),
        ]),
      ),
    );
  }
}
