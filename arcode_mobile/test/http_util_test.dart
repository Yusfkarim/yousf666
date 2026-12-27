import 'package:flutter_test/flutter_test.dart';

import 'package:arcode_mobile/net/http_util.dart';

void main() {
  group('joinUrl', () {
    test('handles trailing and leading slashes', () {
      expect(joinUrl('https://a.b/v1/', '/chat'), 'https://a.b/v1/chat');
      expect(joinUrl('https://a.b/v1', 'chat'), 'https://a.b/v1/chat');
      expect(joinUrl('https://a.b/', '/'), 'https://a.b');
    });
  });

  group('normalizeBaseUrl', () {
    test('adds a scheme and trims trailing slashes', () {
      expect(normalizeBaseUrl('192.168.1.5:4096'), 'http://192.168.1.5:4096');
      expect(normalizeBaseUrl(' http://pc:4096/ '), 'http://pc:4096');
      expect(normalizeBaseUrl(''), '');
    });
  });

  group('buildUri', () {
    test('merges query parameters', () {
      final Uri uri = buildUri(
        'http://pc:4096',
        '/api/session/s1/message',
        <String, String>{'limit': '200', 'order': 'asc'},
      );
      expect(uri.path, '/api/session/s1/message');
      expect(uri.queryParameters['limit'], '200');
      expect(uri.queryParameters['order'], 'asc');
    });
  });

  group('extractApiError', () {
    test('prefers nested provider messages', () {
      expect(
        extractApiError('{"error":{"message":"bad key"}}', status: 401),
        'bad key',
      );
    });

    test('falls back to the raw body', () {
      expect(extractApiError('plain failure', status: 500), 'plain failure');
    });

    test('falls back to the status code', () {
      expect(extractApiError('', status: 503), 'HTTP 503');
    });
  });
}
