import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../data/models/room.dart';
import '../../data/models/team.dart';

final roomProvider = FutureProvider.autoDispose.family<Room, String>(
  (ref, id) => ref.watch(roomsRepositoryProvider).room(id),
);

final roomSlotsProvider = FutureProvider.autoDispose.family<RoomSlots, String>(
  (ref, id) => ref.watch(roomsRepositoryProvider).slots(id),
);

final roomSentInvitationsProvider = FutureProvider.autoDispose.family<List<RoomInvitation>, String>(
  (ref, id) => ref.watch(roomsRepositoryProvider).sentInvitations(id),
);

final roomResultProvider = FutureProvider.autoDispose.family<RoomResult, String>(
  (ref, id) => ref.watch(roomsRepositoryProvider).results(id),
);

final myRoomsProvider = FutureProvider.autoDispose<List<Room>>((ref) => ref.watch(roomsRepositoryProvider).myRooms());

final myTeamsProvider = FutureProvider.autoDispose<List<Team>>((ref) => ref.watch(teamsRepositoryProvider).myTeams());
