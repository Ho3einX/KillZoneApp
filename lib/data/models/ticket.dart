import '../../core/network/json.dart';

class TicketCategory {
  const TicketCategory({required this.id, required this.code, required this.name});

  factory TicketCategory.fromJson(JsonMap json) =>
      TicketCategory(id: asInt(json['id']), code: asString(json['code']), name: asString(json['name']));

  final int id;
  final String code;
  final String name;
}

class TicketMessage {
  const TicketMessage({
    required this.id,
    required this.author,
    required this.body,
    required this.attachments,
    this.createdAt,
  });

  factory TicketMessage.fromJson(JsonMap json) => TicketMessage(
    id: asInt(json['id']),
    author: asString(json['author']),
    body: asString(json['body']),
    attachments: asList(json['attachments'])
        .map((e) => e is Map ? asString(asMap(e)['id']) : e.toString())
        .where((e) => e.isNotEmpty)
        .toList(growable: false),
    createdAt: asDate(json['created_at']),
  );

  final int id;
  final String author;
  final String body;
  final List<String> attachments;
  final DateTime? createdAt;

  bool get isMine => author == 'user';
}

class Ticket {
  const Ticket({
    required this.id,
    required this.title,
    required this.category,
    required this.status,
    required this.statusLabel,
    required this.messages,
    this.createdAt,
    this.updatedAt,
    this.closedAt,
  });

  factory Ticket.fromJson(JsonMap json) => Ticket(
    id: asString(json['id']),
    title: asString(json['title']),
    category: TicketCategory.fromJson(asMap(json['category'])),
    status: asString(json['status']),
    statusLabel: asString(json['status_label']),
    messages: mapList(json['messages'], TicketMessage.fromJson),
    createdAt: asDate(json['created_at']),
    updatedAt: asDate(json['updated_at']),
    closedAt: asDate(json['closed_at']),
  );

  final String id;
  final String title;
  final TicketCategory category;
  final String status;
  final String statusLabel;
  final List<TicketMessage> messages;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? closedAt;

  bool get isUnresolved => status == 'pending' || status == 'open';
  bool get canCancel => status == 'pending';
}
