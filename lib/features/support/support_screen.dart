import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../core/network/paginated.dart';
import '../../data/models/ticket.dart';
import '../../data/repositories/community_repository.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/paged_list.dart';
import '../../ui/widgets/states.dart';
import '../../ui/icons.dart';

Color ticketStatusColor(String status) => switch (status) {
  'pending' => KzColors.amber,
  'open' => KzColors.blueSky,
  'closed' => KzColors.textMuted,
  'cancelled' => KzColors.redLight,
  _ => KzColors.textMuted,
};

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  /// The user ticket statuses, in the server's order, labelled exactly as the
  /// server's `status_label` (`ticket_status` in the backend's fa labels).
  static const _filters = <(String?, String)>[
    (null, 'همه'),
    ('pending', 'در انتظار پذیرش پشتیبانی'),
    ('open', 'باز'),
    ('closed', 'بسته‌شده'),
    ('cancelled', 'لغوشده'),
  ];

  final _scroll = ScrollController();
  String? _status;
  late PagedController<Ticket> _paged;

  @override
  void initState() {
    super.initState();
    _paged = _create();
  }

  PagedController<Ticket> _create() {
    final repo = ref.read(ticketsRepositoryProvider);
    final status = _status;
    return PagedController<Ticket>((page, cancel) => _fetch(repo, page, status, cancel))..refresh();
  }

  /// Requests `GET /tickets?status=` as documented in api.md, and keeps only
  /// tickets that really have [status]: the server may answer with every
  /// ticket, so a page that holds none of them moves on to the next page
  /// instead of showing the filter as empty while more pages remain.
  static Future<Paginated<Ticket>> _fetch(TicketsRepository repo, int page, String? status, CancelToken cancel) async {
    var next = page;
    while (true) {
      final result = await repo.tickets(page: next, status: status);
      if (status == null) return result;
      final items = result.items.where((t) => t.status == status).toList(growable: false);
      if (items.isNotEmpty || !result.hasMore || result.page < next || cancel.isCancelled) {
        return Paginated(
          items: items,
          page: result.page,
          perPage: result.perPage,
          total: result.total,
          totalPages: result.totalPages,
        );
      }
      next = result.page + 1;
    }
  }

  @override
  void dispose() {
    _paged.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _setStatus(String? status) {
    if (status == _status) return;
    final old = _paged;
    setState(() {
      _status = status;
      _paged = _create();
    });
    // The old controller drops whatever its in-flight request returns.
    old.dispose();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _refresh() => _paged.refresh();

  Future<void> _newTicket() async {
    final id = await context.push<String>('/support/new');
    if (!mounted) return;
    await _paged.refresh();
    if (id != null && id.isNotEmpty && mounted) await _open(id);
  }

  Future<void> _open(String id) async {
    await context.push('/ticket/$id');
    if (mounted) await _paged.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _status != null;
    return KzScaffold(
      body: Column(
        children: [
          KzHeader(
            title: 'پشتیبانی',
            actions: [
              GlassCircleButton(semanticLabel: 'تیکت جدید', icon: const Icon(KzIcons.plus), onPressed: _newTicket),
            ],
          ),
          // Outside the scroll view so the filter stays put while the list scrolls.
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 12),
            child: ChipBar<String?>(options: _filters, selected: _status, onChanged: _setStatus),
          ),
          Expanded(
            child: KzRefresh(
              onRefresh: _refresh,
              child: CustomScrollView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  PagedSliverList<Ticket>(
                    key: ObjectKey(_paged),
                    controller: _paged,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                    empty: EmptyView(
                      icon: KzIcons.messageSquareText,
                      title: filtered ? 'تیکتی با این وضعیت ندارید' : 'هنوز تیکتی ثبت نکرده‌اید',
                      message: filtered ? 'وضعیت دیگری را انتخاب کنید.' : 'برای طرح سؤال یا مشکل، یک تیکت جدید بسازید.',
                      actionLabel: filtered ? 'نمایش همهٔ تیکت‌ها' : 'تیکت جدید',
                      onAction: filtered ? () => _setStatus(null) : _newTicket,
                    ),
                    itemBuilder: (context, ticket, _) => TicketTile(ticket: ticket, onTap: () => _open(ticket.id)),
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

class TicketTile extends StatelessWidget {
  const TicketTile({super.key, required this.ticket, required this.onTap});

  final Ticket ticket;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x14FFFFFF)),
            child: const Icon(KzIcons.messageSquareText, size: 18, color: KzColors.link),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ticket.title, style: KzText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  '${ticket.category.name} · ${Fa.relative(ticket.updatedAt ?? ticket.createdAt)}',
                  style: KzText.small,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: StatusPill(label: ticket.statusLabel, color: ticketStatusColor(ticket.status)),
            ),
          ),
        ],
      ),
    );
  }
}
