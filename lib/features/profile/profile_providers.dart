import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/session.dart';
import '../../data/models/avatar_frame.dart';
import '../../data/models/misc.dart';
import '../../data/models/ranking.dart';
import '../../data/models/user.dart';

final meProvider = FutureProvider<Me>((ref) {
  ref.watch(sessionProvider.select((s) => s.isAuthenticated));
  return ref.watch(profileRepositoryProvider).me();
});

final myRankProvider = FutureProvider.autoDispose<MyRank>((ref) => ref.watch(profileRepositoryProvider).myRank());

final myBadgesProvider = FutureProvider.autoDispose<List<Badge>>(
  (ref) => ref.watch(profileRepositoryProvider).myBadges(),
);

final publicProfileProvider = FutureProvider.autoDispose.family<PublicProfile, String>(
  (ref, id) => ref.watch(profileRepositoryProvider).publicProfile(id),
);

final myFramesProvider = FutureProvider.autoDispose<AvatarFrames>(
  (ref) => ref.watch(profileRepositoryProvider).frames(),
);
