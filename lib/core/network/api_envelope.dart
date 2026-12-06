import 'api_exception.dart';
import 'error_messages.dart';
import 'json.dart';

class ApiEnvelope {
  const ApiEnvelope({
    required this.success,
    required this.message,
    required this.data,
    required this.errors,
    required this.code,
    required this.requestId,
  });

  factory ApiEnvelope.fromJson(Object? raw) {
    final json = asMapOrNull(raw);
    if (json == null || json['success'] is! bool) throw ApiException.parse();
    return ApiEnvelope(
      success: json['success'] as bool,
      message: asString(json['message']),
      data: json['data'],
      errors: _parseErrors(json['errors']),
      code: asStringOrNull(json['code']),
      requestId: asStringOrNull(json['request_id']),
    );
  }

  final bool success;
  final String message;
  final Object? data;
  final Map<String, List<String>> errors;
  final String? code;
  final String? requestId;

  ApiException toException({int? statusCode, Duration? retryAfter}) {
    final kind = switch ((statusCode, code)) {
      (401, _) => ApiErrorKind.unauthorized,
      (_, 'validation_failed') => ApiErrorKind.validation,
      (422, _) when errors.isNotEmpty => ApiErrorKind.validation,
      (429, _) => ApiErrorKind.rateLimited,
      (503, 'maintenance') => ApiErrorKind.maintenance,
      (final int s, _) when s >= 500 => ApiErrorKind.server,
      _ => ApiErrorKind.http,
    };
    return ApiException(
      kind: kind,
      message: message.isNotEmpty ? message : ErrorMessages.forStatus(statusCode),
      statusCode: statusCode,
      code: code,
      fieldErrors: errors,
      requestId: requestId,
      retryAfter: retryAfter,
    );
  }

  static Map<String, List<String>> _parseErrors(Object? raw) {
    final map = asMapOrNull(raw);
    if (map == null) return const {};
    final out = <String, List<String>>{};
    map.forEach((key, value) {
      if (value is List) {
        out[key] = value.map((e) => e.toString()).toList(growable: false);
      } else if (value != null) {
        out[key] = [value.toString()];
      }
    });
    return out;
  }
}
