import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/notifications/unread_provider.dart';
import '../ui/theme.dart';
import '../ui/widgets/glass.dart';
import '../ui/icons.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(unreadCountProvider.notifier).resume(),
      onPause: () => ref.read(unreadCountProvider.notifier).pause(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _select(int index) {
    widget.shell.goBranch(index, initialLocation: index == widget.shell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    return KzBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: widget.shell,
        bottomNavigationBar: FloatingNavBar(
          index: widget.shell.currentIndex,
          onSelect: _select,
          unread: ref.watch(unreadCountProvider),
        ),
      ),
    );
  }
}

class NavItem {
  const NavItem(this.icon, this.activeIcon, this.label);

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({super.key, required this.index, required this.onSelect, required this.unread});

  static const items = [
    NavItem(KzIcons.house, KzIcons.houseFill, 'خانه'),
    NavItem(KzIcons.gamepad, KzIcons.gamepadFill, 'روم‌ها'),
    NavItem(KzIcons.leaderboard, KzIcons.leaderboardFill, 'رتبه‌بندی'),
    NavItem(KzIcons.wallet, KzIcons.walletFill, 'کیف پول'),
    NavItem(KzIcons.bell, KzIcons.bellFill, 'اعلان‌ها'),
    NavItem(KzIcons.user, KzIcons.userFill, 'پروفایل'),
  ];

  final int index;
  final ValueChanged<int> onSelect;
  final int unread;

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (keyboardOpen) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Container(
        height: 68,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: const Color(0xE6161618),
          borderRadius: BorderRadius.circular(34),
          border: Border.all(color: KzColors.edge, width: 0.75),
          boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 24, offset: Offset(0, 10))],
        ),
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: _NavButton(
                  item: items[i],
                  selected: i == index,
                  badge: i == 4 ? unread : 0,
                  onTap: () => onSelect(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.selected, required this.badge, required this.onTap});

  final NavItem item;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(
          selected ? item.activeIcon : item.icon,
          size: selected ? 20 : 23,
          color: selected ? Colors.white : const Color(0xCCF5F5F5),
        ),
        if (badge > 0) PositionedDirectional(top: -8, end: -10, child: CountBadge(count: badge)),
      ],
    );
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            width: selected ? 54 : 44,
            height: selected ? 54 : 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: selected ? KzColors.blueGradient : null,
              boxShadow: selected
                  ? const [BoxShadow(color: Color(0x660E58FA), blurRadius: 16, offset: Offset(0, 4))]
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon,
                if (selected)
                  Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: KzText.caption.copyWith(
                      color: Colors.white,
                      fontSize: 8.5,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
