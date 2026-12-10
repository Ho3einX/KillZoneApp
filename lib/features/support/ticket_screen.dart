import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/ticket.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/fields.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/image_viewer.dart';
import '../../ui/widgets/media.dart';
import '../../ui/widgets/states.dart';
import 'support_screen.dart';
import 'ticket_attachments.dart';
import '../../ui/icons.dart';

class TicketScreen extends ConsumerStatefulWidget {
  const TicketScreen({super.key, required this.ticketId});

  final String ticketId;

  @override
  ConsumerState<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends ConsumerState<TicketScreen> with TicketAttachmentPicker<TicketScreen> {
  final _message = TextEditingController();
  final _messageFocus = FocusNode();
  final _scroll = ScrollController();
  AsyncValue<Ticket> _ticket = const AsyncValue.loading();
  bool _sending = false;
  bool _acting = false;
  String? _messageError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _message.dispose();
    _messageFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final ticket = await ref.read(ticketsRepositoryProvider).ticket(widget.ticketId);
      if (!mounted) return;
      setState(() => _ticket = AsyncValue.data(ticket));
      _scrollToEnd();
    } on ApiException catch (e, st) {
      if (!mounted) return;
      setState(() => _ticket = _ticket.hasValue ? _ticket : AsyncValue.error(e, st));
      if (_ticket.hasValue) context.showError(e);
    }
  }

  Future<void> _retry() async {
    setState(() => _ticket = const AsyncValue.loading());
    await _load();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _send() async {
    if (_sending || uploading) return;
    final body = _message.text.trim();
    if (body.isEmpty) {
      setState(() => _messageError = 'متن پیام را بنویسید.');
      _messageFocus.requestFocus();
      return;
    }
    if (body.length > 4000) {
      setState(() => _messageError = 'متن پیام حداکثر ۴۰۰۰ نویسه است.');
      return;
    }
    setState(() {
      _sending = true;
      _messageError = null;
    });
    try {
      final res = await ref
          .read(ticketsRepositoryProvider)
          .reply(widget.ticketId, body: body, attachments: attachmentIds);
      if (!mounted) return;
      _message.clear();
      setState(() {
        attachments.clear();
        _ticket = AsyncValue.data(res.data);
      });
      _scrollToEnd();
    } on ApiException catch (e) {
      if (!mounted) return;
      final field = e.fieldError('body');
      setState(() => _messageError = field);
      if (field == null) context.showError(e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _changeStatus({required bool cancel}) async {
    if (_acting) return;
    final ok = await confirmAction(
      context,
      title: cancel ? 'لغو تیکت' : 'بستن تیکت',
      message: cancel
          ? 'تیکت پیش از پذیرش پشتیبانی لغو می‌شود.'
          : 'پس از بستن، امکان ارسال پیام در این تیکت وجود ندارد.',
      confirmLabel: cancel ? 'لغو تیکت' : 'بستن تیکت',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _acting = true);
    final repo = ref.read(ticketsRepositoryProvider);
    try {
      final res = cancel ? await repo.cancel(widget.ticketId) : await repo.close(widget.ticketId);
      if (!mounted) return;
      setState(() => _ticket = AsyncValue.data(res.data));
      context.showSuccess(res.message);
    } on ApiException catch (e) {
      if (mounted) context.showError(e);
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ticket = _ticket.value;
    return KzScaffold(
      body: Column(
        children: [
          KzHeader(title: ticket?.title ?? 'تیکت'),
          Expanded(
            child: switch (_ticket) {
              AsyncData(:final value) => _Conversation(
                ticket: value,
                controller: _scroll,
                acting: _acting,
                onRefresh: _load,
                onCancel: () => _changeStatus(cancel: true),
                onClose: () => _changeStatus(cancel: false),
              ),
              AsyncError(:final error) => Center(
                child: ErrorView(error: error, onRetry: _retry),
              ),
              _ => const LoadingView(),
            },
          ),
          if (ticket != null)
            ticket.isUnresolved
                ? _Composer(
                    controller: _message,
                    focusNode: _messageFocus,
                    sending: _sending,
                    uploading: uploading,
                    error: _messageError,
                    attachments: attachments,
                    onAttach: pickAttachment,
                    onRemove: removeAttachment,
                    onOpen: openAttachment,
                    onSend: _send,
                  )
                : const _ClosedNotice(),
        ],
      ),
    );
  }
}

class _Conversation extends ConsumerWidget {
  const _Conversation({
    required this.ticket,
    required this.controller,
    required this.acting,
    required this.onRefresh,
    required this.onCancel,
    required this.onClose,
  });

  final Ticket ticket;
  final ScrollController controller;
  final bool acting;
  final Future<void> Function() onRefresh;
  final VoidCallback onCancel;
  final VoidCallback onClose;

  /// One bubble per message; tapping any attachment opens the viewer over
  /// every picture in the ticket, starting at the one tapped.
  List<Widget> _bubbles(BuildContext context, String? token) {
    final gallery = <KzViewerImage>[];
    final bubbles = <Widget>[];
    for (final m in ticket.messages) {
      final first = gallery.length;
      for (var i = 0; i < m.attachments.length; i++) {
        gallery.add(
          KzViewerImage(image: privateFileImageProvider(m.attachments[i], token), heroTag: ticketImageHeroTag(m.id, i)),
        );
      }
      bubbles.add(
        _Bubble(
          message: m,
          token: token,
          onOpenImage: (i) => showKzImageViewer(context, images: gallery, initialIndex: first + i),
        ),
      );
    }
    return bubbles;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final token = ref.watch(accessTokenProvider).value;
    return KzRefresh(
      onRefresh: onRefresh,
      child: ListView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Row(
            children: [
              StatusPill(label: ticket.statusLabel, color: ticketStatusColor(ticket.status)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${ticket.category.name} · ${Fa.date(ticket.createdAt)}',
                  style: KzText.small,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (ticket.canCancel)
                KzTextLink(label: 'لغو تیکت', color: KzColors.redLight, onPressed: acting ? null : onCancel)
              else if (ticket.isUnresolved)
                KzTextLink(label: 'بستن تیکت', color: KzColors.redLight, onPressed: acting ? null : onClose),
            ],
          ),
          const SizedBox(height: 12),
          if (ticket.messages.isEmpty)
            const EmptyView(icon: KzIcons.messageSquareText, title: 'پیامی در این تیکت نیست')
          else
            ..._bubbles(context, token),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.token, required this.onOpenImage});

  final TicketMessage message;
  final String? token;
  final ValueChanged<int> onOpenImage;

  @override
  Widget build(BuildContext context) {
    final mine = message.isMine;
    final radius = BorderRadiusDirectional.only(
      topStart: const Radius.circular(KzRadius.card),
      topEnd: const Radius.circular(KzRadius.card),
      bottomStart: Radius.circular(mine ? 4 : KzRadius.card),
      bottomEnd: Radius.circular(mine ? KzRadius.card : 4),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          if (!mine)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('پشتیبانی', style: KzText.caption.copyWith(color: KzColors.link)),
            ),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: BoxDecoration(
                gradient: mine ? KzColors.blueGradient : KzColors.glassGradient,
                borderRadius: radius,
                border: Border.all(color: mine ? const Color(0x33FFFFFF) : KzColors.edge, width: 0.75),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(message.body, style: KzText.body.copyWith(color: Colors.white, height: 1.7)),
                  if (message.attachments.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var i = 0; i < message.attachments.length; i++)
                          Semantics(
                            button: true,
                            label: 'نمایش تصویر',
                            child: GestureDetector(
                              key: ValueKey('ticket-image-${message.id}-$i'),
                              onTap: () => onOpenImage(i),
                              child: Hero(
                                tag: ticketImageHeroTag(message.id, i),
                                child: PrivateFileImage(fileId: message.attachments[i], token: token, size: 64),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(Fa.dateTime(message.createdAt), style: KzText.caption),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.sending,
    required this.uploading,
    required this.error,
    required this.attachments,
    required this.onAttach,
    required this.onRemove,
    required this.onOpen,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
  final bool uploading;
  final String? error;
  final List<PendingAttachment> attachments;
  final VoidCallback onAttach;
  final ValueChanged<PendingAttachment> onRemove;
  final ValueChanged<int> onOpen;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final full = attachments.length >= maxTicketAttachments;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xE6101012),
        border: Border(top: BorderSide(color: KzColors.edgeSoft, width: 0.75)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (attachments.isNotEmpty) ...[
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: attachments.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, i) => AttachmentChip(
                  item: attachments[i],
                  onRemove: sending ? null : () => onRemove(attachments[i]),
                  onOpen: () => onOpen(i),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: KzTextField(
                  controller: controller,
                  focusNode: focusNode,
                  hint: 'پیام خود را بنویسید...',
                  errorText: error,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  minLines: 1,
                  maxLines: 4,
                  enabled: !sending,
                  prefix: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 10),
                    child: uploading
                        ? const SizedBox.square(
                            dimension: 18,
                            child: FCircularProgress(size: FCircularProgressSizeVariant.sm),
                          )
                        : Semantics(
                            button: true,
                            label: 'افزودن پیوست',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: full || sending ? null : onAttach,
                              child: Icon(
                                KzIcons.paperclip,
                                size: 18,
                                color: full ? KzColors.textFaint : KzColors.textMuted,
                              ),
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: EdgeInsets.only(bottom: error == null ? 0 : 24),
                child: _SendButton(sending: sending, onPressed: uploading ? null : onSend),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({required this.sending, required this.onPressed});

  final bool sending;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !sending;
    return Semantics(
      button: true,
      enabled: enabled,
      label: 'ارسال پیام',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onPressed : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled || sending ? 1 : 0.45,
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: KzColors.blueGradient,
              boxShadow: [BoxShadow(color: Color(0x520E58FA), blurRadius: 14, offset: Offset(0, 4))],
            ),
            child: sending
                ? const SizedBox.square(dimension: 18, child: FCircularProgress(size: FCircularProgressSizeVariant.sm))
                : const DirectionalIcon(KzIcons.sendHorizontal, size: 20, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _ClosedNotice extends StatelessWidget {
  const _ClosedNotice();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: GlassCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const Icon(KzIcons.lock, size: 18, color: KzColors.textMuted),
              const SizedBox(width: 10),
              Expanded(child: Text('این تیکت بسته شده و امکان ارسال پیام ندارد.', style: KzText.small)),
            ],
          ),
        ),
      ),
    );
  }
}
