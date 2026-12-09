import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../state/providers.dart';

/// 프로필 전환 칩
class ProfileChips extends ConsumerWidget {
  const ProfileChips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(profilesProvider).value ?? const [];
    final sel = ref.watch(selectedProfileProvider);
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final p in list)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(p.nickname),
                selected: p.id == sel?.id,
                onSelected: (_) => ref.read(selectedProfileIdProvider.notifier).select(p.id),
              ),
            ),
          if (list.length < AppConfig.maxProfiles)
            ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('추가'),
              onPressed: () => context.push('/profile/new'),
            ),
        ],
      ),
    );
  }
}
