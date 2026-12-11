import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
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
import '../../ui/icons.dart';

final myTeamsProvider = FutureProvider.autoDispose<List<Team>>((ref) => ref.watch(teamsRepositoryProvider).myTeams());

String teamSizeLabel(int size) => switch (size) {
  2 => 'دو نفره',
  4 => 'چهار نفره',
  _ => '${Fa.number(size)} نفره',
};

class TeamsScreen extends ConsumerWidget {
  const TeamsScreen({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    if (ref.read(myTeamsProvider).value?.isNotEmpty ?? false) {
      context.showInfo('شما در یک تیم فعال عضو هستید. برای ساخت تیم جدید ابتدا تیم فعلی را حذف کنید یا از آن خارج شوید.');
      return;
    }
    final team = await showKzSheet<Team>(context, builder: (_) => const CreateTeamSheet());
    if (team == null || !context.mounted) return;
    ref.invalidate(myTeamsProvider);
    await context.push('/team/${team.id}');
    ref.invalidate(myTeamsProvider);
  }

  Future<void> _join(BuildContext context, WidgetRef ref) async {
    final joined = await showKzSheet<bool>(context, builder: (_) => const JoinTeamSheet());
    if (joined == true) ref.invalidate(myTeamsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teams = ref.watch(myTeamsProvider);
    final invites = ref.watch(pendingInvitationsProvider.select((v) => v.value?.length ?? 0));
    return KzScaffold(
      body: Column(
        children: [
          KzHeader(
            title: 'تیم‌های من',
            actions: [
              GlassCircleButton(
                semanticLabel: 'دعوت‌های تیمی',
                badge: invites,
                icon: const Icon(KzIcons.userPlus),
                onPressed: () => context.push('/team-inbox'),
              ),
            ],
          ),
          Expanded(
            child: KzRefresh(
              onRefresh: () async {
                ref.invalidate(myTeamsProvider);
                ref.invalidate(pendingInvitationsProvider);
                await ref.read(myTeamsProvider.future).then((_) {}, onError: (_) {});
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        children: [
                          Expanded(
                            child: KzButton(
                              label: 'ساخت تیم',
                              icon: KzIcons.plus,
                              size: KzButtonSize.small,
                              onPressed: () => _create(context, ref),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: KzButton(
                              label: 'پیوستن با کد',
                              icon: KzIcons.keyRound,
                              size: KzButtonSize.small,
                              variant: KzButtonVariant.glass,
                              onPressed: () => _join(context, ref),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  AsyncSliverBody<List<Team>>(
                    value: teams,
                    onRetry: () => ref.invalidate(myTeamsProvider),
                    data: (items) => [
                      if (items.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: EmptyView(
                              icon: KzIcons.users,
                              title: 'هنوز عضو تیمی نیستید',
                              message: 'تیم بسازید یا با کد دعوت سرگروه به تیمی بپیوندید.',
                              actionLabel: 'ساخت تیم',
                              onAction: () => _create(context, ref),
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                          sliver: SliverList.separated(
                            itemCount: items.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, i) => TeamCard(
                              team: items[i],
                              onTap: () async {
                                await context.push('/team/${items[i].id}');
                                ref.invalidate(myTeamsProvider);
                              },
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

class TeamCard extends StatelessWidget {
  const TeamCard({super.key, required this.team, required this.onTap});

  final Team team;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      tint: team.isLeader ? GlassTint.blue : GlassTint.none,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(team.name, style: KzText.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                      '${teamSizeLabel(team.size)} · سرگروه: ${team.leader.name}',
                      style: KzText.small,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(
                label: team.isLeader ? 'سرگروه' : 'عضو',
                color: team.isLeader ? KzColors.gold : KzColors.blueSky,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              SizedBox(
                height: 30,
                width: 30.0 + (team.members.length.clamp(1, 4) - 1) * 20,
                child: Stack(
                  children: [
                    for (var i = 0; i < team.members.length && i < 4; i++)
                      PositionedDirectional(
                        start: i * 20.0,
                        child: KzAvatar(avatarKey: team.members[i].avatar, size: 27),
                      ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                team.isFull ? 'تکمیل' : '${Fa.number(team.membersCount)} از ${Fa.number(team.size)}',
                style: KzText.bodyStrong.copyWith(color: team.isFull ? KzColors.greenLight : KzColors.text),
              ),
            ],
          ),
          const SizedBox(height: 8),
          CapacityBar(value: team.size == 0 ? 0 : team.membersCount / team.size),
        ],
      ),
    );
  }
}

class CreateTeamSheet extends ConsumerStatefulWidget {
  const CreateTeamSheet({super.key});

  @override
  ConsumerState<CreateTeamSheet> createState() => _CreateTeamSheetState();
}

class _CreateTeamSheetState extends ConsumerState<CreateTeamSheet> {
  final _name = TextEditingController();
  int _size = 4;
  bool _busy = false;
  Map<String, String?> _errors = const {};

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final name = _name.text.trim();
    if (name.length < 2 || name.length > 32) {
      setState(() => _errors = {'name': 'نام تیم باید بین ۲ تا ۳۲ نویسه باشد.'});
      return;
    }
    setState(() {
      _busy = true;
      _errors = const {};
    });
    try {
      final res = await ref.read(teamsRepositoryProvider).create(name: name, size: _size);
      if (!mounted) return;
      context.showSuccess(res.message);
      Navigator.of(context).pop(res.data);
    } on ApiException catch (e) {
      if (!mounted) return;
      final errors = <String, String?>{for (final k in e.fieldErrors.keys) k: e.fieldError(k)};
      if (e.code == 'conflict') errors['name'] = e.message;
      setState(() => _errors = errors);
      if (errors.isEmpty) context.showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('ساخت تیم', style: KzText.headline),
        const SizedBox(height: 4),
        Text('ساخت تیم رایگان است و شما سرگروه آن می‌شوید.', style: KzText.small),
        const SizedBox(height: 16),
        KzTextField(
          controller: _name,
          label: 'نام تیم',
          hint: 'مثلاً Shadows',
          errorText: _errors['name'],
          maxLength: 32,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 14),
        Text('ظرفیت تیم', style: KzText.label),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final size in const [2, 4]) ...[
              KzChoiceChip(
                label: teamSizeLabel(size),
                selected: _size == size,
                onTap: () => setState(() => _size = size),
              ),
              const SizedBox(width: 8),
            ],
          ],
        ),
        if (_errors['size'] != null) ...[
          const SizedBox(height: 6),
          Text(_errors['size']!, style: KzText.small.copyWith(color: KzColors.redLight)),
        ],
        const SizedBox(height: 22),
        KzButton(label: 'ساخت تیم', loading: _busy, onPressed: _submit),
      ],
    );
  }
}

class JoinTeamSheet extends ConsumerStatefulWidget {
  const JoinTeamSheet({super.key});

  @override
  ConsumerState<JoinTeamSheet> createState() => _JoinTeamSheetState();
}

class _JoinTeamSheetState extends ConsumerState<JoinTeamSheet> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final code = _code.text.trim().toUpperCase();
    if (code.length < 4 || code.length > 16) {
      setState(() => _error = 'کد دعوت باید بین ۴ تا ۱۶ نویسه باشد.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await ref.read(teamsRepositoryProvider).join(code);
      if (!mounted) return;
      context.showSuccess(message);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      final field = e.fieldError('invite_code') ?? (e.statusCode == 422 || e.statusCode == 409 ? e.message : null);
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
        Text('پیوستن به تیم', style: KzText.headline),
        const SizedBox(height: 4),
        Text('کد دعوت را از سرگروه بگیرید. درخواست شما پس از تأیید سرگروه پذیرفته می‌شود.', style: KzText.small),
        const SizedBox(height: 16),
        KzTextField(
          controller: _code,
          label: 'کد دعوت',
          hint: 'H6EKJQ8W',
          errorText: _error,
          ltr: true,
          maxLength: 16,
          autofocus: true,
          textInputAction: TextInputAction.done,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]'))],
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 22),
        KzButton(label: 'ارسال درخواست', loading: _busy, onPressed: _submit),
      ],
    );
  }
}
