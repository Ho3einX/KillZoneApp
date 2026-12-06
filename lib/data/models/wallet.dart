import '../../core/network/json.dart';
import 'user.dart';

class WalletBalance {
  const WalletBalance({required this.available, required this.reserved, required this.total, this.updatedAt});

  factory WalletBalance.fromJson(JsonMap json) => WalletBalance(
    available: asInt(json['available']),
    reserved: asInt(json['reserved']),
    total: asInt(json['total']),
    updatedAt: asDate(json['updated_at']),
  );

  final int available;
  final int reserved;
  final int total;
  final DateTime? updatedAt;
}

enum LedgerType {
  deposit('واریز'),
  withdrawalReservation('رزرو برداشت'),
  withdrawalRelease('آزادسازی برداشت'),
  withdrawalPayout('برداشت'),
  roomEntryFee('ورودی'),
  refund('بازگشت'),
  prize('جایزه'),
  killReward('جایزهٔ کیل'),
  adminAdjustment('اصلاح'),
  reversal('برگشت');

  const LedgerType(this.label);

  final String label;

  String get apiValue => switch (this) {
    LedgerType.withdrawalReservation => 'withdrawal_reservation',
    LedgerType.withdrawalRelease => 'withdrawal_release',
    LedgerType.withdrawalPayout => 'withdrawal_payout',
    LedgerType.roomEntryFee => 'room_entry_fee',
    LedgerType.killReward => 'kill_reward',
    LedgerType.adminAdjustment => 'admin_adjustment',
    _ => name,
  };
}

class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.type,
    required this.typeLabel,
    required this.bucket,
    required this.amount,
    required this.direction,
    required this.balanceAfter,
    required this.status,
    required this.description,
    this.createdAt,
  });

  factory LedgerEntry.fromJson(JsonMap json) => LedgerEntry(
    id: asInt(json['id']),
    type: asString(json['type']),
    typeLabel: asString(json['type_label']),
    bucket: asString(json['bucket']),
    amount: asInt(json['amount']),
    direction: asString(json['direction']),
    balanceAfter: asInt(json['balance_after']),
    status: asString(json['status']),
    description: asString(json['description']),
    createdAt: asDate(json['created_at']),
  );

  final int id;
  final String type;
  final String typeLabel;
  final String bucket;
  final int amount;
  final String direction;
  final int balanceAfter;
  final String status;
  final String description;
  final DateTime? createdAt;

  bool get isCredit => direction == 'credit';
}

class BankCardState {
  const BankCardState({required this.card, required this.pendingChange, required this.reviewRequired, this.status});

  factory BankCardState.fromJson(JsonMap json) => BankCardState(
    card: asMapOrNull(json['card']) == null ? null : MaskedCard.fromJson(asMap(json['card'])),
    pendingChange: asMapOrNull(json['pending_change']) == null
        ? null
        : MaskedCard.fromJson(asMap(json['pending_change'])),
    reviewRequired: asBool(json['review_required_for_changes'], true),
    status: asStringOrNull(json['status']),
  );

  final MaskedCard? card;
  final MaskedCard? pendingChange;
  final bool reviewRequired;
  final String? status;
}

class DestinationCard {
  const DestinationCard({required this.cardNumber, required this.holder, this.bank});

  factory DestinationCard.fromJson(JsonMap json) => DestinationCard(
    cardNumber: asString(json['card_number'] ?? json['number'] ?? json['masked']),
    holder: asString(json['holder'] ?? json['card_holder'] ?? json['holder_name']),
    bank: asStringOrNull(json['bank'] ?? json['bank_name']),
  );

  final String cardNumber;
  final String holder;
  final String? bank;
}

class DepositInfo {
  const DepositInfo({
    required this.method,
    required this.destinationCards,
    required this.minAmount,
    required this.maxAmount,
    required this.instructions,
  });

  factory DepositInfo.fromJson(JsonMap json) => DepositInfo(
    method: asString(json['method']),
    destinationCards: mapList(json['destination_cards'], DestinationCard.fromJson),
    minAmount: asInt(json['min_amount']),
    maxAmount: asInt(json['max_amount']),
    instructions: asString(json['instructions']),
  );

  final String method;
  final List<DestinationCard> destinationCards;
  final int minAmount;
  final int maxAmount;
  final String instructions;
}

class DepositRequest {
  const DepositRequest({
    required this.id,
    required this.amount,
    required this.transferReference,
    required this.status,
    required this.statusLabel,
    this.decisionReason,
    this.createdAt,
  });

  factory DepositRequest.fromJson(JsonMap json) => DepositRequest(
    id: asString(json['id']),
    amount: asInt(json['amount']),
    transferReference: asString(json['transfer_reference']),
    status: asString(json['status']),
    statusLabel: asString(json['status_label']),
    decisionReason: asStringOrNull(json['decision_reason']),
    createdAt: asDate(json['created_at']),
  );

  final String id;
  final int amount;
  final String transferReference;
  final String status;
  final String statusLabel;
  final String? decisionReason;
  final DateTime? createdAt;
}

class WithdrawalRequest {
  const WithdrawalRequest({
    required this.id,
    required this.amount,
    required this.status,
    required this.statusLabel,
    required this.destinationMasked,
    this.reason,
    this.createdAt,
  });

  factory WithdrawalRequest.fromJson(JsonMap json) => WithdrawalRequest(
    id: asString(json['id']),
    amount: asInt(json['amount']),
    status: asString(json['status']),
    statusLabel: asString(json['status_label']),
    destinationMasked: asString(asMap(json['destination'])['masked']),
    reason: asStringOrNull(json['reason']),
    createdAt: asDate(json['created_at']),
  );

  final String id;
  final int amount;
  final String status;
  final String statusLabel;
  final String destinationMasked;
  final String? reason;
  final DateTime? createdAt;

  bool get isPending => status == 'pending';
}
