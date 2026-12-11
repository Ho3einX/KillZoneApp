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
import 'br_slot_grid.dart';
import 'slot_teams_view.dart';
import '../../ui/player_name_text.dart';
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

  /// The line on a join confirmation naming the in-game name I join with.
  String _joinAsLine() {
    final name = ref.read(meProvider).value?.codmUsername.trim() ?? '';
    return name.isEmpty ? '' : '\n${GameNameText.joinAs(name)}';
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
      message:
          (room.isFree
              ? 'تیم ${Fa.digits(slot.slotNumber)} · صندلی ${Fa.digits(seat.seatNumber)} برای شما رزرو می‌شود.'
              : 'هزینه ورود ${Fa.toman(room.entryFee)} از کیف پول کسر و تیم ${Fa.digits(slot.slotNumber)} · صندلی ${Fa.digits(seat.seatNumber)} برای شما رزرو می‌شود.') +
          _joinAsLine(),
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
      message:
          (room.isFree
              ? 'یک صندلی خالی به‌صورت تصادفی برای شما انتخاب می‌شود.'
              : 'هزینهٔ ورود ${Fa.toman(room.entryFee)} از کیف پول کسر و یک صندلی خالی به‌صورت تصادفی برای شما انتخاب می‌شود.') +
          _joinAsLine(),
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
    if (room.isBattleRoyale || !room.isTeamFormat || !room.isOpen || slots.movementLocked) return false;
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
      title: 'نشستن تیمی با ${invitee.name}',
      message: '$seatLine ${invitee.name} پس از تأیید دعوت کنار شما می‌نشیند.',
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
      context.showSuccess('در تیم ${Fa.digits(slot.slotNumber)} نشستید. دعوت برای ${invitee.name} ارسال شد.');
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
    final me = ref.watch(meProvider).value;
    final myId = me?.id;
    final roomValue = room.value;
    return KzScaffold(
      body: Column(
        children: [
          _LobbyTopPanel(
            room: roomValue,
            me: me,
            busy: _busy,
            onRefresh: _reload,
            onLeave: roomValue != null && roomValue.isRegistered && roomValue.refundPolicy.leaveAllowed
                ? () => _leaveRoom(roomValue)
                : null,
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
                      const SliverToBoxAdapter(child: SizedBox(height: 14)),
                      if (room.isRegistered)
                        SliverToBoxAdapter(
                          child: _MyStatus(
                            room: room,
                            busy: _busy,
                            onInvite: room.isTeamFormat && !room.isBattleRoyale && room.isOpen
                                ? () => _inviteToMySlot(room, slots.value)
                                : null,
                          ),
                        ),
                      if (room.isRegistered && room.isTeamFormat && !room.isBattleRoyale)
                        SliverToBoxAdapter(child: SentInvitationsList(roomId: room.id)),
                      if (room.isOpen && !room.isRegistered)
                        SliverToBoxAdapter(
                          child: _JoinBar(room: room, busy: _busy, onRandom: () => _randomSeat(room)),
                        ),
                      AsyncSliverBody<RoomSlots>(
                        value: slots,
                        onRetry: _reload,
                        data: (raw) {
                          // Seats carry no in-game name; show mine from my profile.
                          final s = raw.withPlayerName(myId, me?.codmUsername);
                          return [
                            if (s.slots.isEmpty)
                              const SliverToBoxAdapter(
                                child: EmptyView(title: 'جایگاهی تعریف نشده است', icon: KzIcons.layoutGrid),
                              )
                            else if (room.isBattleRoyale)
                              SliverToBoxAdapter(
                                child: BrSlotGrid(
                                  room: room,
                                  slots: s,
                                  myId: myId,
                                  onSeat: (slot, seat) => _onSeat(room, s, slot, seat),
                                ),
                              )
                            else
                              SliverToBoxAdapter(
                                child: SlotTeamsView(
                                  room: room,
                                  slots: s,
                                  myId: myId,
                                  onSeat: (slot, seat) => _onSeat(room, s, slot, seat),
                                  onSitAsTeam: (slot) =>
                                      _canSitAsTeam(room, s, slot, myId) ? () => _sitAsTeam(room, s, slot) : null,
                                ),
                              ),
                            SliverToBoxAdapter(child: _Legend(showReserved: !room.isBattleRoyale)),
                          ];
                        },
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

class _LobbyTopPanel extends StatelessWidget {
  const _LobbyTopPanel({
    required this.room,
    required this.me,
    required this.busy,
    required this.onRefresh,
    this.onLeave,
  });

  final Room? room;
  final Me? me;
  final bool busy;
  final Future<void> Function() onRefresh;
  final VoidCallback? onLeave;

  static const _gradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x001A1A1A), Color(0xFF0E0E0F)],
  );

  @override
  Widget build(BuildContext context) {
    final room = this.room;
    final me = this.me;
    final uid = me?.codmUid ?? '';
    return Container(
      decoration: const BoxDecoration(
        gradient: _gradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const KzBackButton(),
              const SizedBox(width: 10),
              BareAvatar(avatarKey: me?.avatar, name: me?.codmUsername ?? '', size: 44),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (me?.codmUsername ?? '').isNotEmpty ? me!.codmUsername : room?.displayName ?? 'لابی روم',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KzText.body.copyWith(fontSize: 15, height: 20 / 15, fontWeight: FontWeight.w500),
                    ),
                    if (uid.isNotEmpty)
                      Semantics(
                        button: true,
                        label: 'کپی UID',
                        child: GestureDetector(
                          onTap: () async {
                            await Clipboard.setData(ClipboardData(text: uid));
                            if (context.mounted) context.showSuccess('UID کالاف کپی شد.');
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  uid,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textDirection: TextDirection.ltr,
                                  style: KzText.caption.copyWith(
                                    fontSize: 11,
                                    height: 20 / 11,
                                    color: const Color(0xFF919191),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(KzIcons.copy, size: 15, color: Color(0xFF9C9C9C)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              _PanelIcon(
                label: 'به‌روزرسانی',
                onTap: onRefresh,
                child: const Icon(KzIcons.refreshCw, size: 22, color: Color(0xFFA2A2A2)),
              ),
              if (onLeave != null)
                _PanelIcon(
                  label: 'لغو ثبت‌نام',
                  onTap: busy ? null : onLeave,
                  child: const DirectionalIcon(KzIcons.logOut, size: 22, color: Color(0xFFFF383C)),
                ),
            ],
          ),
          if (room != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  roomTagline(room),
                  textDirection: TextDirection.ltr,
                  style: KzText.latinMono.copyWith(
                    fontSize: 11,
                    height: 20 / 11,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.4,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: _DesignCapacityBar(value: room.fillRatio)),
                const SizedBox(width: 8),
                Text(
                  '${Fa.digits(room.registeredCount)}/${Fa.digits(room.playerCapacity)}',
                  style: KzText.caption.copyWith(fontSize: 11, height: 20 / 11, color: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    room.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KzText.small.copyWith(color: KzColors.text),
                  ),
                ),
                StatusPill(label: room.statusLabel, color: roomStatusColor(room.status)),
              ],
            ),
            if (!room.isOpen && !room.isRegistered) ...[
              const SizedBox(height: 8),
              Text('ثبت‌نام این روم بسته است؛ جایگاه‌ها فقط برای مشاهده هستند.', style: KzText.small),
            ],
          ],
        ],
      ),
    );
  }
}

class _PanelIcon extends StatelessWidget {
  const _PanelIcon({required this.label, required this.child, this.onTap});

  final String label;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: 40,
          child: Center(
            child: Opacity(opacity: onTap == null ? 0.4 : 1, child: child),
          ),
        ),
      ),
    );
  }
}

