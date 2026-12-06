import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/models/room.dart';
import '../../data/repositories/rooms_repository.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/fields.dart';
import '../../ui/widgets/paged_list.dart';
import '../../ui/widgets/room_card.dart';
import '../../ui/widgets/states.dart';
import '../home/brand_bar.dart';

enum RoomTypeFilter { all, duo, multiplayer, battleRoyale, free }

enum RoomStatusFilter { all, open, fullLocked, live }

class RoomsScreen extends ConsumerStatefulWidget {
  const RoomsScreen({super.key});

  @override
  ConsumerState<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends ConsumerState<RoomsScreen> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _debounce;
  RoomTypeFilter _type = RoomTypeFilter.all;
  RoomStatusFilter _status = RoomStatusFilter.all;
  String _query = '';
  late PagedController<Room> _paged;

  @override
  void initState() {
    super.initState();
    _paged = _createController();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _searchFocus.dispose();
    _paged.dispose();
    super.dispose();
  }

  RoomFilter get _filter => RoomFilter(
    query: _query,
    kind: 'room',
    gameType: switch (_type) {
      RoomTypeFilter.multiplayer => 'multiplayer',
      RoomTypeFilter.battleRoyale => 'battle_royale',
      _ => null,
    },
    teamFormat: _type == RoomTypeFilter.duo ? 'duo' : null,
    paid: _type == RoomTypeFilter.free ? false : null,
    status: switch (_status) {
      RoomStatusFilter.all => null,
      RoomStatusFilter.open => 'open',
      RoomStatusFilter.fullLocked => 'full,locked',
      RoomStatusFilter.live => 'live',
    },
  );

  PagedController<Room> _createController() {
    final filter = _filter;
    final repo = ref.read(roomsRepositoryProvider);
    final controller = PagedController<Room>((page, token) => repo.rooms(filter, page: page, cancelToken: token));
    controller.refresh();
    return controller;
  }

  void _applyFilters() {
    final old = _paged;
    setState(() => _paged = _createController());
    old.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      final next = value.trim();
      if (next == _query) return;
      _query = next;
      _applyFilters();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: KzRefresh(
        onRefresh: () => _paged.refresh(),
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(child: BrandBar()),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Text('روم‌ها', style: KzText.title.copyWith(fontSize: 24)),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: KzTextField(
                  controller: _search,
                  focusNode: _searchFocus,
                  hint: 'جستجوی نام یا کد روم',
                  textInputAction: TextInputAction.search,
                  onChanged: _onQueryChanged,
                  onSubmitted: (v) {
                    _debounce?.cancel();
                    _query = v.trim();
                    _applyFilters();
                  },
                  prefix: const Padding(
                    padding: EdgeInsetsDirectional.only(start: 12, end: 4),
                    child: Icon(FLucideIcons.search, size: 18, color: KzColors.textMuted),
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            SliverToBoxAdapter(
              child: ChipBar<RoomTypeFilter>(
                options: const [
                  (RoomTypeFilter.all, 'همه'),
                  (RoomTypeFilter.duo, 'دوئل'),
                  (RoomTypeFilter.multiplayer, 'مولتی'),
                  (RoomTypeFilter.battleRoyale, 'بتل'),
                  (RoomTypeFilter.free, 'رایگان'),
                ],
                selected: _type,
                onChanged: (v) {
                  if (v == _type) return;
                  _type = v;
                  _applyFilters();
                },
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 8)),
            SliverToBoxAdapter(
              child: ChipBar<RoomStatusFilter>(
                options: const [
                  (RoomStatusFilter.all, 'همهٔ وضعیت‌ها'),
                  (RoomStatusFilter.open, 'ثبت‌نام باز'),
                  (RoomStatusFilter.fullLocked, 'تکمیل/قفل'),
                  (RoomStatusFilter.live, 'در جریان'),
                ],
                selected: _status,
                onChanged: (v) {
                  if (v == _status) return;
                  _status = v;
                  _applyFilters();
                },
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 14)),
            PagedSliverList<Room>(
              key: ObjectKey(_paged),
              controller: _paged,
              separator: 28,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              empty: const EmptyView(
                title: 'رومی پیدا نشد',
                message: 'فیلترها یا عبارت جستجو را تغییر دهید.',
                icon: FLucideIcons.swords,
              ),
              itemBuilder: (context, room, _) => RoomCard(room: room, onOpen: () => context.push('/room/${room.id}')),
            ),
          ],
        ),
      ),
    );
  }
}
