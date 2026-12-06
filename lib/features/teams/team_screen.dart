import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/team.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/fields.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/media.dart';
import '../../ui/widgets/states.dart';
import '../home/brand_bar.dart';
import 'teams_screen.dart';

final teamProvider = FutureProvider.autoDispose.family<Team, String>(
  (ref, id) => ref.watch(teamsRepositoryProvider).team(id),
);

final joinRequestsProvider = FutureProvider.autoDispose.family<List<TeamRequest>, String>(
  (ref, id) => ref.watch(teamsRepositoryProvider).joinRequests(id),
);

final leaveRequestsProvider = FutureProvider.autoDispose.family<List<TeamRequest>, String>(
  (ref, id) => ref.watch(teamsRepositoryProvider).leaveRequests(id),
);

class TeamScreen extends ConsumerStatefulWidget {
  const TeamScreen({super.key, required this.teamId});

  final String teamId;

  @override
  ConsumerState<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends ConsumerState<TeamScreen> {
  final Set<String> _busy = {};

  String get _id => widget.teamId;

  void _invalidateAll() {
    ref.invalidate(teamProvider(_id));
    ref.invalidate(joinRequestsProvider(_id));
    ref.invalidate(leaveRequestsProvider(_id));
    ref.invalidate(myTeamsProvider);
  }

  Future<void> _refresh() async {
    _invalidateAll();
    await ref.read(teamProvider(_id).future).then((_) {}, onError: (_) {});
  }

  Future<void> _run(String key, Future<String> Function() action, {bool leaveScreen = false}) async {
    if (_busy.contains(key)) return;
    setState(() => _busy.add(key));
    try {
      final message = await action();
      if (!mounted) return;
      context.showSuccess(message);
      if (leaveScreen) {
        ref.invalidate(myTeamsProvider);
        context.pop();
        return;
      }
      _invalidateAll();
    } on ApiException catch (e) {
      if (mounted) context.showError(e);
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  Future<String> _message(Future<ApiResponse<Team>> call) async => (await call).message;

  Future<void> _memberActions(Team team, TeamMember member) async {
    final choice = await showKzSheet<String>(
      context,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              KzAvatar(avatarKey: member.avatar, size: 44),
              const SizedBox(width: 12),
              Expanded(child: Text(member.displayName, style: KzText.headline)),
            ],
          ),
          const SizedBox(height: 14),
          MenuGroup(
            items: [
              MenuItem(
                icon: FLucideIcons.user,
                label: 'مشاهدهٔ پروفایل',
                onTap: () => Navigator.of(context).pop('profile'),
              ),
              MenuItem(
                icon: FLucideIcons.star,
                label: 'انتقال سرگروهی',
                onTap: () => Navigator.of(context).pop('leader'),
              ),
              MenuItem(
                icon: FLucideIcons.userMinus,
                label: 'حذف از تیم',
                color: KzColors.redLight,
                onTap: () => Navigator.of(context).pop('remove'),
              ),
            ],
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    final repo = ref.read(teamsRepositoryProvider);
    switch (choice) {
      case 'profile':
        await context.push('/player/${member.id}');
      case 'leader':
        final ok = await confirmAction(
          context,
          title: 'انتقال سرگروهی',
          message: '«${member.displayName}» سرگروه تیم ${team.name} می‌شود و شما عضو عادی خواهید شد.',
          confirmLabel: 'انتقال',
        );
        if (ok) await _run('leader-${member.id}', () => _message(repo.transferLeader(_id, member.id)));
      case 'remove':
        final ok = await confirmAction(
          context,
          title: 'حذف عضو',
          message: '«${member.displayName}» از تیم ${team.name} حذف می‌شود.',
          confirmLabel: 'حذف',
          destructive: true,
        );
        if (ok) await _run('remove-${member.id}', () => _message(repo.removeMember(_id, member.id)));
    }
  }

  Future<void> _leave(Team team) async {
    final ok = await confirmAction(
      context,
      title: 'خروج از تیم',
      message:
          'از تیم ${team.name} خارج می‌شوید. اگر قانون تیم نیاز به تأیید داشته باشد، درخواست برای سرگروه ارسال می‌شود.',
      confirmLabel: 'خروج',
      destructive: true,
    );
    if (!ok) return;
    await _run('leave', () => ref.read(teamsRepositoryProvider).leave(_id), leaveScreen: true);
  }

  Future<void> _delete(Team team) async {
    final message = await showKzSheet<String>(context, builder: (_) => _DeleteTeamSheet(team: team));
    if (message == null || !mounted) return;
    context.showSuccess(message);
    ref.invalidate(myTeamsProvider);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final team = ref.watch(teamProvider(_id));
    return KzScaffold(
      body: Column(
        children: [
          KzHeader(
            title: 'مدیریت تیم',
            actions: [
              GlassCircleButton(
                semanticLabel: 'به‌روزرسانی',
                icon: const Icon(FLucideIcons.refreshCw),
                onPressed: _refresh,
              ),
            ],
          ),
          Expanded(
            child: KzRefresh(
              onRefresh: _refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  AsyncSliverBody<Team>(
                    value: team,
                    onRetry: () => ref.invalidate(teamProvider(_id)),
                    data: (t) => [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                        sliver: SliverList.list(
                          children: [
                            _TeamHero(team: t),
                            if (t.inviteCode != null) ...[
                              const SizedBox(height: 12),
                              _InviteCodeCard(
                                code: t.inviteCode!,
                                canRegenerate: t.isLeader,
                                busy: _busy.contains('code'),
                                onRegenerate: () => _run(
                                  'code',
                                  () => _message(ref.read(teamsRepositoryProvider).regenerateInviteCode(_id)),
                                ),
                              ),
                            ],
                            const SectionTitle('اعضا', padding: EdgeInsets.fromLTRB(0, 20, 0, 10)),
                            for (final m in t.members)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _MemberTile(
                                  member: m,
                                  busy: _busy.contains('leader-${m.id}') || _busy.contains('remove-${m.id}'),
                                  onTap: t.isLeader && !m.isLeader
                                      ? () => _memberActions(t, m)
                                      : () => context.push('/player/${m.id}'),
                                  showActions: t.isLeader && !m.isLeader,
                                ),
                              ),
                            if (t.isLeader) ...[
                              _RequestsSection(
                                title: 'درخواست‌های عضویت',
                                emptyLabel: 'درخواست عضویت تازه‌ای ندارید.',
                                value: ref.watch(joinRequestsProvider(_id)),
                                onRetry: () => ref.invalidate(joinRequestsProvider(_id)),
                                busy: _busy,
                                keyPrefix: 'join',
                                approveEnabled: !t.isFull,
                                onApprove: (r) => _run(
                                  'join-${r.id}',
                                  () => _message(ref.read(teamsRepositoryProvider).approveJoin(_id, r.id)),
                                ),
                                onReject: (r) => _run(
                                  'join-${r.id}',
                                  () => _message(ref.read(teamsRepositoryProvider).rejectJoin(_id, r.id)),
                                ),
                              ),
                              _RequestsSection(
                                title: 'درخواست‌های خروج',
                                emptyLabel: 'درخواست خروجی ثبت نشده است.',
                                value: ref.watch(leaveRequestsProvider(_id)),
                                onRetry: () => ref.invalidate(leaveRequestsProvider(_id)),
                                busy: _busy,
                                keyPrefix: 'leave',
                                approveEnabled: true,
                                onApprove: (r) => _run(
                                  'leave-${r.id}',
                                  () => ref.read(teamsRepositoryProvider).approveLeave(_id, r.id),
                                ),
                                onReject: (r) => _run(
                                  'leave-${r.id}',
                                  () => ref.read(teamsRepositoryProvider).rejectLeave(_id, r.id),
                                ),
                              ),
                            ],
                            const SizedBox(height: 24),
                            if (t.isLeader) ...[
                              KzButton(
                                label: 'حذف تیم',
                                icon: FLucideIcons.trash2,
                                variant: KzButtonVariant.danger,
                                onPressed: () => _delete(t),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'سرگروه برای خروج از تیم باید ابتدا سرگروهی را منتقل یا تیم را حذف کند. سوابق تیم پس از حذف حفظ می‌شود.',
                                style: KzText.caption,
                                textAlign: TextAlign.center,
                              ),
                            ] else
                              KzButton(
                                label: 'خروج از تیم',
                                icon: FLucideIcons.logOut,
                                variant: KzButtonVariant.danger,
                                loading: _busy.contains('leave'),
                                onPressed: () => _leave(t),
                              ),
                          ],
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

class _TeamHero extends StatelessWidget {
  const _TeamHero({required this.team});

  final Team team;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      strong: true,
      tint: GlassTint.blue,
      radius: KzRadius.hero,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  team.name,
                  style: KzText.title.copyWith(fontSize: 24),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              StatusPill(
                label: team.isFull ? 'تکمیل' : 'در حال تشکیل',
                color: team.isFull ? KzColors.greenLight : KzColors.amber,
              ),
            ],
          ),
          Text(
            '${teamSizeLabel(team.size)} · سرگروه: ${team.leader.displayName}',
            style: KzText.small,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (team.createdAt != null) Text('ساخته‌شده در ${Fa.date(team.createdAt)}', style: KzText.caption),
          const SizedBox(height: 14),
          Text('اعضا', style: KzText.caption),
          Row(
            children: [
              Text(
                '${Fa.number(team.membersCount)} از ${Fa.number(team.size)}',
                style: KzText.headline.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 16),
              Expanded(child: CapacityBar(value: team.size == 0 ? 0 : team.membersCount / team.size, height: 6)),
            ],
          ),
        ],
      ),
    );
  }
}

class _InviteCodeCard extends StatelessWidget {
  const _InviteCodeCard({
    required this.code,
    required this.canRegenerate,
    required this.busy,
    required this.onRegenerate,
  });

  final String code;
  final bool canRegenerate;
  final bool busy;
  final VoidCallback onRegenerate;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          const Icon(FLucideIcons.keyRound, size: 20, color: KzColors.blueSky),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('کد دعوت تیم', style: KzText.caption),
                Text(code, style: KzText.headline.copyWith(letterSpacing: 2), textDirection: TextDirection.ltr),
              ],
            ),
          ),
          GlassCircleButton(
            size: 38,
            semanticLabel: 'کپی کد دعوت',
            icon: const Icon(FLucideIcons.copy, size: 17),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
              if (context.mounted) context.showInfo('کد دعوت کپی شد.');
            },
          ),
          if (canRegenerate) ...[
            const SizedBox(width: 8),
            busy
                ? const SizedBox.square(dimension: 38, child: LoadingView(padding: EdgeInsets.all(8)))
                : GlassCircleButton(
                    size: 38,
                    semanticLabel: 'ساخت کد جدید',
                    icon: const Icon(FLucideIcons.refreshCw, size: 17),
                    onPressed: onRegenerate,
                  ),
          ],
        ],
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.member, required this.busy, required this.onTap, required this.showActions});

