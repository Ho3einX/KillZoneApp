import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/idempotency.dart';
import '../../data/models/room.dart';
import '../../data/models/team.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/media.dart';
import '../../ui/widgets/room_card.dart';
import '../../ui/widgets/states.dart';
import '../home/home_screen.dart';
import '../profile/profile_providers.dart';
import 'room_providers.dart';

class LobbyScreen extends ConsumerStatefulWidget {
  const LobbyScreen({super.key, required this.roomId});

  final String roomId;

  @override
  ConsumerState<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends ConsumerState<LobbyScreen> {
  final _register = IdempotentAction();
  final _leave = IdempotentAction();
  final _teamRegistration = IdempotentAction();
  bool _busy = false;

  Future<void> _reload() async {
    ref.invalidate(roomProvider(widget.roomId));
    ref.invalidate(roomSlotsProvider(widget.roomId));
    await ref.read(roomSlotsProvider(widget.roomId).future);
  }

  void _changed() {
    ref.invalidate(roomProvider(widget.roomId));
    ref.invalidate(roomSlotsProvider(widget.roomId));
    ref.invalidate(myRoomsProvider);
    ref.invalidate(homeProvider);
  }

  Future<void> _run(Future<String> Function() action, {IdempotentAction? idem}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final message = await action();
      idem?.reset();
      if (!mounted) return;
      context.showSuccess(message);
      _changed();
    } on ApiException catch (e) {
      if (e.code != 'idempotency_in_progress') idem?.reset();
      if (!mounted) return;
      context.showError(e);
      if (e.code == 'seat_taken' || e.code == 'room_full') _changed();
      if (e.code == 'insufficient_balance') await context.push('/deposit');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onSeat(Room room, RoomSlots slots, Slot slot, Seat seat) async {
    if (seat.occupied || _busy) return;
    final repo = ref.read(roomsRepositoryProvider);
    if (room.isRegistered) {
      if (slots.movementLocked) return;
      final ok = await confirmAction(
        context,
        title: 'تغییر جایگاه',
        message: 'به تیم ${Fa.digits(slot.slotNumber)} · صندلی ${Fa.digits(seat.seatNumber)} منتقل شوید؟',
        confirmLabel: 'انتقال',
      );
      if (!ok) return;
      await _run(() => repo.moveSeat(room.id, slot: slot.slotNumber, seat: seat.seatNumber));
      return;
    }
    if (!room.isOpen) return;
    final ok = await confirmAction(
      context,
      title: 'ثبت‌نام در این جایگاه',
      message: room.isFree
          ? 'تیم ${Fa.digits(slot.slotNumber)} · صندلی ${Fa.digits(seat.seatNumber)} برای شما رزرو می‌شود.'
          : 'هزینهٔ ورود ${Fa.toman(room.entryFee)} از کیف پول کسر و تیم ${Fa.digits(slot.slotNumber)} · صندلی ${Fa.digits(seat.seatNumber)} برای شما رزرو می‌شود.',
      confirmLabel: 'ثبت‌نام',
    );
    if (!ok) return;
    final body = {'room': room.id, 'slot': slot.slotNumber, 'seat': seat.seatNumber};
    await _run(
      () async => (await repo.register(
        room.id,
        slot: slot.slotNumber,
        seat: seat.seatNumber,
        idempotencyKey: _register.keyFor(body),
      )).message,
      idem: _register,
    );
  }

  Future<void> _leaveRoom(Room room) async {
    final ok = await confirmAction(
      context,
      title: 'لغو ثبت‌نام',
      message: 'ثبت‌نام شما در این روم لغو و مبلغ طبق سیاست روم بازگردانده می‌شود.',
      confirmLabel: 'لغو ثبت‌نام',
      destructive: true,
    );
    if (!ok) return;
    final repo = ref.read(roomsRepositoryProvider);
    await _run(
      () async => (await repo.leave(room.id, idempotencyKey: _leave.keyFor({'room': room.id}))).message,
      idem: _leave,
    );
  }

  Future<void> _registerTeam(Room room, Slot slot) async {
    final teams = await ref.read(myTeamsProvider.future).catchError((Object _) => <Team>[]);
    if (!mounted) return;
    final eligible = teams.where((t) => t.isLeader && t.size >= room.slotSize).toList();
    if (eligible.isEmpty) {
      context.showInfo('برای ثبت‌نام تیمی باید سرگروه تیمی با ظرفیت ${Fa.digits(room.slotSize)} نفر باشید.');
      return;
    }
    final team = await showKzSheet<Team>(
      context,
      builder: (context) => _TeamPicker(teams: eligible, title: 'ثبت‌نام تیم در جایگاه ${Fa.digits(slot.slotNumber)}'),
    );
    if (team == null || !mounted) return;
    final repo = ref.read(roomsRepositoryProvider);
    final body = {'room': room.id, 'team': team.id, 'slot': slot.slotNumber};
    await _run(
      () => repo.registerTeam(
        room.id,
        teamId: team.id,
        slot: slot.slotNumber,
        idempotencyKey: _teamRegistration.keyFor(body),
      ),
      idem: _teamRegistration,
    );
  }

  Future<void> _inviteMember(Room room) async {
    final teams = await ref.read(myTeamsProvider.future).catchError((Object _) => <Team>[]);
    if (!mounted) return;
    final me = ref.read(meProvider).value?.id;
    final eligible = teams.where((t) => t.isLeader && t.members.any((m) => m.id != me)).toList();
    if (eligible.isEmpty) {
      context.showInfo('برای دعوت باید سرگروه تیمی با حداقل یک عضو دیگر باشید.');
      return;
    }
    final pick = await showKzSheet<(Team, TeamMember)>(
      context,
      builder: (context) => _MemberPicker(teams: eligible, myId: me),
    );
    if (pick == null || !mounted) return;
    final repo = ref.read(roomsRepositoryProvider);
    await _run(
      () => repo.inviteMember(room.id, teamId: pick.$1.id, userId: pick.$2.id, slot: room.myRegistration?.slotNumber),
    );
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomProvider(widget.roomId));
    final slots = ref.watch(roomSlotsProvider(widget.roomId));
    final myId = ref.watch(meProvider.select((v) => v.value?.id));
    final roomValue = room.value;
    return KzScaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(
              children: [
                const KzBackButton(),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    roomValue?.displayName ?? 'لابی روم',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KzText.headline,
                  ),
                ),
                if (roomValue != null && roomValue.isRegistered && roomValue.refundPolicy.leaveAllowed)
                  GlassCircleButton(
                    semanticLabel: 'لغو ثبت‌نام',
                    icon: const DirectionalIcon(FLucideIcons.logOut, color: KzColors.redLight, size: 18),
                    onPressed: _busy ? null : () => _leaveRoom(roomValue),
                  ),
                const SizedBox(width: 8),
                GlassCircleButton(
                  semanticLabel: 'به‌روزرسانی',
                  icon: const Icon(FLucideIcons.refreshCw, size: 18),
                  onPressed: _reload,
                ),
              ],
            ),
          ),
          Expanded(
            child: KzRefresh(
              onRefresh: _reload,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  AsyncSliverBody<Room>(
                    value: room,
                    onRetry: _reload,
                    data: (room) => [
                      SliverToBoxAdapter(child: _LobbyHeader(room: room)),
                      if (room.isRegistered)
                        SliverToBoxAdapter(
                          child: _MyStatus(
                            room: room,
                            busy: _busy,
                            onInvite: room.isTeamFormat ? () => _inviteMember(room) : null,
                          ),
                        ),
                      AsyncSliverBody<RoomSlots>(
                        value: slots,
                        onRetry: _reload,
                        data: (s) => [
                          if (s.slots.isEmpty)
                            const SliverToBoxAdapter(
                              child: EmptyView(title: 'جایگاهی تعریف نشده است', icon: FLucideIcons.layoutGrid),
                            )
                          else if (s.slots.length == 2 && room.isTeamFormat)
                            SliverToBoxAdapter(
                              child: _VersusLayout(
                                room: room,
                                slots: s,
                                myId: myId,
                                onSeat: (slot, seat) => _onSeat(room, s, slot, seat),
                              ),
                            )
                          else
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              sliver: SliverGrid.builder(
                                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: room.slotSize == 1 ? 3 : 2,
                                  mainAxisSpacing: 10,
                                  crossAxisSpacing: 10,
                                  mainAxisExtent: room.slotSize == 1 ? 118 : 150,
                                ),
                                itemCount: s.slots.length,
                                itemBuilder: (context, i) => _SlotCard(
                                  room: room,
                                  slot: s.slots[i],
                                  myId: myId,
                                  locked: s.movementLocked,
                                  onSeat: (seat) => _onSeat(room, s, s.slots[i], seat),
                                  onRegisterTeam:
                                      room.isTeamFormat && room.isOpen && !room.isRegistered && s.slots[i].isEmpty
                                      ? () => _registerTeam(room, s.slots[i])
                                      : null,
                                ),
                              ),
                            ),
                          const SliverToBoxAdapter(child: _Legend()),
                        ],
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

class _LobbyHeader extends StatelessWidget {
  const _LobbyHeader({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              StatusPill(label: room.statusLabel, color: roomStatusColor(room.status)),
              const Spacer(),
              Text(roomTagline(room), textDirection: TextDirection.ltr, style: KzText.latinMono),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: CapacityBar(value: room.fillRatio, height: 4)),
              const SizedBox(width: 10),
              Text(
                '${Fa.digits(room.registeredCount)}/${Fa.digits(room.playerCapacity)}',
                style: KzText.caption.copyWith(color: KzColors.text, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          if (!room.isOpen && !room.isRegistered) ...[
            const SizedBox(height: 8),
            Text('ثبت‌نام این روم بسته است؛ جایگاه‌ها فقط برای مشاهده هستند.', style: KzText.small),
          ],
        ],
      ),
    );
  }
}

class _MyStatus extends StatelessWidget {
  const _MyStatus({required this.room, required this.busy, this.onInvite});

  final Room room;
  final bool busy;
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) {
    final reg = room.myRegistration!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: GlassCard(
        tint: GlassTint.green,
        borderColor: const Color(0x5534D08A),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('وضعیت من', style: KzText.bodyStrong)),
                StatusPill(label: reg.statusLabel, color: KzColors.mint),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(FLucideIcons.users, size: 16, color: KzColors.textMuted),
                const SizedBox(width: 8),
                Text('جایگاه', style: KzText.small),
                const Spacer(),
                Text(
                  'تیم ${Fa.digits(reg.slotNumber ?? 0)} · صندلی ${Fa.digits(reg.seatNumber ?? 0)}',
                  style: KzText.bodyStrong,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(FLucideIcons.wallet, size: 16, color: KzColors.textMuted),
                const SizedBox(width: 8),
                Text('پرداخت', style: KzText.small),
                const Spacer(),
                Text(
                  reg.entryFeePaid > 0 ? 'پرداخت‌شده · ${Fa.toman(reg.entryFeePaid)}' : 'رایگان',
                  style: KzText.bodyStrong.copyWith(color: KzColors.mint),
                ),
              ],
            ),
            if (onInvite != null) ...[
              const SizedBox(height: 12),
              KzButton(
                label: 'دعوت هم‌تیمی به این روم',
                icon: FLucideIcons.userPlus,
                size: KzButtonSize.small,
                loading: busy,
                onPressed: onInvite,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SlotCard extends StatelessWidget {
  const _SlotCard({
    required this.room,
    required this.slot,
    required this.myId,
    required this.locked,
    required this.onSeat,
    this.onRegisterTeam,
  });

  final Room room;
  final Slot slot;
  final String? myId;
  final bool locked;
  final ValueChanged<Seat> onSeat;
  final VoidCallback? onRegisterTeam;

  @override
  Widget build(BuildContext context) {
    final mine = slot.seats.any((s) => s.player?.id == myId);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      borderColor: mine ? const Color(0x804A86FF) : null,
      tint: mine ? GlassTint.blue : GlassTint.none,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  slot.teamName ??
                      (room.isTeamFormat
                          ? 'تیم ${Fa.digits(slot.slotNumber)}'
                          : 'جایگاه ${Fa.digits(slot.slotNumber)}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KzText.small.copyWith(color: KzColors.text, fontWeight: FontWeight.w700),
                ),
              ),
              if (room.isTeamFormat)
                Text(
                  'TM | ${slot.slotNumber}',
                  textDirection: TextDirection.ltr,
                  style: KzText.latinMono.copyWith(fontSize: 10, color: KzColors.textMuted),
                ),
            ],
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final seat in slot.seats)
                Expanded(
                  child: _SeatView(
                    seat: seat,
                    isMe: seat.player?.id == myId,
                    tappable: !seat.occupied && !locked,
                    onTap: () => onSeat(seat),
                  ),
                ),
            ],
          ),
          const Spacer(),
          if (onRegisterTeam != null)
            KzButton(label: 'ثبت‌نام تیم', size: KzButtonSize.small, onPressed: onRegisterTeam)
          else if (room.isTeamFormat)
            Center(
              child: Text(
                slot.isFull ? 'تیم کامل' : '${Fa.digits(slot.seats.length - slot.occupiedCount)} جای خالی',
                style: KzText.caption.copyWith(
                  color: slot.isFull ? KzColors.mint : KzColors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SeatView extends StatelessWidget {
  const _SeatView({
    required this.seat,
    required this.isMe,
    required this.tappable,
    required this.onTap,
    this.size = 38,
  });

  final Seat seat;
  final bool isMe;
  final bool tappable;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final player = seat.player;
    if (seat.occupied && player != null) {
      return GestureDetector(
        onTap: () => context.push('/player/${player.id}'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            KzAvatar(avatarKey: player.avatar, size: size, ringColor: isMe ? KzColors.blueSky : KzColors.mint),
            const SizedBox(height: 4),
            Text(
              player.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KzText.caption.copyWith(color: KzColors.text, fontSize: 9.5),
            ),
          ],
        ),
      );
    }
    return Semantics(
      button: tappable,
      label: 'صندلی خالی ${seat.seatNumber}',
      child: GestureDetector(
        onTap: tappable ? onTap : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size / 3),
                border: Border.all(color: KzColors.edge),
                color: const Color(0x0DFFFFFF),
              ),
              child: Icon(FLucideIcons.plus, size: 16, color: tappable ? KzColors.text : KzColors.textFaint),
            ),
            const SizedBox(height: 4),
            Text('خالی', style: KzText.caption.copyWith(fontSize: 9.5)),
          ],
        ),
      ),
    );
  }
}

