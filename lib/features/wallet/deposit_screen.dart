import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/idempotency.dart';
import '../../data/models/misc.dart';
import '../../data/models/wallet.dart';
import '../../data/repositories/uploads_repository.dart';
import '../../data/repositories/wallet_repository.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/fields.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/states.dart';
import 'wallet_screen.dart';

final depositInfoProvider = FutureProvider.autoDispose<DepositInfo>(
  (ref) => ref.watch(walletRepositoryProvider).depositInfo(),
);

class DepositScreen extends ConsumerStatefulWidget {
  const DepositScreen({super.key});

  @override
  ConsumerState<DepositScreen> createState() => _DepositScreenState();
}

class _DepositScreenState extends ConsumerState<DepositScreen> {
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  final _last4 = TextEditingController();
  final _amountFocus = FocusNode();
  final _referenceFocus = FocusNode();
  final _last4Focus = FocusNode();
  final _action = IdempotentAction();
  UploadedFile? _receipt;
  String? _receiptName;
  bool _uploading = false;
  bool _submitting = false;
  Map<String, String?> _errors = const {};

  static const _quick = [100000, 200000, 500000, 1000000];

  @override
  void dispose() {
    for (final c in [_amount, _reference, _last4]) {
      c.dispose();
    }
    for (final f in [_amountFocus, _referenceFocus, _last4Focus]) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _pickReceipt() async {
    if (_uploading) return;
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2400, imageQuality: 85);
    if (picked == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final file = await ref.read(uploadsRepositoryProvider).upload(File(picked.path), UploadPurpose.receipt);
      if (!mounted) return;
      setState(() {
        _receipt = file;
        _receiptName = picked.name;
        _errors = {..._errors, 'receipt_file_id': null};
      });
    } on ApiException catch (e) {
      if (mounted) context.showError(e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _submit(DepositInfo info) async {
    if (_submitting) return;
    final amount = ThousandsFormatter.parse(_amount.text);
    final reference = Fa.latinDigits(_reference.text.trim());
    final last4 = Fa.latinDigits(_last4.text.trim());
    final errors = <String, String?>{
      'amount': amount == null
          ? 'مبلغ را وارد کنید.'
          : (amount < info.minAmount || amount > info.maxAmount)
          ? 'مبلغ باید بین ${Fa.toman(info.minAmount)} و ${Fa.toman(info.maxAmount)} باشد.'
          : null,
      'transfer_reference': !RegExp(r'^[A-Za-z0-9\- ]{4,64}$').hasMatch(reference)
          ? 'شمارهٔ پیگیری ۴ تا ۶۴ نویسهٔ لاتین یا عدد است.'
          : null,
      'source_card_last4': last4.isNotEmpty && !RegExp(r'^\d{4}$').hasMatch(last4)
          ? 'چهار رقم آخر کارت را وارد کنید.'
          : null,
      'receipt_file_id': _receipt == null ? 'تصویر رسید را بارگذاری کنید.' : null,
    };
    if (errors.values.any((e) => e != null)) {
      setState(() => _errors = errors);
      if (errors['amount'] != null) {
        _amountFocus.requestFocus();
      } else if (errors['transfer_reference'] != null) {
        _referenceFocus.requestFocus();
      }
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _errors = const {};
    });
    final input = DepositInput(
      amount: amount!,
      transferReference: reference,
      receiptFileId: _receipt!.id,
      sourceCardLast4: last4.isEmpty ? null : last4,
    );
    try {
      final res = await ref
          .read(walletRepositoryProvider)
          .createDeposit(input, idempotencyKey: _action.keyFor(input.toJson()));
      _action.reset();
      ref.invalidate(walletBalanceProvider);
      if (!mounted) return;
      context.showSuccess(res.message);
      context.pop();
    } on ApiException catch (e) {
      if (e.code != 'idempotency_in_progress') _action.reset();
      if (!mounted) return;
      setState(() => _errors = {for (final k in e.fieldErrors.keys) k: e.fieldError(k)});
      if (e.fieldErrors.isEmpty) context.showError(e);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = ref.watch(depositInfoProvider);
    return KzScaffold(
      body: Column(
        children: [
          const KzHeader(title: 'درخواست واریز'),
          Expanded(
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                AsyncSliverBody<DepositInfo>(
                  value: info,
                  onRetry: () => ref.invalidate(depositInfoProvider),
                  data: (info) => [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                      sliver: SliverList.list(
                        children: [
                          if (info.destinationCards.isEmpty)
                            GlassCard(
                              child: Text(
                                'کارت مقصدی برای واریز تعریف نشده است. لطفاً با پشتیبانی تماس بگیرید.',
                                style: KzText.bodyRegular,
                              ),
                            )
                          else
                            for (final card in info.destinationCards) ...[
                              _DestinationCard(card: card),
                              const SizedBox(height: 10),
                            ],
                          const SizedBox(height: 8),
                          KzTextField(
                            controller: _amount,
                            focusNode: _amountFocus,
                            label: 'مبلغ (تومان)',
                            hint: '۵۰۰,۰۰۰',
                            errorText: _errors['amount'],
                            keyboardType: TextInputType.number,
                            inputFormatters: const [ThousandsFormatter()],
                            ltr: true,
                            onSubmitted: (_) => _referenceFocus.requestFocus(),
                          ),
                          const SizedBox(height: 10),
                          _QuickAmounts(
                            amounts: _quick.where((a) => a >= info.minAmount && a <= info.maxAmount).toList(),
                            controller: _amount,
                          ),
                          const SizedBox(height: 14),
                          KzTextField(
                            controller: _reference,
                            focusNode: _referenceFocus,
                            label: 'شمارهٔ پیگیری / مرجع',
                            errorText: _errors['transfer_reference'],
                            keyboardType: TextInputType.visiblePassword,
                            inputFormatters: [
                              const PersianDigitsFormatter(),
                              FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\- ۰-۹]')),
                            ],
                            maxLength: 64,
                            ltr: true,
                            onSubmitted: (_) => _last4Focus.requestFocus(),
                          ),
                          const SizedBox(height: 14),
                          KzTextField(
                            controller: _last4,
                            focusNode: _last4Focus,
                            label: '۴ رقم آخر کارت مبدأ (اختیاری)',
                            errorText: _errors['source_card_last4'],
                            keyboardType: TextInputType.number,
                            inputFormatters: const [DigitsOnlyFormatter()],
                            maxLength: 4,
                            ltr: true,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => FocusScope.of(context).unfocus(),
                          ),
                          const SizedBox(height: 14),
                          Text('رسید پرداخت', style: KzText.label),
                          const SizedBox(height: 8),
                          _ReceiptPicker(
                            fileName: _receiptName,
                            sizeBytes: _receipt?.sizeBytes,
                            uploading: _uploading,
                            error: _errors['receipt_file_id'],
                            onTap: _pickReceipt,
                          ),
                          const SizedBox(height: 14),
                          GlassCard(
                            tint: GlassTint.blue,
                            borderColor: const Color(0x554A86FF),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(FLucideIcons.shieldCheck, color: KzColors.link, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    info.instructions.isNotEmpty
                                        ? info.instructions
                                        : 'پس از بررسی رسید توسط پشتیبانی، مبلغ به موجودی قابل استفاده اضافه می‌شود.',
                                    style: KzText.small.copyWith(color: KzColors.text),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 22),
                          KzButton(
                            label: 'ثبت درخواست واریز',
                            loading: _submitting,
                            onPressed: info.destinationCards.isEmpty || _uploading ? null : () => _submit(info),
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

class _DestinationCard extends StatelessWidget {
  const _DestinationCard({required this.card});

  final DestinationCard card;

  @override
  Widget build(BuildContext context) {
    final digits = card.cardNumber.replaceAll(RegExp(r'\D'), '');
    final grouped = [for (var i = 0; i < digits.length; i += 4) digits.substring(i, (i + 4).clamp(0, digits.length))]
        .join(' ');
    return GlassCard(
      child: Row(
        children: [
          const Icon(FLucideIcons.landmark, color: KzColors.link, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('کارت مقصد', style: KzText.caption),
                Text(
                  Fa.digits(grouped),
                  textDirection: TextDirection.ltr,
                  style: KzText.bodyStrong.copyWith(letterSpacing: 1),
                ),
                Text(
                  [
                    if (card.holder.isNotEmpty) 'به نام ${card.holder}',
                    if ((card.bank ?? '').isNotEmpty) card.bank!,
                  ].join(' · '),
                  style: KzText.caption,
                ),
              ],
            ),
          ),
          GlassCircleButton(
            size: 36,
            semanticLabel: 'کپی شمارهٔ کارت',
            icon: const Icon(FLucideIcons.copy, size: 16),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: digits));
              if (context.mounted) context.showSuccess('شمارهٔ کارت کپی شد.');
            },
          ),
        ],
      ),
    );
  }
}

class _QuickAmounts extends StatelessWidget {
  const _QuickAmounts({required this.amounts, required this.controller});

  final List<int> amounts;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final current = ThousandsFormatter.parse(value.text);
        return Row(
          children: [
            for (final a in amounts)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: KzChoiceChip(
                    label: Fa.number(a),
                    selected: current == a,
                    onTap: () => controller.text = ThousandsFormatter.format(a),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ReceiptPicker extends StatelessWidget {
  const _ReceiptPicker({
    required this.fileName,
    required this.sizeBytes,
    required this.uploading,
    required this.error,
    required this.onTap,
  });

  final String? fileName;
  final int? sizeBytes;
  final bool uploading;
  final String? error;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          label: 'انتخاب تصویر رسید',
          child: GestureDetector(
            onTap: uploading ? null : onTap,
            child: CustomPaint(
              painter: DashedBorderPainter(color: error != null ? KzColors.redLight : const Color(0x55FFFFFF)),
              child: Container(
                height: 120,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0x0AFFFFFF),
                  borderRadius: BorderRadius.circular(KzRadius.card),
                ),
                child: uploading
                    ? const LoadingView(padding: EdgeInsets.zero)
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            fileName == null ? FLucideIcons.imagePlus : FLucideIcons.image,
                            color: KzColors.link,
                            size: 28,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            fileName ?? 'انتخاب تصویر رسید (JPG/PNG/WebP · حداکثر ۵ مگابایت)',
                            style: KzText.body,
                            textAlign: TextAlign.center,
                          ),
                          if (fileName != null)
                            Text(
                              '${Fa.number(((sizeBytes ?? 0) / 1024).round())} کیلوبایت · برای تغییر بزنید',
                              style: KzText.caption,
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

class DashedBorderPainter extends CustomPainter {
  const DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(KzRadius.card)));
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 6), paint);
        distance += 11;
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter oldDelegate) => oldDelegate.color != color;
}
