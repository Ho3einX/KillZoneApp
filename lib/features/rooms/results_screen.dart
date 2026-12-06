import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/room.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/states.dart';
import 'room_providers.dart';

class ResultsScreen extends ConsumerWidget {
  const ResultsScreen({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(roomResultProvider(roomId));
    final notPublished = result.error is ApiException && (result.error! as ApiException).statusCode == 404;
    return KzScaffold(
      body: Column(
        children: [
          KzHeader(
            title: 'نتایج',
            actions: [
              GlassCircleButton(
                semanticLabel: 'به‌روزرسانی',
                icon: const Icon(FLucideIcons.refreshCw, size: 18),
                onPressed: () => ref.invalidate(roomResultProvider(roomId)),
              ),
            ],
          ),
          Expanded(
            child: KzRefresh(
              onRefresh: () => ref.refresh(roomResultProvider(roomId).future),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  if (notPublished)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyView(
                        icon: FLucideIcons.hourglass,
                        title: 'نتیجه هنوز منتشر نشده است',
                        message: 'پس از بررسی و انتشار نتایج توسط داوران، اینجا نمایش داده می‌شود.',
                      ),
                    )
                  else
                    AsyncSliverBody<RoomResult>(
                      value: result,
                      onRetry: () => ref.invalidate(roomResultProvider(roomId)),
                      data: (r) => [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                          sliver: SliverList.list(
                            children: [
                              GlassCard(
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(r.roomName, style: KzText.headline),
                                          Text(
                                            r.publishedAt == null
                                                ? ''
                                                : 'انتشار: ${Fa.dateTime(r.publishedAt)} · نسخهٔ ${Fa.digits(r.version)}',
                                            style: KzText.caption,
                                          ),
                                        ],
                                      ),
                                    ),
                                    StatusPill(label: r.statusLabel, color: KzColors.mint),
                                  ],
                                ),
                              ),
                              if (r.placements.isNotEmpty) ...[
                                const SectionTitle('برندگان', padding: EdgeInsets.fromLTRB(4, 18, 4, 10)),
                                _Podium(placements: r.placements),
                              ],
                              if (r.players.isNotEmpty) ...[
                                SectionTitle(
                                  r.mode == 'kill' ? 'جدول کیل‌ها' : 'شرکت‌کنندگان',
                                  padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
                                ),
                                for (var i = 0; i < r.players.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: _PlayerRow(index: i + 1, player: r.players[i], showKills: r.mode == 'kill'),
                                  ),
                              ],
                              if ((r.note ?? '').isNotEmpty) ...[
                                const SizedBox(height: 10),
                                GlassCard(child: Text(r.note!, style: KzText.bodyRegular)),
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

class _Podium extends StatelessWidget {
  const _Podium({required this.placements});

  final List<ResultPlacement> placements;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final p in placements)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassCard(
              tint: p.position == 1 ? GlassTint.gold : GlassTint.none,
              borderColor: p.position == 1 ? const Color(0x80FFC53D) : null,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: switch (p.position) {
                        1 => KzColors.goldGradient,
                        2 => KzColors.silverGradient,
                        3 => KzColors.bronzeGradient,
                        _ => KzColors.glassButtonGradient,
                      },
                    ),
                    child: Text(
                      Fa.digits(p.position),
                      style: KzText.bodyStrong.copyWith(color: const Color(0xFF1A1206)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(p.label, style: KzText.bodyStrong)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({required this.index, required this.player, required this.showKills});

  final int index;
  final ResultPlayer player;
  final bool showKills;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text('#${Fa.digits(index)}', style: KzText.bodyStrong.copyWith(color: KzColors.textMuted)),
          ),
          Expanded(child: Text(player.displayName, style: KzText.bodyStrong)),
          if (player.absent) const StatusPill(label: 'غایب', color: KzColors.redLight),
          if (showKills && player.kills != null)
            Text('${Fa.digits(player.kills!)} کیل', style: KzText.small.copyWith(color: KzColors.text)),
          if (player.prize != null && player.prize! > 0)
            Text(
              Fa.toman(player.prize!),
              style: KzText.small.copyWith(color: KzColors.gold, fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}