class _VersusLayout extends StatelessWidget {
  const _VersusLayout({required this.room, required this.slots, required this.myId, required this.onSeat});

  final Room room;
  final RoomSlots slots;
  final String? myId;
  final void Function(Slot slot, Seat seat) onSeat;

  @override
  Widget build(BuildContext context) {
    Widget team(Slot slot, String label, GlassTint tint) => GlassCard(
      tint: tint,
      radius: KzRadius.hero,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(slot.teamName ?? label, style: KzText.bodyStrong),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 18,
            runSpacing: 14,
            children: [
              for (final seat in slot.seats)
                SizedBox(
                  width: 72,
                  child: _SeatView(
                    seat: seat,
                    size: 60,
                    isMe: seat.player?.id == myId,
                    tappable: !seat.occupied && !slots.movementLocked,
                    onTap: () => onSeat(slot, seat),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          team(slots.slots[0], 'تیم A', GlassTint.blue),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: KzColors.background,
                border: Border.all(color: KzColors.edge),
              ),
              child: Text('VS', style: KzText.bodyStrong.copyWith(fontWeight: FontWeight.w800)),
            ),
          ),
          team(slots.slots[1], 'تیم B', GlassTint.red),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: KzText.caption),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 40),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 18,
        runSpacing: 8,
        children: [
          item(KzColors.mint, 'ثبت‌نام‌شده'),
          item(KzColors.blueSky, 'جایگاه من'),
          item(KzColors.textMuted, 'خالی'),
        ],
      ),
    );
  }
}

