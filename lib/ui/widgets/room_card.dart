import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/format/persian.dart';
import '../../data/models/room.dart';
import '../theme.dart';
import 'buttons.dart';
import 'chips.dart';
import 'media.dart';
import '../icons.dart';

Color roomStatusColor(String status) => switch (status) {
  'open' => KzColors.mint,
  'full' => KzColors.amber,
  'locked' => KzColors.blueSky,
  'live' => KzColors.redLight,
  'cancelled' => KzColors.red,
  _ => KzColors.textMuted,
};

String roomTagline(Room room) {
  final format = room.teamFormat.toUpperCase();
  final game = room.gameType == 'multiplayer' ? 'MULTIPLAYER' : 'BATTLE ROYALE';
  return 'KZ${room.code} | $format | $game';
}

String roomSchedule(Room room) {
  final at = room.startAt;
  if (at == null) return room.startMode == 'manual' ? 'زمان شروع توسط مدیر اعلام می‌شود' : '—';
  return '${Fa.weekday(at)} ساعت ${Fa.time(at)} · ${Fa.date(at)}';
}

class RoomBanner extends StatelessWidget {
  const RoomBanner({super.key, required this.room, this.height = 120, this.titleSize = 17});

  final Room room;
  final double height;
  final double titleSize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ServerImage(
            fileId: room.imageFileId,
            fallbackAsset: RoomArt.assetFor(gameType: room.gameType, teamFormat: room.teamFormat),
          ),
          const DecoratedBox(decoration: BoxDecoration(gradient: KzColors.shadeGradient)),
          PositionedDirectional(
            top: 10,
            start: 10,
            child: _GamePill(text: '${room.gameTypeLabel} · ${room.teamFormatLabel}'),
          ),
          PositionedDirectional(
            top: 10,
            end: 10,
            child: StatusPill(label: room.statusLabel, color: roomStatusColor(room.status)),
          ),
          PositionedDirectional(
            bottom: 10,
            start: 14,
            end: 110,
            child: Text(
              room.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KzText.headline.copyWith(fontSize: titleSize, fontWeight: FontWeight.w800),
            ),
          ),
          PositionedDirectional(
            bottom: 14,
            end: 14,
            child: Text(
              '${Fa.digits(room.freeSeats)} نفر باقی مانده',
              style: KzText.caption.copyWith(color: KzColors.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _GamePill extends StatelessWidget {
  const _GamePill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: const Color(0xB3101012),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: KzColors.edge, width: 0.75),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(KzIcons.crosshair, size: 12, color: KzColors.blueSky),
          const SizedBox(width: 5),
          Text(text, style: KzText.caption.copyWith(color: KzColors.text, height: 1.2)),
        ],
      ),
    );
  }
}

class MoneyTile extends StatelessWidget {
  const MoneyTile({super.key, required this.icon, required this.caption, required this.value, this.gold = false});

  final IconData icon;
  final String caption;
  final String value;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final color = gold ? KzColors.gold : KzColors.text;
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        gradient: KzColors.glassGradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: KzColors.edge, width: 0.75),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KzText.caption.copyWith(fontSize: 9.5, height: 1.3),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KzText.body.copyWith(color: color, fontWeight: FontWeight.w800, height: 1.3),
                ),
              ],
            ),
          ),
          Icon(icon, size: 18, color: gold ? KzColors.gold : KzColors.textMuted),
        ],
      ),
    );
  }
}

class RoomCard extends StatelessWidget {
  const RoomCard({super.key, required this.room, required this.onOpen});