  final TeamMember member;
  final bool busy;
  final VoidCallback onTap;
  final bool showActions;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: busy ? null : onTap,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: [
          KzAvatar(avatarKey: member.avatar, size: 42, ringColor: member.isLeader ? KzColors.gold : null),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        member.displayName,
                        style: KzText.bodyStrong,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (member.isLeader) ...[
                      const SizedBox(width: 6),
                      const Icon(FLucideIcons.star, size: 14, color: KzColors.gold),
                    ],
                  ],
                ),
                Text(member.roleLabel, style: KzText.small.copyWith(color: member.isLeader ? KzColors.gold : null)),
              ],
            ),
          ),
          if (member.joinedAt != null) Text(Fa.shortDate(member.joinedAt), style: KzText.caption),
          if (busy)
            const SizedBox.square(dimension: 28, child: LoadingView(padding: EdgeInsets.all(4)))
          else if (showActions) ...[
            const SizedBox(width: 8),
            const Icon(FLucideIcons.ellipsisVertical, size: 18, color: KzColors.textMuted),
          ],
        ],
      ),
    );
  }
}

class _RequestsSection extends StatelessWidget {
  const _RequestsSection({
    required this.title,
    required this.emptyLabel,
    required this.value,
    required this.onRetry,
    required this.busy,
    required this.keyPrefix,
    required this.approveEnabled,
    required this.onApprove,
    required this.onReject,
  });

