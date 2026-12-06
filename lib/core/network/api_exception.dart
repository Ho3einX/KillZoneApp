import 'error_messages.dart';

enum ApiErrorKind {
  network,
  timeout,
  cancelled,
  unauthorized,
  validation,
  rateLimited,
  maintenance,
  server,
  http,
  parse,
}

class ApiException implements Exception {
  const ApiException({
    required this.kind,
    required this.message,
    this.statusCode,
    this.code,
    this.fieldErrors = const {},
    this.requestId,
    this.retryAfter,
  });

  factory ApiException.network() => const ApiException(kind: ApiErrorKind.network, message: ErrorMessages.network);

  factory ApiException.timeout() => const ApiException(kind: ApiErrorKind.timeout, message: ErrorMessages.timeout);

  factory ApiException.cancelled() =>
      const ApiException(kind: ApiErrorKind.cancelled, message: ErrorMessages.cancelled);

  factory ApiException.parse() => const ApiException(kind: ApiErrorKind.parse, message: ErrorMessages.parse);

  final ApiErrorKind kind;
  final String message;
  final int? statusCode;
  final String? code;
  final Map<String, List<String>> fieldErrors;
  final String? requestId;
  final Duration? retryAfter;

  bool get isConnectivity => kind == ApiErrorKind.network || kind == ApiErrorKind.timeout;

  String? fieldError(String field) {
    final list = fieldErrors[field];
    return list == null || list.isEmpty ? null : list.first;
  }

  @override
  String toString() => 'ApiException($kind, $statusCode, $code, $message)';
}
