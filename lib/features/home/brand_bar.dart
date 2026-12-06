import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/models/room.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/media.dart';
import '../profile/profile_providers.dart';

final pendingInvitationsProvider = FutureProvider.autoDispose<List<RoomInvitation>>(
  (ref) => ref.watch(roomsRepositoryProvider).invitations(),
);

class BrandBar extends ConsumerWidget {
  const BrandBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avatar = ref.watch(meProvider.select((v) => v.value?.avatar));
    final invites = ref.watch(pendingInvitationsProvider.select((v) => v.value?.length ?? 0));
    return BrandHeader(
      leading: GlassCircleButton(
        semanticLabel: 'منو',
        badge: invites,
        icon: const Icon(FLucideIcons.menu),
        onPressed: () => showKzSheet<void>(context, builder: (_) => QuickMenu(pendingInvitations: invites)),
      ),
      trailing: GestureDetector(
        onTap: () => context.go('/profile'),
        child: Container(
          width: 44,
          height: 44,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: KzColors.glassGradient,
            border: Border.all(color: KzColors.edge, width: 0.75),
          ),
          child: KzAvatar(avatarKey: avatar ?? 'avatar_01', size: 36),
        ),
      ),
    );
  }
}

class QuickMenu extends StatelessWidget {
  const QuickMenu({super.key, required this.pendingInvitations});

  final int pendingInvitations;

  @override
  Widget build(BuildContext context) {
    void go(String path) {
      Navigator.of(context).pop();
      context.push(path);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('دسترسی سریع', style: KzText.headline),
        const SizedBox(height: 12),
        MenuGroup(
          items: [
            MenuItem(icon: FLucideIcons.swords, label: 'روم‌های فعال من', onTap: () => go('/my-rooms')),
            MenuItem(icon: FLucideIcons.medal, label: 'تورنمنت‌ها', onTap: () => go('/tournaments')),
            MenuItem(icon: FLucideIcons.users, label: 'تیم‌های من', onTap: () => go('/teams')),
            MenuItem(
              icon: FLucideIcons.userPlus,
              label: 'دعوت‌های تیمی',
              badge: pendingInvitations,
              onTap: () => go('/team-inbox'),
            ),
            MenuItem(icon: FLucideIcons.history, label: 'تاریخچهٔ امتیاز', onTap: () => go('/match-history')),
            MenuItem(icon: FLucideIcons.lifeBuoy, label: 'پشتیبانی', onTap: () => go('/support')),
            MenuItem(icon: FLucideIcons.settings, label: 'تنظیمات', onTap: () => go('/settings')),
          ],
        ),
      ],
    );
  }
}

class MenuItem {
  const MenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
    this.trailing,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final int badge;
  final String? trailing;
  final Color? color;
}

class MenuGroup extends StatelessWidget {
  const MenuGroup({super.key, required this.items});

  final List<MenuItem> items;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[if (i > 0) const GlassDivider(), _MenuRow(item: items[i])],
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.item});

  final MenuItem item;

  @override
  Widget build(BuildContext context) {
    final color = item.color ?? KzColors.text;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: item.onTap,
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              Icon(item.icon, size: 20, color: item.color ?? KzColors.blueSky),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.label,
                  style: KzText.bodyStrong.copyWith(color: color, fontWeight: FontWeight.w600),
                ),
              ),
              if (item.badge > 0) ...[CountBadge(count: item.badge), const SizedBox(width: 8)],
              if (item.trailing != null) ...[Text(item.trailing!, style: KzText.small), const SizedBox(width: 6)],
              if (item.onTap != null)
                const DirectionalIcon(FLucideIcons.chevronRight, size: 18, color: KzColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
