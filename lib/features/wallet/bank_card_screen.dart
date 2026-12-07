import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/user.dart';
import '../../data/models/wallet.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/fields.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/states.dart';
import '../../ui/icons.dart';

final bankCardProvider = FutureProvider.autoDispose<BankCardState>((ref) => ref.watch(walletRepositoryProvider).card());

bool luhnValid(String digits) {
  if (!RegExp(r'^\d{16}$').hasMatch(digits)) return false;
  var sum = 0;
  for (var i = 0; i < digits.length; i++) {
    var d = int.parse(digits[digits.length - 1 - i]);
    if (i.isOdd) {
      d *= 2;
      if (d > 9) d -= 9;
    }
    sum += d;
  }
  return sum % 10 == 0;
}

class BankCardScreen extends ConsumerStatefulWidget {
  const BankCardScreen({super.key});

  @override
  ConsumerState<BankCardScreen> createState() => _BankCardScreenState();
}

class _BankCardScreenState extends ConsumerState<BankCardScreen> {
  final _number = TextEditingController();
  final _holder = TextEditingController();
  final _numberFocus = FocusNode();
  final _holderFocus = FocusNode();
  bool _confirmed = false;
  bool _busy = false;
  Map<String, String?> _errors = const {};

  @override
  void dispose() {
    _number.dispose();
    _holder.dispose();
    _numberFocus.dispose();
    _holderFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final digits = Fa.latinDigits(_number.text).replaceAll(RegExp(r'\D'), '');
    final holder = _holder.text.trim();
    final errors = <String, String?>{
      'card_number': luhnValid(digits) ? null : 'شمارهٔ کارت ۱۶ رقمی معتبر نیست.',
      'card_holder': holder.length < 3 ? 'نام دارندهٔ کارت را وارد کنید.' : null,
      'confirm': _confirmed ? null : 'صحت اطلاعات کارت را تأیید کنید.',
    };
    if (errors.values.any((e) => e != null)) {
      setState(() => _errors = errors);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _errors = const {};
    });
    try {
      final res = await ref.read(walletRepositoryProvider).saveCard(number: digits, holder: holder);
      ref.invalidate(bankCardProvider);
      if (!mounted) return;
      _number.clear();
      _holder.clear();
      setState(() => _confirmed = false);
      context.showSuccess(res.message);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = {for (final k in e.fieldErrors.keys) k: e.fieldError(k)});
      if (e.fieldErrors.isEmpty) context.showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = ref.watch(bankCardProvider);
    return KzScaffold(
      body: Column(
        children: [
          const KzHeader(title: 'کارت بانکی'),
          Expanded(
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                AsyncSliverBody<BankCardState>(
                  value: card,
                  onRetry: () => ref.invalidate(bankCardProvider),
                  data: (state) => [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                      sliver: SliverList.list(
                        children: [
                          if (state.card != null) _CardView(card: state.card!, label: 'کارت ثبت‌شده'),
                          if (state.pendingChange != null) ...[
                            const SizedBox(height: 10),
                            _CardView(
                              card: state.pendingChange!,
                              label: 'درخواست تغییر در انتظار بررسی',
                              pending: true,
                            ),
                          ],
                          const SizedBox(height: 18),
                          Text(state.card == null ? 'ثبت کارت' : 'درخواست تغییر کارت', style: KzText.section),
                          const SizedBox(height: 4),
                          Text(
                            state.card == null
                                ? 'کارت به نام خودتان را برای برداشت جوایز ثبت کنید. شمارهٔ کارت رمزنگاری‌شده ذخیره می‌شود.'
                                : (state.reviewRequired
                                      ? 'تغییر کارت پس از بررسی پشتیبانی اعمال می‌شود.'
                                      : 'کارت جدید جایگزین کارت فعلی می‌شود.'),
                            style: KzText.small,
                          ),
                          const SizedBox(height: 14),
                          KzTextField(
                            controller: _number,
                            focusNode: _numberFocus,
                            label: 'شمارهٔ کارت',
                            hint: '6037 9900 0000 0000',
                            errorText: _errors['card_number'],
                            keyboardType: TextInputType.number,
                            inputFormatters: const [CardNumberFormatter()],
                            ltr: true,
                            onSubmitted: (_) => _holderFocus.requestFocus(),
                          ),
                          const SizedBox(height: 12),
                          KzTextField(
                            controller: _holder,
                            focusNode: _holderFocus,
                            label: 'نام دارندهٔ کارت',
                            errorText: _errors['card_holder'],
                            maxLength: 100,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => FocusScope.of(context).unfocus(),
                          ),
                          const SizedBox(height: 12),
                          FCheckbox(
                            value: _confirmed,
                            onChange: (v) => setState(() => _confirmed = v),
                            label: Text(
                              'تأیید می‌کنم کارت به نام خودم است و اطلاعات آن درست است.',
                              style: KzText.small.copyWith(color: KzColors.text),
                            ),
                            error: _errors['confirm'] == null
                                ? null
                                : Text(_errors['confirm']!, style: KzText.small.copyWith(color: KzColors.redLight)),
                          ),
                          const SizedBox(height: 20),
                          KzButton(
                            label: state.card == null ? 'ثبت کارت' : 'ارسال درخواست تغییر',
                            loading: _busy,
                            onPressed: _submit,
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

class _CardView extends StatelessWidget {
  const _CardView({required this.card, required this.label, this.pending = false});

  final MaskedCard card;
  final String label;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      tint: pending ? GlassTint.gold : GlassTint.blue,
      child: Row(
        children: [
          const Icon(KzIcons.creditCard, color: KzColors.link),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(card.holder, style: KzText.bodyStrong),
                Text(Fa.digits(card.masked), textDirection: TextDirection.ltr, style: KzText.small),
              ],
            ),
          ),
          StatusPill(label: label, color: pending ? KzColors.amber : KzColors.mint),
        ],
      ),
    );
  }
}