  final String title;
  final String emptyLabel;
  final AsyncValue<List<TeamRequest>> value;
  final VoidCallback onRetry;
  final Set<String> busy;
  final String keyPrefix;
  final bool approveEnabled;
  final ValueChanged<TeamRequest> onApprove;
  final ValueChanged<TeamRequest> onReject;

  @override
  Widget build(BuildContext context) {
    final count = value.value?.length ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          title,
          padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
          trailing: count > 0 ? CountBadge(count: count) : null,
        ),
        switch (value) {
          AsyncData(:final value) when value.isEmpty => Text(emptyLabel, style: KzText.small),
          AsyncData(:final value) => Column(
            children: [
              for (final r in value)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RequestTile(
                    request: r,
                    busy: busy.contains('$keyPrefix-${r.id}'),
                    approveEnabled: approveEnabled,
                    onApprove: () => onApprove(r),
                    onReject: () => onReject(r),
                  ),
                ),
            ],
          ),
          AsyncError(:final error) => ErrorView(error: error, onRetry: onRetry),
          _ => const LoadingView(padding: EdgeInsets.all(16)),
        },
      ],
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({
    required this.request,
    required this.busy,
    required this.approveEnabled,
    required this.onApprove,
    required this.onReject,
  });

  final TeamRequest request;
  final bool busy;
  final bool approveEnabled;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              KzAvatar(avatarKey: request.user.avatar, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.user.displayName,
                      style: KzText.bodyStrong,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(Fa.relative(request.createdAt), style: KzText.caption),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: KzButton(
                  label: 'پذیرش',
                  variant: KzButtonVariant.success,
                  size: KzButtonSize.small,
                  loading: busy,
                  onPressed: approveEnabled ? onApprove : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: KzButton(
                  label: 'رد',
                  variant: KzButtonVariant.glass,
                  size: KzButtonSize.small,
                  onPressed: busy ? null : onReject,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeleteTeamSheet extends ConsumerStatefulWidget {
  const _DeleteTeamSheet({required this.team});

  final Team team;

  @override
  ConsumerState<_DeleteTeamSheet> createState() => _DeleteTeamSheetState();
}

class _DeleteTeamSheetState extends ConsumerState<_DeleteTeamSheet> {
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final name = _name.text.trim();
    if (name != widget.team.name) {
      setState(() => _error = 'نام تیم را دقیقاً مانند «${widget.team.name}» وارد کنید.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await ref.read(teamsRepositoryProvider).delete(widget.team.id, name);
      if (mounted) Navigator.of(context).pop(message);
    } on ApiException catch (e) {
      if (!mounted) return;
      final field = e.fieldError('confirm_name') ?? (e.code == 'unprocessable' ? e.message : null);
      setState(() => _error = field);
      if (field == null) context.showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('حذف تیم', style: KzText.headline.copyWith(color: KzColors.redLight)),
        const SizedBox(height: 6),
        Text(
          'برای تأیید، نام تیم «${widget.team.name}» را وارد کنید. سوابق بازی و مالی تیم حفظ می‌شود.',
          style: KzText.small,
        ),
        const SizedBox(height: 16),
        KzTextField(
          controller: _name,
          label: 'نام تیم',
          errorText: _error,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 20),
        KzButton(label: 'حذف تیم', variant: KzButtonVariant.danger, loading: _busy, onPressed: _submit),
      ],
    );
  }
}
