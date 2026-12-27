'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');

const core = require('../assets/www/core.js');

test('joinUrl and normalizeBaseUrl keep a single slash', () => {
  assert.equal(core.joinUrl('https://a.b/v1/', '/chat'), 'https://a.b/v1/chat');
  assert.equal(core.joinUrl('https://a.b/v1', 'chat'), 'https://a.b/v1/chat');
  assert.equal(core.joinUrl('https://a.b/', '/'), 'https://a.b');
  assert.equal(core.normalizeBaseUrl('192.168.1.5:4096'), 'http://192.168.1.5:4096');
  assert.equal(core.normalizeBaseUrl(' http://pc:4096/ '), 'http://pc:4096');
  assert.equal(core.normalizeBaseUrl(''), '');
});

test('openAiUrl adds /v1 only when the base has no path', () => {
  assert.equal(
    core.openAiUrl('https://api.openai.com', 'chat/completions'),
    'https://api.openai.com/v1/chat/completions'
  );
  assert.equal(
    core.openAiUrl('https://api.openai.com/v1', 'chat/completions'),
    'https://api.openai.com/v1/chat/completions'
  );
  assert.equal(
    core.openAiUrl('http://192.168.1.4:11434/v1', 'models'),
    'http://192.168.1.4:11434/v1/models'
  );
});

test('SseParser decodes data lines and ignores noise', () => {
  const parser = new core.SseParser();
  assert.deepEqual(parser.push('event: message'), []);
  assert.deepEqual(parser.push(''), []);
  assert.deepEqual(parser.push(': keep-alive'), []);
  assert.deepEqual(parser.push('data: [DONE]'), []);
  assert.deepEqual(parser.push('data: not-json'), []);
  assert.deepEqual(parser.push('data: {"a":1}'), [{ a: 1 }]);
  assert.deepEqual(parser.push('data: [{"b":2},{"b":3}]'), [{ b: 2 }, { b: 3 }]);
});

test('deltaText reads the three provider shapes', () => {
  assert.equal(
    core.deltaText('openai', { choices: [{ delta: { content: 'hello' } }] }),
    'hello'
  );
  assert.equal(
    core.deltaText('anthropic', { type: 'content_block_delta', delta: { text: 'hi' } }),
    'hi'
  );
  assert.equal(
    core.deltaText('gemini', {
      candidates: [{ content: { parts: [{ text: 'par' }, { text: 'tial' }] } }]
    }),
    'partial'
  );
  assert.equal(core.deltaText('openai', { ping: true }), null);
  assert.equal(core.deltaText('anthropic', { type: 'message_start' }), null);
});

test('extractApiError prefers provider messages', () => {
  assert.equal(core.extractApiError('{"error":{"message":"bad key"}}', 401), 'bad key');
  assert.equal(core.extractApiError('plain failure', 500), 'plain failure');
  assert.equal(core.extractApiError('', 503), 'HTTP 503');
});

test('buildDirectRequest builds an OpenAI-compatible call', () => {
  const request = core.buildDirectRequest(
    {
      preset: 'openai',
      kind: 'openai',
      baseUrl: 'https://api.openai.com/v1',
      apiKey: 'sk-test',
      model: 'gpt-4.1-mini',
      systemPrompt: 'Be brief.'
    },
    [
      { role: 'user', text: 'hello' },
      { role: 'assistant', text: 'hi' },
      { role: 'user', text: 'again' }
    ]
  );
  assert.equal(request.method, 'POST');
  assert.equal(request.url, 'https://api.openai.com/v1/chat/completions');
  assert.equal(request.shape, 'openai');
  assert.equal(request.headers.authorization, 'Bearer sk-test');
  const body = JSON.parse(request.body);
  assert.equal(body.model, 'gpt-4.1-mini');
  assert.equal(body.stream, true);
  assert.deepEqual(body.messages, [
    { role: 'system', content: 'Be brief.' },
    { role: 'user', content: 'hello' },
    { role: 'assistant', content: 'hi' },
    { role: 'user', content: 'again' }
  ]);
});

test('buildDirectRequest builds an Anthropic call', () => {
  const request = core.buildDirectRequest(
    {
      preset: 'anthropic',
      kind: 'anthropic',
      baseUrl: 'https://api.anthropic.com',
      apiKey: 'sk-ant',
      model: 'claude-sonnet-4-5',
      systemPrompt: 'Be kind.'
    },
    [{ role: 'user', text: 'hello' }]
  );
  assert.equal(request.url, 'https://api.anthropic.com/v1/messages');
  assert.equal(request.headers['x-api-key'], 'sk-ant');
  assert.equal(request.headers['anthropic-version'], '2023-06-01');
  const body = JSON.parse(request.body);
  assert.equal(body.system, 'Be kind.');
  assert.equal(body.stream, true);
  assert.deepEqual(body.messages, [{ role: 'user', content: 'hello' }]);
});

test('buildDirectRequest builds a Gemini call', () => {
  const request = core.buildDirectRequest(
    {
      preset: 'gemini',
      kind: 'gemini',
      baseUrl: 'https://generativelanguage.googleapis.com',
      apiKey: 'AIza-test',
      model: 'models/gemini-2.5-flash'
    },
    [{ role: 'user', text: 'hello' }]
  );
  assert.match(request.url, /v1beta\/models\/gemini-2\.5-flash:streamGenerateContent/);
  assert.match(request.url, /alt=sse/);
  assert.match(request.url, /key=AIza-test/);
  const body = JSON.parse(request.body);
  assert.deepEqual(body.contents, [{ role: 'user', parts: [{ text: 'hello' }] }]);
});

