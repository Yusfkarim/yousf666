import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'models.dart';
import 'net/arcode_server.dart';
import 'net/providers.dart';

/// All app state that survives a restart: sessions plus connection settings.
class AppStore extends ChangeNotifier {
  static const String _sessionsKey = 'arcode.sessions.v1';
  static const String _settingsKey = 'arcode.settings.v1';

  SharedPreferences? _prefs;
  bool _loaded = false;

  final List<ChatSession> sessions = <ChatSession>[];

  ClientMode mode = ClientMode.direct;
  String providerPresetId = 'openai';
  String baseUrl = 'https://api.openai.com/v1';
  String apiKey = '';
  String model = 'gpt-4.1-mini';
  String systemPrompt = '';
  String serverUrl = '';
  String serverKey = '';
  String projectDir = '';
  String themeId = 'arcode-dark';
  String locale = 'ku';
  bool onboarded = false;

  bool get loaded => _loaded;

  Strings get t => Strings(locale);

  ProviderKind get providerKind => presetFor(providerPresetId).kind;

  DirectConfig get directConfig => DirectConfig(
        kind: providerKind,
        baseUrl: baseUrl,
        apiKey: apiKey,
        model: model,
        systemPrompt: systemPrompt,
      );

  ArcodeServerClient get serverClient =>
      ArcodeServerClient(baseUrl: serverUrl, serverKey: serverKey);

  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      _prefs = null;
    }
    final String? settingsRaw = _prefs?.getString(_settingsKey);
    if (settingsRaw != null && settingsRaw.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(settingsRaw);
        if (decoded is Map<String, dynamic>) {
          mode = decoded['mode'] == 'server' ? ClientMode.server : ClientMode.direct;
          providerPresetId = (decoded['provider'] as String?) ?? providerPresetId;
          baseUrl = (decoded['baseUrl'] as String?) ?? baseUrl;
          apiKey = (decoded['apiKey'] as String?) ?? apiKey;
          model = (decoded['model'] as String?) ?? model;
          systemPrompt = (decoded['systemPrompt'] as String?) ?? systemPrompt;
          serverUrl = (decoded['serverUrl'] as String?) ?? serverUrl;
          serverKey = (decoded['serverKey'] as String?) ?? serverKey;
          projectDir = (decoded['projectDir'] as String?) ?? projectDir;
          themeId = (decoded['theme'] as String?) ?? themeId;
          locale = (decoded['locale'] as String?) ?? locale;
          onboarded = decoded['onboarded'] == true;
        }
      } catch (_) {
        // Corrupt settings: keep defaults rather than crash on launch.
      }
    }
    final String? sessionsRaw = _prefs?.getString(_sessionsKey);
    if (sessionsRaw != null && sessionsRaw.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(sessionsRaw);
        if (decoded is List) {
          sessions
            ..clear()
            ..addAll(decoded
                .whereType<Map<dynamic, dynamic>>()
                .map((Map<dynamic, dynamic> raw) =>
                    ChatSession.fromJson(Map<String, dynamic>.from(raw))));
        }
      } catch (_) {
        // Corrupt session list: start clean.
      }
    }
    _sort();
    _loaded = true;
    notifyListeners();
  }

  List<ChatSession> get sortedSessions {
    final List<ChatSession> copy = List<ChatSession>.of(sessions);
    copy.sort((ChatSession a, ChatSession b) => b.updatedAt.compareTo(a.updatedAt));
    return copy;
  }

  ChatSession createSession({String? title}) {
    final ChatSession session = ChatSession(title: title ?? '');
    sessions.add(session);
    _persist();
    return session;
  }

  void removeSession(String id) {
    sessions.removeWhere((ChatSession session) => session.id == id);
    _persist();
  }

  void renameSession(String id, String title) {
    for (final ChatSession session in sessions) {
      if (session.id == id) {
        session.title = title.trim();
        session.touch();
      }
    }
    _persist();
  }

  void clearAll() {
    sessions.clear();
    apiKey = '';
    serverKey = '';
    serverUrl = '';
    projectDir = '';
    systemPrompt = '';
    onboarded = false;
    _persist();
  }

  void setOnboarded(bool value) {
    onboarded = value;
    _persist(notify: true);
  }

  void setMode(ClientMode value) {
    mode = value;
    _persist(notify: true);
  }

  void setProviderPreset(String id) {
    providerPresetId = id;
    final ProviderPreset preset = presetFor(id);
    baseUrl = preset.baseUrl;
    if (!preset.models.contains(model)) {
      model = preset.models.isEmpty ? model : preset.models.first;
    }
    _persist(notify: true);
  }

  void setBaseUrl(String value) {
    baseUrl = value.trim();
    _persist(notify: false);
  }

  void setApiKey(String value) {
    apiKey = value.trim();
    _persist(notify: false);
  }

  void setModel(String value) {
    model = value.trim();
    _persist(notify: false);
  }

  void setSystemPrompt(String value) {
    systemPrompt = value;
    _persist(notify: false);
  }

  void setServerUrl(String value) {
    serverUrl = value.trim();
    _persist(notify: false);
  }

  void setServerKey(String value) {
    serverKey = value.trim();
    _persist(notify: false);
  }

  void setProjectDir(String value) {
    projectDir = value.trim();
    _persist(notify: false);
  }

  void setTheme(String id) {
    themeId = id;
    _persist(notify: true);
  }

  void setLocale(String value) {
    locale = value == 'en' ? 'en' : 'ku';
    _persist(notify: true);
  }

  Future<void> save() async {
    _persist(notify: false);
  }

  void _sort() {
    sessions.sort((ChatSession a, ChatSession b) => b.updatedAt.compareTo(a.updatedAt));
  }

  void _persist({bool notify = true}) {
    _sort();
    final SharedPreferences? prefs = _prefs;
    if (prefs != null) {
      final Map<String, dynamic> settings = <String, dynamic>{
        'mode': mode.name,
        'provider': providerPresetId,
        'baseUrl': baseUrl,
        'apiKey': apiKey,
        'model': model,
        'systemPrompt': systemPrompt,
        'serverUrl': serverUrl,
        'serverKey': serverKey,
        'projectDir': projectDir,
        'theme': themeId,
        'locale': locale,
        'onboarded': onboarded,
      };
      prefs.setString(_settingsKey, jsonEncode(settings));
      prefs.setString(
        _sessionsKey,
        jsonEncode(sessions.map((ChatSession s) => s.toJson()).toList()),
      );
    }
    if (notify) notifyListeners();
  }
}
