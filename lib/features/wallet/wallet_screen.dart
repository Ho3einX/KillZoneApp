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
import '../../ui/widgets/chips.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/kz_coin.dart';
import '../../ui/widgets/paged_list.dart';
import '../../ui/widgets/states.dart';
import '../home/brand_bar.dart';
import '../../ui/icons.dart';

final walletBalanceProvider = FutureProvider.autoDispose<WalletBalance>(
  (ref) => ref.watch(walletRepositoryProvider).balance(),
);

sealed class WalletRequest {
  const WalletRequest(this.createdAt);

  final DateTime? createdAt;
}

class DepositItem extends WalletRequest {
  DepositItem(this.deposit) : super(deposit.createdAt);

  final DepositRequest deposit;
}

class WithdrawalItem extends WalletRequest {
  WithdrawalItem(this.withdrawal) : super(withdrawal.createdAt);

  final WithdrawalRequest withdrawal;
}

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  /// The animated coin on the balance card, for tests.
  static const balanceCoinKey = ValueKey('wallet-balance-coin');

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  int _tab = 0;
  LedgerType? _type;
  late PagedController<LedgerEntry> _ledger;
  late final PagedController<DepositRequest> _deposits;
  late final PagedController<WithdrawalRequest> _withdrawals;
  final _cancelAction = IdempotentAction();
  String? _cancelling;

  @override
  void initState() {
    super.initState();
    final repo = ref.read(walletRepositoryProvider);
    _ledger = _ledgerController();
    _deposits = PagedController((page, _) => repo.deposits(page: page));
    _withdrawals = PagedController((page, _) => repo.withdrawals(page: page));
  }

  PagedController<LedgerEntry> _ledgerController() {
    final repo = ref.read(walletRepositoryProvider);
    final type = _type;
    return PagedController<LedgerEntry>((page, _) => repo.transactions(page: page, type: type))..refresh();
  }

  @override
  void dispose() {
    _ledger.dispose();
    _deposits.dispose();
    _withdrawals.dispose();
    super.dispose();
  }

  void _setType(LedgerType? type) {
    if (type == _type) return;
    final old = _ledger;
    setState(() {
      _type = type;
      _ledger = _ledgerController();
    });
    old.dispose();
  }

  void _setTab(int tab) {
    setState(() => _tab = tab);
    if (tab == 1) {
      if (!_deposits.initialized) _deposits.refresh();
      if (!_withdrawals.initialized) _withdrawals.refresh();
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(walletBalanceProvider);
    if (_tab == 0) {
      await _ledger.refresh();
    } else {
      await Future.wait([_deposits.refresh(), _withdrawals.refresh()]);
    }
  }

  Future<void> _cancelWithdrawal(WithdrawalRequest w) async {
    final ok = await confirmAction(
      context,
      title: 'لغو درخواست برداشت',
      message: 'مبلغ ${Fa.toman(w.amount)} از حالت رزرو خارج و به موجودی قابل استفاده برمی‌گردد.',
      confirmLabel: 'لغو درخواست',
      destructive: true,
    );
    if (!ok || _cancelling != null || !mounted) return;
    setState(() => _cancelling = w.id);
    try {
      final res = await ref
          .read(walletRepositoryProvider)
          .cancelWithdrawal(w.id, idempotencyKey: _cancelAction.keyFor({'id': w.id}));
      _cancelAction.reset();
      _withdrawals.replaceWhere((x) => x.id == w.id, res.data);
      ref.invalidate(walletBalanceProvider);
      if (mounted) context.showSuccess(res.message);
    } on ApiException catch (e) {
      if (e.code != 'idempotency_in_progress') _cancelAction.reset();
      if (mounted) context.showError(e);
    } finally {
      if (mounted) setState(() => _cancelling = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final balance = ref.watch(walletBalanceProvider);
    return SafeArea(
      bottom: false,
      child: KzRefresh(
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(child: BrandBar()),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Text('کیف پول', style: KzText.title.copyWith(fontSize: 24)),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: switch (balance) {
                  AsyncData(:final value) => _BalanceCard(balance: value),
                  AsyncError(:final error) => GlassCard(
                    child: ErrorView(error: error, onRetry: () => ref.invalidate(walletBalanceProvider)),
                  ),
                  _ => const GlassCard(
                    radius: KzRadius.hero,
                    child: LoadingView(padding: EdgeInsets.all(40)),
                  ),
                },
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: KzButton(
                        label: 'واریز',
                        icon: KzIcons.arrowDownToLine,
                        onPressed: () => context.push('/deposit'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: KzButton(
                        label: 'برداشت',
                        icon: KzIcons.arrowUpFromLine,
                        variant: KzButtonVariant.glass,
                        onPressed: () => context.push('/withdraw'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: SegmentedTabs(
                  labels: const ['تراکنش‌ها', 'درخواست‌های واریز و برداشت'],
                  selected: _tab,
                  onChanged: _setTab,
                ),
              ),
            ),
            if (_tab == 0) ...[
              SliverToBoxAdapter(
                child: ChipBar<LedgerType?>(
                  options: [
                    (null, 'همه'),
                    (LedgerType.deposit, LedgerType.deposit.label),
                    (LedgerType.withdrawalPayout, LedgerType.withdrawalPayout.label),
                    (LedgerType.roomEntryFee, LedgerType.roomEntryFee.label),
                    (LedgerType.prize, LedgerType.prize.label),
                    (LedgerType.killReward, LedgerType.killReward.label),
                    (LedgerType.refund, LedgerType.refund.label),
                  ],
                  selected: _type,
                  onChanged: _setType,
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 12)),
              PagedSliverList<LedgerEntry>(
                key: ObjectKey(_ledger),
                controller: _ledger,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
                empty: const EmptyView(icon: KzIcons.receipt, title: 'تراکنشی ثبت نشده است'),
                itemBuilder: (context, e, _) => _LedgerTile(entry: e),
              ),
            ] else ...[
              _RequestsSliver(
                deposits: _deposits,
                withdrawals: _withdrawals,
                cancelling: _cancelling,
                onCancel: _cancelWithdrawal,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.balance});

  final WalletBalance balance;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: KzRadius.hero,
      tint: GlassTint.blue,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('موجودی قابل استفاده', style: KzText.body.copyWith(color: KzColors.textMuted)),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: KzTomanAmount(
                        Fa.number(balance.available),
                        key: const ValueKey('wallet-balance-amount'),
                        coinKey: WalletScreen.balanceCoinKey,
                        style: KzText.display,
                        coinSize: 44,
                        animate: true,
                        gap: 6,
                        unitStyle: KzText.body.copyWith(color: KzColors.gold, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _BalanceStat(label: 'رزرو شده', amount: balance.reserved, color: KzColors.amber),
              ),
              Expanded(
                child: _BalanceStat(label: 'کل موجودی', amount: balance.total),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BalanceStat extends StatelessWidget {
  const _BalanceStat({required this.label, required this.amount, this.color = KzColors.text});

  final String label;
  final int amount;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: KzText.caption),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: KzTomanAmount(
          Fa.number(amount),
          style: KzText.small.copyWith(color: color, fontWeight: FontWeight.w700),
          coinSize: 15,
        ),
      ),
    ],
  );
}

class _LedgerTile extends StatelessWidget {
  const _LedgerTile({required this.entry});

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context) {
    final credit = entry.isCredit;
    final color = credit ? KzColors.mint : KzColors.redLight;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.15)),
            child: Icon(credit ? KzIcons.arrowDownToLine : KzIcons.arrowUpFromLine, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.typeLabel, style: KzText.bodyStrong),
                Text(
                  '${entry.description} · ${Fa.dateTime(entry.createdAt)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KzText.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // A still coin per row: a long ledger never runs dozens of
              // animated images at once.
              KzTomanAmount(
                '${credit ? '+' : '−'}${Fa.number(entry.amount.abs())}',
                style: KzText.small.copyWith(color: color, fontWeight: FontWeight.w800),
                coinSize: 16,
              ),
              if (entry.bucket == 'reserved') const StatusPill(label: 'رزرو', color: KzColors.amber),
            ],
          ),
        ],
      ),
    );
  }
}

