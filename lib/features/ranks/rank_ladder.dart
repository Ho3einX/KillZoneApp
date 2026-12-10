import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/session.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/ranking.dart';
import '../profile/profile_providers.dart';

/// `GET /rankings/tiers`.
final tiersProvider = FutureProvider.autoDispose<List<RankTier>>(
  (ref) => ref.watch(rankingsRepositoryProvider).tiers(),
);

/// Every tier with the player's progress, from `GET /rankings/tiers` and
/// `GET /rankings/me`.
final rankLadderProvider = FutureProvider.autoDispose<RankLadder>((ref) async {
  final tiers = ref.watch(tiersProvider.future);
  final me = ref.watch(myRankProvider.future);
  return RankLadder.build(await tiers, await me);
});

/// True when the Owner switched the rankings module off: either the boot
/// `/system/info` says so or a rankings call answered `503 module_disabled`.
bool rankingsDisabled(WidgetRef ref, [Object? error]) {
  final info = ref.watch(sessionProvider.select((s) => s.info));
  if (info != null && !info.module('rankings')) return true;
  return isModuleDisabled(error);
}

bool isModuleDisabled(Object? error) => error is ApiException && error.code == 'module_disabled';

enum RankStepState {
  /// Below the player's tier: earned.
  unlocked,

  /// The player's tier.
  current,

  /// Above the player's tier.
  locked,
}

class RankStep {
  const RankStep({required this.tier, required this.state, this.pointsToUnlock, this.isNext = false});

  final RankTier tier;
  final RankStepState state;

  /// Points still needed to reach this tier (locked tiers only).
  final int? pointsToUnlock;

  /// The first locked tier, the one the player is climbing toward.
  final bool isNext;

  bool get isLocked => state == RankStepState.locked;
  bool get isCurrent => state == RankStepState.current;
}

/// The tier ladder for one player.
class RankLadder {
  const RankLadder({
    required this.steps,
    required this.score,
    this.current,
    this.next,
    this.pointsToNext,
    this.positionInTier,
  });

  /// Orders [tiers] lowest → highest by `order` (then `min_score`), finds the
  /// player's tier by id, then name, then by score range, and marks every
  /// tier at or below it unlocked and every tier above it locked.
  factory RankLadder.build(List<RankTier> tiers, MyRank? me) {
    final ascending = [...tiers]
      ..sort((a, b) {
        final byOrder = a.order.compareTo(b.order);
        return byOrder != 0 ? byOrder : a.minScore.compareTo(b.minScore);
      });
    final score = me?.score ?? 0;
    var currentIndex = -1;
    final myTier = me?.tier;
    if (me != null) {
      if (myTier != null) {
        currentIndex = ascending.indexWhere((t) => t.id == myTier.id);
        if (currentIndex < 0) currentIndex = ascending.indexWhere((t) => t.name == myTier.name);
      }
      if (currentIndex < 0) {
        currentIndex = ascending.lastIndexWhere(
          (t) => score >= t.minScore && (t.maxScore == null || score < t.maxScore!),
        );
      }
    }
    final current = currentIndex >= 0 ? ascending[currentIndex] : null;
    final nextIndex = currentIndex + 1;
    final next = me != null && nextIndex < ascending.length ? ascending[nextIndex] : null;
    int? pointsToNext;
    if (next != null) {
      final reported = me?.nextTier?.id == next.id ? me?.pointsToNextTier : null;
      pointsToNext = reported ?? _gap(next.minScore, score);
    }
    final steps = <RankStep>[
      for (var i = ascending.length - 1; i >= 0; i--)
        RankStep(
          tier: ascending[i],
          state: currentIndex < 0 || i > currentIndex
              ? RankStepState.locked
              : (i == currentIndex ? RankStepState.current : RankStepState.unlocked),
          pointsToUnlock: currentIndex < 0 || i > currentIndex
              ? (i == nextIndex && pointsToNext != null ? pointsToNext : _gap(ascending[i].minScore, score))
              : null,
          isNext: next != null && i == nextIndex,
        ),
    ];
    return RankLadder(
      steps: steps,
      score: score,
      current: current,
      next: next,
      pointsToNext: pointsToNext,
      positionInTier: me?.positionInTier,
    );
  }

  static int _gap(int target, int score) => target - score < 0 ? 0 : target - score;

  /// Highest tier first.
  final List<RankStep> steps;
  final int score;
  final RankTier? current;
  final RankTier? next;
  final int? pointsToNext;
  final int? positionInTier;

  bool get isEmpty => steps.isEmpty;

  /// The player is in the top tier.
  bool get atTop => current != null && next == null;

  /// 0–1 progress from the current tier's floor toward [next].
  double get progress {
    if (atTop) return 1;
    final cur = current;
    final nxt = next;
    if (cur == null || nxt == null) return 0;
    final span = nxt.minScore - cur.minScore;
    if (span <= 0) return 0;
    final remaining = pointsToNext ?? _gap(nxt.minScore, score);
    return ((span - remaining) / span).clamp(0.0, 1.0);
  }

  int get unlockedCount => steps.where((s) => !s.isLocked).length;
}
