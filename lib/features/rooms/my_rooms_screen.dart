import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/room.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/media.dart';
import '../../ui/widgets/room_card.dart';
import '../../ui/widgets/states.dart';
import 'room_providers.dart';

class MyRoomsScreen extends ConsumerWidget {
  const MyRoomsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rooms = ref.watch(myRoomsProvider);
    return KzScaffold(
      body: Column(
        children: [
          const KzHeader(title: 'روم‌های فعال'),
          Expanded(
            child: KzRefresh(
              onRefresh: () => ref.refresh(myRoomsProvider.future),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  AsyncSliverBody<List<Room>>(
                    value: rooms,
                    onRetry: () => ref.invalidate(myRoomsProvider),
                    data: (items) => [
                      if (items.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: EmptyView(
                            icon: FLucideIcons.swords,
                            title: 'روم فعالی ندارید',
                            message: 'در روم‌های باز ثبت‌نام کنید تا اینجا نمایش داده شوند.',
                            actionLabel: 'مشاهدهٔ روم‌ها',
                            onAction: () => context.go('/rooms'),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                          sliver: SliverList.separated(
                            itemCount: items.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, i) => _ActiveRoomTile(room: items[i]),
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

class _ActiveRoomTile extends StatelessWidget {
  const _ActiveRoomTile({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(10),
      onTap: () => context.push('/room/${room.id}'),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        room.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KzText.bodyStrong,
                      ),
                    ),
                    StatusPill(label: room.statusLabel, color: roomStatusColor(room.status)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${room.gameTypeLabel} | ${room.teamFormatLabel} | ${roomSchedule(room)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KzText.caption,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusPill(
                      label: room.isFree ? 'رایگان' : 'پرداخت‌شده',
                      color: room.isFree ? KzColors.textMuted : KzColors.mint,
                    ),
                    StatusPill(label: room.kindLabel, color: KzColors.blueSky),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 64,
              height: 76,
              child: ServerImage(
                fileId: room.imageFileId,
                fallbackAsset: RoomArt.assetFor(gameType: room.gameType, teamFormat: room.teamFormat),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
