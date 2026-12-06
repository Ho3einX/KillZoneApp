import 'json.dart';

class Paginated<T> {
  const Paginated({
    required this.items,
    required this.page,
    required this.perPage,
    required this.total,
    required this.totalPages,
  });

  factory Paginated.fromJson(Object? raw, T Function(JsonMap json) parse) {
    final json = asMap(raw);
    final pagination = asMap(json['pagination']);
    final items = mapList(json['items'], parse);
    return Paginated(
      items: items,
      page: asInt(pagination['page'], 1),
      perPage: asInt(pagination['per_page'], items.length),
      total: asInt(pagination['total'], items.length),
      totalPages: asInt(pagination['total_pages'], 1),
    );
  }

  final List<T> items;
  final int page;
  final int perPage;
  final int total;
  final int totalPages;

  bool get hasMore => page < totalPages;
}
