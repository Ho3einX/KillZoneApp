import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/persian.dart';
import '../../ui/icons.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/states.dart';
import '../profile/profile_providers.dart';
import 'rank_ladder.dart';
import 'rank_widgets.dart';

/// Every tier from highest to lowest: earned tiers animated, the player's
/// tier highlighted, higher tiers locked with the points still needed.
class RankLadderScreen extends ConsumerWidget {
  const RankLadderScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(tiersProvider);
    ref.invalidate(myRankProvider);
    await ref.read(rankLadderProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ladder = ref.watch(rankLadderProvider);
    final off = rankingsDisabled(ref, ladder.error);
    return KzScaffold(
      body: Column(
        children: [
          const KzHeader(title: 'رتبه‌ها'),
          Expanded(
            child: KzRefresh(
              onRefresh: () => _refresh(ref),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  if (off)
                    const SliverFillRemaining(hasScrollBody: false, child: Center(child: RankingsOffView()))
                  else
                    AsyncSliverBody<RankLadder>(
                      value: ladder,
                      onRetry: () {
                        ref.invalidate(tiersProvider);
                        ref.invalidate(myRankProvider);
                      },
                      data: (value) => [
                        if (value.isEmpty)
                          const SliverFillRemaining(
                            hasScrollBody: false,
                            child: EmptyView(title: 'رده‌ای تعریف نشده است', icon: KzIcons.trophy),
                          )
                        else ...[
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                            sliver: SliverToBoxAdapter(child: CurrentRankHero(ladder: value)),
                          ),
                          SliverToBoxAdapter(
                            child: SectionTitle(
                              'همه رتبه‌ها',
                              dotColor: KzColors.blueLight,
                              trailing: Text(
                                '${Fa.digits(value.unlockedCount)} از ${Fa.digits(value.steps.length)} باز شده',
                                style: KzText.small,
                              ),
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                            sliver: RankLadderList(ladder: value),
                          ),
                        ],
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
