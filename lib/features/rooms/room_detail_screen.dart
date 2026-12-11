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
import '../../ui/widgets/room_card.dart';
import '../../ui/widgets/states.dart';
import '../home/home_screen.dart';
import 'room_providers.dart';
import '../profile/profile_providers.dart';
import '../../ui/player_name_text.dart';
import '../../ui/icons.dart';

class RoomDetailScreen extends ConsumerStatefulWidget {
  const RoomDetailScreen({super.key, required this.roomId});

  final String roomId;

  @override
  ConsumerState<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends ConsumerState<RoomDetailScreen> {
  final _registerAction = IdempotentAction();
  final _leaveAction = IdempotentAction();
  bool _busy = false;

  Future<void> _refresh() => ref.refresh(roomProvider(widget.roomId).future);

  void _afterChange() {
    ref.invalidate(roomProvider(widget.roomId));
    ref.invalidate(roomSlotsProvider(widget.roomId));
    ref.invalidate(myRoomsProvider);
    ref.invalidate(homeProvider);
  }

  Future<void> _quickRegister(Room room) async {
    final gameName = ref.read(meProvider).value?.codmUsername.trim() ?? '';
    final ok = await confirmAction(
      context,
      title: 'ثبت‌نام در ${room.displayName}',
      message:
          (room.isFree
              ? 'این روم رایگان است. یک جایگاه خالی به‌صورت تصادفی برای شما رزرو می‌شود.'
              : 'هزینهٔ ورود ${Fa.toman(room.entryFee)} از موجودی کیف پول شما کسر می‌شود و یک جایگاه خالی به‌صورت تصادفی برای شما رزرو می‌شود.') +
          (gameName.isEmpty ? '' : '\n${GameNameText.joinAs(gameName)}'),
      confirmLabel: 'ثبت‌نام',
    );
    if (!ok || _busy || !mounted) return;
    setState(() => _busy = true);
    try {
      final res = await ref
          .read(roomsRepositoryProvider)
          .register(room.id, idempotencyKey: _registerAction.keyFor({'room': room.id}));
      _registerAction.reset();
      if (!mounted) return;
      context.showSuccess(res.message);
      _afterChange();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code != 'idempotency_in_progress') _registerAction.reset();
      context.showError(e);
      if (e.code == 'insufficient_balance') await context.push('/deposit');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave(Room room) async {
    final refund = room.entryFee * room.refundPolicy.leaveRefundBps ~/ 10000;
    final ok = await confirmAction(
      context,
      title: 'لغو ثبت‌نام',
      message: room.isFree
          ? 'ثبت‌نام شما در این روم لغو می‌شود.'
          : 'ثبت‌نام شما لغو می‌شود و طبق سیاست روم حدود ${Fa.toman(refund)} به کیف پول برمی‌گردد.',
      confirmLabel: 'لغو ثبت‌نام',
      destructive: true,
    );
    if (!ok || _busy || !mounted) return;
    setState(() => _busy = true);
    try {
      final res = await ref
          .read(roomsRepositoryProvider)
          .leave(room.id, idempotencyKey: _leaveAction.keyFor({'room': room.id}));
      _leaveAction.reset();
      if (!mounted) return;
      context.showSuccess(res.message);
      _afterChange();
    } on ApiException catch (e) {
      if (e.code != 'idempotency_in_progress') _leaveAction.reset();
      if (mounted) context.showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomProvider(widget.roomId));
    return KzScaffold(
      body: Column(
        children: [
          KzHeader(
            title: 'جزئیات روم',
            actions: [
              GlassCircleButton(
                semanticLabel: 'به‌روزرسانی',
                icon: const Icon(KzIcons.refreshCw, size: 18),
                onPressed: () => ref.invalidate(roomProvider(widget.roomId)),
              ),
            ],
          ),
          Expanded(
            child: KzRefresh(
              onRefresh: _refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  AsyncSliverBody<Room>(
                    value: room,
                    onRetry: () => ref.invalidate(roomProvider(widget.roomId)),
                    data: (room) => [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                        sliver: SliverList.list(
                          children: [
                            _Hero(room: room),
                            const SizedBox(height: 14),
                            KzButton(
                              label: 'لابی و جایگاه‌ها',
                              icon: KzIcons.layoutGrid,
                              onPressed: () => context.push('/room/${room.id}/lobby'),
                            ),
                            const SizedBox(height: 10),
                            _RegistrationCard(
                              room: room,
                              gameName: ref.watch(meProvider.select((v) => v.value?.codmUsername)),
                              busy: _busy,
                              onRegister: () => _quickRegister(room),
                              onLeave: () => _leave(room),
                            ),
                            const SizedBox(height: 14),
                            _Specs(room: room),
                            const SizedBox(height: 14),
                            if (room.hasPrize) ...[_Prizes(room: room), const SizedBox(height: 14)],
                            _Schedule(room: room),
                            const SizedBox(height: 14),
                            _RefundPolicyCard(room: room),
                            if ((room.rules ?? '').isNotEmpty || (room.description ?? '').isNotEmpty) ...[
                              const SizedBox(height: 14),
                              _TextCard(room: room),
                            ],
                            if (room.status == 'completed') ...[
                              const SizedBox(height: 14),
                              GlassCard(
                                onTap: () => context.push('/room/${room.id}/results'),
                                child: Row(
                                  children: [
                                    const Icon(KzIcons.trophy, color: KzColors.link, size: 20),
                                    const SizedBox(width: 10),
                                    Expanded(child: Text('نتایج روم', style: KzText.bodyStrong)),
                                    const DirectionalIcon(KzIcons.chevronRight, color: KzColors.textMuted, size: 18),
                                  ],
                                ),
                              ),
                            ],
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

class _Hero extends StatelessWidget {
  const _Hero({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    return RoomDetailHeader(
      key: const ValueKey('room-detail-header'),
      room: room,
      panel: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  roomTagline(room, withFormat: false),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.right,
                  style: KzText.latinMono.copyWith(color: KzColors.textMuted),
                ),
              ),
              const SizedBox(width: 10),
              Text('${Fa.digits(room.freeSeats)} نفر باقی مانده', style: KzText.caption.copyWith(color: KzColors.text)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _Tile(caption: 'هزینهٔ ورود', value: room.isFree ? 'رایگان' : Fa.toman(room.entryFee)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Tile(
                  caption: 'جایزه',
                  value: room.hasPrize ? Fa.toman(room.prizePool) : 'ندارد',
                  color: KzColors.gold,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Tile(
                  caption: 'ظرفیت',
                  value: '${Fa.digits(room.registeredCount)}/${Fa.digits(room.playerCapacity)}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          CapacityBar(value: room.fillRatio),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.caption, required this.value, this.color = KzColors.text});

  final String caption;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        gradient: KzColors.glassGradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: KzColors.edge, width: 0.75),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(caption, style: KzText.caption),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KzText.small.copyWith(color: color, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _RegistrationCard extends StatelessWidget {
  const _RegistrationCard({
    required this.room,
    required this.busy,
    required this.onRegister,
    required this.onLeave,
    this.gameName,
  });

  final Room room;

  /// My in-game name: the name I am seated under.
  final String? gameName;
  final bool busy;
  final VoidCallback onRegister;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final reg = room.myRegistration;
    if (reg != null && reg.isActive) {
      return GlassCard(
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
            if ((gameName ?? '').trim().isNotEmpty)
              _KeyValue(key: const ValueKey('joined-game-name'), label: GameNameText.label, value: gameName!.trim()),
            _KeyValue(
              label: 'جایگاه',
              value: 'تیم ${Fa.digits(reg.slotNumber ?? 0)} · صندلی ${Fa.digits(reg.seatNumber ?? 0)}',
            ),
            _KeyValue(
              label: 'پرداخت',
              value: reg.entryFeePaid > 0 ? 'پرداخت‌شده · ${Fa.toman(reg.entryFeePaid)}' : 'رایگان',
              color: KzColors.mint,
            ),
            if (room.refundPolicy.leaveAllowed && (room.status == 'open' || room.status == 'full')) ...[
              const SizedBox(height: 10),
              KzButton(
                label: 'لغو ثبت‌نام',
                variant: KzButtonVariant.danger,
                size: KzButtonSize.small,
                loading: busy,
                onPressed: onLeave,
              ),
            ],
          ],
        ),
      );
    }
    if (!room.isOpen) return const SizedBox.shrink();
    if (room.isTeamFormat) {
      return Text(
        'برای ثبت‌نام در این روم وارد لابی شوید و جایگاه خالی را انتخاب کنید؛ سرگروه تیم می‌تواند کل تیم را ثبت‌نام کند.',
        style: KzText.small,
        textAlign: TextAlign.center,
      );
    }
    return KzButton(
      label: room.isFree ? 'ثبت‌نام سریع (رایگان)' : 'ثبت‌نام سریع · ${Fa.toman(room.entryFee)}',
      variant: KzButtonVariant.success,
      loading: busy,
      onPressed: onRegister,
    );
  }
}

class _KeyValue extends StatelessWidget {
  const _KeyValue({super.key, required this.label, required this.value, this.icon, this.color = KzColors.text});

  final String label;
  final String value;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, size: 16, color: KzColors.textMuted), const SizedBox(width: 8)],
          Text(label, style: KzText.small),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.left,
              style: KzText.body.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, this.trailing, this.tint = GlassTint.none});

  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final GlassTint tint;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      tint: tint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: KzText.section)),
              ?trailing,
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class _Specs extends StatelessWidget {
  const _Specs({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    return _Section(
      title: 'مشخصات بازی',
      children: [
        const _KeyValue(icon: KzIcons.gamepad2, label: 'بازی', value: 'کالاف دیوتی موبایل'),
        _KeyValue(icon: KzIcons.crosshair, label: 'مود', value: room.gameTypeLabel),
        _KeyValue(icon: KzIcons.users, label: 'قالب', value: room.teamFormatLabel),
        _KeyValue(
          icon: KzIcons.armchair,
          label: 'ظرفیت',
          value: room.isTeamFormat
              ? '${Fa.digits(room.slotCount)} تیم / ${Fa.digits(room.playerCapacity)} نفر'
              : '${Fa.digits(room.playerCapacity)} نفر',
        ),
        _KeyValue(icon: KzIcons.tag, label: 'نوع', value: room.kindLabel),
        _KeyValue(icon: KzIcons.award, label: 'مدل جایزه', value: room.payoutModelLabel),
      ],
    );
  }
}

class _Prizes extends StatelessWidget {
  const _Prizes({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    final p = room.projection;
    return _Section(
      title: 'جوایز',
      tint: GlassTint.gold,
      trailing: Text(
        'بودجه: ${Fa.toman(p.distributableAtFull)}',
        style: KzText.small.copyWith(color: KzColors.gold, fontWeight: FontWeight.w700),
      ),
      children: [
        for (final row in p.rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0x0FFFFFFF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: KzColors.edgeSoft),
              ),
              child: Row(
                children: [
                  _Medal(position: row.position),
                  const SizedBox(width: 10),
                  Text(
                    row.label == 'place' ? 'رتبهٔ ${Fa.digits(row.position)}' : 'رتبهٔ کیل ${Fa.digits(row.position)}',
                    style: KzText.body,
                  ),
                  const Spacer(),
                  Text(
                    Fa.toman(row.atFull),
                    style: KzText.body.copyWith(color: KzColors.gold, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ),
        if (p.perKillAmount != null && p.perKillAmount! > 0)
          _KeyValue(
            icon: KzIcons.crosshair,
            label: 'جایزهٔ هر کیل',
            value: Fa.toman(p.perKillAmount!),
            color: KzColors.gold,
          ),
        _KeyValue(label: 'مبلغ قابل توزیع فعلی', value: Fa.toman(p.distributableAtCurrent)),
        const SizedBox(height: 4),
        Text(p.note, style: KzText.caption),
      ],
    );
  }
}

class _Medal extends StatelessWidget {
  const _Medal({required this.position});

  final int position;

  @override
  Widget build(BuildContext context) {
    final gradient = switch (position) {
      1 => KzColors.goldGradient,
      2 => KzColors.silverGradient,
      3 => KzColors.bronzeGradient,
      _ => KzColors.glassButtonGradient,
    };
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: gradient),
      child: Text(
        Fa.digits(position),
        style: KzText.small.copyWith(color: const Color(0xFF1A1206), fontWeight: FontWeight.w800, height: 1.1),
      ),
    );
  }
}

class _Schedule extends StatelessWidget {
  const _Schedule({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, DateTime?)>[
      ('پایان ثبت‌نام', room.registrationDeadline),
      ('شروع مسابقه', room.startAt),
      if (room.startedAt != null) ('شروع واقعی', room.startedAt),
      if (room.completedAt != null) ('پایان مسابقه', room.completedAt),
      if (room.cancelledAt != null) ('لغو روم', room.cancelledAt),
    ];
    return _Section(
      title: 'زمان‌بندی (به وقت تهران)',
      children: [
        if (rows.every((r) => r.$2 == null))
          Text(
            room.startMode == 'manual' ? 'زمان شروع توسط مدیر اعلام می‌شود.' : 'زمان‌بندی هنوز اعلام نشده است.',
            style: KzText.small,
          )
        else
          for (final (label, at) in rows)
            if (at != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: KzColors.blueSky, width: 2),
                        color: at.isBefore(DateTime.now().toUtc()) ? KzColors.blueSky : Colors.transparent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(label, style: KzText.body),
                    const Spacer(),
                    Text(
                      '${Fa.shortDate(at)} — ${Fa.time(at)}',
                      style: KzText.body.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
      ],
    );
  }
}

class _RefundPolicyCard extends StatelessWidget {
  const _RefundPolicyCard({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    final policy = room.refundPolicy;
    final refund = room.entryFee * policy.leaveRefundBps ~/ 10000;
    return _Section(
      title: 'سیاست لغو و بازگشت وجه',
      tint: GlassTint.gold,
      children: [
        Text(
          policy.leaveAllowed
              ? 'تا پیش از پایان ثبت‌نام می‌توانید انصراف دهید؛ ${Fa.percentFromBps(policy.leaveRefundBps)} ورودی به کیف پول برمی‌گردد.'
              : 'انصراف از این روم پس از ثبت‌نام امکان‌پذیر نیست.',
          style: KzText.bodyRegular.copyWith(color: KzColors.text),
        ),
        const SizedBox(height: 6),
        if (room.registrationDeadline != null)
          _KeyValue(icon: KzIcons.clock, label: 'مهلت لغو', value: Fa.dateTime(room.registrationDeadline)),
        if (!room.isFree) ...[
          _KeyValue(icon: KzIcons.rotateCcw, label: 'مبلغ قابل بازگشت', value: Fa.toman(refund), color: KzColors.mint),
          _KeyValue(
            icon: KzIcons.minus,
            label: 'مبلغ کسرشونده',
            value: Fa.toman(room.entryFee - refund),
            color: KzColors.redLight,
          ),
          _KeyValue(icon: KzIcons.percent, label: 'کارمزد پلتفرم', value: Fa.percentFromBps(room.platformFeeBps)),
        ],
        _KeyValue(
          icon: KzIcons.ban,
          label: 'لغو روم توسط مدیر',
          value: 'بازگشت ${Fa.percentFromBps(policy.cancelRefundBps)}',
        ),
      ],
    );
  }
}

class _TextCard extends StatelessWidget {
  const _TextCard({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    return _Section(
      title: 'توضیحات و قوانین روم',
      children: [
        if ((room.description ?? '').isNotEmpty)
          Text(room.description!, style: KzText.bodyRegular.copyWith(color: KzColors.text)),
        if ((room.rules ?? '').isNotEmpty) ...[const SizedBox(height: 8), Text(room.rules!, style: KzText.bodyRegular)],
      ],
    );
  }
}