  final Room room;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final winners = room.projection.rows.length;
    return Semantics(
      button: true,
      label: room.displayName,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(KzRadius.card),
              child: SizedBox(
                height: 150,
                child: ServerImage(
                  fileId: room.imageFileId,
                  fallbackAsset: RoomArt.assetFor(gameType: room.gameType, teamFormat: room.teamFormat),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    room.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KzText.headline.copyWith(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 8),
                StatusPill(label: room.statusLabel, color: roomStatusColor(room.status)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(KzIcons.crosshair, size: 14, color: KzColors.blueSky),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${room.gameTypeLabel} · ${room.teamFormatLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KzText.small.copyWith(color: KzColors.text),
                  ),
                ),
                Text('${Fa.digits(room.freeSeats)} نفر باقی مانده', style: KzText.caption),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              roomTagline(room),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
              style: KzText.latinMono.copyWith(color: KzColors.textMuted),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(KzIcons.calendar, size: 14, color: KzColors.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(roomSchedule(room), style: KzText.small.copyWith(color: KzColors.text)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: MoneyTile(
                    icon: KzIcons.trophy,
                    gold: true,
                    caption: winners > 0
                        ? 'جایزه · برای ${Fa.digits(winners)} نفر'
                        : (room.hasPrize ? room.payoutModelLabel : 'جایزه'),
                    value: room.hasPrize ? Fa.toman(room.prizePool) : 'بدون جایزه',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MoneyTile(
                    icon: KzIcons.ticket,
                    caption: 'هزینهٔ ورود',
                    value: room.isFree ? 'رایگان' : Fa.toman(room.entryFee),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text('ظرفیت', style: KzText.caption),
                const Spacer(),
                Text(
                  '${Fa.digits(room.registeredCount)}/${Fa.digits(room.playerCapacity)}',
                  style: KzText.caption.copyWith(color: KzColors.text, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 6),
            CapacityBar(value: room.fillRatio),
            const SizedBox(height: 12),
            KzButton(
              label: room.isRegistered ? 'ورود به روم' : (room.isOpen ? 'عضویت' : 'مشاهده'),
              size: KzButtonSize.small,
              variant: room.isRegistered ? KzButtonVariant.success : KzButtonVariant.primary,
              onPressed: onOpen,
            ),
          ],
        ),
      ),
    );
  }
}

/// Persian name of a room's team format; prefers the API's `team_format_label`.
String roomTeamFormatName(Room room) {
  if (room.teamFormatLabel.trim().isNotEmpty) return room.teamFormatLabel;
  return switch (KzTeamFormat.parse(room.teamFormat)) {
    KzTeamFormat.solo => 'انفرادی',
    KzTeamFormat.duo => 'دونفره',
    KzTeamFormat.squad => 'اسکواد',
    null => room.teamFormat,
  };
}

class RoomMiniCard extends StatelessWidget {
  const RoomMiniCard({super.key, required this.room, required this.onOpen});

  final Room room;
  final VoidCallback onOpen;

  static const double imageHeight = 64;
  static const double radius = 16;

  /// Height of the zone where the image's bottom edge stretches into the info panel.
  static const double bleedHeight = 24;

  /// Height of the image's bottom band where the blur fades in ahead of the bleed.
  static const double seamHeight = 10;

  static const _imageShape = BorderRadius.vertical(top: Radius.circular(radius));
  static const _panelShape = BorderRadius.vertical(bottom: Radius.circular(radius));

  Widget _art() => Stack(
    fit: StackFit.expand,
    children: [
      ServerImage(
        fileId: room.imageFileId,
        fallbackAsset: RoomArt.assetFor(gameType: room.gameType, teamFormat: room.teamFormat),
      ),
      const DecoratedBox(decoration: BoxDecoration(gradient: _miniShade)),
    ],
  );

  static const _miniShade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.3, 1],
    colors: [Color(0x00000000), Color(0x80000000)],
  );

  @override
  Widget build(BuildContext context) {
    final format = KzTeamFormat.parse(room.teamFormat);
    return SizedBox(
      width: 150,
      child: Align(
        alignment: Alignment.topCenter,
        child: Semantics(
          button: true,
          label: room.displayName,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpen,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 8))],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    key: const ValueKey('room-mini-image'),
                    borderRadius: _imageShape,
                    child: SizedBox(
                      height: imageHeight,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _art(),
                          // Blur ramps in over the image's last rows so the sharp art meets the stretched bleed
                          // below without a seam.
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: seamHeight,
                            child: _SeamBlur(imageHeight: imageHeight, child: _art()),
                          ),
                          PositionedDirectional(
                            bottom: 4,
                            start: 8,
                            end: format == null ? 8 : 36,
                            child: Text(
                              room.gameTypeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KzText.bodyStrong.copyWith(
                                fontWeight: FontWeight.w800,
                                shadows: const [Shadow(color: Color(0x99000000), blurRadius: 6)],
                              ),
                            ),
                          ),
                          // Sits on the image's lower band so it reads on art with a transparent pop-out top.
                          if (format != null)
                            PositionedDirectional(
                              bottom: 6,
                              end: 6,
                              child: _TeamFormatBadge(format: format, label: roomTeamFormatName(room)),
                            ),
                        ],
                      ),
                    ),
                  ),
                  CustomPaint(
                    key: const ValueKey('room-mini-info'),
                    foregroundPainter: const _OpenTopEdgePainter(radius: radius, fadeIn: bleedHeight),
                    child: ClipRRect(
                      borderRadius: _panelShape,
                      child: DecoratedBox(
                        decoration: const BoxDecoration(gradient: KzColors.glassGradient),
                        child: Stack(
                          children: [
                            Positioned(
                              left: 0,
                              right: 0,
                              top: 0,
                              height: bleedHeight,
                              child: _ImageBleed(imageHeight: imageHeight, sourceRows: 9, child: _art()),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
                              child: _MiniInfo(room: room, onOpen: onOpen),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniInfo extends StatelessWidget {
  const _MiniInfo({required this.room, required this.onOpen});

  final Room room;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          room.teamFormat.toUpperCase(),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          style: KzText.latinMono.copyWith(fontSize: 9.5, color: KzColors.textMuted),
        ),
        const SizedBox(height: 4),
        _MiniLine(
          text: room.startAt == null ? 'زمان اعلام می‌شود' : '${Fa.weekday(room.startAt)} ${Fa.time(room.startAt)}',
        ),
        const SizedBox(height: 4),
        _MiniLine(text: room.isFree ? 'رایگان' : Fa.toman(room.entryFee)),
        const SizedBox(height: 4),
        _MiniLine(text: room.hasPrize ? Fa.toman(room.prizePool) : room.payoutModelLabel, gold: room.hasPrize),
        const SizedBox(height: 6),
        KzButton(
          label: room.isRegistered ? 'ورود به روم' : 'مشاهده',
          size: KzButtonSize.small,
          variant: room.isRegistered ? KzButtonVariant.success : KzButtonVariant.primary,
          onPressed: onOpen,
        ),
      ],
    );
  }
}

/// Room-type chip drawn on top of the mini-card image.
class _TeamFormatBadge extends StatelessWidget {
  const _TeamFormatBadge({required this.format, required this.label});

  final KzTeamFormat format;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0x99101012),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0x33FFFFFF), width: 0.75),
          ),
          child: KzTeamFormatIcon(
            key: ValueKey('room-type-icon-${format.name}'),
            format: format,
            size: 15,
            color: KzColors.text,
          ),
        ),
      ),
    );
  }
}

