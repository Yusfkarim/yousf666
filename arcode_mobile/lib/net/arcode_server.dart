import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models.dart';
import 'http_util.dart';

/// Talks to an Arcode / OpenCode engine (`opencode serve`) over its REST API.
///
/// The engine answers with `{ data: …, location: { directory } }` envelopes in
/// most builds, so every read unwraps `data` when it is present and tolerates a
/// bare list/map otherwise.
class ArcodeServerClient {
  ArcodeServerClient({required String baseUrl, this.serverKey = ''})
      : baseUrl = normalizeBaseUrl(baseUrl);

  final String baseUrl;
  final String serverKey;

  Map<String, String> get _headers => <String, String>{
        'accept': 'application/json',
        if (serverKey.trim().isNotEmpty) 'x-arcode-key': serverKey.trim(),
      };

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final HttpClient client = HttpClient()..connectionTimeout = timeout;
    try {
      final HttpClientRequest request =
          await client.openUrl(method, buildUri(baseUrl, path, query));
      _headers.forEach(request.headers.set);
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.add(utf8.encode(jsonEncode(body)));
      }
      final HttpClientResponse response = await request.close().timeout(timeout);
      final String raw =
          await response.transform(utf8.decoder).join().timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ArcodeHttpException(
          extractApiError(raw, status: response.statusCode),
          status: response.statusCode,
        );
      }
      final String trimmed = raw.trim();
      if (trimmed.isEmpty) return null;
      return jsonDecode(trimmed);
    } on SocketException catch (error) {
      throw ArcodeHttpException(
        'Engine unreachable: ${error.message.isEmpty ? error.osError?.message ?? baseUrl : error.message}',
      );
    } on HandshakeException {
      throw ArcodeHttpException('TLS handshake failed — check the server URL.');
    } on TimeoutException {
      throw ArcodeHttpException('The engine did not answer in time.');
    } on FormatException {
      throw ArcodeHttpException('The engine returned an unexpected response.');
    } finally {
      client.close(force: true);
    }
  }

  Object? _unwrap(Object? payload) {
    if (payload is Map<String, dynamic> && payload.containsKey('data')) {
      return payload['data'];
    }
    return payload;
  }

  Future<String> engineVersion() async {
    final Object? payload = _unwrap(await _send('GET', '/api/info'));
    if (payload is Map) {
      for (final String key in <String>['version', 'engine', 'name']) {
        final Object? value = payload[key];
        if (value is String && value.isNotEmpty) return value;
      }
    }
    return '';
  }

  Future<List<Map<String, dynamic>>> projects() async {
    final Object? payload = _unwrap(await _send('GET', '/api/project'));
    return _asMaps(payload);
  }

  Future<List<Map<String, dynamic>>> sessions({String? directory}) async {
    final Object? payload = _unwrap(await _send(
      'GET',
      '/api/session',
      query: <String, String>{
        if (directory != null && directory.trim().isNotEmpty)
          'location[directory]': directory.trim(),
      },
    ));
    return _asMaps(payload);
  }

  Future<Map<String, dynamic>?> createSession({
    required String title,
    String? directory,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{
      'title': title,
      if (directory != null && directory.trim().isNotEmpty)
        'location': <String, dynamic>{'directory': directory.trim()},
    };
    final Object? payload = _unwrap(await _send('POST', '/api/session', body: body));
    if (payload is Map<String, dynamic>) {
      final String? id = payload['id'] as String? ??
          (payload['session'] is Map ? (payload['session'] as Map)['id'] as String? : null);
      if (id != null) return <String, dynamic>{'id': id, 'title': payload['title'] ?? title};
    }
    return null;
  }

  Future<void> deleteSession(String sessionId) async {
    await _send('DELETE', '/api/session/$sessionId');
  }

  Future<List<Map<String, dynamic>>> messages(String sessionId) async {
    final Object? payload = _unwrap(await _send(
      'GET',
      '/api/session/$sessionId/message',
      query: <String, String>{'limit': '200', 'order': 'asc'},
    ));
    return _asMaps(payload);
  }

  Future<void> prompt(String sessionId, String text, {bool resume = true}) async {
    await _send(
      'POST',
      '/api/session/$sessionId/prompt',
      body: <String, dynamic>{'text': text, 'resume': resume},
    );
  }

  Future<List<String>> models({String? directory}) async {
    final Object? payload = _unwrap(await _send(
      'GET',
      '/api/model',
      query: <String, String>{
        if (directory != null && directory.trim().isNotEmpty)
          'location[directory]': directory.trim(),
      },
    ));
    final List<String> out = <String>[];
    for (final Map<String, dynamic> item in _asMaps(payload)) {
      final Object? name = item['name'] ?? item['id'] ?? item['modelID'];
      if (name is String) out.add(name);
    }
    return out;
  }

  /// Converts engine payloads into the app's message model, tolerating schema
  /// differences between engine versions.
  static List<ChatMessage> toChatMessages(List<Map<String, dynamic>> raw) {
    final List<ChatMessage> out = <ChatMessage>[];
    for (final Map<String, dynamic> item in raw) {
      final String text = messageText(item);
      if (text.trim().isEmpty) continue;
      out.add(ChatMessage(
        id: (item['id'] as String?) ?? newId('r'),
        role: messageRole(item),
        text: text,
        createdAt: DateTime.tryParse(
              (item['created'] as String?) ??
                  (item['createdAt'] as String?) ??
                  ((item['time'] is Map ? (item['time'] as Map)['created'] : null)
                          ?.toString() ??
                      ''),
            ),
      ));
    }
    return out;
  }

  static String messageRole(Map<String, dynamic> item) {
    final Object? role = item['role'];
    if (role is String && role.isNotEmpty) {
      return role == 'user' ? 'user' : 'assistant';
    }
    final Object? info = item['info'];
    if (info is Map && info['role'] is String) {
      return info['role'] == 'user' ? 'user' : 'assistant';
    }
    final Object? parts = item['parts'];
    if (parts is List && parts.isNotEmpty && parts.first is Map) {
      final Object? type = (parts.first as Map)['type'];
      if (type == 'user') return 'user';
    }
    return 'assistant';
  }

  static String messageText(Map<String, dynamic> item) {
    final Object? parts = item['parts'];
    if (parts is List && parts.isNotEmpty) {
      final List<String> chunks = <String>[];
      for (final Object? part in parts) {
        if (part is Map) {
          final Object? text = part['text'];
          if (text is String && text.trim().isNotEmpty) {
            chunks.add(text);
            continue;
          }
          final Object? content = part['content'];
          if (content is String && content.trim().isNotEmpty) chunks.add(content);
        } else if (part is String && part.trim().isNotEmpty) {
          chunks.add(part);
        }
      }
      if (chunks.isNotEmpty) return chunks.join('\n\n');
    }
    final Object? content = item['content'];
    if (content is String && content.trim().isNotEmpty) return content;
    if (content is List) {
      final List<String> chunks = <String>[];
      for (final Object? entry in content) {
        if (entry is String) {
          chunks.add(entry);
        } else if (entry is Map && entry['text'] is String) {
          chunks.add(entry['text'] as String);
        }
      }
      if (chunks.isNotEmpty) return chunks.join('\n\n');
    }
    final Object? text = item['text'];
    if (text is String) return text;
    return '';
  }

  static List<Map<String, dynamic>> _asMaps(Object? payload) {
    if (payload is List) {
      return payload.whereType<Map<dynamic, dynamic>>().map(
            (Map<dynamic, dynamic> item) => Map<String, dynamic>.from(item),
          ).toList();
    }
    if (payload is Map<String, dynamic>) {
      for (final String key in <String>['sessions', 'messages', 'items', 'projects']) {
        final Object? value = payload[key];
        if (value is List) {
          return value.whereType<Map<dynamic, dynamic>>().map(
                (Map<dynamic, dynamic> item) => Map<String, dynamic>.from(item),
              ).toList();
        }
      }
    }
    return <Map<String, dynamic>>[];
  }
}
