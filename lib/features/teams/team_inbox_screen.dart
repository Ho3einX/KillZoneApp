import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/idempotency.dart';
import '../../data/models/room.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/media.dart';
import '../../ui/widgets/states.dart';
import '../home/brand_bar.dart';
import '../../ui/icons.dart';

final roomInvitationsProvider = FutureProvider.autoDispose.family<List<RoomInvitation>, bool>(
  (ref, pendingOnly) => ref.watch(roomsRepositoryProvider).invitations(pendingOnly: pendingOnly),
);

String invitationKindLabel(String kind) => switch (kind) {
  'team_registration' => 'ثبت‌نام تیمی در روم',
  'team_member' => 'دعوت هم‌تیمی به جایگاه تیم',
  'direct' => 'دعوت برای نشستن کنار هم',
  _ => 'دعوت روم',
};

Color invitationStatusColor(String status) => switch (status) {
  'pending' => KzColors.amber,
  'accepted' => KzColors.greenLight,
  'rejected' || 'failed' => KzColors.redLight,
  _ => KzColors.textMuted,
};

class TeamInboxScreen extends ConsumerStatefulWidget {
  const TeamInboxScreen({super.key});

  @override
  ConsumerState<TeamInboxScreen> createState() => _TeamInboxScreenState();
}

class _TeamInboxScreenState extends ConsumerState<TeamInboxScreen> {
  int _tab = 0;
  final Map<String, IdempotentAction> _actions = {};
  final Set<String> _busy = {};

  bool get _pendingOnly => _tab == 0;

  void _invalidate() {
    ref.invalidate(roomInvitationsProvider(true));
    ref.invalidate(roomInvitationsProvider(false));
    ref.invalidate(pendingInvitationsProvider);
  }

  Future<void> _accept(RoomInvitation inv) async {
    if (_busy.contains(inv.id)) return;
    final fee = inv.roomIsFree
        ? 'این روم رایگان است.'
        : 'ورودیهٔ ${Fa.toman(inv.roomEntryFee)} از کیف پول شما کسر می‌شود.';
    final ok = await confirmAction(
      context,
      title: 'پذیرش دعوت',
      message: inv.inviter != null
          ? 'با پذیرش، در روم «${inv.roomName}» کنار ${inv.inviter!.displayName}${inv.slotNumber != null ? ' در تیم ${Fa.digits(inv.slotNumber!)}' : ''} می‌نشینید. $fee'
          : 'با پذیرش، در روم «${inv.roomName}»${inv.teamName != null ? ' همراه تیم ${inv.teamName}' : ''} ثبت‌نام می‌شوید. $fee',
      confirmLabel: 'پذیرش',
    );
    if (!ok || !mounted) return;
    setState(() => _busy.add(inv.id));
    final action = _actions.putIfAbsent(inv.id, IdempotentAction.new);
    try {
      final message = await ref
          .read(roomsRepositoryProvider)
          .acceptInvitation(inv.id, idempotencyKey: action.keyFor({'invitation': inv.id}));
      _actions.remove(inv.id);
      if (!mounted) return;
      context.showSuccess(message);
      _invalidate();
    } on ApiException catch (e) {
      if (e.code != 'idempotency_in_progress') _actions.remove(inv.id);
      if (!mounted) return;
      context.showError(e);
      _invalidate();
      if (e.code == 'insufficient_balance') await context.push('/deposit');
    } finally {
      if (mounted) setState(() => _busy.remove(inv.id));
    }
  }

  Future<void> _reject(RoomInvitation inv) async {
    if (_busy.contains(inv.id)) return;
    setState(() => _busy.add(inv.id));
    try {
      final message = await ref.read(roomsRepositoryProvider).rejectInvitation(inv.id);
      if (!mounted) return;
      context.showSuccess(message);
      _invalidate();
    } on ApiException catch (e) {
      if (mounted) context.showError(e);
    } finally {
      if (mounted) setState(() => _busy.remove(inv.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(roomInvitationsProvider(_pendingOnly));
    return KzScaffold(
      body: Column(
        children: [
          const KzHeader(title: 'صندوق دعوت‌ها'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SegmentedTabs(
              labels: const ['در انتظار پاسخ', 'همهٔ دعوت‌ها'],
              selected: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
            child: KzRefresh(
              onRefresh: () async {
                _invalidate();
                await ref.read(roomInvitationsProvider(_pendingOnly).future).then((_) {}, onError: (_) {});
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  AsyncSliverBody<List<RoomInvitation>>(
                    value: value,
                    onRetry: () => ref.invalidate(roomInvitationsProvider(_pendingOnly)),
                    data: (items) => [
                      if (items.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: EmptyView(
                              icon: KzIcons.userPlus,
                              title: _pendingOnly ? 'دعوت در انتظاری ندارید' : 'هنوز دعوتی دریافت نکرده‌اید',
                              message: 'وقتی سرگروه تیم شما را به رومی دعوت کند، اینجا نمایش داده می‌شود.',
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                          sliver: SliverList.separated(
                            itemCount: items.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, i) => _InvitationCard(
                              invitation: items[i],
                              busy: _busy.contains(items[i].id),
                              onOpen: () => context.push('/room/${items[i].roomId}'),
                              onAccept: () => _accept(items[i]),
                              onReject: () => _reject(items[i]),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InvitationCard extends StatelessWidget {
  const _InvitationCard({
    required this.invitation,
    required this.busy,
    required this.onOpen,
    required this.onAccept,
    required this.onReject,
  });

  final RoomInvitation invitation;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final inv = invitation;
    return GlassCard(
      onTap: onOpen,
      tint: inv.isPending ? GlassTint.blue : GlassTint.none,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (inv.inviter != null)
                KzAvatar(avatarKey: inv.inviter!.avatar, size: 44)
              else
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x330E58FA)),
                  child: const Icon(KzIcons.users, size: 20, color: KzColors.link),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(inv.fromLabel, style: KzText.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(invitationKindLabel(inv.kind), style: KzText.small),
                  ],
                ),
              ),
              if (!inv.isPending) StatusPill(label: inv.statusLabel, color: invitationStatusColor(inv.status)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(KzIcons.swords, size: 15, color: KzColors.textMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(inv.roomName, style: KzText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              Text(
                inv.roomIsFree ? 'رایگان' : Fa.toman(inv.roomEntryFee),
                style: KzText.small.copyWith(color: inv.roomIsFree ? KzColors.greenLight : KzColors.gold),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              if (inv.slotNumber != null) ...[
                Text('تیم ${Fa.number(inv.slotNumber!)}', style: KzText.caption),
                const SizedBox(width: 10),
              ],
              Text(Fa.relative(inv.createdAt), style: KzText.caption),
            ],
          ),
          if (inv.failReasonLabel != null) ...[
            const SizedBox(height: 6),
            Text(inv.failReasonLabel!, style: KzText.small.copyWith(color: KzColors.redLight)),
          ],
          if (inv.isPending) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: KzButton(label: 'پذیرش', variant: KzButtonVariant.success, loading: busy, onPressed: onAccept),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: KzButton(label: 'رد', variant: KzButtonVariant.glass, onPressed: busy ? null : onReject),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
