import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../data/models/ticket.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/paged_list.dart';
import '../../ui/widgets/states.dart';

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
  static const _filters = <(String?, String)>[
    (null, 'همه'),
    ('pending', 'در انتظار پذیرش'),
    ('open', 'باز'),
    ('closed', 'بسته‌شده'),
    ('cancelled', 'لغوشده'),
  ];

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
    return PagedController<Ticket>((page, _) => repo.tickets(page: page, status: status))..refresh();
  }

  @override
  void dispose() {
    _paged.dispose();
    super.dispose();
  }

  void _setStatus(String? status) {
    if (status == _status) return;
    final old = _paged;
    setState(() {
      _status = status;
      _paged = _create();
    });
    old.dispose();
  }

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
    return KzScaffold(
      body: Column(
        children: [
          KzHeader(
            title: 'پشتیبانی',
            actions: [
              GlassCircleButton(semanticLabel: 'تیکت جدید', icon: const Icon(FLucideIcons.plus), onPressed: _newTicket),
            ],
          ),
          Expanded(
            child: KzRefresh(
              onRefresh: _paged.refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 12),
                      child: ChipBar<String?>(options: _filters, selected: _status, onChanged: _setStatus),
                    ),
                  ),
                  PagedSliverList<Ticket>(
                    key: ObjectKey(_paged),
                    controller: _paged,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                    empty: EmptyView(
                      icon: FLucideIcons.messageSquareText,
                      title: _status == null ? 'هنوز تیکتی ثبت نکرده‌اید' : 'تیکتی با این وضعیت ندارید',
                      message: _status == null ? 'برای طرح سؤال یا مشکل، یک تیکت جدید بسازید.' : null,
                      actionLabel: _status == null ? 'تیکت جدید' : null,
                      onAction: _status == null ? _newTicket : null,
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
            child: const Icon(FLucideIcons.messageSquareText, size: 18, color: KzColors.link),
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
