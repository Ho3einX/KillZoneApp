typedef JsonMap = Map<String, dynamic>;

JsonMap asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.map((key, v) => MapEntry(key.toString(), v));
  return const {};
}

JsonMap? asMapOrNull(Object? value) => value is Map ? asMap(value) : null;

List<Object?> asList(Object? value) => value is List ? value : const [];

List<T> mapList<T>(Object? value, T Function(JsonMap json) parse) =>
    asList(value).whereType<Map<Object?, Object?>>().map((e) => parse(asMap(e))).toList(growable: false);

int asInt(Object? value, [int fallback = 0]) => asIntOrNull(value) ?? fallback;

int? asIntOrNull(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

String asString(Object? value, [String fallback = '']) => asStringOrNull(value) ?? fallback;

String? asStringOrNull(Object? value) {
  if (value == null) return null;
  if (value is String) return value;
  return value.toString();
}

bool asBool(Object? value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) return value == 'true' || value == '1';
  return fallback;
}

DateTime? asDate(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toUtc();
}