Color requestStatusColor(String status) => switch (status) {
  'approved' || 'completed' || 'paid' => KzColors.mint,
  'pending' || 'processing' => KzColors.amber,
  'rejected' || 'failed' => KzColors.redLight,
  _ => KzColors.textMuted,
};

class _RequestsSliver extends StatelessWidget {
  const _RequestsSliver({
    required this.deposits,
    required this.withdrawals,
    required this.cancelling,
    required this.onCancel,
  });

  final PagedController<DepositRequest> deposits;
  final PagedController<WithdrawalRequest> withdrawals;
  final String? cancelling;
  final ValueChanged<WithdrawalRequest> onCancel;

  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(
      slivers: [
        const SliverToBoxAdapter(child: _GroupTitle('درخواست‌های برداشت')),
        PagedSliverList<WithdrawalRequest>(
          controller: withdrawals,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          fillRemaining: false,
          empty: const _InlineEmpty('درخواست برداشتی ندارید.'),
          itemBuilder: (context, w, _) => GlassCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      KzTomanAmount(Fa.number(w.amount), style: KzText.bodyStrong, coinSize: 18),
                      Text(
                        '${w.destinationMasked} · ${Fa.dateTime(w.createdAt)}',
                        textDirection: TextDirection.rtl,
                        style: KzText.caption,
                      ),
                      if ((w.reason ?? '').isNotEmpty)
                        Text(w.reason!, style: KzText.caption.copyWith(color: KzColors.redLight)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    StatusPill(label: w.statusLabel, color: requestStatusColor(w.status)),
                    if (w.isPending) ...[
                      const SizedBox(height: 6),
                      KzButton(
                        label: 'لغو',
                        variant: KzButtonVariant.danger,
                        size: KzButtonSize.small,
                        expand: false,
                        loading: cancelling == w.id,
                        onPressed: cancelling == null ? () => onCancel(w) : null,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        const SliverToBoxAdapter(child: _GroupTitle('درخواست‌های واریز')),
        PagedSliverList<DepositRequest>(
          controller: deposits,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
          fillRemaining: false,
          empty: const _InlineEmpty('درخواست واریزی ثبت نکرده‌اید.'),
          itemBuilder: (context, d, _) => GlassCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      KzTomanAmount(Fa.number(d.amount), style: KzText.bodyStrong, coinSize: 18),
                      Text(
                        'شناسه ${Fa.digits(d.transferReference)} · ${Fa.dateTime(d.createdAt)}',
                        style: KzText.caption,
                      ),
                      if ((d.decisionReason ?? '').isNotEmpty)
                        Text(d.decisionReason!, style: KzText.caption.copyWith(color: KzColors.redLight)),
                    ],
                  ),
                ),
                StatusPill(label: d.statusLabel, color: requestStatusColor(d.status)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
    child: Text(text, style: KzText.section),
  );
}

class _InlineEmpty extends StatelessWidget {
  const _InlineEmpty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Text(text, style: KzText.small, textAlign: TextAlign.center),
  );
}
