import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models.dart';
import 'http_util.dart';
import 'sse.dart';

/// Everything the direct (key based) transport needs for one conversation.
class DirectConfig {
  const DirectConfig({
    required this.kind,
    required this.baseUrl,
    required this.apiKey,
    required this.model,
    this.systemPrompt = '',
  });

  final ProviderKind kind;
  final String baseUrl;
  final String apiKey;
  final String model;
  final String systemPrompt;

  bool get isUsable =>
      baseUrl.trim().isNotEmpty && model.trim().isNotEmpty;

  DirectConfig copyWith({
    ProviderKind? kind,
    String? baseUrl,
    String? apiKey,
    String? model,
    String? systemPrompt,
  }) =>
      DirectConfig(
        kind: kind ?? this.kind,
        baseUrl: baseUrl ?? this.baseUrl,
        apiKey: apiKey ?? this.apiKey,
        model: model ?? this.model,
        systemPrompt: systemPrompt ?? this.systemPrompt,
      );
}

class _Prepared {
  _Prepared({
    required this.uri,
    required this.headers,
    required this.body,
    required this.shape,
  });

  final Uri uri;
  final Map<String, String> headers;
  final Map<String, dynamic> body;
  final ProviderStreamShape shape;
}

/// Streams model replies straight from a provider, with no backend in between.
class DirectChatClient {
  HttpClient? _client;
  bool _aborted = false;

  void abort() {
    _aborted = true;
    final HttpClient? client = _client;
    _client = null;
    client?.close(force: true);
  }