test('modelsRequest and parseModels handle every provider', () => {
  const openai = core.modelsRequest({
    preset: 'openrouter',
    kind: 'openai',
    baseUrl: 'https://openrouter.ai/api/v1',
    apiKey: 'k'
  });
  assert.equal(openai.url, 'https://openrouter.ai/api/v1/models');
  assert.deepEqual(
    core.parseModels('openai', '{"data":[{"id":"b"},{"id":"a"}]}'),
    ['a', 'b']
  );

  const anthropic = core.modelsRequest({
    preset: 'anthropic',
    kind: 'anthropic',
    baseUrl: 'https://api.anthropic.com',
    apiKey: 'k'
  });
  assert.equal(anthropic.url, 'https://api.anthropic.com/v1/models');

  const gemini = core.modelsRequest({
    preset: 'gemini',
    kind: 'gemini',
    baseUrl: 'https://generativelanguage.googleapis.com',
    apiKey: 'k'
  });
  assert.match(gemini.url, /\/v1beta\/models\?key=k/);
  assert.deepEqual(
    core.parseModels(
      'gemini',
      JSON.stringify({
        models: [
          { name: 'models/gemini-2.5-flash', supportedGenerationMethods: ['generateContent'] },
          { name: 'models/embedding-001', supportedGenerationMethods: ['embedContent'] }
        ]
      })
    ),
    ['gemini-2.5-flash']
  );
});

test('engineApi targets the documented OpenCode routes', () => {
  const api = core.engineApi('http://192.168.1.10:4096/', 'secret', '/home/user/project');
  assert.equal(api.info.url, 'http://192.168.1.10:4096/api/info');
  assert.equal(api.info.headers['x-arcode-key'], 'secret');
  assert.match(api.sessions.url, /\/api\/session\?location%5Bdirectory%5D=%2Fhome%2Fuser%2Fproject/);
  assert.match(api.messages('ses_1').url, /\/api\/session\/ses_1\/message\?limit=200&order=asc/);
  assert.equal(api.prompt('ses_1', 'hi').method, 'POST');
  assert.deepEqual(JSON.parse(api.prompt('ses_1', 'hi').body), { text: 'hi', resume: true });
  assert.deepEqual(JSON.parse(api.createSession('t').body), {
    title: 't',
    location: { directory: '/home/user/project' }
  });
});

test('engineMessages tolerates several engine schemas', () => {
  const fromParts = core.engineMessages({
    data: [
      { id: 'a', role: 'user', parts: [{ type: 'text', text: 'hello' }] },
      { id: 'b', info: { role: 'assistant' }, parts: [{ text: 'hi' }, { text: 'there' }] }
    ]
  });
  assert.deepEqual(fromParts, [
    { role: 'user', text: 'hello' },
    { role: 'assistant', text: 'hi\n\nthere' }
  ]);

  const fromContent = core.engineMessages([
    { role: 'assistant', content: 'plain' },
    { role: 'assistant', content: [{ text: 'a' }, { text: 'b' }] }
  ]);
  assert.deepEqual(fromContent, [
    { role: 'assistant', text: 'plain' },
    { role: 'assistant', text: 'a\n\nb' }
  ]);

  assert.deepEqual(core.engineMessages(null), []);
  assert.deepEqual(core.engineMessages({ data: 'nonsense' }), []);
});

test('parseMarkdown understands the constructs replies use', () => {
  const blocks = core.parseMarkdown(
    '# Title\n\nhello **world**\n\n- one\n- two\n\n```js\nconst a = 1;\n```\n\n> quoted\n'
  );
  assert.deepEqual(blocks.map((block) => block.type), [
    'heading',
    'paragraph',
    'bullets',
    'code',
    'quote'
  ]);
  assert.equal(blocks[3].lang, 'js');
  assert.equal(blocks[3].text, 'const a = 1;');
  assert.deepEqual(blocks[2].items, ['one', 'two']);
});

test('markdownToHtml escapes model output', () => {
  const html = core.markdownToHtml('hello <script>alert(1)</script> **bold** `code`');
  assert.equal(html.includes('<script>'), false);
  assert.equal(html.includes('&lt;script&gt;'), true);
  assert.equal(html.includes('<strong>bold</strong>'), true);
  assert.equal(html.includes('<code>code</code>'), true);
});

test('titleFromText trims long prompts', () => {
  assert.equal(core.titleFromText('  hello   world  '), 'hello world');
  const long = core.titleFromText('x'.repeat(80));
  assert.equal(long.length, 43);
  assert.equal(long.endsWith('…'), true);
});

test('relativeTime renders Kurdish and English', () => {
  const now = Date.now();
  assert.equal(core.relativeTime(now, 'en'), 'now');
  assert.equal(core.relativeTime(now - 120000, 'en'), '2m ago');
  assert.equal(core.relativeTime(now - 120000, 'ku').includes('خولەک'), true);
});

test('every English string has a Kurdish translation', () => {
  const missing = Object.keys(core.I18N.en).filter(
    (key) => !core.I18N.ku[key] || !core.I18N.ku[key].trim()
  );
  assert.deepEqual(missing, []);
});

test('normalizeState survives junk from storage', () => {
  const state = core.normalizeState({
    lang: 'fr',
    theme: 'nope',
    mode: 'weird',
    preset: 'ghost',
    sessions: [
      null,
      { id: 'a', messages: [{ role: 'user', text: 'hi' }, 'junk'] }
    ]
  });
  assert.equal(state.lang, 'ku');
  assert.equal(state.theme, 'arcode-dark');
  assert.equal(state.mode, 'direct');
  assert.equal(state.preset, 'ghost');
  assert.equal(state.sessions.length, 1);
  assert.equal(state.sessions[0].messages.length, 1);
  assert.deepEqual(core.normalizeState(null).sessions, []);
});
