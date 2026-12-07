import 'package:flutter/services.dart';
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
import '../../data/models/user.dart';
import '../../ui/widgets/fields.dart';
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
import '../../ui/icons.dart';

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

  Future<void> _randomSeat(Room room) async {
    final ok = await confirmAction(
      context,
      title: 'نشستن تصادفی',
      message: room.isFree
          ? 'یک صندلی خالی به‌صورت تصادفی برای شما انتخاب می‌شود.'
          : 'هزینهٔ ورود ${Fa.toman(room.entryFee)} از کیف پول کسر و یک صندلی خالی به‌صورت تصادفی برای شما انتخاب می‌شود.',
      confirmLabel: 'بنشین',
    );
    if (!ok) return;
    final repo = ref.read(roomsRepositoryProvider);
    await _run(
      () async =>
          (await repo.register(room.id, idempotencyKey: _register.keyFor({'room': room.id, 'random': true}))).message,
      idem: _register,
    );
  }

  bool _canSitAsTeam(Room room, RoomSlots slots, Slot slot, String? myId) {
    if (!room.isTeamFormat || !room.isOpen || slots.movementLocked) return false;
    final inSlot = room.isRegistered && slot.hasPlayer(myId);
    return slot.openCount >= (inSlot ? 1 : 2);
  }

  Future<void> _sitAsTeam(Room room, RoomSlots slots, Slot slot) async {
    if (_busy) return;
    final myId = ref.read(meProvider).value?.id;
    final target = await showKzSheet<SitAsTeamChoice>(
      context,
      builder: (context) => SitAsTeamSheet(
        slotNumber: slot.slotNumber,
        openSeats: slot.openCount,
        myId: myId,
        canRegisterWholeTeam: !room.isRegistered && slot.isEmpty && slot.pendingInvitations == 0,
      ),
    );
    if (target == null || !mounted) return;
    if (target.wholeTeam) {
      await _registerTeam(room, slot);
      return;
    }
    final invitee = target.invitee!;
    final inSlot = room.isRegistered && slot.hasPlayer(myId);
    final seatLine = inSlot
        ? 'شما در همین تیم نشسته‌اید.'
        : room.isRegistered
        ? 'جایگاه شما به تیم ${Fa.digits(slot.slotNumber)} منتقل می‌شود.'
        : room.isFree
        ? 'همین حالا در تیم ${Fa.digits(slot.slotNumber)} می‌نشینید.'
        : 'هزینهٔ ورود ${Fa.toman(room.entryFee)} از کیف پول شما کسر و همین حالا در تیم ${Fa.digits(slot.slotNumber)} می‌نشینید.';
    final ok = await confirmAction(
      context,
      title: 'نشستن تیمی با ${invitee.displayName}',
      message: '$seatLine ${invitee.displayName} پس از تأیید دعوت کنار شما می‌نشیند.',
      confirmLabel: 'بنشین و دعوت کن',
    );
    if (!ok || !mounted) return;
    final repo = ref.read(roomsRepositoryProvider);
    setState(() => _busy = true);
    var seated = inSlot;
    try {
      if (!room.isRegistered) {
        final body = {'room': room.id, 'slot': slot.slotNumber};
        await repo.register(room.id, slot: slot.slotNumber, idempotencyKey: _register.keyFor(body));
        _register.reset();
      } else if (!inSlot) {
        final seat = slot.firstFreeSeat;
        if (seat == null) {
          throw const ApiException(kind: ApiErrorKind.http, code: 'slot_full', message: 'این تیم صندلی خالی ندارد.');
        }
        await repo.moveSeat(room.id, slot: slot.slotNumber, seat: seat.seatNumber);
      }
      seated = true;
      await repo.invitePlayer(room.id, teamId: target.teamId, userId: invitee.id, slot: slot.slotNumber);
      if (!mounted) return;
      context.showSuccess('در تیم ${Fa.digits(slot.slotNumber)} نشستید. دعوت برای ${invitee.displayName} ارسال شد.');
    } on ApiException catch (e) {
      if (e.code != 'idempotency_in_progress') _register.reset();
      if (!mounted) return;
      context.showError(e);
      if (!seated && e.code == 'insufficient_balance') await context.push('/deposit');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _changed();
        ref.invalidate(roomSentInvitationsProvider(room.id));
      }
    }
  }

  Future<void> _inviteToMySlot(Room room, RoomSlots? slots) async {
    final mine = room.myRegistration?.slotNumber;
    final slot = slots?.slots.where((s) => s.slotNumber == mine).firstOrNull;
    if (slots == null || slot == null) return;
    if (slot.openCount < 1) {
      context.showInfo('تیم شما صندلی خالیِ رزرونشده ندارد.');
      return;
    }
    await _sitAsTeam(room, slots, slot);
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
                    icon: const DirectionalIcon(KzIcons.logOut, color: KzColors.redLight, size: 18),
                    onPressed: _busy ? null : () => _leaveRoom(roomValue),
                  ),
                const SizedBox(width: 8),
                GlassCircleButton(
                  semanticLabel: 'به‌روزرسانی',
                  icon: const Icon(KzIcons.refreshCw, size: 18),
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
                            onInvite: room.isTeamFormat && room.isOpen
                                ? () => _inviteToMySlot(room, slots.value)
                                : null,
                          ),
                        ),
                      if (room.isRegistered && room.isTeamFormat)
                        SliverToBoxAdapter(child: SentInvitationsList(roomId: room.id)),
                      if (room.isOpen && !room.isRegistered)
                        SliverToBoxAdapter(
                          child: _JoinBar(room: room, busy: _busy, onRandom: () => _randomSeat(room)),
                        ),
                      AsyncSliverBody<RoomSlots>(
                        value: slots,
                        onRetry: _reload,
                        data: (s) => [
                          if (s.slots.isEmpty)
                            const SliverToBoxAdapter(
                              child: EmptyView(title: 'جایگاهی تعریف نشده است', icon: KzIcons.layoutGrid),
                            )
                          else if (s.slots.length == 2 && room.isTeamFormat)
                            SliverToBoxAdapter(
                              child: _VersusLayout(
                                room: room,
                                slots: s,
                                myId: myId,
                                onSeat: (slot, seat) => _onSeat(room, s, slot, seat),
                                onSitAsTeam: (slot) =>
                                    _canSitAsTeam(room, s, slot, myId) ? () => _sitAsTeam(room, s, slot) : null,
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
                                  onSitAsTeam: _canSitAsTeam(room, s, s.slots[i], myId)
                                      ? () => _sitAsTeam(room, s, s.slots[i])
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
                const Icon(KzIcons.users, size: 16, color: KzColors.textMuted),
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
                const Icon(KzIcons.wallet, size: 16, color: KzColors.textMuted),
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
                label: 'دعوت هم‌تیمی کنار خودم',
                icon: KzIcons.userPlus,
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
    this.onSitAsTeam,
  });

  final Room room;
  final Slot slot;
  final String? myId;
  final bool locked;
  final ValueChanged<Seat> onSeat;
  final VoidCallback? onSitAsTeam;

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
                    reserved: reservedSeats(slot).contains(seat.seatNumber),
                    tappable: !seat.occupied && !locked && !reservedSeats(slot).contains(seat.seatNumber),
                    onTap: () => onSeat(seat),
                  ),
                ),
            ],
          ),
          const Spacer(),
          if (onSitAsTeam != null)
            KzButton(label: 'نشستن تیمی', icon: KzIcons.teamUp, size: KzButtonSize.small, onPressed: onSitAsTeam)
          else if (room.isTeamFormat)
            Center(
              child: Text(
                slot.isFull ? 'تیم کامل' : '${Fa.digits(slot.freeCount)} جای خالی',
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
    this.reserved = false,
    this.size = 38,
  });

  final Seat seat;
  final bool isMe;
  final bool reserved;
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
    if (reserved) {
      return Semantics(
        label: 'صندلی رزروشده برای دعوت ${seat.seatNumber}',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size / 3),
                border: Border.all(color: const Color(0x80FFB020)),
                color: const Color(0x1AFFB020),
              ),
              child: Icon(KzIcons.hourglass, size: size * 0.42, color: KzColors.amber),
            ),
            const SizedBox(height: 4),
            Text('رزرو', style: KzText.caption.copyWith(fontSize: 9.5, color: KzColors.amber)),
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
              child: Icon(KzIcons.plus, size: size * 0.42, color: tappable ? KzColors.text : KzColors.textFaint),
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
  const _VersusLayout({
    required this.room,
    required this.slots,
    required this.myId,
    required this.onSeat,
    required this.onSitAsTeam,
  });

  final Room room;
  final RoomSlots slots;
  final String? myId;
  final void Function(Slot slot, Seat seat) onSeat;
  final VoidCallback? Function(Slot slot) onSitAsTeam;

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
                    reserved: reservedSeats(slot).contains(seat.seatNumber),
                    tappable: !seat.occupied && !slots.movementLocked && !reservedSeats(slot).contains(seat.seatNumber),
                    onTap: () => onSeat(slot, seat),
                  ),
                ),
            ],
          ),
          if (onSitAsTeam(slot) != null) ...[
            const SizedBox(height: 14),
            KzButton(
              label: 'نشستن تیمی',
              icon: KzIcons.teamUp,
              size: KzButtonSize.small,
              variant: KzButtonVariant.glass,
              onPressed: onSitAsTeam(slot),
            ),
          ],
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
          item(KzColors.amber, 'رزرو برای دعوت'),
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
                  const Icon(KzIcons.users, color: KzColors.blueSky),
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

