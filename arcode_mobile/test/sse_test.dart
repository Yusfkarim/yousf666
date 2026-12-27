import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:arcode_mobile/net/sse.dart';

void main() {
  group('decodeSse', () {
    test('yields JSON from data lines and skips noise', () async {
      final Stream<String> lines = Stream<String>.fromIterable(<String>[
        'event: message',
        'data: {"a":1}',
        '',
        ': keep-alive',
        'data: [DONE]',
        'data: not-json',
        'data: {"b":2}',
      ]);
      final List<Map<String, dynamic>> events =
          await decodeSse(lines).toList();
      expect(events.length, 2);
      expect(events.first['a'], 1);
      expect(events.last['b'], 2);
    });

    test('expands JSON array payloads', () async {
      final Stream<String> lines =
          Stream<String>.fromIterable(<String>['data: [{"x":1},{"x":2}]']);
      final List<Map<String, dynamic>> events =
          await decodeSse(lines).toList();
      expect(events.length, 2);
      expect(events.last['x'], 2);
    });
  });

  group('deltaText', () {
    test('reads OpenAI deltas', () {
      final Map<String, dynamic> event = <String, dynamic>{
        'choices': <dynamic>[
          <String, dynamic>{
            'delta': <String, dynamic>{'content': 'hello'},
          },
        ],
      };
      expect(deltaText(ProviderStreamShape.openai, event), 'hello');
    });

    test('reads Anthropic deltas', () {
      final Map<String, dynamic> event = <String, dynamic>{
        'type': 'content_block_delta',
        'delta': <String, dynamic>{'type': 'text_delta', 'text': 'hi'},
      };
      expect(deltaText(ProviderStreamShape.anthropic, event), 'hi');
    });

    test('reads Gemini deltas', () {
      final Map<String, dynamic> event = <String, dynamic>{
        'candidates': <dynamic>[
          <String, dynamic>{
            'content': <String, dynamic>{
              'parts': <dynamic>[
                <String, dynamic>{'text': 'par'},
                <String, dynamic>{'text': 'tial'},
              ],
            },
          },
        ],
      };
      expect(deltaText(ProviderStreamShape.gemini, event), 'partial');
    });

    test('ignores unrelated events', () {
      expect(
        deltaText(ProviderStreamShape.openai, <String, dynamic>{'ping': true}),
        isNull,
      );
    });
  });
}