class _TeamPicker extends StatelessWidget {
  const _TeamPicker({required this.teams, required this.title});

  final List<Team> teams;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: KzText.headline),
        const SizedBox(height: 6),
        Text('هر عضو جداگانه دعوت را می‌پذیرد و ورودی از کیف پول خودش کسر می‌شود.', style: KzText.small),
        const SizedBox(height: 12),
        for (final team in teams)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassCard(
              onTap: () => Navigator.of(context).pop(team),
              child: Row(
                children: [
                  const Icon(FLucideIcons.users, color: KzColors.blueSky),
                  const SizedBox(width: 10),
                  Expanded(child: Text(team.name, style: KzText.bodyStrong)),
                  Text('${Fa.digits(team.membersCount)} از ${Fa.digits(team.size)}', style: KzText.small),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _MemberPicker extends StatelessWidget {
  const _MemberPicker({required this.teams, required this.myId});

  final List<Team> teams;
  final String? myId;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('دعوت هم‌تیمی', style: KzText.headline),
        const SizedBox(height: 12),
        for (final team in teams) ...[
          Text(team.name, style: KzText.label),
          const SizedBox(height: 6),
          for (final member in team.members.where((m) => m.id != myId))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                onTap: () => Navigator.of(context).pop((team, member)),
                child: Row(
                  children: [
                    KzAvatar(avatarKey: member.avatar, size: 36),
                    const SizedBox(width: 10),
                    Expanded(child: Text(member.displayName, style: KzText.bodyStrong)),
                    const Icon(FLucideIcons.send, size: 18, color: KzColors.link),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
