import 'dart:async';
import 'dart:convert';

/// Turns a line stream of Server-Sent Events into decoded JSON payloads.
///
/// Provider streams occasionally contain comments, empty `data:` lines and the
/// OpenAI `[DONE]` sentinel; all of them are skipped instead of throwing.
Stream<Map<String, dynamic>> decodeSse(Stream<String> lines) async* {
  await for (final String rawLine in lines) {
    final String line = rawLine.trimRight();
    if (!line.startsWith('data:')) continue;
    final String payload = line.substring(5).trim();
    if (payload.isEmpty || payload == '[DONE]') continue;
    Object? decoded;
    try {
      decoded = jsonDecode(payload);
    } catch (_) {
      continue;
    }
    if (decoded is Map<String, dynamic>) {
      yield decoded;
    } else if (decoded is List) {
      for (final Object? item in decoded) {
        if (item is Map<String, dynamic>) yield item;
      }
    }
  }
}

/// Reads `text` deltas out of the three provider streaming shapes.
String? deltaText(ProviderStreamShape shape, Map<String, dynamic> event) {
  switch (shape) {
    case ProviderStreamShape.openai:
      final Object? choices = event['choices'];
      if (choices is List && choices.isNotEmpty) {
        final Object? first = choices.first;
        if (first is Map) {
          final Object? delta = first['delta'];
          if (delta is Map) {
            final Object? content = delta['content'];
            if (content is String) return content;
            final Object? reasoning = delta['reasoning'];
            if (reasoning is String) return reasoning;
          }
          final Object? text = first['text'];
          if (text is String) return text;
        }
      }
      return null;
    case ProviderStreamShape.anthropic:
      final Object? type = event['type'];
      if (type == 'content_block_delta') {
        final Object? delta = event['delta'];
        if (delta is Map) {
          final Object? text = delta['text'];
          if (text is String) return text;
        }
      }
      return null;
    case ProviderStreamShape.gemini:
      final Object? candidates = event['candidates'];
      if (candidates is List && candidates.isNotEmpty) {
        final Object? first = candidates.first;
        if (first is Map) {
          final Object? content = first['content'];
          if (content is Map) {
            final Object? parts = content['parts'];
            if (parts is List) {
              final StringBuffer buffer = StringBuffer();
              for (final Object? part in parts) {
                if (part is Map && part['text'] is String) {
                  buffer.write(part['text'] as String);
                }
              }
              if (buffer.isNotEmpty) return buffer.toString();
            }
          }
        }
      }
      return null;
  }
}

enum ProviderStreamShape { openai, anthropic, gemini }
