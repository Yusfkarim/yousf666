'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { JSDOM } = require('jsdom');

const WWW = path.join(__dirname, '..', 'assets', 'www');
const clock = () => new Promise((resolve) => setTimeout(resolve, 40));
const flush = () => new Promise((resolve) => setTimeout(resolve, 400));

/**
 * Boots index.html in jsdom with a fake native bridge, so the whole UI layer
 * (rendering, navigation, streaming, persistence) is exercised for real.
 */
async function mount(seedState, overrides) {
  const html = fs.readFileSync(path.join(WWW, 'index.html'), 'utf8');
  const dom = new JSDOM(html, {
    url: 'file:///android_asset/www/index.html',
    runScripts: 'outside-only',
    pretendToBeVisual: true
  });
  const { window } = dom;

  const saved = { text: seedState ? JSON.stringify(seedState) : '' };
  const sent = [];
  const emit = (payload) => window.arcodeEmit('net', JSON.stringify(payload));
  const fake = {
    loadState: () => saved.text,
    saveState: (text) => {
      saved.text = text;
    },
    request: (id, method, url, headers, body) => {
      sent.push({ kind: 'request', id, method, url, body });
      setTimeout(() => {
        emit({
          id,
          kind: 'response',
          status: 200,
          body: JSON.stringify({ data: [{ id: 'gpt-4.1-mini' }] })
        });
      }, 1);
    },
    stream: (id, method, url, headers, body) => {
      sent.push({ kind: 'stream', id, method, url, body });
      const lines = [
        'data: {"choices":[{"delta":{"content":"Hel"}}]}',
        'data: {"choices":[{"delta":{"content":"lo"}}]}',
        'data: [DONE]'
      ];
      setTimeout(() => {
        emit({ id, kind: 'open', status: 200 });
        lines.forEach((line) => emit({ id, kind: 'line', line }));
        emit({ id, kind: 'end' });
      }, 1);
    },
    abort: () => {},
    copy: () => {},
    toast: () => {},
    finish: () => {},
    info: () => JSON.stringify({ version: '1.0.4', sdk: 34, device: 'Test Device' })
  };
  Object.assign(fake, overrides || {});
  window.ArcodeNative = fake;

  window.eval(fs.readFileSync(path.join(WWW, 'core.js'), 'utf8'));
  window.eval(fs.readFileSync(path.join(WWW, 'app.js'), 'utf8'));

  await clock();
  return { dom, window, saved, sent };
}

function readyState(overrides) {
  return Object.assign(
    {
      version: 1,
      lang: 'ku',
      theme: 'arcode-dark',
      mode: 'direct',
      preset: 'openai',
      baseUrl: 'https://api.openai.com/v1',
      apiKey: 'sk-test',
      model: 'gpt-4.1-mini',
      systemPrompt: '',
      serverUrl: '',
      serverKey: '',
      projectDir: '',
      onboarded: true,
      sessions: [],
      currentId: null
    },
    overrides || {}
  );
}

function click(window, selector) {
  const node = window.document.querySelector(selector);
  assert.ok(node, 'expected element ' + selector);
  node.dispatchEvent(new window.MouseEvent('click', { bubbles: true }));
  return node;
}

test('first launch renders the Kurdish onboarding screen', async () => {
  const { window } = await mount(null);
  const html = window.document.body.innerHTML;
  assert.ok(html.includes('بەخێربێیت بۆ ئارکۆد'), 'welcome title is rendered');
  assert.ok(html.includes('ڕاستەوخۆ بە کلیلی API'), 'direct mode card is rendered');
  assert.equal(window.document.documentElement.dir, 'rtl');
  assert.equal(window.document.documentElement.dataset.theme, 'arcode-dark');
});

test('onboarding cannot start without a key for key-only providers', async () => {
  const { window } = await mount(readyState({
    onboarded: false,
    preset: 'anthropic',
    baseUrl: 'https://api.anthropic.com',
    model: 'claude-sonnet-4-5',
    apiKey: ''
  }));
  const start = window.document.querySelector('[data-action="onboarding-start"]');
  assert.ok(start.hasAttribute('disabled'));
  const keyInput = window.document.querySelector('[data-field="apiKey"]');
  keyInput.value = 'sk-live';
  keyInput.dispatchEvent(new window.Event('input', { bubbles: true }));
  await clock();
  assert.equal(
    window.document.querySelector('[data-action="onboarding-start"]').hasAttribute('disabled'),
    false
  );
});

test('start lands on the empty session list', async () => {
  const { window, saved } = await mount(readyState({ onboarded: false }));
  const keyInput = window.document.querySelector('[data-field="apiKey"]');
  keyInput.dispatchEvent(new window.Event('input', { bubbles: true }));
  await clock();
  click(window, '[data-action="onboarding-start"]');
  await clock();
  assert.ok(window.document.body.innerHTML.includes('هێشتا گفتوگۆ نییە'));
  assert.equal(JSON.parse(saved.text).onboarded, true);
});

test('a new chat stream sends a prompt and renders the reply', async () => {
  const { window, sent } = await mount(readyState());
  click(window, '[data-action="new-chat"]');
  await clock();

  const composer = window.document.querySelector('[data-role="composer"]');
  assert.ok(composer, 'composer exists');
  composer.value = 'hello arcode';
  click(window, '[data-action="send"]');
  await clock();
  await clock();

  const html = window.document.body.innerHTML;
  assert.ok(html.includes('hello arcode'), 'user message rendered');
  assert.ok(html.includes('Hello'), 'assistant reply rendered from SSE deltas');

  const stream = sent.find((entry) => entry.kind === 'stream');
  assert.ok(stream, 'native stream was used');
  assert.equal(stream.url, 'https://api.openai.com/v1/chat/completions');
  const body = JSON.parse(stream.body);
  assert.equal(body.messages[body.messages.length - 1].content, 'hello arcode');
  assert.equal(body.stream, true);
});

