import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../i18n.dart';
import '../models.dart';
import '../net/arcode_server.dart';
import '../net/http_util.dart';
import '../net/providers.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/markdown_view.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.store, required this.session});

  final AppStore store;
  final ChatSession session;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  DirectChatClient? _client;
  Timer? _ticker;
  bool _sending = false;
  bool _stopRequested = false;

  AppStore get _store => widget.store;

  ChatSession get _session => widget.session;

  @override
  void dispose() {
    _client?.abort();
    _ticker?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (Timer _) {
      if (mounted) setState(() {});
    });
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void _scrollToEnd({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!_scroll.hasClients) return;
      final double target = _scroll.position.maxScrollExtent;
      if (animate) {
        _scroll.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      } else {
        _scroll.jumpTo(target);
      }
    });
  }

  Future<void> _send() async {
    final String text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    final Strings s = _store.t;
    _input.clear();
    _stopRequested = false;

    final ChatMessage user = ChatMessage(role: 'user', text: text);
    final ChatMessage assistant = ChatMessage(role: 'assistant', pending: true);
    setState(() {
      _session.messages.add(user);
      _session.messages.add(assistant);
      if (_session.title.trim().isEmpty) {
        _session.title = text.length > 42 ? '${text.substring(0, 42)}…' : text;
      }
      _sending = true;
    });
    _session.touch();
    await _store.save();
    _scrollToEnd();

    try {
      if (_store.mode == ClientMode.server) {
        await _sendThroughEngine(assistant, text);
      } else {
        await _sendDirect(assistant);
      }
    } catch (error) {
      assistant.isError = true;
      assistant.text = error is ArcodeHttpException
          ? error.message
          : error.toString().replaceFirst('Exception: ', '');
    } finally {
      _stopTicker();
      assistant.pending = false;
      if (assistant.text.trim().isEmpty && !assistant.isError) {
        assistant.text = s['emptyReply'];
      }
      _session.touch();
      if (mounted) setState(() => _sending = false);
      await _store.save();
      _scrollToEnd();
    }
  }

  Future<void> _sendDirect(ChatMessage assistant) async {
    final DirectConfig config = _store.directConfig;
    if (config.baseUrl.trim().isEmpty ||
        config.model.trim().isEmpty ||
        (config.kind != ProviderKind.openai && config.apiKey.trim().isEmpty)) {
      throw ArcodeHttpException(_store.t['notConfigured']);
    }
    final List<ChatMessage> history = _session.messages
        .where((ChatMessage message) =>
            message.id != assistant.id &&
            !message.isError &&
            message.text.trim().isNotEmpty)
        .toList();
    final DirectChatClient client = DirectChatClient();
    _client = client;
    _startTicker();
    try {
      await for (final String delta in client.streamReply(config, history)) {
        if (_stopRequested) break;
        assistant.text += delta;
        _scrollToEnd(animate: false);
      }
    } finally {
      _client = null;
    }
  }

  Future<void> _sendThroughEngine(ChatMessage assistant, String text) async {
    final Strings s = _store.t;
    if (text.trim().isEmpty) return;
    final ArcodeServerClient server = _store.serverClient;
    String? remoteId = _session.remoteId;
    if (remoteId == null) {
      final Map<String, dynamic>? created = await server.createSession(
        title: _session.title,
        directory: _store.projectDir,
      );
      remoteId = created?['id'] as String?;
      if (remoteId == null) throw ArcodeHttpException(s['remoteFail']);
      _session.remoteId = remoteId;
    }
    await server.prompt(remoteId, text);
    _startTicker();
    String last = '';
    int stable = 0;
    final DateTime deadline = DateTime.now().add(const Duration(minutes: 4));
    while (mounted && !_stopRequested && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted || _stopRequested) break;
      final List<Map<String, dynamic>> raw = await server.messages(remoteId);
      final List<ChatMessage> converted = ArcodeServerClient.toChatMessages(raw);
      String candidate = '';
      for (final ChatMessage message in converted.reversed) {
        if (!message.isUser) {
          candidate = message.text;
          break;
        }
      }
      if (candidate.isEmpty) continue;
      if (candidate == last) {
        stable += 1;
        if (stable >= 2) {
          assistant.text = candidate;
          break;
        }
      } else {
        stable = 0;
        last = candidate;
        assistant.text = candidate;
        _scrollToEnd(animate: false);
      }
    }
    if (assistant.text.trim().isEmpty) throw ArcodeHttpException(s['remoteFail']);
  }

  void _stop() {
    _stopRequested = true;
    _client?.abort();
    setState(() {});
  }

  Future<void> _pickModel() async {
    final Strings s = _store.t;
    final ArcodePalette palette = context.palette;
    if (_store.mode == ClientMode.server) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s['chooseModel'])),
      );
      return;
    }
    final ProviderPreset preset = presetFor(_store.providerPresetId);
    final TextEditingController controller =
        TextEditingController(text: _store.model);
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      builder: (BuildContext sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                s['chooseModel'],
                style: TextStyle(
                  color: palette.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autocorrect: false,
                enableSuggestions: false,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(hintText: s['modelHint']),
                onSubmitted: (String value) =>
                    Navigator.of(sheetContext).pop(value.trim()),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: preset.models.map((String name) {
                      return ActionChip(
                        label: Text(name),
                        onPressed: () => Navigator.of(sheetContext).pop(name),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () =>
                      Navigator.of(sheetContext).pop(controller.text.trim()),
                  child: Text(s['save']),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (picked != null && picked.trim().isNotEmpty) {
      _store.setModel(picked.trim());
      if (mounted) setState(() {});
    }
  }

  Future<void> _rename() async {
    final Strings s = _store.t;
    final TextEditingController controller =
        TextEditingController(text: _session.title);
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(s['rename']),
        content: TextField(controller: controller, autofocus: true),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(s['cancel']),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: Text(s['save']),
          ),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      _store.renameSession(_session.id, name.trim());
      if (mounted) setState(() {});
    }
  }

  Future<void> _copyChat() async {
    final Strings s = _store.t;
    final StringBuffer buffer = StringBuffer();
    for (final ChatMessage message in _session.messages) {
      buffer.writeln('${message.isUser ? 'You' : 'Arcode'}: ${message.text}');
      buffer.writeln();
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s['chatCopied'])));
  }

  Future<void> _deleteSession() async {
    final Strings s = _store.t;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(s['delete']),
        content: Text(s['deleteSession']),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(s['cancel']),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(s['delete']),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      _store.removeSession(_session.id);
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final Strings s = _store.t;
    final ArcodePalette palette = context.palette;
    final String subtitle = _store.mode == ClientMode.server
        ? '${s['modeServer']} · ${_store.serverUrl}'
        : '${presetFor(_store.providerPresetId).label} · ${_store.model}';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              _session.title.trim().isEmpty ? s['newChat'] : _session.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.text,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.textWeak, fontSize: 11),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: s['chooseModel'],
            onPressed: _sending ? null : _pickModel,
            icon: const Icon(Icons.memory_outlined, size: 21),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 21),
            onSelected: (String value) {
              if (value == 'rename') {
                _rename();
              } else if (value == 'copy') {
                _copyChat();
              } else if (value == 'delete') {
                _deleteSession();
              }
            },
            itemBuilder: (BuildContext _) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(value: 'rename', child: Text(s['rename'])),
              PopupMenuItem<String>(value: 'copy', child: Text(s['exportChat'])),
              PopupMenuItem<String>(value: 'delete', child: Text(s['delete'])),
            ],
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: _session.messages.isEmpty
                ? _hint(s, palette)
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    itemCount: _session.messages.length,
                    itemBuilder: (BuildContext context, int index) {
                      return _MessageBubble(
                        message: _session.messages[index],
                        strings: s,
                      );
                    },
                  ),
          ),
          _composer(s, palette),
        ],
      ),
    );
  }

  Widget _hint(Strings s, ArcodePalette palette) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.auto_awesome_outlined, size: 34, color: palette.textWeak),
            const SizedBox(height: 12),
            Text(
              s['typeMessage'],
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textWeak, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _composer(Strings s, ArcodePalette palette) {
    return Container(
      decoration: BoxDecoration(
        color: palette.base,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: palette.border),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 6,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  style: TextStyle(color: palette.text, fontSize: 15),
                  decoration: InputDecoration(
                    hintText: s['typeMessage'],
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (_sending)
              IconButton.filled(
                onPressed: _stop,
                style: IconButton.styleFrom(
                  backgroundColor: palette.colorError,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.stop_rounded),
              )
            else
              IconButton.filled(
                onPressed: _send,
                style: IconButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: palette.onAccent,
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.arrow_upward_rounded),
              ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.strings});

  final ChatMessage message;
  final Strings strings;

  @override
  Widget build(BuildContext context) {
    final ArcodePalette palette = context.palette;
    final bool user = message.isUser;
    final bool waiting = message.pending && message.text.trim().isEmpty;

    if (user) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.82,
          ),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: palette.userBubble,
            borderRadius: BorderRadiusDirectional.only(
              topStart: const Radius.circular(16),
              topEnd: const Radius.circular(16),
              bottomStart: const Radius.circular(16),
              bottomEnd: const Radius.circular(4),
            ),
            border: Border.all(color: palette.border),
          ),
          child: Text(
            message.text,
            style: TextStyle(color: palette.text, fontSize: 15, height: 1.5),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: message.isError
            ? palette.colorError.withOpacity(0.1)
            : palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: message.isError
              ? palette.colorError.withOpacity(0.5)
              : palette.border,
        ),
      ),
      child: waiting
          ? Row(
              children: <Widget>[
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: palette.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  strings['thinking'],
                  style: TextStyle(color: palette.textWeak, fontSize: 13),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (message.isError)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.error_outline,
                          size: 15,
                          color: palette.colorError,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          strings['errorPrefix'],
                          style: TextStyle(
                            color: palette.colorError,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                MarkdownView(message.text, selectable: true),
                if (message.pending)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.accent,
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
