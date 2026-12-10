import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/idempotency.dart';
import '../../data/models/wallet.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/fields.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/kz_coin.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/states.dart';
import 'bank_card_screen.dart';
import 'wallet_screen.dart';
import '../../ui/icons.dart';

class WithdrawScreen extends ConsumerStatefulWidget {
  const WithdrawScreen({super.key});

  @override
  ConsumerState<WithdrawScreen> createState() => _WithdrawScreenState();
}

class _WithdrawScreenState extends ConsumerState<WithdrawScreen> {
  final _amount = TextEditingController();
  final _cardNumber = TextEditingController();
  final _cardHolder = TextEditingController();
  final _amountFocus = FocusNode();
  final _cardFocus = FocusNode();
  final _holderFocus = FocusNode();
  final _action = IdempotentAction();
  bool _otherCard = false;
  bool _busy = false;
  Map<String, String?> _errors = const {};

  static const _minExclusive = 20000;

  @override
  void dispose() {
    for (final c in [_amount, _cardNumber, _cardHolder]) {
      c.dispose();
    }
    for (final f in [_amountFocus, _cardFocus, _holderFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _submit(WalletBalance balance, BankCardState card) async {
    if (_busy) return;
    final amount = ThousandsFormatter.parse(_amount.text);
    final number = Fa.latinDigits(_cardNumber.text).replaceAll(RegExp(r'\D'), '');
    final holder = _cardHolder.text.trim();
    final useOther = _otherCard || card.card == null;
    final errors = <String, String?>{
      'amount': amount == null
          ? 'مبلغ را وارد کنید.'
          : amount <= _minExclusive
          ? 'مبلغ برداشت باید بیشتر از ${Fa.toman(_minExclusive)} باشد.'
          : amount > balance.available
          ? 'مبلغ از موجودی قابل برداشت بیشتر است.'
          : null,
      'card_number': useOther && number.length != 16 ? 'شمارهٔ کارت ۱۶ رقمی را وارد کنید.' : null,
      'card_holder': useOther && holder.length < 3 ? 'نام دارندهٔ کارت را وارد کنید.' : null,
    };
    if (errors.values.any((e) => e != null)) {
      setState(() => _errors = errors);
      (errors['amount'] != null ? _amountFocus : (errors['card_number'] != null ? _cardFocus : _holderFocus))
          .requestFocus();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _errors = const {};
    });
    final body = {'amount': amount, if (useOther) 'card_number': number, if (useOther) 'card_holder': holder};
    try {
      final res = await ref
          .read(walletRepositoryProvider)
          .createWithdrawal(
            amount: amount!,
            cardNumber: useOther ? number : null,
            cardHolder: useOther ? holder : null,
            idempotencyKey: _action.keyFor(body),
          );
      _action.reset();
      ref.invalidate(walletBalanceProvider);
      if (!mounted) return;
      context.showSuccess(res.message);
      context.pop();
    } on ApiException catch (e) {
      if (e.code != 'idempotency_in_progress') _action.reset();
      if (!mounted) return;
      final fieldErrors = {for (final k in e.fieldErrors.keys) k: e.fieldError(k)};
      if (e.code == 'amount_too_low' || e.code == 'balance_too_low' || e.code == 'insufficient_balance') {
        fieldErrors['amount'] = e.message;
      }
      setState(() => _errors = fieldErrors);
      if (fieldErrors.isEmpty) context.showError(e);
      if (e.code == 'no_card') await context.push('/bank-card');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final balance = ref.watch(walletBalanceProvider);
    final card = ref.watch(bankCardProvider);
    final both = switch ((balance, card)) {
      (AsyncData(value: final b), AsyncData(value: final c)) => AsyncValue<(WalletBalance, BankCardState)>.data((b, c)),
      (AsyncError(:final error, :final stackTrace), _) || (_, AsyncError(:final error, :final stackTrace)) =>
        AsyncValue<(WalletBalance, BankCardState)>.error(error, stackTrace),
      _ => const AsyncValue<(WalletBalance, BankCardState)>.loading(),
    };
    return KzScaffold(
      body: Column(
        children: [
          const KzHeader(title: 'درخواست برداشت'),
          Expanded(
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                AsyncSliverBody<(WalletBalance, BankCardState)>(
                  value: both,
                  onRetry: () {
                    ref.invalidate(walletBalanceProvider);
                    ref.invalidate(bankCardProvider);
                  },
                  data: (pair) {
                    final (b, c) = pair;
                    final useOther = _otherCard || c.card == null;
                    return [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                        sliver: SliverList.list(
                          children: [
                            GlassCard(
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('قابل برداشت', style: KzText.small),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: AlignmentDirectional.centerStart,
                                          child: KzTomanAmount(
                                            Fa.number(b.available),
                                            style: KzText.headline.copyWith(fontWeight: FontWeight.w800),
                                            coinSize: 26,
                                            animate: true,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  KzButton(
                                    label: 'همه',
                                    variant: KzButtonVariant.glass,
                                    size: KzButtonSize.small,
                                    expand: false,
                                    onPressed: b.available > 0
                                        ? () => _amount.text = ThousandsFormatter.format(b.available)
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            KzTextField(
                              controller: _amount,
                              focusNode: _amountFocus,
                              label: 'مبلغ برداشت (تومان)',
                              errorText: _errors['amount'],
                              keyboardType: TextInputType.number,
                              inputFormatters: const [ThousandsFormatter()],
                              ltr: true,
                              textInputAction: useOther ? TextInputAction.next : TextInputAction.done,
                              onSubmitted: (_) => useOther ? _cardFocus.requestFocus() : _submit(b, c),
                            ),
                            const SizedBox(height: 16),
                            Text('حساب مقصد', style: KzText.label),
                            const SizedBox(height: 8),
                            if (c.card != null)
                              _DestinationOption(
                                title: c.card!.holder,
                                subtitle: Fa.digits(c.card!.masked),
                                badge: 'کارت ثبت‌شده',
                                selected: !_otherCard,
                                onTap: () => setState(() => _otherCard = false),
                              ),
                            if (c.card != null) const SizedBox(height: 8),
                            _DestinationOption(
                              title: 'کارت دیگر',
                              subtitle: 'واریز به کارت دیگری به نام خودتان',
                              selected: useOther,
                              onTap: () => setState(() => _otherCard = true),
                            ),
                            if (useOther) ...[
                              const SizedBox(height: 12),
                              KzTextField(
                                controller: _cardNumber,
                                focusNode: _cardFocus,
                                label: 'شمارهٔ کارت مقصد',
                                hint: '6037 9900 0000 0000',
                                errorText: _errors['card_number'],
                                keyboardType: TextInputType.number,
                                inputFormatters: const [CardNumberFormatter()],
                                ltr: true,
                                onSubmitted: (_) => _holderFocus.requestFocus(),
                              ),
                              const SizedBox(height: 12),
                              KzTextField(
                                controller: _cardHolder,
                                focusNode: _holderFocus,
                                label: 'نام دارندهٔ کارت',
                                errorText: _errors['card_holder'],
                                maxLength: 100,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _submit(b, c),
                              ),
                            ],
                            if (c.card == null) ...[
                              const SizedBox(height: 10),
                              Center(
                                child: KzTextLink(
                                  label: 'ثبت کارت بانکی برای برداشت‌های بعدی',
                                  onPressed: () => context.push('/bank-card'),
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            Text(
                              'حداقل برداشت بیش از ${Fa.toman(_minExclusive)} · برای برداشت، موجودی باید دست‌کم ${Fa.toman(5000)} باشد. مبلغ تا تأیید پشتیبانی رزرو می‌شود.',
                              style: KzText.caption,
                            ),
                            const SizedBox(height: 22),
                            KzButton(label: 'ثبت درخواست برداشت', loading: _busy, onPressed: () => _submit(b, c)),
                          ],
                        ),
                      ),
                    ];
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DestinationOption extends StatelessWidget {
  const _DestinationOption({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String subtitle;
  final String? badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      tint: selected ? GlassTint.blue : GlassTint.none,
      borderColor: selected ? const Color(0x804A86FF) : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(title, style: KzText.bodyStrong)),
                    if (badge != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0x1FFFFFFF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(badge!, style: KzText.caption.copyWith(color: KzColors.text)),
                      ),
                    ],
                  ],
                ),
                Text(subtitle, textDirection: TextDirection.rtl, style: KzText.caption),
              ],
            ),
          ),
          Icon(
            selected ? KzIcons.circleCheck : KzIcons.circle,
            color: selected ? KzColors.blueSky : KzColors.textMuted,
            size: 22,
          ),
        ],
      ),
    );
  }
}
