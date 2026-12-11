import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../core/network/paginated.dart';
import '../../data/models/ranking.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/paged_list.dart';
import '../../ui/widgets/states.dart';
import '../profile/profile_providers.dart';
import 'leaderboard_screen.dart';
import '../../ui/icons.dart';

class SeasonLeaderboardScreen extends ConsumerStatefulWidget {
  const SeasonLeaderboardScreen({super.key, required this.seasonId});

  final int seasonId;

  @override
  ConsumerState<SeasonLeaderboardScreen> createState() => _SeasonLeaderboardScreenState();
}

class _SeasonLeaderboardScreenState extends ConsumerState<SeasonLeaderboardScreen> {
  late final PagedController<LeaderboardEntry> _paged;
  Season? _season;

  @override
  void initState() {
    super.initState();
    final repo = ref.read(rankingsRepositoryProvider);
    _paged = PagedController<LeaderboardEntry>((page, _) async {
      final board = await repo.seasonLeaderboard(widget.seasonId, page: page);
      if (mounted && _season == null) setState(() => _season = board.season);
      return Paginated(
        items: board.items,
        page: board.page,
        perPage: 30,
        total: 0,
        totalPages: board.hasMore ? board.page + 1 : board.page,
      );
    })..refresh();
  }

  @override
  void dispose() {
    _paged.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final season = _season;
    final me = ref.watch(meProvider).value;
    final myId = me?.id;
    return KzScaffold(
      body: Column(
        children: [
          KzHeader(title: season?.name ?? 'فصل بایگانی‌شده'),
          if (season != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('${Fa.date(season.startsAt)} تا ${Fa.date(season.endsAt)}', style: KzText.small),
              ),
            ),
          Expanded(
            child: KzRefresh(
              onRefresh: _paged.refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  PagedSliverList<LeaderboardEntry>(
                    controller: _paged,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                    separator: 8,
                    empty: const EmptyView(title: 'اطلاعاتی برای این فصل ثبت نشده است', icon: KzIcons.trophy),
                    itemBuilder: (context, e, _) =>
                        LeaderRow(entry: e.withNameFor(myId, me?.codmUsername), isMe: myId != null && e.id == myId),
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