class _DesignCapacityBar extends StatelessWidget {
  const _DesignCapacityBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 12,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: const Color(0x2B2F2F2F), borderRadius: BorderRadius.circular(15)),
      alignment: AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: value.clamp(0, 1),
        child: Container(
          height: 3,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            gradient: const LinearGradient(colors: [Color(0x2B5F53FF), Color(0x2BFF0000)]),
          ),
        ),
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

class _Legend extends StatelessWidget {
  const _Legend({required this.showReserved});

  final bool showReserved;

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
          item(SlotTeamStyle.avatarStroke, 'ثبت‌نام‌شده'),
          item(KzColors.blueSky, 'جایگاه من'),
          item(KzColors.textMuted, 'خالی'),
          if (showReserved) item(KzColors.amber, 'رزرو برای دعوت'),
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
              room.isTeamFormat && !room.isBattleRoyale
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
                    BareAvatar(avatarKey: inv.invitee?.avatar, name: inv.invitee?.name ?? '', size: 32),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            inv.invitee?.name ?? '',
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
    Navigator.of(context).pop(SitAsTeamChoice.invite(UserSummary(id: id, name: 'بازیکن', avatar: '')));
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
                    UserSummary(id: member.id, name: member.name, avatar: member.avatar),
                    teamId: team.id,
                  ),
                ),
                child: Row(
                  children: [
                    BareAvatar(avatarKey: member.avatar, name: member.name, size: 36),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(member.name, style: KzText.bodyStrong),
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
