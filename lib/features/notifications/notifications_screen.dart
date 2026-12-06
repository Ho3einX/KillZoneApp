import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/notification.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/paged_list.dart';
import '../../ui/widgets/states.dart';
import 'unread_provider.dart';

String? deepLinkPath(DeepLink? link) {
  final id = link?.id;
  return switch (link?.type) {
    'room' when id != null => '/room/$id',
    'ticket' when id != null => '/ticket/$id',
    'team' when id != null => '/team/$id',
    'invitation' => '/team-inbox',
    'deposit' || 'withdrawal' || 'wallet' => '/wallet',
    'profile' => '/profile',
    _ => null,
  };
}

IconData notificationIcon(String type) {
  if (type.contains('team') || type.contains('invitation')) return FLucideIcons.users;
  if (type.contains('prize') || type.contains('result')) return FLucideIcons.trophy;
  if (type.contains('ticket')) return FLucideIcons.lifeBuoy;
  const money = ['deposit', 'withdraw', 'wallet', 'fee'];
  if (money.any(type.contains)) return FLucideIcons.wallet;
  if (type.contains('room')) return FLucideIcons.swords;
  return FLucideIcons.bell;
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  int _tab = 0;
  late PagedController<AppNotification> _paged;
  bool _markingAll = false;

  @override
  void initState() {
    super.initState();
    _paged = _create();
  }

  PagedController<AppNotification> _create() {
    final repo = ref.read(notificationsRepositoryProvider);
    final unreadOnly = _tab == 1;
    return PagedController<AppNotification>((page, _) => repo.list(page: page, unreadOnly: unreadOnly))..refresh();
  }

  @override
  void dispose() {
    _paged.dispose();
    super.dispose();
  }

  void _setTab(int tab) {
    if (tab == _tab) return;
    final old = _paged;
    setState(() {
      _tab = tab;
      _paged = _create();
    });
    old.dispose();
  }

  Future<void> _markAll() async {
    if (_markingAll) return;
    setState(() => _markingAll = true);
    try {
      final count = await ref.read(notificationsRepositoryProvider).markAllRead();
      ref.read(unreadCountProvider.notifier).set(count);
      await _paged.refresh();
    } on ApiException catch (e) {
      if (mounted) context.showError(e);
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  Future<void> _open(AppNotification n) async {
    if (!n.read) {
      _paged.replaceWhere((x) => x.id == n.id, n.markRead());
      try {
        final count = await ref.read(notificationsRepositoryProvider).markRead(n.id);
        ref.read(unreadCountProvider.notifier).set(count);
      } on ApiException {
        _paged.replaceWhere((x) => x.id == n.id, n);
      }
    }
    final path = deepLinkPath(n.deepLink);
    if (path != null && mounted) await context.push(path);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: KzRefresh(
        onRefresh: () async {
          await ref.read(unreadCountProvider.notifier).poll();
          await _paged.refresh();
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Row(
                  children: [
                    Expanded(child: Text('اعلان‌ها', style: KzText.title.copyWith(fontSize: 24))),
                    GlassCircleButton(
                      semanticLabel: 'خواندن همه',
                      icon: const Icon(FLucideIcons.checkCheck, size: 20),
                      onPressed: ref.watch(unreadCountProvider) == 0 || _markingAll ? null : _markAll,
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SizedBox(
                    width: 210,
                    child: SegmentedTabs(labels: const ['همه', 'خوانده‌نشده'], selected: _tab, onChanged: _setTab),
                  ),
                ),
              ),
            ),
            PagedSliverList<AppNotification>(
              key: ObjectKey(_paged),
              controller: _paged,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              empty: EmptyView(
                icon: FLucideIcons.bellOff,
                title: _tab == 1 ? 'اعلان خوانده‌نشده‌ای ندارید' : 'اعلانی ندارید',
              ),
              itemBuilder: (context, n, _) => _NotificationTile(notification: n, onTap: () => _open(n)),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unread = !notification.read;
    return GlassCard(
      onTap: onTap,
      tint: unread ? GlassTint.blue : GlassTint.none,
      borderColor: unread ? const Color(0x664A86FF) : null,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: unread ? const Color(0x330E58FA) : const Color(0x14FFFFFF),
            ),
            child: Icon(
              notificationIcon(notification.type),
              size: 18,
              color: unread ? KzColors.link : KzColors.textMuted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(notification.title, style: KzText.bodyStrong),
                const SizedBox(height: 2),
                Text(notification.body, style: KzText.small.copyWith(color: KzColors.text)),
                const SizedBox(height: 6),
                Text(Fa.relative(notification.createdAt), style: KzText.caption),
              ],
            ),
          ),
          if (unread)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(top: 6),
              decoration: const BoxDecoration(color: KzColors.blueSky, shape: BoxShape.circle),
            ),
        ],
      ),
    );
  }
}