Set<int> reservedSeats(Slot slot) {
  if (slot.pendingInvitations <= 0) return const {};
  final free = slot.seats.where((s) => !s.occupied).map((s) => s.seatNumber).toList();
  return free.reversed.take(slot.pendingInvitations).toSet();
}

class _JoinBar extends StatelessWidget {
  const _JoinBar({required this.room, required this.busy, required this.onRandom});

  final Room room;
  final bool busy;
  final VoidCallback onRandom;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: GlassCard(
        tint: GlassTint.blue,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(KzIcons.seat, size: 18, color: KzColors.blueSky),
                const SizedBox(width: 8),
                Expanded(child: Text('صندلی‌ات را انتخاب کن', style: KzText.bodyStrong)),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              room.isTeamFormat
                  ? 'روی هر صندلی خالی بزن تا همان‌جا بنشینی، یا با «نشستن تیمی» کنار یک هم‌تیمی جا بگیر.'
                  : 'روی هر صندلی خالی بزن تا همان‌جا بنشینی.',
              style: KzText.small,
            ),
            const SizedBox(height: 12),
            KzButton(
              label: 'نشستن تصادفی',
              icon: KzIcons.shuffle,
              size: KzButtonSize.small,
              variant: KzButtonVariant.glass,
              loading: busy,
              onPressed: onRandom,
            ),
          ],
        ),
      ),
    );
  }
}

