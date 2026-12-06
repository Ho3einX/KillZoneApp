import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../../core/network/paginated.dart';
import '../models/wallet.dart';

class DepositInput {
  const DepositInput({
    required this.amount,
    required this.transferReference,
    required this.receiptFileId,
    this.sourceCardLast4,
    this.note,
  });

  final int amount;
  final String transferReference;
  final String receiptFileId;
  final String? sourceCardLast4;
  final String? note;

  Map<String, Object?> toJson() => {
    'amount': amount,
    'transfer_reference': transferReference,
    'receipt_file_id': receiptFileId,
    'source_card_last4': ?sourceCardLast4,
    'note': ?note,
  };
}

class WalletRepository {
  WalletRepository(this._api);

  final ApiClient _api;

  Future<WalletBalance> balance() async =>
      (await _api.get('/wallet', parse: (d) => WalletBalance.fromJson(asMap(d)))).data;

  Future<Paginated<LedgerEntry>> transactions({required int page, LedgerType? type}) =>
      _api.page('/wallet/transactions', item: LedgerEntry.fromJson, page: page, query: {'type': type?.apiValue});

  Future<BankCardState> card() async =>
      (await _api.get('/wallet/card', parse: (d) => BankCardState.fromJson(asMap(d)))).data;

  Future<ApiResponse<BankCardState>> saveCard({required String number, required String holder}) => _api.post(
    '/wallet/card',
    body: {'card_number': number, 'card_holder': holder, 'confirm': true},
    parse: (d) => BankCardState.fromJson(asMap(d)),
  );

  Future<DepositInfo> depositInfo() async =>
      (await _api.get('/deposits/info', parse: (d) => DepositInfo.fromJson(asMap(d)))).data;

  Future<Paginated<DepositRequest>> deposits({required int page}) =>
      _api.page('/deposits', item: DepositRequest.fromJson, page: page);

  Future<ApiResponse<DepositRequest>> createDeposit(DepositInput input, {required String idempotencyKey}) => _api.post(
    '/deposits',
    body: input.toJson(),
    idempotencyKey: idempotencyKey,
    parse: (d) => DepositRequest.fromJson(asMap(d)),
  );

  Future<Paginated<WithdrawalRequest>> withdrawals({required int page}) =>
      _api.page('/withdrawals', item: WithdrawalRequest.fromJson, page: page);

  Future<ApiResponse<WithdrawalRequest>> createWithdrawal({
    required int amount,
    String? cardNumber,
    String? cardHolder,
    required String idempotencyKey,
  }) => _api.post(
    '/withdrawals',
    body: {'amount': amount, 'card_number': ?cardNumber, 'card_holder': ?cardHolder},
    idempotencyKey: idempotencyKey,
    parse: (d) => WithdrawalRequest.fromJson(asMap(d)),
  );

  Future<ApiResponse<WithdrawalRequest>> cancelWithdrawal(String id, {required String idempotencyKey}) => _api.post(
    '/withdrawals/$id/cancel',
    idempotencyKey: idempotencyKey,
    parse: (d) => WithdrawalRequest.fromJson(asMap(d)),
  );
}