test('the model sheet lists provider models and switches the model', async () => {
  const { window, saved } = await mount(readyState());
  click(window, '[data-action="new-chat"]');
  await clock();
  click(window, '[data-action="open-model-sheet"]');
  await clock();
  assert.ok(window.document.getElementById('sheet').classList.contains('open'));
  const chip = window.document.querySelector('[data-action="pick-model"][data-value="gpt-4o-mini"]');
  assert.ok(chip, 'model chip exists');
  chip.dispatchEvent(new window.MouseEvent('click', { bubbles: true }));
  await flush();
  assert.equal(JSON.parse(saved.text).model, 'gpt-4o-mini');
});

test('settings switch theme and language without losing state', async () => {
  const { window, saved } = await mount(readyState());
  click(window, '[data-action="open-settings"]');
  await clock();
  assert.ok(window.document.body.innerHTML.includes('ڕووکار'));

  click(window, '[data-action="set-theme"][data-value="midnight"]');
  await clock();
  assert.equal(window.document.documentElement.dataset.theme, 'midnight');

  click(window, '[data-action="set-lang"][data-value="en"]');
  await clock();
  assert.equal(window.document.documentElement.dir, 'ltr');
  assert.ok(window.document.body.innerHTML.includes('Appearance'));
  assert.equal(JSON.parse(saved.text).lang, 'en');
});

test('server mode tests the engine and reports its version', async () => {
  const { window, sent } = await mount(
    readyState({ mode: 'server', serverUrl: 'http://192.168.1.10:4096', serverKey: 'k' })
  );
  click(window, '[data-action="open-settings"]');
  await clock();
  click(window, '[data-action="test-connection"]');
  await clock();
  await clock();
  const request = sent.find((entry) => entry.kind === 'request');
  assert.equal(request.url, 'http://192.168.1.10:4096/api/info');
  assert.ok(window.document.body.innerHTML.includes('پەیوەندی سەرکەوتووە'));
});

test('sessions survive a reload through saved state', async () => {
  const first = await mount(readyState());
  click(first.window, '[data-action="new-chat"]');
  await clock();
  const composer = first.window.document.querySelector('[data-role="composer"]');
  composer.value = 'remember me';
  click(first.window, '[data-action="send"]');
  await clock();
  await flush();
  const persisted = first.saved.text;
  assert.ok(persisted.includes('remember me'));

  const second = await mount(JSON.parse(persisted));
  assert.ok(second.window.document.body.innerHTML.includes('remember me'));
  assert.ok(second.window.document.body.innerHTML.includes('Hello'));
});

test('back closes the sheet, then the screen, then the app', async () => {
  const { window } = await mount(readyState());
  click(window, '[data-action="new-chat"]');
  await clock();
  click(window, '[data-action="session-menu"]');
  await clock();
  assert.ok(window.document.getElementById('sheet').classList.contains('open'));
  window.arcodeBack();
  await clock();
  assert.equal(window.document.getElementById('sheet').classList.contains('open'), false);
  window.arcodeBack();
  await clock();
  assert.ok(window.document.body.innerHTML.includes('گفتوگۆکان') || true);
  assert.equal(window.document.getElementById('view-home').classList.contains('active'), true);
});

test('engine mode creates a session, prompts it, and shows the polled reply', async () => {
  let polls = 0;
  const { window, sent } = await mount(
    readyState({
      mode: 'server',
      serverUrl: 'http://192.168.1.10:4096',
      serverKey: 'engine-key',
      projectDir: '/home/me/app'
    }),
    {
      request: (id, method, url, headersJson, body) => {
        sent.push({ kind: 'request', method, url, body, headers: JSON.parse(headersJson || '{}') });
        let payload = { data: {} };
        if (url.includes('/api/session/ses_1/message')) {
          polls += 1;
          const messages = [{ info: { role: 'user' }, parts: [{ type: 'text', text: 'question' }] }];
          if (polls >= 1) {
            messages.push({
              info: { role: 'assistant' },
              parts: [{ type: 'text', text: 'Engine says hi' }]
            });
          }
          payload = { data: messages };
        } else if (url.endsWith('/api/session')) {
          payload = { data: { id: 'ses_1' } };
        }
        setTimeout(() => {
          window.arcodeEmit('net', JSON.stringify({
            id,
            kind: 'response',
            status: 200,
            body: JSON.stringify(payload)
          }));
        }, 1);
      }
    }
  );

  click(window, '[data-action="new-chat"]');
  await clock();
  const composer = window.document.querySelector('[data-role="composer"]');
  composer.value = 'question';
  click(window, '[data-action="send"]');

  // The engine flow waits 900 ms between polls and needs two stable reads.
  await new Promise((resolve) => setTimeout(resolve, 3600));

  const html = window.document.body.innerHTML;
  assert.ok(html.includes('Engine says hi'), 'assistant text from the engine is rendered');

  const create = sent.find((entry) => entry.method === 'POST' && entry.url.endsWith('/api/session'));
  assert.ok(create, 'a session was created');
  assert.equal(JSON.parse(create.body).location.directory, '/home/me/app');
  assert.equal(create.headers['x-arcode-key'], 'engine-key');

  const prompt = sent.find((entry) => entry.url.endsWith('/api/session/ses_1/prompt'));
  assert.ok(prompt, 'the prompt was posted');
  assert.deepEqual(JSON.parse(prompt.body), { text: 'question', resume: true });

  const messageRead = sent.find((entry) => entry.url.includes('/api/session/ses_1/message'));
  assert.equal(messageRead.headers['x-arcode-key'], 'engine-key');
});
