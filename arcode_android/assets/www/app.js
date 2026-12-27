/*
 * Arcode Mobile — UI layer.
 * All model/engine work happens here in JavaScript; the native side only
 * performs HTTP, persistence and clipboard calls (window.ArcodeNative).
 */
(function () {
  'use strict';

  var C = window.ArcodeCore;
  var native = window.ArcodeNative || null;
  var REPO_URL = 'https://github.com/Yusfkarim/yousf666';
  var THEME_LABELS = {
    'arcode-dark': { ku: 'تاریکی ئارکۆد', en: 'Arcode dark' },
    'arcode-light': { ku: 'ڕووناکی ئارکۆد', en: 'Arcode light' },
    midnight: { ku: 'شەوانە', en: 'Midnight' },
    forest: { ku: 'دارستان', en: 'Forest' },
    rose: { ku: 'گۆڵابی', en: 'Rosé' },
    amoled: { ku: 'ڕەسی ڕەش', en: 'AMOLED' }
  };

  var state = C.defaultState();
  var view = 'home';
  var appInfo = {};
  var job = null;
  var handlers = {};
  var ui = {
    showKey: false,
    testBusy: false,
    testStatus: null,
    modelsBusy: false,
    modelsStatus: null,
    models: []
  };
  var sheetOpen = false;
  var saveTimer = null;
  var toastTimer = null;
  var booted = false;

  /* ------------------------------------------------------------- utilities */

  function t(key) {
    return C.t(state.lang, key);
  }

  function el(id) {
    return document.getElementById(id);
  }

  function esc(value) {
    return C.escapeHtml(value);
  }

  function dir() {
    return state.lang === 'ku' ? 'rtl' : 'ltr';
  }

  function backGlyph() {
    return state.lang === 'ku' ? '→' : '←';
  }

  function hasNative() {
    return !!(native && native.request);
  }

  function sessionById(id) {
    for (var i = 0; i < state.sessions.length; i += 1) {
      if (state.sessions[i].id === id) return state.sessions[i];
    }
    return null;
  }

  function currentSession() {
    return sessionById(state.currentId);
  }

  function sortedSessions() {
    return state.sessions.slice().sort(function (a, b) {
      return (b.updated || 0) - (a.updated || 0);
    });
  }

  function save() {
    if (saveTimer) clearTimeout(saveTimer);
    saveTimer = setTimeout(saveNow, 250);
  }

  function saveNow() {
    saveTimer = null;
    var text = JSON.stringify(state);
    if (native && native.saveState) {
      try {
        native.saveState(text);
        return;
      } catch (error) {
        showFatal('saveState: ' + error.message);
      }
    }
    try {
      window.localStorage.setItem('arcode.state', text);
    } catch (error) {
      // Storage may be unavailable; the session still works in memory.
    }
  }

  function toast(text) {
    var node = el('toast');
    if (!node) return;
    node.textContent = text;
    node.classList.add('show');
    if (toastTimer) clearTimeout(toastTimer);
    toastTimer = setTimeout(function () {
      node.classList.remove('show');
    }, 1600);
  }

  function showFatal(text) {
    var node = el('fatal');
    if (!node) return;
    node.textContent = String(text);
    node.classList.add('show');
  }

  function copyText(text) {
    var value = String(text == null ? '' : text);
    if (native && native.copy) {
      try {
        native.copy(value);
        return;
      } catch (error) {
        // Fall through to the DOM based clipboard below.
      }
    }
    try {
      var area = document.createElement('textarea');
      area.value = value;
      area.style.position = 'fixed';
      area.style.opacity = '0';
      document.body.appendChild(area);
      area.select();
      document.execCommand('copy');
      document.body.removeChild(area);
    } catch (error) {
      showFatal('copy: ' + error.message);
    }
  }

  /* ------------------------------------------------------------ native net */

  window.arcodeEmit = function (type, payload) {
    if (type !== 'net') return;
    var data;
    try {
      data = JSON.parse(payload);
    } catch (error) {
      return;
    }
    var handler = handlers[data.id];
    if (!handler) return;
    try {
      if (data.kind === 'response') {
        delete handlers[data.id];
        if (handler.onResponse) handler.onResponse(data.status, data.body);
      } else if (data.kind === 'open') {
        if (handler.onOpen) handler.onOpen(data.status);
      } else if (data.kind === 'line') {
        if (handler.onLine) handler.onLine(data.line);
      } else if (data.kind === 'end') {
        delete handlers[data.id];
        if (handler.onEnd) handler.onEnd();
      } else if (data.kind === 'error') {
        delete handlers[data.id];
        if (handler.onError) handler.onError(data.body, data.status);
      }
    } catch (error) {
      showFatal('emit: ' + error.message);
    }
  };

  function requestJsonBody(request) {
    return request.body == null ? null : request.body;
  }

  function httpRequest(request) {
    return new Promise(function (resolve) {
      var id = C.newId('rq');
      var settled = false;
      function settle(result) {
        if (settled) return;
        settled = true;
        delete handlers[id];
        resolve(result);
      }
      handlers[id] = {
        onResponse: function (status, body) {
          settle({ status: status, body: body });
        },
        onError: function (body, status) {
          settle({ status: status || 0, body: body });
        }
      };
      if (hasNative()) {
        try {
          native.request(id, request.method, request.url,
            JSON.stringify(request.headers || {}), requestJsonBody(request));
        } catch (error) {
          settle({ status: 0, body: String(error.message || error) });
        }
        return;
      }
      fetchRequest(request).then(settle);
    });
  }

  function fetchRequest(request) {
    return fetch(request.url, {
      method: request.method,
      headers: request.headers || {},
      body: request.body == null ? undefined : request.body
    }).then(function (response) {
      return response.text().then(function (text) {
        return { status: response.status, body: text };
      });
    }).catch(function (error) {
      return { status: 0, body: String((error && error.message) || error) };
    });
  }

  function httpStream(request, onLine, onEnd, onError) {
    var id = C.newId('st');
    handlers[id] = {
      onLine: onLine,
      onEnd: function () {
        delete handlers[id];
        onEnd();
      },
      onError: function (body, status) {
        delete handlers[id];
        onError(body, status);
      }
    };
    if (hasNative()) {
      try {
        native.stream(id, request.method, request.url,
          JSON.stringify(request.headers || {}), requestJsonBody(request));
      } catch (error) {
        delete handlers[id];
        onError(String(error.message || error), 0);
      }
      return id;
    }
    fetchStreamFallback(id, request, onLine, onEnd, onError);
    return id;
  }

  /** Browser-only fallback so the UI stays testable outside a WebView. */
  function fetchStreamFallback(id, request, onLine, onEnd, onError) {
    fetch(request.url, {
      method: request.method,
      headers: request.headers || {},
      body: request.body == null ? undefined : request.body
    }).then(function (response) {
      if (!response.ok) {
        return response.text().then(function (text) {
          delete handlers[id];
          onError(text, response.status);
        });
      }
      if (!response.body || !response.body.getReader) {
        return response.text().then(function (text) {
          text.split('\n').forEach(onLine);
          delete handlers[id];
          onEnd();
        });
      }
      var reader = response.body.getReader();
      var decoder = new TextDecoder();
      var buffer = '';
      function pump() {
        return reader.read().then(function (chunk) {
          if (chunk.done) {
            delete handlers[id];
            onEnd();
            return null;
          }
          buffer += decoder.decode(chunk.value, { stream: true });
          var lines = buffer.split('\n');
          buffer = lines.pop();
          lines.forEach(function (line) {
            onLine(line.replace(/\r$/, ''));
          });
          return pump();
        });
      }
      return pump();
    }).catch(function (error) {
      delete handlers[id];
      onError(String((error && error.message) || error), 0);
    });
  }

  /* --------------------------------------------------------------- helpers */

  function configFromState() {
    var preset = C.presetFor(state.preset);
    return {
      preset: preset.id,
      kind: preset.kind,
      baseUrl: state.baseUrl || preset.baseUrl,
      apiKey: state.apiKey || '',
      model: state.model || '',
      systemPrompt: state.systemPrompt || ''
    };
  }

  function canStart() {
    if (state.mode === 'server') return !!(state.serverUrl || '').trim();
    var config = configFromState();
    if (!config.baseUrl || !config.model) return false;
    if (config.kind !== 'openai' && !config.apiKey) return false;
    return true;
  }

  /** Keeps the onboarding button honest while fields are being typed into. */
  function syncStartButton() {
    var button = document.querySelector('[data-action="onboarding-start"]');
    if (!button) return;
    if (canStart()) button.removeAttribute('disabled');
    else button.setAttribute('disabled', 'disabled');
  }

  function connectionSummary() {
    if (state.mode === 'server') {
      return state.serverUrl ? state.serverUrl : t('modeServer');
    }
    return C.presetFor(state.preset).label + ' · ' + (state.model || '—');
  }

  function scrollChatToEnd(animate) {
    var node = el('messages');
    if (!node) return;
    if (animate && typeof node.scrollTo === 'function') {
      node.scrollTo({ top: node.scrollHeight, behavior: 'smooth' });
    } else {
      node.scrollTop = node.scrollHeight;
    }
  }

  function sleep(ms) {
    return new Promise(function (resolve) {
      setTimeout(resolve, ms);
    });
  }

  /* ---------------------------------------------------------------- render */

  function render() {
    document.documentElement.lang = state.lang;
    document.documentElement.dir = dir();
    document.documentElement.dataset.theme = state.theme;

    if (!state.onboarded) view = 'onboarding';
    if (view === 'chat' && !currentSession()) view = 'home';
    if (view === 'settings' && !state.onboarded) view = 'onboarding';

    var names = ['onboarding', 'home', 'chat', 'settings'];
    for (var i = 0; i < names.length; i += 1) {
      var node = el('view-' + names[i]);
      if (!node) continue;
      if (names[i] === view) node.classList.add('active');
      else node.classList.remove('active');
    }

    if (view === 'onboarding') el('view-onboarding').innerHTML = onboardingHtml();
    if (view === 'home') el('view-home').innerHTML = homeHtml();
    if (view === 'chat') el('view-chat').innerHTML = chatHtml();
    if (view === 'settings') el('view-settings').innerHTML = settingsHtml();
  }

  /* ------------------------------------------------------------- fragments */

  function statusHtml(status) {
    if (!status || !status.text) return '';
    return '<div class="status ' + (status.ok ? 'ok' : 'bad') + '">' + esc(status.text) + '</div>';
  }

  function modeCardsHtml() {
    var direct = state.mode !== 'server';
    return '' +
      '<div class="mode-card' + (direct ? ' selected' : '') + '" data-action="set-mode" data-value="direct">' +
        '<span class="glyph">🔑</span>' +
        '<span><span class="name">' + esc(t('modeDirect')) + '</span>' +
        '<span class="sub">' + esc(t('modeDirectSub')) + '</span></span>' +
      '</div>' +
      '<div class="mode-card' + (direct ? '' : ' selected') + '" data-action="set-mode" data-value="server">' +
        '<span class="glyph">🖥</span>' +
        '<span><span class="name">' + esc(t('modeServer')) + '</span>' +
        '<span class="sub">' + esc(t('modeServerSub')) + '</span></span>' +
      '</div>';
  }

  function presetChipsHtml() {
    return C.PRESETS.map(function (preset) {
      return '<button class="chip' + (state.preset === preset.id ? ' selected' : '') + '"' +
        ' data-action="set-preset" data-value="' + esc(preset.id) + '">' + esc(preset.label) + '</button>';
    }).join('');
  }

  function modelChipsHtml() {
    var preset = C.presetFor(state.preset);
    var models = ui.models.length ? ui.models : preset.models;
    return '<div class="chips" style="margin-top:8px">' + models.slice(0, 24).map(function (name) {
      return '<button class="chip small' + (state.model === name ? ' selected' : '') + '"' +
        ' data-action="set-model" data-value="' + esc(name) + '">' + esc(name) + '</button>';
    }).join('') + '</div>';
  }

  function apiKeyFieldHtml() {
    return '' +
      '<div class="field">' +
        '<span class="label">' + esc(t('apiKey')) + '</span>' +
        '<div class="row">' +
          '<input class="ltr" type="' + (ui.showKey ? 'text' : 'password') + '" data-field="apiKey"' +
            ' value="' + esc(state.apiKey) + '" placeholder="' + esc(t('pasteKey')) + '"' +
            ' autocapitalize="off" autocorrect="off" spellcheck="false">' +
          '<button class="chip" data-action="toggle-key" style="flex:0 0 auto">' + (ui.showKey ? '⦸' : '👁') + '</button>' +
        '</div>' +
        '<p class="hint">' + esc(t('apiKeyHint')) + '</p>' +
      '</div>';
  }

  function directFormHtml() {
    return '' +
      '<div class="card">' +
        '<h2>' + esc(t('provider')) + '</h2>' +
        '<div class="chips">' + presetChipsHtml() + '</div>' +
        apiKeyFieldHtml() +
        '<div class="field"><span class="label">' + esc(t('baseUrl')) + '</span>' +
          '<input class="ltr" data-field="baseUrl" value="' + esc(state.baseUrl) + '"' +
            ' placeholder="' + esc(t('baseUrlHint')) + '" autocapitalize="off" autocorrect="off" spellcheck="false">' +
        '</div>' +
        '<div class="field"><span class="label">' + esc(t('model')) + '</span>' +
          '<div class="row">' +
            '<input class="ltr" data-field="model" value="' + esc(state.model) + '"' +
              ' placeholder="' + esc(t('modelHint')) + '" autocapitalize="off" autocorrect="off" spellcheck="false">' +
            '<button class="chip" data-action="fetch-models" style="flex:0 0 auto">' +
              (ui.modelsBusy ? '…' : '⤓') + '</button>' +
          '</div>' +
        '</div>' +
        modelChipsHtml() +
        statusHtml(ui.modelsStatus) +
        '<p class="hint">' + esc(t('directNote')) + '</p>' +
      '</div>';
  }

  function serverFormHtml() {
    return '' +
      '<div class="card">' +
        '<h2>' + esc(t('connection')) + '</h2>' +
        '<div class="field"><span class="label">' + esc(t('serverUrl')) + '</span>' +
          '<input class="ltr" data-field="serverUrl" value="' + esc(state.serverUrl) + '"' +
            ' placeholder="' + esc(t('serverUrlHint')) + '" autocapitalize="off" autocorrect="off" spellcheck="false">' +
        '</div>' +
        '<div class="field"><span class="label">' + esc(t('serverKey')) + ' · ' + esc(t('optional')) + '</span>' +
          '<input class="ltr" type="password" data-field="serverKey" value="' + esc(state.serverKey) + '"' +
            ' autocapitalize="off" autocorrect="off" spellcheck="false">' +
        '</div>' +
        '<div class="field"><span class="label">' + esc(t('projectDir')) + ' · ' + esc(t('optional')) + '</span>' +
          '<input class="ltr" data-field="projectDir" value="' + esc(state.projectDir) + '"' +
            ' placeholder="' + esc(t('projectDirHint')) + '" autocapitalize="off" autocorrect="off" spellcheck="false">' +
        '</div>' +
        '<p class="hint">' + esc(t('serverNote')) + '</p>' +
      '</div>';
  }

  function onboardingHtml() {
    return '' +
      '<div class="scroll padded">' +
        '<div class="hero">' +
          '<div class="mark">A</div>' +
          '<h1>' + esc(t('welcome')) + '</h1>' +
          '<p>' + esc(t('welcomeSub')) + '</p>' +
        '</div>' +
        '<div class="card">' +
          '<h2>' + esc(t('chooseMode')) + '</h2>' +
          modeCardsHtml() +
        '</div>' +
        (state.mode === 'server' ? serverFormHtml() : directFormHtml()) +
        statusHtml(ui.testStatus) +
        '<div class="row" style="margin-top:12px">' +
          '<button class="ghost" data-action="test-connection">' +
            esc(ui.testBusy ? t('testing') : t('testConnection')) + '</button>' +
        '</div>' +
        '<div style="margin-top:10px">' +
          '<button class="primary" data-action="onboarding-start"' + (canStart() ? '' : ' disabled') + '>' +
            esc(t('start')) + '</button>' +
        '</div>' +
        '<p class="hint" style="text-align:center">' + esc(t('disclaimer')) + '</p>' +
      '</div>';
  }

  function sessionHtml(session) {
    var preview = '';
    for (var i = session.messages.length - 1; i >= 0; i -= 1) {
      if (session.messages[i].text) {
        preview = session.messages[i].text.replace(/\s+/g, ' ').trim();
        break;
      }
    }
    return '' +
      '<div class="session" data-action="open-session" data-value="' + esc(session.id) + '">' +
        '<div class="body">' +
          '<div class="name">' + esc(session.title || t('newChat')) + '</div>' +
          (preview ? '<div class="preview">' + esc(preview) + '</div>' : '') +
          '<div class="meta">' + esc(session.messages.length + ' · ' + C.relativeTime(session.updated, state.lang)) + '</div>' +
        '</div>' +
        '<span class="icon-btn" data-action="session-menu" data-value="' + esc(session.id) + '">⋯</span>' +
      '</div>';
  }

  function homeHtml() {
    var sessions = sortedSessions();
    return '' +
      '<div class="bar">' +
        '<div class="mark">A</div>' +
        '<div class="titles">' +
          '<div class="title">' + esc(t('appName')) + '</div>' +
          '<div class="subtitle">' + esc(connectionSummary()) + '</div>' +
        '</div>' +
        '<button class="icon-btn" data-action="open-settings">⚙</button>' +
      '</div>' +
      '<div class="scroll">' +
        (sessions.length
          ? sessions.map(sessionHtml).join('')
          : '<div class="empty"><div><div class="mark">A</div>' +
            '<h2>' + esc(t('noSessions')) + '</h2>' +
            '<p>' + esc(t('noSessionsSub')) + '</p></div></div>') +
      '</div>' +
      '<div style="padding:0 14px calc(14px + env(safe-area-inset-bottom,0px))">' +
        '<button class="primary" data-action="new-chat">＋ ' + esc(t('newChat')) + '</button>' +
      '</div>';
  }

  function messageHtml(message, index) {
    if (message.role === 'user') {
      return '<div class="msg user">' + esc(message.text) + '</div>';
    }
    var streaming = !!(job && job.assistant === message);
    var classes = 'msg assistant' + (message.error ? ' error' : '');
    var inner;
    if (message.error) {
      inner = '<div class="err-tag">⚠ ' + esc(t('errorPrefix')) + '</div>' + esc(message.text);
      return '<div class="' + classes + '">' + inner + '</div>';
    }
    if (streaming && !message.text) {
      return '<div class="' + classes + '"><div class="typing">' +
        '<span class="spinner"></span>' + esc(t('thinking')) + '</div></div>';
    }
    inner = '<div class="markdown"' + (streaming ? ' id="streaming-body"' : '') + '>' +
      C.markdownToHtml(message.text) + '</div>';
    if (streaming) inner += '<span class="cursor"></span>';
    return '<div class="' + classes + '" data-index="' + index + '">' + inner + '</div>';
  }

  function chatHtml() {
    var session = currentSession();
    if (!session) return '';
    var messages = session.messages.map(messageHtml).join('');
    return '' +
      '<div class="bar">' +
        '<button class="icon-btn" data-action="go-home">' + backGlyph() + '</button>' +
        '<div class="titles">' +
          '<div class="title">' + esc(session.title || t('newChat')) + '</div>' +
          '<div class="subtitle">' + esc(connectionSummary()) + '</div>' +
        '</div>' +
        '<button class="icon-btn" data-action="open-model-sheet">◈</button>' +
        '<button class="icon-btn" data-action="session-menu" data-value="' + esc(session.id) + '">⋯</button>' +
      '</div>' +
      '<div class="messages" id="messages">' + messages + '</div>' +
      '<div class="composer">' +
        '<div class="grow"><textarea data-role="composer" rows="1" placeholder="' +
          esc(t('typeMessage')) + '"></textarea></div>' +
        (job
          ? '<button class="send stop" data-action="stop">■</button>'
          : '<button class="send go" data-action="send">↑</button>') +
      '</div>';
  }

  function settingsHtml() {
    var direct = state.mode !== 'server';
    var engineLabel = appInfo.version ? 'Arcode ' + appInfo.version : 'Arcode';
    return '' +
      '<div class="bar">' +
        '<button class="icon-btn" data-action="go-home">' + backGlyph() + '</button>' +
        '<div class="titles"><div class="title">' + esc(t('settings')) + '</div></div>' +
      '</div>' +
      '<div class="scroll padded">' +
        '<div class="card">' +
          '<h2>' + esc(t('appearance')) + '</h2>' +
          '<div class="section-title">' + esc(t('theme')) + '</div>' +
          '<div class="chips">' + C.THEMES.map(function (theme) {
            var label = THEME_LABELS[theme] || { ku: theme, en: theme };
            return '<button class="chip' + (state.theme === theme ? ' selected' : '') + '"' +
              ' data-action="set-theme" data-value="' + theme + '">' +
              esc(state.lang === 'ku' ? label.ku : label.en) + '</button>';
          }).join('') + '</div>' +
          '<div class="section-title">' + esc(t('language')) + '</div>' +
          '<div class="chips">' +
            '<button class="chip' + (state.lang === 'ku' ? ' selected' : '') + '" data-action="set-lang" data-value="ku">' +
              esc(t('kurdish')) + '</button>' +
            '<button class="chip' + (state.lang === 'en' ? ' selected' : '') + '" data-action="set-lang" data-value="en">' +
              esc(t('english')) + '</button>' +
          '</div>' +
        '</div>' +
        '<div class="card">' +
          '<h2>' + esc(t('connection')) + '</h2>' +
          modeCardsHtml() +
          (direct
            ? '<div class="chips">' + presetChipsHtml() + '</div>' +
              apiKeyFieldHtml() +
              '<div class="field"><span class="label">' + esc(t('baseUrl')) + '</span>' +
                '<input class="ltr" data-field="baseUrl" value="' + esc(state.baseUrl) + '" autocapitalize="off" autocorrect="off" spellcheck="false">' +
              '</div>' +
              '<div class="field"><span class="label">' + esc(t('model')) + '</span>' +
                '<div class="row">' +
                  '<input class="ltr" data-field="model" value="' + esc(state.model) + '" autocapitalize="off" autocorrect="off" spellcheck="false">' +
                  '<button class="chip" data-action="fetch-models" style="flex:0 0 auto">' + (ui.modelsBusy ? '…' : '⤓') + '</button>' +
                '</div>' +
              '</div>' +
              modelChipsHtml() +
              '<div class="field"><span class="label">' + esc(t('systemPrompt')) + '</span>' +
                '<textarea rows="2" data-field="systemPrompt" placeholder="' + esc(t('systemPromptHint')) + '">' +
                  esc(state.systemPrompt) + '</textarea>' +
              '</div>' +
              statusHtml(ui.modelsStatus)
            : '<div class="field"><span class="label">' + esc(t('serverUrl')) + '</span>' +
                '<input class="ltr" data-field="serverUrl" value="' + esc(state.serverUrl) + '" placeholder="' + esc(t('serverUrlHint')) + '" autocapitalize="off" autocorrect="off" spellcheck="false">' +
              '</div>' +
              '<div class="field"><span class="label">' + esc(t('serverKey')) + '</span>' +
                '<input class="ltr" type="password" data-field="serverKey" value="' + esc(state.serverKey) + '" autocapitalize="off" autocorrect="off" spellcheck="false">' +
              '</div>' +
              '<div class="field"><span class="label">' + esc(t('projectDir')) + '</span>' +
                '<input class="ltr" data-field="projectDir" value="' + esc(state.projectDir) + '" placeholder="' + esc(t('projectDirHint')) + '" autocapitalize="off" autocorrect="off" spellcheck="false">' +
              '</div>') +
          statusHtml(ui.testStatus) +
          '<div class="row" style="margin-top:10px">' +
            '<button class="ghost" data-action="test-connection">' +
              esc(ui.testBusy ? t('testing') : t('testConnection')) + '</button>' +
          '</div>' +
        '</div>' +
        '<div class="card">' +
          '<h2>' + esc(t('data')) + '</h2>' +
          '<button class="danger" data-action="clear-all">' + esc(t('clearAllData')) + '</button>' +
        '</div>' +
        '<div class="card">' +
          '<h2>' + esc(t('about')) + '</h2>' +
          '<p class="hint" style="margin-top:0">' + esc(t('aboutText')) + '</p>' +
          '<div class="row" style="margin-top:10px">' +
            '<span style="flex:1 1 auto;font-size:12.5px">' + esc(engineLabel) +
              (appInfo.device ? ' · ' + esc(appInfo.device) : '') + '</span>' +
            '<button class="chip" data-action="copy-github">' + esc(t('github')) + '</button>' +
          '</div>' +
          '<p class="hint">' + esc(t('disclaimer')) + '</p>' +
        '</div>' +
      '</div>';
  }

  /* ----------------------------------------------------------------- sheet */

  function openSheet(html) {
    var sheet = el('sheet');
    sheet.innerHTML = html;
    sheet.classList.add('open');
    el('sheet-backdrop').classList.add('open');
    sheetOpen = true;
  }

  function closeSheet() {
    var sheet = el('sheet');
    sheet.classList.remove('open');
    el('sheet-backdrop').classList.remove('open');
    sheetOpen = false;
  }

  function openSessionMenu(sessionId) {
    var session = sessionById(sessionId);
    if (!session) return;
    openSheet('' +
      '<h2>' + esc(session.title || t('newChat')) + '</h2>' +
      '<button class="menu-item" data-action="rename-session" data-value="' + esc(session.id) + '">' +
        esc(t('rename')) + '</button>' +
      '<button class="menu-item" data-action="copy-chat" data-value="' + esc(session.id) + '">' +
        esc(t('exportChat')) + '</button>' +
      '<button class="menu-item danger" data-action="delete-session" data-value="' + esc(session.id) + '">' +
        esc(t('delete')) + '</button>');
  }

  function openRenameSheet(sessionId) {
    var session = sessionById(sessionId);
    if (!session) return;
    openSheet('' +
      '<h2>' + esc(t('rename')) + '</h2>' +
      '<div class="field"><input data-role="rename" value="' + esc(session.title) + '"></div>' +
      '<div class="row">' +
        '<button class="ghost" data-action="sheet-close">' + esc(t('cancel')) + '</button>' +
        '<button class="primary" data-action="rename-save" data-value="' + esc(session.id) + '">' +
          esc(t('save')) + '</button>' +
      '</div>');
  }

  function openModelSheet() {
    var preset = C.presetFor(state.preset);
    var models = ui.models.length ? ui.models : preset.models;
    openSheet('' +
      '<h2>' + esc(t('chooseModel')) + '</h2>' +
      '<div class="field"><input class="ltr" data-field="model" value="' + esc(state.model) + '"' +
        ' placeholder="' + esc(t('modelHint')) + '" autocapitalize="off" autocorrect="off" spellcheck="false"></div>' +
      '<div class="chips">' + models.slice(0, 40).map(function (name) {
        return '<button class="chip small' + (state.model === name ? ' selected' : '') + '"' +
          ' data-action="pick-model" data-value="' + esc(name) + '">' + esc(name) + '</button>';
      }).join('') + '</div>' +
      '<div class="row" style="margin-top:6px">' +
        '<button class="ghost" data-action="fetch-models">' + esc(t('fetchModels')) + '</button>' +
        '<button class="primary" data-action="sheet-close">' + esc(t('save')) + '</button>' +
      '</div>' +
      statusHtml(ui.modelsStatus));
  }

  function confirmClear() {
    openSheet('' +
      '<h2>' + esc(t('clearAllData')) + '</h2>' +
      '<p class="hint" style="margin-top:0">' + esc(t('clearAllConfirm')) + '</p>' +
      '<div class="row" style="margin-top:14px">' +
        '<button class="ghost" data-action="sheet-close">' + esc(t('cancel')) + '</button>' +
        '<button class="danger" data-action="clear-all-confirm">' + esc(t('delete')) + '</button>' +
      '</div>');
  }

  /* ------------------------------------------------------------ chat logic */

  function newSession() {
    var session = {
      id: C.newId('s'),
      title: '',
      updated: Date.now(),
      remoteId: null,
      messages: []
    };
    state.sessions.unshift(session);
    state.currentId = session.id;
    view = 'chat';
    save();
    render();
    focusComposer();
    return session;
  }

  function openSession(sessionId) {
    state.currentId = sessionId;
    view = 'chat';
    save();
    render();
    scrollChatToEnd(false);
  }

  function focusComposer() {
    var node = document.querySelector('[data-role="composer"]');
    if (node) {
      try {
        node.focus();
      } catch (error) {
        // Focus is a nicety only.
      }
    }
  }

  function beginJob(session, assistant) {
    var current = {
      sessionId: session.id,
      assistant: assistant,
      requestId: null,
      stopped: false,
      done: false
    };
    job = current;
    return current;
  }

  function appendDelta(current, delta) {
    if (!current || current.done) return;
    current.assistant.text += delta;
    var node = el('streaming-body');
    if (!node) {
      // The view was re-rendered while streaming; rebuild it once.
      if (view === 'chat') {
        el('view-chat').innerHTML = chatHtml();
        node = el('streaming-body');
      }
    }
    if (node) node.innerHTML = C.markdownToHtml(current.assistant.text);
    scrollChatToEnd(false);
  }

  function finishJob(current, errorMessage) {
    if (!current || current.done) return;
    current.done = true;
    if (job === current) job = null;
    var session = sessionById(current.sessionId);
    var assistant = current.assistant;
    if (errorMessage) {
      assistant.error = true;
      assistant.text = errorMessage;
    }
    if (!assistant.error && !(assistant.text || '').trim()) {
      assistant.text = current.stopped ? t('stopped') : t('emptyReply');
    }
    if (session) session.updated = Date.now();
    save();
    render();
    scrollChatToEnd(false);
  }

  function send() {
    if (job) return;
    var input = document.querySelector('[data-role="composer"]');
    if (!input) return;
    var text = String(input.value || '').trim();
    if (!text) return;
    var session = currentSession() || newSession();
    input.value = '';

    var user = { id: C.newId('m'), role: 'user', text: text };
    var assistant = { id: C.newId('m'), role: 'assistant', text: '', error: false };
    session.messages.push(user);
    session.messages.push(assistant);
    if (!(session.title || '').trim()) session.title = C.titleFromText(text);
    session.updated = Date.now();

    var current = beginJob(session, assistant);
    save();
    render();
    scrollChatToEnd(false);

    if (state.mode === 'server') {
      runEngine(current, session, text);
    } else {
      runDirect(current, session);
    }
  }

  function runDirect(current, session) {
    var config = configFromState();
    if (!config.baseUrl || !config.model ||
      (config.kind !== 'openai' && !config.apiKey)) {
      finishJob(current, t('notConfigured'));
      return;
    }
    var history = session.messages.filter(function (message) {
      return message !== current.assistant && !message.error && message.text && message.text.trim();
    });
    var request;
    try {
      request = C.buildDirectRequest(config, history);
    } catch (error) {
      finishJob(current, String(error.message || error));
      return;
    }
    var parser = new C.SseParser();
    current.requestId = httpStream(
      request,
      function (line) {
        if (current.done || current.stopped) return;
        var events = parser.push(line);
        for (var i = 0; i < events.length; i += 1) {
          var event = events[i];
          if (event && event.error) {
            finishJob(current, C.extractApiError(JSON.stringify(event.error)));
            return;
          }
          var delta = C.deltaText(request.shape, event);
          if (delta) appendDelta(current, delta);
        }
      },
      function () {
        finishJob(current, null);
      },
      function (body, status) {
        if (current.stopped || current.done) return;
        finishJob(current, C.extractApiError(body, status));
      }
    );
  }

  function runEngine(current, session, text) {
    var api = C.engineApi(state.serverUrl, state.serverKey, state.projectDir);
    (function () {
      var remoteId = session.remoteId;
      return Promise.resolve()
        .then(function () {
          if (!(state.serverUrl || '').trim()) throw new Error(t('remoteFail'));
          if (remoteId) return null;
          return httpRequest(api.createSession(session.title)).then(function (res) {
            if (res.status < 200 || res.status >= 300) {
              throw new Error(C.extractApiError(res.body, res.status));
            }
            var payload = null;
            try {
              payload = JSON.parse(res.body || '{}');
            } catch (error) {
              payload = null;
            }
            var data = C.envelope(payload) || {};
            var id = data.id || (data.session && data.session.id) || null;
            if (!id) throw new Error(t('remoteFail'));
            session.remoteId = id;
            remoteId = id;
            save();
            return null;
          });
        })
        .then(function () {
          return httpRequest(api.prompt(remoteId, text));
        })
        .then(function (res) {
          if (res.status < 200 || res.status >= 300) {
            throw new Error(C.extractApiError(res.body, res.status));
          }
          return pollEngine(current, api, remoteId);
        })
        .then(function () {
          finishJob(current, null);
        })
        .catch(function (error) {
          if (current.stopped) {
            finishJob(current, null);
            return;
          }
          finishJob(current, String(error && error.message ? error.message : error));
        });
    })();
  }

  function pollEngine(current, api, remoteId) {
    var last = '';
    var stable = 0;
    var deadline = Date.now() + 4 * 60 * 1000;
    function step() {
      if (current.done || current.stopped) return Promise.resolve();
      if (Date.now() > deadline) return Promise.resolve();
      return sleep(900).then(function () {
        if (current.done || current.stopped) return null;
        return httpRequest(api.messages(remoteId)).then(function (res) {
          if (res.status < 200 || res.status >= 300) {
            throw new Error(C.extractApiError(res.body, res.status));
          }
          var payload = null;
          try {
            payload = JSON.parse(res.body || 'null');
          } catch (error) {
            payload = null;
          }
          var messages = C.engineMessages(payload);
          var candidate = '';
          for (var i = messages.length - 1; i >= 0; i -= 1) {
            if (messages[i].role !== 'user') {
              candidate = messages[i].text;
              break;
            }
          }
          if (!candidate) return step();
          if (candidate === last) {
            stable += 1;
            if (stable >= 2) return null;
          } else {
            stable = 0;
            last = candidate;
            current.assistant.text = candidate;
            var node = el('streaming-body');
            if (node) node.innerHTML = C.markdownToHtml(candidate);
            scrollChatToEnd(false);
          }
          return step();
        });
      });
    }
    return step();
  }

  function stopChat() {
    if (!job) return;
    job.stopped = true;
    if (job.requestId && native && native.abort) {
      try {
        native.abort(job.requestId);
      } catch (error) {
        // The request may already be finished.
      }
    }
    finishJob(job, null);
  }

  function fetchModels() {
    if (ui.modelsBusy) return;
    var config = configFromState();
    ui.modelsBusy = true;
    ui.modelsStatus = null;
    render();
    var request;
    try {
      request = C.modelsRequest(config);
    } catch (error) {
      ui.modelsBusy = false;
      ui.modelsStatus = { ok: false, text: String(error.message || error) };
      render();
      return;
    }
    httpRequest(request).then(function (res) {
      ui.modelsBusy = false;
      if (res.status >= 200 && res.status < 300) {
        var models = C.parseModels(config.kind, res.body);
        if (!models.length) {
          ui.modelsStatus = { ok: false, text: t('noModels') };
        } else {
          ui.models = models;
          ui.modelsStatus = { ok: true, text: models.length + ' ' + t('modelsFetched') };
          if (models.indexOf(state.model) === -1) {
            state.model = models[0];
            save();
          }
        }
      } else {
        ui.modelsStatus = { ok: false, text: C.extractApiError(res.body, res.status) };
      }
      render();
    });
  }

  function testConnection() {
    if (ui.testBusy) return;
    ui.testBusy = true;
    ui.testStatus = null;
    render();
    if (state.mode === 'server') {
      var api = C.engineApi(state.serverUrl, state.serverKey, state.projectDir);
      httpRequest(api.info).then(function (res) {
        ui.testBusy = false;
        if (res.status >= 200 && res.status < 300) {
          var version = '';
          try {
            var payload = JSON.parse(res.body || '{}');
            var data = C.envelope(payload) || {};
            version = data.version || '';
          } catch (error) {
            version = '';
          }
          ui.testStatus = {
            ok: true,
            text: t('connectionOk') + (version ? ' · ' + t('engine') + ' ' + version : '')
          };
        } else {
          ui.testStatus = { ok: false, text: C.extractApiError(res.body, res.status) };
        }
        render();
      });
      return;
    }
    var request = C.modelsRequest(configFromState());
    httpRequest(request).then(function (res) {
      ui.testBusy = false;
      if (res.status >= 200 && res.status < 300) {
        var models = C.parseModels(configFromState().kind, res.body);
        ui.testStatus = {
          ok: true,
          text: t('connectionOk') + (models.length ? ' · ' + models.length + ' ' + t('modelsFetched') : '')
        };
        if (models.length) ui.models = models;
      } else {
        ui.testStatus = { ok: false, text: C.extractApiError(res.body, res.status) };
      }
      render();
    });
  }

  function renameSession(sessionId) {
    var input = document.querySelector('[data-role="rename"]');
    if (!input) return;
    var title = String(input.value || '').trim();
    var session = sessionById(sessionId);
    if (session && title) {
      session.title = title;
      session.updated = Date.now();
      save();
    }
    closeSheet();
    render();
  }

  function deleteSession(sessionId) {
    state.sessions = state.sessions.filter(function (session) {
      return session.id !== sessionId;
    });
    if (state.currentId === sessionId) {
      state.currentId = null;
      view = 'home';
    }
    save();
    closeSheet();
    render();
    toast(t('sessionDeleted'));
  }

  function copyChat(sessionId) {
    var session = sessionById(sessionId);
    if (!session) return;
    var lines = session.messages.map(function (message) {
      return (message.role === 'user' ? t('you') : t('arcode')) + ': ' + message.text;
    });
    copyText(lines.join('\n\n'));
    closeSheet();
    toast(t('chatCopied'));
  }

  /* ---------------------------------------------------------------- events */

  document.addEventListener('click', function (event) {
    if (!event.target || !event.target.closest) return;
    var target = event.target.closest('[data-action]');
    if (!target) return;
    var action = target.dataset.action;
    var value = target.dataset.value;

    switch (action) {
      case 'set-mode':
        state.mode = value === 'server' ? 'server' : 'direct';
        ui.testStatus = null;
        ui.modelsStatus = null;
        save();
        render();
        break;
      case 'set-preset':
        var preset = C.presetFor(value);
        state.preset = preset.id;
        state.baseUrl = preset.baseUrl;
        if (preset.models.indexOf(state.model) === -1) state.model = preset.models[0];
        ui.models = [];
        ui.modelsStatus = null;
        ui.testStatus = null;
        save();
        render();
        break;
      case 'set-model':
      case 'pick-model':
        state.model = value;
        save();
        render();
        if (action === 'pick-model') closeSheet();
        break;
      case 'toggle-key':
        ui.showKey = !ui.showKey;
        render();
        break;
      case 'fetch-models':
        fetchModels();
        break;
      case 'test-connection':
        testConnection();
        break;
      case 'onboarding-start':
        if (!canStart()) return;
        state.onboarded = true;
        view = 'home';
        saveNow();
        render();
        break;
      case 'new-chat':
        newSession();
        break;
      case 'open-session':
        openSession(value);
        break;
      case 'go-home':
        view = 'home';
        render();
        break;
      case 'open-settings':
        view = 'settings';
        render();
        break;
      case 'set-theme':
        state.theme = value;
        save();
        render();
        break;
      case 'set-lang':
        state.lang = value === 'en' ? 'en' : 'ku';
        saveNow();
        render();
        break;
      case 'clear-all':
        confirmClear();
        break;
      case 'clear-all-confirm':
        state = C.defaultState();
        ui.models = [];
        ui.modelsStatus = null;
        ui.testStatus = null;
        view = 'onboarding';
        saveNow();
        closeSheet();
        render();
        break;
      case 'copy-github':
        copyText(REPO_URL);
        toast(t('copied'));
        break;
      case 'send':
        send();
        break;
      case 'stop':
        stopChat();
        break;
      case 'open-model-sheet':
        openModelSheet();
        break;
      case 'sheet-close':
        closeSheet();
        break;
      case 'session-menu':
        openSessionMenu(value);
        break;
      case 'rename-session':
        openRenameSheet(value);
        break;
      case 'rename-save':
        renameSession(value);
        break;
      case 'delete-session':
        deleteSession(value);
        break;
      case 'copy-chat':
        copyChat(value);
        break;
      default:
        break;
    }
  });

  document.addEventListener('input', function (event) {
    var node = event.target;
    if (node.dataset && node.dataset.field) {
      state[node.dataset.field] = node.value;
      save();
      if (view === 'onboarding') syncStartButton();
      return;
    }
    if (node.dataset && node.dataset.role === 'composer') {
      node.style.height = 'auto';
      node.style.height = Math.min(140, node.scrollHeight) + 'px';
    }
  });

  document.addEventListener('keydown', function (event) {
    var node = event.target;
    if (!node || !node.dataset) return;
    if (node.dataset.role === 'composer' && event.key === 'Enter' && (event.ctrlKey || event.metaKey)) {
      event.preventDefault();
      send();
    }
    if (node.dataset.role === 'rename' && event.key === 'Enter') {
      event.preventDefault();
      var saveButton = document.querySelector('[data-action="rename-save"]');
      if (saveButton) saveButton.click();
    }
  });

  document.addEventListener('click', function (event) {
    if (!event.target || !event.target.closest) return;
    var copyButton = event.target.closest('.code-copy');
    if (!copyButton) return;
    var block = copyButton.closest('.code-block');
    if (!block) return;
    copyText(block.getAttribute('data-code') || '');
    toast(t('copied'));
  });

  el('sheet-backdrop').addEventListener('click', function () {
    closeSheet();
  });

  window.arcodeBack = function () {
    try {
      if (sheetOpen) {
        closeSheet();
        return true;
      }
      if (!state.onboarded) {
        if (native && native.finish) native.finish();
        return true;
      }
      if (view === 'chat' || view === 'settings') {
        view = 'home';
        render();
        return true;
      }
      if (native && native.finish) native.finish();
      return true;
    } catch (error) {
      showFatal('back: ' + error.message);
      return true;
    }
  };

  window.onerror = function (message, source, line) {
    showFatal(message + ' (' + line + ')');
    return false;
  };

  /* ------------------------------------------------------------------ boot */

  function loadState() {
    var raw = '';
    if (native && native.loadState) {
      try {
        raw = native.loadState() || '';
      } catch (error) {
        raw = '';
      }
    } else {
      try {
        raw = window.localStorage.getItem('arcode.state') || '';
      } catch (error) {
        raw = '';
      }
    }
    if (raw) {
      try {
        state = C.normalizeState(JSON.parse(raw));
        return;
      } catch (error) {
        showFatal('state: ' + error.message);
      }
    }
    state = C.defaultState();
  }

  function boot() {
    if (booted) return;
    booted = true;
    try {
      if (native && native.info) {
        appInfo = JSON.parse(native.info() || '{}');
      }
    } catch (error) {
      appInfo = {};
    }
    loadState();
    view = state.onboarded ? 'home' : 'onboarding';
    render();
    if (view === 'chat') scrollChatToEnd(false);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot);
  } else {
    boot();
  }
})();
