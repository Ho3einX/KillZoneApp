import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/idempotency.dart';
import '../../data/models/ticket.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/fields.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/states.dart';
import '../wallet/deposit_screen.dart';
import 'ticket_attachments.dart';
import '../../ui/icons.dart';

final ticketCategoriesProvider = FutureProvider.autoDispose<List<TicketCategory>>(
  (ref) => ref.watch(ticketsRepositoryProvider).categories(),
);

class NewTicketScreen extends ConsumerStatefulWidget {
  const NewTicketScreen({super.key});

  @override
  ConsumerState<NewTicketScreen> createState() => _NewTicketScreenState();
}

class _NewTicketScreenState extends ConsumerState<NewTicketScreen> with TicketAttachmentPicker<NewTicketScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _titleFocus = FocusNode();
  final _bodyFocus = FocusNode();
  final _action = IdempotentAction();
  int? _categoryId;
  bool _busy = false;
  Map<String, String?> _errors = const {};

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _titleFocus.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || uploading) return;
    final title = _title.text.trim();
    final body = _body.text.trim();
    final errors = <String, String?>{
      'category_id': _categoryId == null ? 'دسته‌بندی را انتخاب کنید.' : null,
      'title': title.length < 3
          ? 'موضوع باید دست‌کم ۳ نویسه باشد.'
          : title.length > 150
          ? 'موضوع حداکثر ۱۵۰ نویسه است.'
          : null,
      'body': body.isEmpty
          ? 'متن پیام را بنویسید.'
          : body.length > 4000
          ? 'متن پیام حداکثر ۴۰۰۰ نویسه است.'
          : null,
    };
    if (errors.values.any((e) => e != null)) {
      setState(() => _errors = errors);
      if (errors['title'] != null) {
        _titleFocus.requestFocus();
      } else if (errors['body'] != null) {
        _bodyFocus.requestFocus();
      }
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _errors = const {};
    });
    final ids = attachmentIds;
    final payload = {'category_id': _categoryId, 'title': title, 'body': body, 'attachments': ids};
    try {
      final res = await ref
          .read(ticketsRepositoryProvider)
          .create(
            categoryId: _categoryId!,
            title: title,
            body: body,
            attachments: ids,
            idempotencyKey: _action.keyFor(payload),
          );
      _action.reset();
      if (!mounted) return;
      context.showSuccess(res.message);
      context.pop(res.data.id);
    } on ApiException catch (e) {
      if (e.code != 'idempotency_in_progress') _action.reset();
      if (!mounted) return;
      final fieldErrors = <String, String?>{for (final k in e.fieldErrors.keys) k.split('.').first: e.fieldError(k)};
      setState(() => _errors = fieldErrors);
      if (fieldErrors.isEmpty) context.showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(ticketCategoriesProvider);
    return KzScaffold(
      body: Column(
        children: [
          const KzHeader(title: 'تیکت جدید'),
          Expanded(
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                AsyncSliverBody<List<TicketCategory>>(
                  value: categories,
                  onRetry: () => ref.invalidate(ticketCategoriesProvider),
                  data: (items) => [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                      sliver: SliverList.list(
                        children: [
                          Text('دسته‌بندی', style: KzText.label),
                          const SizedBox(height: 8),
                          if (items.isEmpty)
                            Text('دسته‌بندی فعالی برای تیکت وجود ندارد.', style: KzText.small)
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final c in items)
                                  KzChoiceChip(
                                    label: c.name,
                                    selected: c.id == _categoryId,
                                    onTap: () => setState(() {
                                      _categoryId = c.id;
                                      _errors = {..._errors, 'category_id': null};
                                    }),
                                  ),
                              ],
                            ),
                          if (_errors['category_id'] != null) ...[
                            const SizedBox(height: 6),
                            Text(_errors['category_id']!, style: KzText.small.copyWith(color: KzColors.redLight)),
                          ],
                          const SizedBox(height: 18),
                          KzTextField(
                            controller: _title,
                            focusNode: _titleFocus,
                            label: 'موضوع',
                            hint: 'خلاصهٔ مشکل یا سؤال',
                            errorText: _errors['title'],
                            maxLength: 150,
                            onSubmitted: (_) => _bodyFocus.requestFocus(),
                          ),
                          const SizedBox(height: 14),
                          KzTextField(
                            controller: _body,
                            focusNode: _bodyFocus,
                            label: 'پیام',
                            hint: 'جزئیات را بنویسید',
                            errorText: _errors['body'],
                            keyboardType: TextInputType.multiline,
                            textInputAction: TextInputAction.newline,
                            minLines: 5,
                            maxLines: 10,
                            maxLength: 4000,
                          ),
                          const SizedBox(height: 18),
                          _AttachmentArea(
                            count: attachments.length,
                            uploading: uploading,
                            error: _errors['attachments'],
                            onAdd: pickAttachment,
                          ),
                          if (attachments.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (var i = 0; i < attachments.length; i++)
                                  AttachmentChip(
                                    item: attachments[i],
                                    onRemove: _busy ? null : () => removeAttachment(attachments[i]),
                                    onOpen: () => openAttachment(i),
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 28),
                          KzButton(
                            label: 'ارسال تیکت',
                            loading: _busy,
                            onPressed: uploading || items.isEmpty ? null : _submit,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'هر کاربر در هر زمان فقط یک تیکت باز یا در انتظار پاسخ می‌تواند داشته باشد.',
                            style: KzText.caption,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachmentArea extends StatelessWidget {
  const _AttachmentArea({required this.count, required this.uploading, required this.error, required this.onAdd});

  final int count;
  final bool uploading;
  final String? error;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final full = count >= maxTicketAttachments;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          label: 'افزودن پیوست',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: uploading || full ? null : onAdd,
            child: CustomPaint(
              painter: DashedBorderPainter(color: error != null ? KzColors.redLight : const Color(0x55FFFFFF)),
              child: Container(
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0x0AFFFFFF),
                  borderRadius: BorderRadius.circular(KzRadius.card),
                ),
                child: uploading
                    ? const LoadingView(padding: EdgeInsets.zero)
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(KzIcons.paperclip, size: 18, color: full ? KzColors.textFaint : KzColors.link),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              full
                                  ? 'حداکثر ${Fa.number(maxTicketAttachments)} پیوست'
                                  : 'افزودن پیوست (حداکثر ${Fa.number(maxTicketAttachments)} تصویر)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KzText.body.copyWith(color: full ? KzColors.textFaint : KzColors.link),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 6),
          Text(error!, style: KzText.small.copyWith(color: KzColors.redLight)),
        ],
      ],
    );
  }
}
