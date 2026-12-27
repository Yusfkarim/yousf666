import 'dart:convert';

/// Error raised by the app's HTTP layer, always carrying a human readable text.
class ArcodeHttpException implements Exception {
  ArcodeHttpException(this.message, {this.status});

  final String message;
  final int? status;

  @override
  String toString() => message;
}

/// Joins a base URL and a path without doubling or dropping the slash.
String joinUrl(String base, String path) {
  String left = base.trim();
  while (left.endsWith('/')) {
    left = left.substring(0, left.length - 1);
  }
  String right = path.trim();
  while (right.startsWith('/')) {
    right = right.substring(1);
  }
  if (left.isEmpty) return right;
  if (right.isEmpty) return left;
  return '$left/$right';
}

/// Accepts `host:port`, `192.168.1.5:8080` or a full URL and returns a URL.
String normalizeBaseUrl(String input) {
  String value = input.trim();
  if (value.isEmpty) return '';
  if (!value.contains('://')) {
    value = 'http://$value';
  }
  while (value.endsWith('/')) {
    value = value.substring(0, value.length - 1);
  }
  return value;
}

Uri buildUri(String base, String path, [Map<String, String>? query]) {
  final Uri uri = Uri.parse(joinUrl(base, path));
  if (query == null || query.isEmpty) return uri;
  return uri.replace(queryParameters: <String, String>{
    ...uri.queryParameters,
    ...query,
  });
}

/// Pulls the most useful message out of a provider error body.
String extractApiError(String body, {int? status}) {
  final String raw = body.trim();
  if (raw.isNotEmpty) {
    try {
      final Object? decoded = jsonDecode(raw);
      final String? message = _messageFrom(decoded);
      if (message != null && message.trim().isNotEmpty) return message.trim();
    } catch (_) {
      // Not JSON: fall through to the truncated raw body.
    }
    if (raw.length > 400) {
      return '${raw.substring(0, 400)}…';
    }
    return raw;
  }
  if (status != null) return 'HTTP $status';
  return 'Request failed';
}

String? _messageFrom(Object? node) {
  if (node is String) return node;
  if (node is List) {
    for (final Object? item in node) {
      final String? found = _messageFrom(item);
      if (found != null) return found;
    }
    return null;
  }
  if (node is Map) {
    for (final String key in <String>[
      'message',
      'error',
      'detail',
      'error_description',
      'reason',
    ]) {
      final Object? value = node[key];
      if (value is String && value.trim().isNotEmpty) return value;
      final String? nested = _messageFrom(value);
      if (nested != null && nested.trim().isNotEmpty) return nested;
    }
  }
  return null;
}
