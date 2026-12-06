import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/misc.dart';
import '../../data/repositories/uploads_repository.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/feedback.dart';

const maxTicketAttachments = 5;

class PendingAttachment {
  const PendingAttachment({required this.file, required this.name});

  final UploadedFile file;
  final String name;
}

mixin TicketAttachmentPicker<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  final List<PendingAttachment> attachments = [];
  bool uploading = false;

  Future<void> pickAttachment() async {
    if (uploading || attachments.length >= maxTicketAttachments) return;
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2400, imageQuality: 85);
    if (picked == null || !mounted) return;
    setState(() => uploading = true);
    try {
      final file = await ref.read(uploadsRepositoryProvider).upload(File(picked.path), UploadPurpose.ticket);
      if (!mounted) return;
      setState(() => attachments.add(PendingAttachment(file: file, name: picked.name)));
    } on ApiException catch (e) {
      if (mounted) context.showError(e);
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  void removeAttachment(PendingAttachment item) => setState(() => attachments.remove(item));

  List<String> get attachmentIds => [for (final a in attachments) a.file.id];
}

class AttachmentChip extends StatelessWidget {
  const AttachmentChip({super.key, required this.item, required this.onRemove});

  final PendingAttachment item;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
      decoration: BoxDecoration(
        gradient: KzColors.glassButtonGradient,
        borderRadius: BorderRadius.circular(KzRadius.chip),
        border: Border.all(color: KzColors.edge, width: 0.75),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(FLucideIcons.paperclip, size: 14, color: KzColors.link),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(
              item.name,
              style: KzText.small.copyWith(color: KzColors.text),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.ltr,
            ),
          ),
          const SizedBox(width: 4),
          Text('${Fa.number((item.file.sizeBytes / 1024).ceil())} کیلوبایت', style: KzText.caption),
          Semantics(
            button: true,
            label: 'حذف پیوست',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onRemove,
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(FLucideIcons.x, size: 14, color: KzColors.textMuted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