  Stream<String> streamReply(DirectConfig config, List<ChatMessage> history) async* {
    _aborted = false;
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25);
    _client = client;
    try {
      final _Prepared prepared = _prepare(config, history);
      final HttpClientRequest request = await client.postUrl(prepared.uri);
      request.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
      request.headers.contentType = ContentType.json;
      prepared.headers.forEach(request.headers.set);
      request.add(utf8.encode(jsonEncode(prepared.body)));
      final HttpClientResponse response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final String body = await response.transform(utf8.decoder).join();
        throw ArcodeHttpException(
          extractApiError(body, status: response.statusCode),
          status: response.statusCode,
        );
      }
      final Stream<String> lines =
          response.transform(utf8.decoder).transform(const LineSplitter());
      await for (final Map<String, dynamic> event in decodeSse(lines)) {
        if (_aborted) break;
        if (event['error'] != null) {
          throw ArcodeHttpException(
            extractApiError(jsonEncode(event['error']), status: response.statusCode),
            status: response.statusCode,
          );
        }
        final String? text = deltaText(prepared.shape, event);
        if (text != null && text.isNotEmpty) yield text;
      }
    } on SocketException catch (error) {
      if (!_aborted) {
        throw ArcodeHttpException(
          'Network error: ${error.message.isEmpty ? error.osError?.message ?? 'unreachable' : error.message}',
        );
      }
    } on HandshakeException {
      if (!_aborted) {
        throw ArcodeHttpException('TLS handshake failed — check the base URL.');
      }
    } on TimeoutException {
      if (!_aborted) {
        throw ArcodeHttpException('The provider took too long to answer.');
      }
    } on HttpException catch (error) {
      if (!_aborted) throw ArcodeHttpException(error.message);
    } finally {
      _client = null;
      client.close(force: true);
    }
  }

  Future<List<String>> listModels(DirectConfig config) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25);
    try {
      late final Uri uri;
      final Map<String, String> headers = <String, String>{};
      switch (config.kind) {
        case ProviderKind.openai:
          uri = _openAiUri(config.baseUrl, 'models');
          if (config.apiKey.trim().isNotEmpty) {
            headers['authorization'] = 'Bearer ${config.apiKey.trim()}';
          }
          break;
        case ProviderKind.anthropic:
          uri = buildUri(config.baseUrl, 'v1/models');
          headers['x-api-key'] = config.apiKey.trim();
          headers['anthropic-version'] = '2023-06-01';
          break;
        case ProviderKind.gemini:
          uri = buildUri(
            config.baseUrl,
            'v1beta/models',
            <String, String>{'key': config.apiKey.trim()},
          );
          break;
      }
      final HttpClientRequest request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      headers.forEach(request.headers.set);
      final HttpClientResponse response = await request.close();
      final String body = await response.transform(utf8.decoder).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ArcodeHttpException(
          extractApiError(body, status: response.statusCode),
          status: response.statusCode,
        );
      }
      final Object? decoded = jsonDecode(body);
      final List<String> models = <String>[];
      if (decoded is Map<String, dynamic>) {
        final Object? data = decoded['data'];
        final Object? geminiModels = decoded['models'];
        if (data is List) {
          for (final Object? item in data) {
            if (item is Map && item['id'] is String) {
              models.add(item['id'] as String);
            }
          }
        } else if (geminiModels is List) {
          for (final Object? item in geminiModels) {
            if (item is Map && item['name'] is String) {
              final Object? methods = item['supportedGenerationMethods'];
              final bool supportsChat = methods is! List ||
                  methods.any((Object? m) => m == 'generateContent');
              if (supportsChat) {
                models.add((item['name'] as String).replaceFirst('models/', ''));
              }
            }
          }
        }
      }
      models.sort();
      return models;
    } on SocketException catch (error) {
      throw ArcodeHttpException('Network error: ${error.message}');
    } finally {
      client.close(force: true);
    }
  }

  /// Returns a short human readable confirmation, or throws.
  Future<String> testConnection(DirectConfig config) async {
    final List<String> models = await listModels(config);
    if (models.isEmpty) return 'Reachable (no models listed)';
    return 'Reachable · ${models.length} models';
  }

  _Prepared _prepare(DirectConfig config, List<ChatMessage> history) {
    final String system = config.systemPrompt.trim();
    final String model = config.model.trim();
    switch (config.kind) {
      case ProviderKind.openai:
        final List<Map<String, dynamic>> messages = <Map<String, dynamic>>[];
        if (system.isNotEmpty) {
          messages.add(<String, dynamic>{'role': 'system', 'content': system});
        }
        for (final ChatMessage message in history) {
          if (message.text.trim().isEmpty) continue;
          messages.add(<String, dynamic>{
            'role': message.isUser ? 'user' : 'assistant',
            'content': message.text,
          });
        }
        return _Prepared(
          uri: _openAiUri(config.baseUrl, 'chat/completions'),
          headers: <String, String>{
            if (config.apiKey.trim().isNotEmpty)
              'authorization': 'Bearer ${config.apiKey.trim()}',
          },
          body: <String, dynamic>{
            'model': model,
            'stream': true,
            'messages': messages,
          },
          shape: ProviderStreamShape.openai,
        );
      case ProviderKind.anthropic:
        final List<Map<String, dynamic>> messages = <Map<String, dynamic>>[];
        for (final ChatMessage message in history) {
          if (message.text.trim().isEmpty) continue;
          messages.add(<String, dynamic>{
            'role': message.isUser ? 'user' : 'assistant',
            'content': message.text,
          });
        }
        return _Prepared(
          uri: buildUri(config.baseUrl, 'v1/messages'),
          headers: <String, String>{
            'x-api-key': config.apiKey.trim(),
            'anthropic-version': '2023-06-01',
          },
          body: <String, dynamic>{
            'model': model,
            'max_tokens': 8192,
            'stream': true,
            if (system.isNotEmpty) 'system': system,
            'messages': messages,
          },
          shape: ProviderStreamShape.anthropic,
        );
      case ProviderKind.gemini:
        final String cleanModel = model.replaceFirst(RegExp(r'^models/'), '');
        final List<Map<String, dynamic>> contents = <Map<String, dynamic>>[];
        for (final ChatMessage message in history) {
          if (message.text.trim().isEmpty) continue;
          contents.add(<String, dynamic>{
            'role': message.isUser ? 'user' : 'model',
            'parts': <Map<String, dynamic>>[
              <String, dynamic>{'text': message.text},
            ],
          });
        }
        return _Prepared(
          uri: buildUri(
            config.baseUrl,
            'v1beta/models/${Uri.encodeComponent(cleanModel)}:streamGenerateContent',
            <String, String>{'alt': 'sse', 'key': config.apiKey.trim()},
          ),
          headers: <String, String>{},
          body: <String, dynamic>{
            'contents': contents,
            if (system.isNotEmpty)
              'systemInstruction': <String, dynamic>{
                'parts': <Map<String, dynamic>>[
                  <String, dynamic>{'text': system},
                ],
              },
          },
          shape: ProviderStreamShape.gemini,
        );
    }
  }

  /// OpenAI-compatible servers differ on whether `/v1` belongs in the base URL.
  Uri _openAiUri(String baseUrl, String leaf) {
    final Uri base = Uri.parse(normalizeBaseUrl(baseUrl));
    final bool hasPath =
        base.pathSegments.where((String segment) => segment.isNotEmpty).isNotEmpty;
    if (hasPath) return buildUri(baseUrl, leaf);
    return buildUri(baseUrl, 'v1/$leaf');
  }
}
