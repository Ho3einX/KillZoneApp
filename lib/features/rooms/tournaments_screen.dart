import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/models/room.dart';
import '../../data/repositories/rooms_repository.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/paged_list.dart';
import '../../ui/widgets/room_card.dart';
import '../../ui/widgets/states.dart';

class TournamentsScreen extends ConsumerStatefulWidget {
  const TournamentsScreen({super.key});

  @override
  ConsumerState<TournamentsScreen> createState() => _TournamentsScreenState();
}

class _TournamentsScreenState extends ConsumerState<TournamentsScreen> {
  late final PagedController<Room> _paged;

  @override
  void initState() {
    super.initState();
    final repo = ref.read(roomsRepositoryProvider);
    const filter = RoomFilter(kind: 'tournament', status: 'open,full,locked,live,completed');
    _paged = PagedController<Room>((page, token) => repo.rooms(filter, page: page, cancelToken: token))..refresh();
  }

  @override
  void dispose() {
    _paged.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return KzScaffold(
      body: Column(
        children: [
          const KzHeader(title: 'تورنمنت‌ها'),
          Expanded(
            child: KzRefresh(
              onRefresh: _paged.refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  PagedSliverList<Room>(
                    controller: _paged,
                    separator: 28,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                    empty: const EmptyView(
                      icon: FLucideIcons.medal,
                      title: 'تورنمنتی در حال حاضر نیست',
                      message: 'تورنمنت‌های جدید پس از انتشار اینجا نمایش داده می‌شوند.',
                    ),
                    itemBuilder: (context, room, _) =>
                        RoomCard(room: room, onOpen: () => context.push('/room/${room.id}')),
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
