/*
 * Arcode Mobile — pure logic shared by the UI and the tests.
 * No DOM access happens in this file: it is loaded by index.html and by
 * test/core.test.js (via node) so every parser and request builder is covered.
 */
(function (root, factory) {
  var api = factory();
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  root.ArcodeCore = api;
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  /* ------------------------------------------------------------------ i18n */

  var KU = {
    appName: 'ئارکۆد',
    tagline: 'ئەو شوێنەی کار کە لە سندووقی داخراو دەرچوو.',
    welcome: 'بەخێربێیت بۆ ئارکۆد',
    welcomeSub: 'لەگەڵ ئەو مۆدێلانە بدوێ کە خۆت بۆیانی دەدەیت — یان ببەستەرەوە بە ئەنجینی ئارکۆد / OpenCode لەسەر کۆمپیوتەرەکەت.',
    chooseMode: 'ئارکۆد چۆن کار بکات؟',
    modeDirect: 'ڕاستەوخۆ بە کلیلی API',
    modeDirectSub: 'پێویست بە کۆمپیوتەر نییە. کلیلەکەت لەم ئامێرە دەمێنێتەوە.',
    modeServer: 'ئەنجینی ئارکۆد / OpenCode',
    modeServerSub: 'ئەو ئەنجینە بەکاربهێنە کە لەسەر کۆمپیوتەر یان سێرڤەرەکەت ڕادەکات.',
    provider: 'دابینکەر',
    providerModel: 'دابینکەر و مۆدێل',
    apiKey: 'کلیلی API',
    apiKeyHint: 'لە بیرگەی تایبەتی ئەپەکەدا دەمێنێتەوە',
    pasteKey: 'کلیلەکەت لێرە دابنێ',
    baseUrl: 'ناونیشانی بنکە',
    baseUrlHint: 'https://api.example.com/v1',
    model: 'مۆدێل',
    modelHint: 'ناوی مۆدێل',
    fetchModels: 'مۆدێلەکان بهێنە',
    fetchingModels: 'مۆدێلەکان دەهێنرێن…',
    modelsFetched: 'مۆدێل هێنرا',
    testConnection: 'تاقیکردنەوەی پەیوەندی',
    testing: 'تاقیدەکرێتەوە…',
    connectionOk: 'پەیوەندی سەرکەوتووە',
    connectionFailed: 'پەیوەندی سەرنەکەوت',
    start: 'دەستپێبکە',
    continueLabel: 'بەردەوامبە',
    optional: 'ئارەزوومەندانە',
    serverUrl: 'ناونیشانی سێرڤەر',
    serverUrlHint: 'http://192.168.1.10:4096',
    serverKey: 'کلیلی سێرڤەر',
    projectDir: 'ڕێڕەوی پرۆژە',
    projectDirHint: '/home/user/project',
    directNote: 'ئارکۆد بەو کلیلە لەگەڵ دابینکەرەکەت دەدوێ کە لێرە دایدەنێیت. هیچ شتێکی تر بۆ هیچ شوێنێک نانێردرێت.',
    serverNote: 'لەسەر کۆمپیوتەرەکەت ئەنجینەکە بە «opencode serve --hostname 0.0.0.0» بکەرەوە و ناونیشانەکەی لێرە بنووسە.',
    sessions: 'گفتوگۆکان',
    newChat: 'گفتوگۆی نوێ',
    noSessions: 'هێشتا گفتوگۆ نییە',
    noSessionsSub: 'گفتوگۆیەک دەستپێبکە و لێرە دەردەکەوێت.',
    settings: 'ڕێکخستن',
    send: 'ناردن',
    stop: 'وەستان',
    thinking: 'دەفکرێت…',
    copy: 'کۆپی',
    copied: 'کۆپی کرا',
    delete: 'سڕینەوە',
    rename: 'ناونان',
    cancel: 'پاشگەزبوونەوە',
    save: 'پاشەکەوت',
    chooseModel: 'مۆدێل هەڵبژێرە',
    errorPrefix: 'هەڵە',
    exportChat: 'هەموو گفتوگۆکە کۆپی بکە',
    chatCopied: 'هەموو گفتوگۆکە کۆپی کرا',
    deleteSession: 'ئەم گفتوگۆیە بسڕدرێتەوە؟',
    appearance: 'ڕوخسار',
    theme: 'ڕووکار',
    language: 'زمان',
    kurdish: 'کوردی',
    english: 'ئینگلیزی',
    connection: 'پەیوەندی',
    systemPrompt: 'فەرمانی سیستەم',
    systemPromptHint: 'تۆ یارمەتیدەرێکی بەکارهاتوویت…',
    data: 'داتا',
    clearAllData: 'هەموو گفتوگۆکان و کلیلەکان بسڕەوە',
    clearAllConfirm: 'هەموو گفتوگۆکان، کلیلەکان و ڕێکخستنەکانی سەر ئەم ئامێرە دەسڕدرێنەوە. بەردەوام دەبیت؟',
    about: 'دەربارە',
    aboutText: 'ئارکۆد بۆ ئەندرۆید — کلاینتێکی کراوە و بێ‌دەروازە بۆ شوێنی کاری ئارکۆد و بۆ کلیلی مۆدێلی خۆت.',
    github: 'پڕۆژە لە گیت‌هەب',
    disclaimer: 'کلیلەکان لەم ئامێرە دەرناچن، مەگەر خۆت ئەپەکە بە سێرڤەرێکەوە ببەستیتەوە.',
    notConfigured: 'سەرەتا کلیلێک لە ڕێکخستن زیاد بکە.',
    emptyReply: '(وەڵامی بەتاڵ)',
    typeMessage: 'نامەیەک بۆ ئارکۆد…',
    remoteFail: 'ئەنجینەکە وەڵامی نەدایەوە. ناونیشانەکە بپشکنە و دڵنیابە «opencode serve» ڕادەکات.',
    back: 'گەڕانەوە',
    version: 'وەشان',
    engine: 'ئەنجین',
    close: 'داخستن',
    error: 'هەڵە',
    newSession: 'گفتوگۆی نوێ',
    sessionDeleted: 'سڕایەوە',
    noModels: 'هیچ مۆدێلێک نەدۆزرایەوە',
    you: 'تۆ',
    arcode: 'ئارکۆد',
    stopped: 'وەستێنرا'
  };

  var EN = {
    appName: 'Arcode',
    tagline: 'The workspace that got out of the locked drawer.',
    welcome: 'Welcome to Arcode',
    welcomeSub: 'Chat with the models you already pay for — or plug into the Arcode / OpenCode engine on your computer.',
    chooseMode: 'How should Arcode run?',
    modeDirect: 'Direct with an API key',
    modeDirectSub: 'No computer needed. Your key stays on this device.',
    modeServer: 'Arcode / OpenCode engine',
    modeServerSub: 'Use the engine running on your PC or a server you own.',
    provider: 'Provider',
    providerModel: 'Provider & model',
    apiKey: 'API key',
    apiKeyHint: 'Kept in this app’s private storage',
    pasteKey: 'Paste your API key',
    baseUrl: 'Base URL',
    baseUrlHint: 'https://api.example.com/v1',
    model: 'Model',
    modelHint: 'Model name',
    fetchModels: 'Fetch models',
    fetchingModels: 'Fetching models…',
    modelsFetched: 'models loaded',
    testConnection: 'Test connection',
    testing: 'Testing…',
    connectionOk: 'Connection works',
    connectionFailed: 'Connection failed',
    start: 'Start',
    continueLabel: 'Continue',
    optional: 'optional',
    serverUrl: 'Server URL',
    serverUrlHint: 'http://192.168.1.10:4096',
    serverKey: 'Server key',
    projectDir: 'Project directory',
    projectDirHint: '/home/user/project',
    directNote: 'Arcode talks to your provider with the key you paste here. Nothing else is uploaded anywhere.',
    serverNote: 'Start the engine on your computer with “opencode serve --hostname 0.0.0.0” and enter its address.',
    sessions: 'Sessions',
    newChat: 'New chat',
    noSessions: 'No sessions yet',
    noSessionsSub: 'Start a chat and it will show up here.',
    settings: 'Settings',
    send: 'Send',
    stop: 'Stop',
    thinking: 'Thinking…',
    copy: 'Copy',
    copied: 'Copied',
    delete: 'Delete',
    rename: 'Rename',
    cancel: 'Cancel',
    save: 'Save',
    chooseModel: 'Choose model',
    errorPrefix: 'Error',
    exportChat: 'Copy whole chat',
    chatCopied: 'Whole chat copied',
    deleteSession: 'Delete this session?',
    appearance: 'Appearance',
    theme: 'Theme',
    language: 'Language',
    kurdish: 'Kurdish',
    english: 'English',
    connection: 'Connection',
    systemPrompt: 'System prompt',
    systemPromptHint: 'You are a helpful assistant…',
    data: 'Data',
    clearAllData: 'Delete all sessions and keys',
    clearAllConfirm: 'This removes every session, key and setting on this device. Continue?',
    about: 'About',
    aboutText: 'Arcode for Android — an open, gate-free client for the Arcode workspace and for your own model keys.',
    github: 'Project on GitHub',
    disclaimer: 'Keys never leave this device unless you point the app at your own server.',
    notConfigured: 'Add a key in Settings first.',
    emptyReply: '(empty reply)',
    typeMessage: 'Message Arcode…',
    remoteFail: 'The engine did not answer. Check the address and that “opencode serve” is running.',
    back: 'Back',
    version: 'Version',
    engine: 'Engine',
    close: 'Close',
    error: 'Error',
    newSession: 'New session',
    sessionDeleted: 'Deleted',
    noModels: 'No models found',
    you: 'You',
    arcode: 'Arcode',
    stopped: 'Stopped'
  };

  function t(lang, key) {
    var table = lang === 'ku' ? KU : EN;
    if (table[key] != null) return table[key];
    if (EN[key] != null) return EN[key];
    return key;
  }

  /* -------------------------------------------------------------- providers */

  var PRESETS = [
    {
      id: 'openai',
      kind: 'openai',
      label: 'OpenAI',
      baseUrl: 'https://api.openai.com/v1',
      models: ['gpt-4.1-mini', 'gpt-4.1', 'gpt-4o-mini', 'o4-mini']
    },
    {
      id: 'openrouter',
      kind: 'openai',
      label: 'OpenRouter',
      baseUrl: 'https://openrouter.ai/api/v1',
      models: ['anthropic/claude-sonnet-4', 'openai/gpt-4.1-mini', 'google/gemini-2.5-flash', 'deepseek/deepseek-chat']
    },
    {
      id: 'deepseek',
      kind: 'openai',
      label: 'DeepSeek',
      baseUrl: 'https://api.deepseek.com/v1',
      models: ['deepseek-chat', 'deepseek-reasoner']
    },
    {
      id: 'groq',
      kind: 'openai',
      label: 'Groq',
      baseUrl: 'https://api.groq.com/openai/v1',
      models: ['llama-3.3-70b-versatile', 'qwen/qwen3-32b', 'moonshotai/kimi-k2-instruct']
    },
    {
      id: 'anthropic',
      kind: 'anthropic',
      label: 'Anthropic',
      baseUrl: 'https://api.anthropic.com',
      models: ['claude-sonnet-4-5', 'claude-opus-4-1', 'claude-3-5-haiku-latest']
    },
    {
      id: 'gemini',
      kind: 'gemini',
      label: 'Google Gemini',
      baseUrl: 'https://generativelanguage.googleapis.com',
      models: ['gemini-2.5-flash', 'gemini-2.5-pro', 'gemini-2.0-flash']
    }
  ];

  var THEMES = ['arcode-dark', 'arcode-light', 'midnight', 'forest', 'rose', 'amoled'];

  function presetFor(id) {
    for (var i = 0; i < PRESETS.length; i += 1) {
      if (PRESETS[i].id === id) return PRESETS[i];
    }
    return PRESETS[0];
  }

  /* -------------------------------------------------------------- URL utils */

  function trimSlashes(value, side) {
    var out = String(value == null ? '' : value).trim();
    if (side === 'end') {
      while (out.length && out.charAt(out.length - 1) === '/') out = out.slice(0, -1);
    } else {
      while (out.length && out.charAt(0) === '/') out = out.slice(1);
    }
    return out;
  }

  function normalizeBaseUrl(value) {
    var out = String(value == null ? '' : value).trim();
    if (!out) return '';
    if (out.indexOf('://') === -1) out = 'http://' + out;
    while (out.length && out.charAt(out.length - 1) === '/') out = out.slice(0, -1);
    return out;
  }

  function joinUrl(base, path) {
    var left = trimSlashes(base, 'end');
    var right = trimSlashes(path, 'start');
    if (!left) return right;
    if (!right) return left;
    return left + '/' + right;
  }

  /** OpenAI-compatible servers disagree on whether `/v1` is part of the base. */
  function openAiUrl(baseUrl, leaf) {
    var base = normalizeBaseUrl(baseUrl);
    var withoutScheme = base.replace(/^[a-z]+:\/\//i, '');
    var hasPath = withoutScheme.indexOf('/') !== -1;
    return hasPath ? joinUrl(base, leaf) : joinUrl(base, 'v1/' + leaf);
  }

  function query(params) {
    var parts = [];
    Object.keys(params || {}).forEach(function (key) {
      var value = params[key];
      if (value == null || value === '') return;
      parts.push(encodeURIComponent(key) + '=' + encodeURIComponent(value));
    });
    return parts.length ? '?' + parts.join('&') : '';
  }

  /* ------------------------------------------------------------------- SSE */

  function SseParser() {
    this.events = [];
  }

  /** Feeds one response line; returns the JSON payloads it completed. */
  SseParser.prototype.push = function (line) {
    var out = [];
    var text = String(line == null ? '' : line).trim();
    if (text.indexOf('data:') !== 0) return out;
    var payload = text.slice(5).trim();
    if (!payload || payload === '[DONE]') return out;
    var decoded;
    try {
      decoded = JSON.parse(payload);
    } catch (err) {
      return out;
    }
    if (Object.prototype.toString.call(decoded) === '[object Array]') {
      decoded.forEach(function (item) {
        if (item && typeof item === 'object') out.push(item);
      });
    } else if (decoded && typeof decoded === 'object') {
      out.push(decoded);
    }
    return out;
  };

  /** Reads text deltas out of the three provider streaming shapes. */
  function deltaText(shape, event) {
    if (!event) return null;
    if (shape === 'openai') {
      var choices = event.choices;
      if (choices && choices.length) {
        var first = choices[0];
        if (first) {
          if (first.delta) {
            if (typeof first.delta.content === 'string') return first.delta.content;
            if (typeof first.delta.reasoning === 'string') return first.delta.reasoning;
          }
          if (typeof first.text === 'string') return first.text;
        }
      }
      return null;
    }
    if (shape === 'anthropic') {
      if (event.type === 'content_block_delta' && event.delta && typeof event.delta.text === 'string') {
        return event.delta.text;
      }
      return null;
    }
    if (shape === 'gemini') {
      var candidates = event.candidates;
      if (candidates && candidates.length) {
        var content = candidates[0] && candidates[0].content;
        if (content && content.parts && content.parts.length) {
          var buffer = '';
          content.parts.forEach(function (part) {
            if (part && typeof part.text === 'string') buffer += part.text;
          });
          return buffer || null;
        }
      }
      return null;
    }
    return null;
  }

  function extractApiError(body, status) {
    var raw = String(body == null ? '' : body).trim();
    if (raw) {
      try {
        var decoded = JSON.parse(raw);
        var message = messageFrom(decoded);
        if (message) return String(message).trim();
      } catch (err) {
        // Not JSON: fall through to the truncated body.
      }
      return raw.length > 400 ? raw.slice(0, 400) + '…' : raw;
    }
    return status ? 'HTTP ' + status : 'Request failed';
  }

  function messageFrom(node) {
    if (node == null) return null;
    if (typeof node === 'string') return node;
    if (Object.prototype.toString.call(node) === '[object Array]') {
      for (var i = 0; i < node.length; i += 1) {
        var found = messageFrom(node[i]);
        if (found) return found;
      }
      return null;
    }
    if (typeof node === 'object') {
      var keys = ['message', 'error', 'detail', 'error_description', 'reason'];
      for (var k = 0; k < keys.length; k += 1) {
        var value = node[keys[k]];
        if (typeof value === 'string' && value.trim()) return value;
        var nested = messageFrom(value);
        if (nested && String(nested).trim()) return nested;
      }
    }
    return null;
  }

  /* ------------------------------------------------------- request builders */

  function historyMessages(history) {
    var out = [];
    (history || []).forEach(function (message) {
      if (!message || !message.text || !String(message.text).trim()) return;
      out.push({ role: message.role === 'user' ? 'user' : 'assistant', text: String(message.text) });
    });
    return out;
  }

  function buildDirectRequest(config, history) {
    var kind = config.kind || presetFor(config.preset).kind;
    var baseUrl = normalizeBaseUrl(config.baseUrl || presetFor(config.preset).baseUrl);
    var key = String(config.apiKey || '').trim();
    var model = String(config.model || '').trim();
    var system = String(config.systemPrompt || '').trim();
    var messages = historyMessages(history);

    if (kind === 'anthropic') {
      var anthropicMessages = messages.map(function (message) {
        return { role: message.role, content: message.text };
      });
      var anthropicBody = {
        model: model,
        max_tokens: 8192,
        stream: true,
        messages: anthropicMessages
      };
      if (system) anthropicBody.system = system;
      return {
        method: 'POST',
        url: joinUrl(baseUrl, 'v1/messages'),
        headers: {
          'content-type': 'application/json',
          accept: 'text/event-stream',
          'x-api-key': key,
          'anthropic-version': '2023-06-01',
          'anthropic-dangerous-direct-browser-access': 'true'
        },
        body: JSON.stringify(anthropicBody),
        shape: 'anthropic'
      };
    }

    if (kind === 'gemini') {
      var cleanModel = model.replace(/^models\//, '');
      var contents = messages.map(function (message) {
        return {
          role: message.role === 'user' ? 'user' : 'model',
          parts: [{ text: message.text }]
        };
      });
      var geminiBody = { contents: contents };
      if (system) geminiBody.systemInstruction = { parts: [{ text: system }] };
      return {
        method: 'POST',
        url: joinUrl(
          baseUrl,
          'v1beta/models/' + encodeURIComponent(cleanModel) + ':streamGenerateContent'
        ) + query({ alt: 'sse', key: key }),
        headers: {
          'content-type': 'application/json',
          accept: 'text/event-stream'
        },
        body: JSON.stringify(geminiBody),
        shape: 'gemini'
      };
    }

    var openAiMessages = messages.map(function (message) {
      return { role: message.role, content: message.text };
    });
    if (system) openAiMessages.unshift({ role: 'system', content: system });
    var headers = {
      'content-type': 'application/json',
      accept: 'text/event-stream'
    };
    if (key) headers.authorization = 'Bearer ' + key;
    return {
      method: 'POST',
      url: openAiUrl(baseUrl, 'chat/completions'),
      headers: headers,
      body: JSON.stringify({ model: model, stream: true, messages: openAiMessages }),
      shape: 'openai'
    };
  }

  function modelsRequest(config) {
    var kind = config.kind || presetFor(config.preset).kind;
    var baseUrl = normalizeBaseUrl(config.baseUrl || presetFor(config.preset).baseUrl);
    var key = String(config.apiKey || '').trim();
    if (kind === 'anthropic') {
      return {
        method: 'GET',
        url: joinUrl(baseUrl, 'v1/models'),
        headers: {
          accept: 'application/json',
          'x-api-key': key,
          'anthropic-version': '2023-06-01',
          'anthropic-dangerous-direct-browser-access': 'true'
        }
      };
    }
    if (kind === 'gemini') {
      return {
        method: 'GET',
        url: joinUrl(baseUrl, 'v1beta/models') + query({ key: key }),
        headers: { accept: 'application/json' }
      };
    }
    var headers = { accept: 'application/json' };
    if (key) headers.authorization = 'Bearer ' + key;
    return { method: 'GET', url: openAiUrl(baseUrl, 'models'), headers: headers };
  }

  function parseModels(kind, body) {
    var out = [];
    var decoded;
    try {
      decoded = JSON.parse(body || '');
    } catch (err) {
      return out;
    }
    if (!decoded || typeof decoded !== 'object') return out;
    if (Object.prototype.toString.call(decoded.data) === '[object Array]') {
      decoded.data.forEach(function (item) {
        if (item && typeof item.id === 'string') out.push(item.id);
      });
    } else if (Object.prototype.toString.call(decoded.models) === '[object Array]') {
      decoded.models.forEach(function (item) {
        if (!item || typeof item.name !== 'string') return;
        var methods = item.supportedGenerationMethods;
        var supportsChat = Object.prototype.toString.call(methods) !== '[object Array]' ||
          methods.indexOf('generateContent') !== -1;
        if (supportsChat) out.push(item.name.replace(/^models\//, ''));
      });
    }
    out.sort();
    return out;
  }

  /* ------------------------------------------------- Arcode / OpenCode API */

  function engineHeaders(serverKey) {
    var headers = { accept: 'application/json' };
    if (serverKey && String(serverKey).trim()) headers['x-arcode-key'] = String(serverKey).trim();
    return headers;
  }

  function envelope(payload) {
    if (payload && typeof payload === 'object' && payload.data != null) return payload.data;
    return payload;
  }

  function asList(payload) {
    var data = envelope(payload);
    if (Object.prototype.toString.call(data) === '[object Array]') return data;
    if (data && typeof data === 'object') {
      var keys = ['sessions', 'messages', 'items', 'projects', 'models'];
      for (var i = 0; i < keys.length; i += 1) {
        if (Object.prototype.toString.call(data[keys[i]]) === '[object Array]') return data[keys[i]];
      }
    }
    return [];
  }

  function engineMessageText(item) {
    if (!item || typeof item !== 'object') return '';
    if (Object.prototype.toString.call(item.parts) === '[object Array]' && item.parts.length) {
      var chunks = [];
      item.parts.forEach(function (part) {
        if (!part) return;
        if (typeof part.text === 'string' && part.text.trim()) chunks.push(part.text);
        else if (typeof part.content === 'string' && part.content.trim()) chunks.push(part.content);
      });
      if (chunks.length) return chunks.join('\n\n');
    }
    if (typeof item.content === 'string' && item.content.trim()) return item.content;
    if (Object.prototype.toString.call(item.content) === '[object Array]') {
      var texts = [];
      item.content.forEach(function (entry) {
        if (typeof entry === 'string') texts.push(entry);
        else if (entry && typeof entry.text === 'string') texts.push(entry.text);
      });
      if (texts.length) return texts.join('\n\n');
    }
    if (typeof item.text === 'string') return item.text;
    return '';
  }

  function engineMessageRole(item) {
    if (!item || typeof item !== 'object') return 'assistant';
    if (typeof item.role === 'string' && item.role) return item.role === 'user' ? 'user' : 'assistant';
    if (item.info && typeof item.info.role === 'string') {
      return item.info.role === 'user' ? 'user' : 'assistant';
    }
    return 'assistant';
  }

  function engineMessages(payload) {
    return asList(payload).map(function (item) {
      return { role: engineMessageRole(item), text: engineMessageText(item) };
    }).filter(function (message) {
      return message.text && message.text.trim();
    });
  }

  function sessionRequest(method, url, serverKey, body) {
    return {
      method: method,
      url: url,
      headers: engineHeaders(serverKey),
      body: body == null ? null : JSON.stringify(body)
    };
  }

  function engineApi(serverUrl, serverKey, directory) {
    var base = normalizeBaseUrl(serverUrl);
    var dir = String(directory || '').trim();
    var locQuery = dir ? query({ 'location[directory]': dir }) : '';
    return {
      info: sessionRequest('GET', joinUrl(base, 'api/info'), serverKey),
      sessions: sessionRequest('GET', joinUrl(base, 'api/session') + locQuery, serverKey),
      models: sessionRequest('GET', joinUrl(base, 'api/model') + locQuery, serverKey),
      createSession: function (title) {
        var body = { title: title };
        if (dir) body.location = { directory: dir };
        return sessionRequest('POST', joinUrl(base, 'api/session'), serverKey, body);
      },
      messages: function (sessionId) {
        return sessionRequest(
          'GET',
          joinUrl(base, 'api/session/' + encodeURIComponent(sessionId) + '/message') +
            query({ limit: '200', order: 'asc' }),
          serverKey
        );
      },
      prompt: function (sessionId, text) {
        return sessionRequest(
          'POST',
          joinUrl(base, 'api/session/' + encodeURIComponent(sessionId) + '/prompt'),
          serverKey,
          { text: text, resume: true }
        );
      }
    };
  }

  /* -------------------------------------------------------------- Markdown */

  function escapeHtml(text) {
    return String(text == null ? '' : text)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  /** Splits a reply into renderable blocks (fences, headings, lists, quotes). */
  function parseMarkdown(source) {
    var lines = String(source == null ? '' : source).replace(/\r\n/g, '\n').split('\n');
    var blocks = [];
    var paragraph = [];
    var index = 0;

    function flushParagraph() {
      var text = paragraph.join('\n').trim();
      if (text) blocks.push({ type: 'paragraph', text: text });
      paragraph = [];
    }

    while (index < lines.length) {
      var line = lines[index];
      var trimmed = line.trim();

      if (/^```/.test(trimmed)) {
        flushParagraph();
        var lang = trimmed.slice(3).trim();
        var code = [];
        index += 1;
        while (index < lines.length && !/^```/.test(lines[index].trim())) {
          code.push(lines[index]);
          index += 1;
        }
        index += 1;
        blocks.push({ type: 'code', text: code.join('\n'), lang: lang || '' });
        continue;
      }

      if (!trimmed) {
        flushParagraph();
        index += 1;
        continue;
      }

      var heading = /^(#{1,6})\s+(.*)$/.exec(trimmed);
      if (heading) {
        flushParagraph();
        blocks.push({ type: 'heading', level: heading[1].length, text: heading[2].trim() });
        index += 1;
        continue;
      }

      if (trimmed.charAt(0) === '>') {
        flushParagraph();
        var quoted = [];
        while (index < lines.length && lines[index].trim().charAt(0) === '>') {
          quoted.push(lines[index].trim().replace(/^>\s?/, ''));
          index += 1;
        }
        blocks.push({ type: 'quote', text: quoted.join('\n') });
        continue;
      }

      var bullet = /^[-*+]\s+/.test(trimmed);
      var ordered = /^\d+[.)]\s+/.test(trimmed);
      if (bullet || ordered) {
        flushParagraph();
        var items = [];
        while (index < lines.length) {
          var current = lines[index].trim();
          if (ordered && /^\d+[.)]\s+/.test(current)) {
            items.push(current.replace(/^\d+[.)]\s+/, ''));
            index += 1;
          } else if (!ordered && /^[-*+]\s+/.test(current)) {
            items.push(current.replace(/^[-*+]\s+/, ''));
            index += 1;
          } else {
            break;
          }
        }
        blocks.push({ type: ordered ? 'ordered' : 'bullets', items: items });
        continue;
      }

      paragraph.push(trimmed);
      index += 1;
    }

    flushParagraph();
    return blocks;
  }

  /** Escapes, then applies the inline styles a model reply actually uses. */
  function inlineHtml(text) {
    var safe = escapeHtml(text);
    safe = safe.replace(/`([^`\n]+)`/g, '<code>$1</code>');
    safe = safe.replace(/\*\*([^*\n]+)\*\*/g, '<strong>$1</strong>');
    safe = safe.replace(/__([^_\n]+)__/g, '<strong>$1</strong>');
    safe = safe.replace(/\*([^*\n]+)\*/g, '<em>$1</em>');
    safe = safe.replace(/_([^_\n]+)_/g, '<em>$1</em>');
    return safe.replace(/\n/g, '<br>');
  }

  function markdownToHtml(source) {
    var blocks = parseMarkdown(source);
    if (!blocks.length) return '';
    return blocks.map(function (block) {
      if (block.type === 'code') {
        return '<div class="code-block" data-code="' + escapeHtml(block.text) + '">' +
          '<div class="code-head"><span>' + escapeHtml(block.lang || 'code') + '</span>' +
          '<button class="code-copy" type="button">' + '⧉' + '</button></div>' +
          '<pre dir="ltr"><code>' + escapeHtml(block.text) + '</code></pre></div>';
      }
      if (block.type === 'heading') {
        var level = Math.min(3, Math.max(1, block.level));
        return '<h' + level + '>' + inlineHtml(block.text) + '</h' + level + '>';
      }
      if (block.type === 'quote') {
        return '<blockquote>' + inlineHtml(block.text) + '</blockquote>';
      }
      if (block.type === 'bullets' || block.type === 'ordered') {
        var tag = block.type === 'ordered' ? 'ol' : 'ul';
        return '<' + tag + '>' + block.items.map(function (item) {
          return '<li>' + inlineHtml(item) + '</li>';
        }).join('') + '</' + tag + '>';
      }
      return '<p>' + inlineHtml(block.text) + '</p>';
    }).join('');
  }

  /* ----------------------------------------------------------------- misc */

  function titleFromText(text) {
    var clean = String(text == null ? '' : text).replace(/\s+/g, ' ').trim();
    if (!clean) return '';
    return clean.length > 42 ? clean.slice(0, 42) + '…' : clean;
  }

  function relativeTime(timestamp, lang) {
    var then = Number(timestamp) || 0;
    var seconds = Math.max(0, Math.floor((Date.now() - then) / 1000));
    var kurdish = lang === 'ku';
    if (seconds < 60) return kurdish ? 'ئێستا' : 'now';
    if (seconds < 3600) {
      var minutes = Math.floor(seconds / 60);
      return kurdish ? minutes + ' خولەک لەمەوپێش' : minutes + 'm ago';
    }
    if (seconds < 86400) {
      var hours = Math.floor(seconds / 3600);
      return kurdish ? hours + ' کاتژمێر لەمەوپێش' : hours + 'h ago';
    }
    var days = Math.floor(seconds / 86400);
    if (days < 30) return kurdish ? days + ' ڕۆژ لەمەوپێش' : days + 'd ago';
    var date = new Date(then);
    var month = String(date.getMonth() + 1).padStart(2, '0');
    var day = String(date.getDate()).padStart(2, '0');
    return date.getFullYear() + '-' + month + '-' + day;
  }

  function newId(prefix) {
    return (prefix || 'id') + '-' + Date.now().toString(36) + '-' +
      Math.floor(Math.random() * 1e9).toString(36);
  }

  function defaultState() {
    return {
      version: 1,
      lang: 'ku',
      theme: 'arcode-dark',
      mode: 'direct',
      preset: 'openai',
      baseUrl: PRESETS[0].baseUrl,
      apiKey: '',
      model: PRESETS[0].models[0],
      systemPrompt: '',
      serverUrl: '',
      serverKey: '',
      projectDir: '',
      onboarded: false,
      sessions: [],
      currentId: null
    };
  }

  /** Migrates anything that came back from storage into a usable state. */
  function normalizeState(raw) {
    var base = defaultState();
    if (!raw || typeof raw !== 'object') return base;
    Object.keys(base).forEach(function (key) {
      if (raw[key] !== undefined) base[key] = raw[key];
    });
    if (THEMES.indexOf(base.theme) === -1) base.theme = 'arcode-dark';
    if (base.lang !== 'ku' && base.lang !== 'en') base.lang = 'ku';
    if (base.mode !== 'server') base.mode = 'direct';
    if (!presetFor(base.preset)) base.preset = 'openai';
    if (Object.prototype.toString.call(base.sessions) !== '[object Array]') base.sessions = [];
    base.sessions = base.sessions.filter(function (session) {
      return session && typeof session === 'object' && session.id;
    }).map(function (session) {
      var copy = {
        id: String(session.id),
        title: typeof session.title === 'string' ? session.title : '',
        updated: Number(session.updated) || Date.now(),
        remoteId: session.remoteId || null,
        messages: Object.prototype.toString.call(session.messages) === '[object Array]'
          ? session.messages.filter(function (message) {
            return message && typeof message === 'object';
          }).map(function (message) {
            return {
              id: String(message.id || newId('m')),
              role: message.role === 'user' ? 'user' : 'assistant',
              text: typeof message.text === 'string' ? message.text : '',
              error: message.error === true
            };
          })
          : []
      };
      return copy;
    });
    return base;
  }

  return {
    I18N: { ku: KU, en: EN },
    t: t,
    PRESETS: PRESETS,
    THEMES: THEMES,
    presetFor: presetFor,
    normalizeBaseUrl: normalizeBaseUrl,
    joinUrl: joinUrl,
    openAiUrl: openAiUrl,
    query: query,
    SseParser: SseParser,
    deltaText: deltaText,
    extractApiError: extractApiError,
    buildDirectRequest: buildDirectRequest,
    modelsRequest: modelsRequest,
    parseModels: parseModels,
    engineApi: engineApi,
    engineMessages: engineMessages,
    asList: asList,
    envelope: envelope,
    parseMarkdown: parseMarkdown,
    inlineHtml: inlineHtml,
    markdownToHtml: markdownToHtml,
    escapeHtml: escapeHtml,
    titleFromText: titleFromText,
    relativeTime: relativeTime,
    newId: newId,
    defaultState: defaultState,
    normalizeState: normalizeState
  };
});