/// The bottom [sourceRows] of an [imageHeight]-tall image, mirrored and stretched down to fill this box,
/// blurred, and faded out so the image appears to pour into the glass panel underneath.
/// The bottom edge of an [imageHeight]-tall image, blurred, fading in from transparent at its top.
class _SeamBlur extends StatelessWidget {
  const _SeamBlur({required this.imageHeight, required this.child});

  final double imageHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF)],
        ).createShader(rect),
        child: ImageFiltered(
          imageFilter: _bleedBlur,
          child: OverflowBox(
            alignment: Alignment.bottomCenter,
            minHeight: imageHeight,
            maxHeight: imageHeight,
            child: child,
          ),
        ),
      ),
    );
  }
}

final _bleedBlur = ui.ImageFilter.blur(sigmaX: 2.5, sigmaY: 3, tileMode: TileMode.clamp);

class _ImageBleed extends StatelessWidget {
  const _ImageBleed({required this.imageHeight, required this.sourceRows, required this.child});

  final double imageHeight;
  final double sourceRows;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stretch = constraints.maxHeight / sourceRows;
        // y' = stretch * (imageHeight - y): the image's bottom row lands on this box's top edge.
        final transform = Matrix4.translationValues(0, stretch * imageHeight, 0)
          ..multiply(Matrix4.diagonal3Values(1, -stretch, 1));
        return ClipRect(
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, 0.4, 1],
              colors: [Color(0xFFFFFFFF), Color(0xB3FFFFFF), Color(0x00FFFFFF)],
            ).createShader(rect),
            child: ImageFiltered(
              imageFilter: _bleedBlur,
              child: OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: imageHeight,
                maxHeight: imageHeight,
                child: Transform(transform: transform, child: child),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Glass edge for the info panel: side and bottom lines only, fading in from the open top edge.
class _OpenTopEdgePainter extends CustomPainter {
  const _OpenTopEdgePainter({required this.radius, required this.fadeIn});

  final double radius;
  final double fadeIn;

  @override
  void paint(Canvas canvas, Size size) {
    const w = 0.75;
    final rect = Offset.zero & size;
    final inner = rect.deflate(w / 2);
    final r = radius - w / 2;
    final path = Path()
      ..moveTo(inner.left, 0)
      ..lineTo(inner.left, inner.bottom - r)
      ..arcToPoint(Offset(inner.left + r, inner.bottom), radius: Radius.circular(r), clockwise: false)
      ..lineTo(inner.right - r, inner.bottom)
      ..arcToPoint(Offset(inner.right, inner.bottom - r), radius: Radius.circular(r), clockwise: false)
      ..lineTo(inner.right, 0);
    final fade = (fadeIn / size.height).clamp(0.0, 1.0);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [0, fade],
        colors: const [Color(0x00FFFFFF), KzColors.edge],
      ).createShader(rect);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_OpenTopEdgePainter old) => old.radius != radius || old.fadeIn != fadeIn;
}

class _MiniLine extends StatelessWidget {
  const _MiniLine({required this.text, this.gold = false});

  final String text;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(12)),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: KzText.caption.copyWith(color: gold ? KzColors.gold : KzColors.text, fontSize: 9.5, height: 1.2),
      ),
    );
  }
}