class SentInvitationsList extends ConsumerWidget {
  const SentInvitationsList({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(roomSentInvitationsProvider(roomId)).value ?? const <RoomInvitation>[];
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('دعوت‌های من', style: KzText.bodyStrong),
            const SizedBox(height: 8),
            for (final inv in items.take(6))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    KzAvatar(avatarKey: inv.invitee?.avatar ?? '', size: 32, ring: false),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            inv.invitee?.displayName ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: KzText.body.copyWith(fontWeight: FontWeight.w600),
                          ),
                          if (inv.slotNumber != null) Text('تیم ${Fa.digits(inv.slotNumber!)}', style: KzText.caption),
                        ],
                      ),
                    ),
                    StatusPill(label: sentInvitationLabel(inv.status), color: sentInvitationColor(inv.status)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String sentInvitationLabel(String status) => switch (status) {
  'pending' => 'در انتظار تأیید',
  'accepted' => 'کنار شما نشست',
  'rejected' => 'رد کرد',
  'failed' => 'ناموفق',
  'expired' => 'منقضی',
  _ => status,
};

Color sentInvitationColor(String status) => switch (status) {
  'pending' => KzColors.amber,
  'accepted' => KzColors.greenLight,
  'rejected' || 'failed' => KzColors.redLight,
  _ => KzColors.textMuted,
};

class SitAsTeamChoice {
  const SitAsTeamChoice.invite(UserSummary this.invitee, {this.teamId}) : wholeTeam = false;
  const SitAsTeamChoice.wholeTeam() : invitee = null, teamId = null, wholeTeam = true;

  final UserSummary? invitee;
  final String? teamId;
  final bool wholeTeam;
}

final _uuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

class SitAsTeamSheet extends ConsumerStatefulWidget {
  const SitAsTeamSheet({
    super.key,
    required this.slotNumber,
    required this.openSeats,
    required this.myId,
    this.canRegisterWholeTeam = false,
  });

  final int slotNumber;
  final int openSeats;
  final String? myId;
  final bool canRegisterWholeTeam;

  @override
  ConsumerState<SitAsTeamSheet> createState() => _SitAsTeamSheetState();
}

class _SitAsTeamSheetState extends ConsumerState<SitAsTeamSheet> {
  final _playerId = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _playerId.dispose();
    super.dispose();
  }

  void _submitId() {
    final id = _playerId.text.trim();
    if (!_uuid.hasMatch(id)) {
      setState(() => _error = 'شناسهٔ بازیکن معتبر نیست. آن را از پروفایل بازیکن کپی کنید.');
      return;
    }
    if (id == widget.myId) {
      setState(() => _error = 'نمی‌توانید خودتان را دعوت کنید.');
      return;
    }
    Navigator.of(context).pop(SitAsTeamChoice.invite(UserSummary(id: id, displayName: 'بازیکن', avatar: '')));
  }

  @override
  Widget build(BuildContext context) {
    final teams = ref.watch(myTeamsProvider);
    final seen = <String>{};
    final members = <(Team, TeamMember)>[
      for (final team in teams.value ?? const <Team>[])
        for (final m in team.members)
          if (m.id != widget.myId && seen.add(m.id)) (team, m),
    ];
    final leaderTeams = (teams.value ?? const <Team>[]).where((t) => t.isLeader).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('نشستن تیمی · تیم ${Fa.digits(widget.slotNumber)}', style: KzText.headline),
        const SizedBox(height: 6),
        Text(
          'شما همین حالا می‌نشینید و یک صندلی برای هم‌تیمی‌تان رزرو می‌شود. او پس از تأیید دعوت کنارتان قرار می‌گیرد.',
          style: KzText.small,
        ),
        const SizedBox(height: 6),
        Text(
          '${Fa.digits(widget.openSeats)} صندلی آزاد در این تیم',
          style: KzText.caption.copyWith(color: KzColors.mint),
        ),
        const SizedBox(height: 14),
        Text('هم‌تیمی‌های من', style: KzText.label),
        const SizedBox(height: 8),
        if (teams.isLoading)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: FCircularProgress()),
          )
        else if (members.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('هنوز عضو تیمی نیستید؛ می‌توانید با شناسهٔ بازیکن دعوت کنید.', style: KzText.small),
          )
        else
          for (final (team, member) in members)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                onTap: () => Navigator.of(context).pop(
                  SitAsTeamChoice.invite(
                    UserSummary(id: member.id, displayName: member.displayName, avatar: member.avatar),
                    teamId: team.id,
                  ),
                ),
                child: Row(
                  children: [
                    KzAvatar(avatarKey: member.avatar, size: 36),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(member.displayName, style: KzText.bodyStrong),
                          Text(team.name, style: KzText.caption),
                        ],
                      ),
                    ),
                    const Icon(KzIcons.send, size: 18, color: KzColors.link),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 8),
        Text('یا با شناسهٔ بازیکن', style: KzText.label),
        const SizedBox(height: 8),
        KzTextField(
          controller: _playerId,
          hint: 'xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx',
          errorText: _error,
          ltr: true,
          textInputAction: TextInputAction.send,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _submitId(),
          suffix: IconButton(
            tooltip: 'چسباندن',
            icon: const Icon(KzIcons.copy, size: 18, color: KzColors.textMuted),
            onPressed: () async {
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              final text = data?.text?.trim();
              if (text != null && text.isNotEmpty) {
                _playerId.text = text;
                _submitId();
              }
            },
          ),
        ),
        const SizedBox(height: 10),
        KzButton(label: 'دعوت این بازیکن', icon: KzIcons.userPlus, size: KzButtonSize.small, onPressed: _submitId),
        if (widget.canRegisterWholeTeam && leaderTeams.isNotEmpty) ...[
          const SizedBox(height: 14),
          KzButton(
            label: 'ثبت‌نام کل تیم در این جایگاه',
            icon: KzIcons.users,
            size: KzButtonSize.small,
            variant: KzButtonVariant.glass,
            onPressed: () => Navigator.of(context).pop(const SitAsTeamChoice.wholeTeam()),
          ),
        ],
      ],
    );
  }
}
