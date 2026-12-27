import 'dart:math';

final Random _random = Random.secure();

/// Generates a locally unique identifier without touching the platform.
String newId(String prefix) {
  final String stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final String salt = _random.nextInt(1 << 32).toRadixString(36);
  return '$prefix-$stamp-$salt';
}

/// How the app reaches a model.
enum ClientMode {
  /// Talk to a model provider directly with a user supplied API key.
  direct,

  /// Talk to an Arcode / OpenCode engine (`opencode serve`) over HTTP.
  server,
}

/// Providers that speak a documented streaming protocol.
enum ProviderKind { openai, anthropic, gemini }

const Map<String, String> providerLabels = <String, String>{
  'openai': 'OpenAI compatible',
  'anthropic': 'Anthropic',
  'gemini': 'Google Gemini',
};

String providerToId(ProviderKind kind) => kind.name;

ProviderKind providerFromId(String? id) {
  for (final ProviderKind kind in ProviderKind.values) {
    if (kind.name == id) return kind;
  }
  return ProviderKind.openai;
}

class ChatMessage {
  ChatMessage({
    String? id,
    required this.role,
    this.text = '',
    DateTime? createdAt,
    this.isError = false,
    this.pending = false,
  })  : id = id ?? newId('m'),
        createdAt = createdAt ?? DateTime.now();

  final String id;

  /// `user`, `assistant` or `system`.
  final String role;
  String text;
  final DateTime createdAt;
  bool isError;
  bool pending;

  bool get isUser => role == 'user';

  bool get isAssistant => role == 'assistant';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'role': role,
        'text': text,
        'createdAt': createdAt.toIso8601String(),
        'isError': isError,
      };

  static ChatMessage fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String?,
        role: (json['role'] as String?) ?? 'assistant',
        text: (json['text'] as String?) ?? '',
        createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? ''),
        isError: json['isError'] == true,
      );
}

class ChatSession {
  ChatSession({
    String? id,
    required this.title,
    List<ChatMessage>? messages,
    DateTime? updatedAt,
    this.remoteId,
    this.directory,
  })  : id = id ?? newId('s'),
        messages = messages ?? <ChatMessage>[],
        updatedAt = updatedAt ?? DateTime.now();

  final String id;
  String title;
  final List<ChatMessage> messages;
  DateTime updatedAt;

  /// Session id on an Arcode / OpenCode engine, when [ClientMode.server] is used.
  String? remoteId;

  /// Project directory the remote session belongs to.
  String? directory;

  int get messageCount => messages.length;

  ChatMessage? get lastMessage => messages.isEmpty ? null : messages.last;

  void touch() {
    updatedAt = DateTime.now();
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'updatedAt': updatedAt.toIso8601String(),
        'remoteId': remoteId,
        'directory': directory,
        'messages': messages.map((ChatMessage m) => m.toJson()).toList(),
      };

  static ChatSession fromJson(Map<String, dynamic> json) => ChatSession(
        id: json['id'] as String?,
        title: (json['title'] as String?) ?? '',
        updatedAt: DateTime.tryParse((json['updatedAt'] as String?) ?? ''),
        remoteId: json['remoteId'] as String?,
        directory: json['directory'] as String?,
        messages: ((json['messages'] as List<dynamic>?) ?? <dynamic>[])
            .whereType<Map<dynamic, dynamic>>()
            .map((Map<dynamic, dynamic> raw) =>
                ChatMessage.fromJson(Map<String, dynamic>.from(raw)))
            .toList(),
      );
}

/// A configurable provider endpoint shown on the onboarding and settings screens.
class ProviderPreset {
  const ProviderPreset({
    required this.id,
    required this.kind,
    required this.label,
    required this.baseUrl,
    required this.models,
  });

  final String id;
  final ProviderKind kind;
  final String label;
  final String baseUrl;
  final List<String> models;
}

const List<ProviderPreset> providerPresets = <ProviderPreset>[
  ProviderPreset(
    id: 'openai',
    kind: ProviderKind.openai,
    label: 'OpenAI',
    baseUrl: 'https://api.openai.com/v1',
    models: <String>['gpt-4.1-mini', 'gpt-4.1', 'gpt-4o-mini', 'o4-mini'],
  ),
  ProviderPreset(
    id: 'openrouter',
    kind: ProviderKind.openai,
    label: 'OpenRouter',
    baseUrl: 'https://openrouter.ai/api/v1',
    models: <String>[
      'anthropic/claude-sonnet-4',
      'openai/gpt-4.1-mini',
      'google/gemini-2.5-flash',
      'deepseek/deepseek-chat',
    ],
  ),
  ProviderPreset(
    id: 'deepseek',
    kind: ProviderKind.openai,
    label: 'DeepSeek',
    baseUrl: 'https://api.deepseek.com/v1',
    models: <String>['deepseek-chat', 'deepseek-reasoner'],
  ),
  ProviderPreset(
    id: 'groq',
    kind: ProviderKind.openai,
    label: 'Groq',
    baseUrl: 'https://api.groq.com/openai/v1',
    models: <String>[
      'llama-3.3-70b-versatile',
      'qwen/qwen3-32b',
      'moonshotai/kimi-k2-instruct',
    ],
  ),
  ProviderPreset(
    id: 'anthropic',
    kind: ProviderKind.anthropic,
    label: 'Anthropic',
    baseUrl: 'https://api.anthropic.com',
    models: <String>[
      'claude-sonnet-4-5',
      'claude-opus-4-1',
      'claude-3-5-haiku-latest',
    ],
  ),
  ProviderPreset(
    id: 'gemini',
    kind: ProviderKind.gemini,
    label: 'Google Gemini',
    baseUrl: 'https://generativelanguage.googleapis.com',
    models: <String>['gemini-2.5-flash', 'gemini-2.5-pro', 'gemini-2.0-flash'],
  ),
];

ProviderPreset presetFor(String id) {
  for (final ProviderPreset preset in providerPresets) {
    if (preset.id == id) return preset;
  }
  return providerPresets.first;
}

ProviderPreset presetForBaseUrl(String baseUrl) {
  final String needle = baseUrl.trim().toLowerCase();
  for (final ProviderPreset preset in providerPresets) {
    if (preset.baseUrl.toLowerCase() == needle) return preset;
  }
  return providerPresets.first;
}
