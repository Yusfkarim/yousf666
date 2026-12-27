import 'package:flutter/material.dart';

import '../i18n.dart';
import '../main.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'chat_screen.dart';
import 'onboarding_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final Strings s = store.t;
    final ArcodePalette palette = context.palette;
    if (!store.onboarded) {
      return OnboardingScreen(store: store);
    }
    final List<ChatSession> sessions = store.sortedSessions;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: <Widget>[
            const ArcodeMark(),
            const SizedBox(width: 10),
            Text(s['appName']),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: s['settings'],
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext _) => SettingsScreen(store: store),
              ),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: sessions.isEmpty
          ? _EmptyState(store: store, palette: palette, strings: s)
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 110),
              itemCount: sessions.length,
              separatorBuilder: (BuildContext _, int __) => const SizedBox(height: 8),
              itemBuilder: (BuildContext context, int index) {
                final ChatSession session = sessions[index];
                return _SessionTile(
                  store: store,
                  session: session,
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _startChat(context),
        backgroundColor: palette.accent,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        icon: const Icon(Icons.add_comment_outlined),
        label: Text(
          s['newChat'],
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  void _startChat(BuildContext context) {
    final ChatSession session = store.createSession();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => ChatScreen(store: store, session: session),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.store,
    required this.palette,
    required this.strings,
  });

  final AppStore store;
  final ArcodePalette palette;
  final Strings strings;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ArcodeMark(size: 64),
            const SizedBox(height: 18),
            Text(
              strings['noSessions'],
              style: TextStyle(
                color: palette.text,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              strings['noSessionsSub'],
              style: TextStyle(color: palette.textWeak, fontSize: 14, height: 1.5),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: palette.border),
              ),
              child: Text(
                store.mode == ClientMode.server
                    ? '${strings['modeServer']} · ${store.serverUrl.isEmpty ? '—' : store.serverUrl}'
                    : '${presetFor(store.providerPresetId).label} · ${store.model}',
                style: TextStyle(color: palette.textWeak, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.store, required this.session});

  final AppStore store;
  final ChatSession session;

  @override
  Widget build(BuildContext context) {
    final ArcodePalette palette = context.palette;
    final Strings s = store.t;
    final ChatMessage? last = session.lastMessage;
    final String title = session.title.trim().isNotEmpty
        ? session.title.trim()
        : s['newChat'];
    final String preview =
        (last?.text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext _) => ChatScreen(store: store, session: session),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (preview.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        preview,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textWeak,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      '${session.messageCount} · ${relativeTime(session.updatedAt, s)}',
                      style: TextStyle(color: palette.textWeak, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: palette.textWeak, size: 20),
                onSelected: (String value) async {
                  if (value == 'rename') {
                    final String? name = await _promptRename(context, s, title);
                    if (name != null) store.renameSession(session.id, name);
                  } else if (value == 'delete') {
                    store.removeSession(session.id);
                  }
                },
                itemBuilder: (BuildContext _) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(value: 'rename', child: Text(s['rename'])),
                  PopupMenuItem<String>(value: 'delete', child: Text(s['delete'])),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String?> _promptRename(
    BuildContext context,
    Strings s,
    String current,
  ) async {
    final TextEditingController controller =
        TextEditingController(text: current);
    final String? result = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(s['rename']),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: current),
        ),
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
    return result;
  }
}

String relativeTime(DateTime time, Strings s) {
  final Duration age = DateTime.now().difference(time);
  if (age.inMinutes < 1) return s.isKurdish ? 'ئێستا' : 'now';
  if (age.inMinutes < 60) {
    return s.isKurdish ? '${age.inMinutes} خولەک لەمەوپێش' : '${age.inMinutes}m ago';
  }
  if (age.inHours < 24) {
    return s.isKurdish ? '${age.inHours} کاتژمێر لەمەوپێش' : '${age.inHours}h ago';
  }
  if (age.inDays < 30) {
    return s.isKurdish ? '${age.inDays} ڕۆژ لەمەوپێش' : '${age.inDays}d ago';
  }
  final String month = time.month.toString().padLeft(2, '0');
  final String day = time.day.toString().padLeft(2, '0');
  return '${time.year}-$month-$day';
}
