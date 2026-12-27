import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../i18n.dart';
import '../models.dart';
import '../net/arcode_server.dart';
import '../net/providers.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/section_card.dart';

const String kRepoUrl = 'https://github.com/Yusfkarim/yousf666';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.store});

  final AppStore store;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _apiKey;
  late final TextEditingController _baseUrl;
  late final TextEditingController _model;
  late final TextEditingController _serverUrl;
  late final TextEditingController _serverKey;
  late final TextEditingController _projectDir;
  late final TextEditingController _systemPrompt;

  bool _busy = false;
  bool _obscure = true;
  String? _status;
  bool _statusOk = false;

  AppStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    _apiKey = TextEditingController(text: _store.apiKey);
    _baseUrl = TextEditingController(text: _store.baseUrl);
    _model = TextEditingController(text: _store.model);
    _serverUrl = TextEditingController(text: _store.serverUrl);
    _serverKey = TextEditingController(text: _store.serverKey);
    _projectDir = TextEditingController(text: _store.projectDir);
    _systemPrompt = TextEditingController(text: _store.systemPrompt);
  }

  @override
  void dispose() {
    _apiKey.dispose();
    _baseUrl.dispose();
    _model.dispose();
    _serverUrl.dispose();
    _serverKey.dispose();
    _projectDir.dispose();
    _systemPrompt.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    final Strings s = _store.t;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      if (_store.mode == ClientMode.direct) {
        final String result =
            await DirectChatClient().testConnection(_store.directConfig);
        if (!mounted) return;
        setState(() {
          _status = result;
          _statusOk = true;
        });
      } else {
        final String version = await _store.serverClient.engineVersion();
        if (!mounted) return;
        setState(() {
          _status = version.isEmpty
              ? s['connectionOk']
              : '${s['connectionOk']} · ${s['engineVersion']} $version';
          _statusOk = true;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _status = error.toString();
        _statusOk = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clearAll() async {
    final Strings s = _store.t;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(s['clearAllData']),
        content: Text(s['clearAllConfirm']),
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
    if (confirmed != true) return;
    _store.clearAll();
    _apiKey.clear();
    _serverKey.clear();
    _serverUrl.clear();
    _projectDir.clear();
    _systemPrompt.clear();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final Strings s = _store.t;
    final ArcodePalette palette = context.palette;
    final bool direct = _store.mode == ClientMode.direct;

    return Scaffold(
      appBar: AppBar(title: Text(s['settings'])),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        children: <Widget>[
          SectionCard(
            title: s['appearance'],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  s['theme'],
                  style: TextStyle(color: palette.textWeak, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: arcodePalettes.map((ArcodePalette option) {
                    final bool selected = _store.themeId == option.id;
                    return GestureDetector(
                      onTap: () => setState(() => _store.setTheme(option.id)),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: option.base,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? option.accent : palette.border,
                            width: selected ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: option.accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              s.isKurdish ? option.labelKu : option.label,
                              style: TextStyle(
                                color: option.text,
                                fontSize: 12,
                                fontWeight:
                                    selected ? FontWeight.w700 : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Text(
                  s['language'],
                  style: TextStyle(color: palette.textWeak, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    ChoiceChip(
                      label: Text(s['kurdish']),
                      selected: _store.locale == 'ku',
                      onSelected: (bool _) => setState(() => _store.setLocale('ku')),
                    ),
                    ChoiceChip(
                      label: Text(s['english']),
                      selected: _store.locale == 'en',
                      onSelected: (bool _) => setState(() => _store.setLocale('en')),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SectionCard(
            title: s['connection'],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    ChoiceChip(
                      label: Text(s['modeDirect']),
                      selected: direct,
                      onSelected: (bool _) =>
                          setState(() => _store.setMode(ClientMode.direct)),
                    ),
                    ChoiceChip(
                      label: Text(s['modeServer']),
                      selected: !direct,
                      onSelected: (bool _) =>
                          setState(() => _store.setMode(ClientMode.server)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (direct) ...<Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: providerPresets.map((ProviderPreset preset) {
                      final bool selected = _store.providerPresetId == preset.id;
                      return ChoiceChip(
                        label: Text(preset.label),
                        selected: selected,
                        onSelected: (bool _) => setState(() {
                          _store.setProviderPreset(preset.id);
                          _baseUrl.text = _store.baseUrl;
                          _model.text = _store.model;
                        }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _apiKey,
                    obscureText: _obscure,
                    autocorrect: false,
                    enableSuggestions: false,
                    onChanged: _store.setApiKey,
                    decoration: InputDecoration(
                      labelText: s['apiKey'],
                      hintText: s['pasteKey'],
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                          color: palette.textWeak,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _baseUrl,
                    autocorrect: false,
                    enableSuggestions: false,
                    keyboardType: TextInputType.url,
                    textDirection: TextDirection.ltr,
                    onChanged: _store.setBaseUrl,
                    decoration: InputDecoration(labelText: s['baseUrl']),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _model,
                    autocorrect: false,
                    enableSuggestions: false,
                    textDirection: TextDirection.ltr,
                    onChanged: _store.setModel,
                    decoration: InputDecoration(
                      labelText: s['model'],
                      hintText: s['modelHint'],
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _systemPrompt,
                    minLines: 2,
                    maxLines: 5,
                    onChanged: _store.setSystemPrompt,
                    decoration: InputDecoration(
                      labelText: s['systemPrompt'],
                      hintText: s['systemPromptHint'],
                    ),
                  ),
                ] else ...<Widget>[
                  TextField(
                    controller: _serverUrl,
                    autocorrect: false,
                    enableSuggestions: false,
                    keyboardType: TextInputType.url,
                    textDirection: TextDirection.ltr,
                    onChanged: _store.setServerUrl,
                    decoration: InputDecoration(
                      labelText: s['serverUrl'],
                      hintText: s['serverUrlHint'],
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _serverKey,
                    autocorrect: false,
                    enableSuggestions: false,
                    obscureText: true,
                    textDirection: TextDirection.ltr,
                    onChanged: _store.setServerKey,
                    decoration: InputDecoration(
                      labelText: '${s['serverKey']} (${s['optional']})',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _projectDir,
                    autocorrect: false,
                    enableSuggestions: false,
                    textDirection: TextDirection.ltr,
                    onChanged: _store.setProjectDir,
                    decoration: InputDecoration(
                      labelText: '${s['projectDir']} (${s['optional']})',
                      hintText: s['projectDirHint'],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _test,
                  icon: _busy
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.wifi_tethering, size: 17),
                  label: Text(_busy ? s['testing'] : s['testConnection']),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: palette.border),
                    foregroundColor: palette.text,
                  ),
                ),
                if (_status != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    _status!,
                    style: TextStyle(
                      color: _statusOk ? palette.accent : palette.colorError,
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          SectionCard(
            title: s['data'],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _clearAll,
                    icon: Icon(Icons.delete_outline, size: 17, color: palette.colorError),
                    label: Text(
                      s['clearAllData'],
                      style: TextStyle(color: palette.colorError),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: palette.colorError.withOpacity(0.5),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SectionCard(
            title: s['about'],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  s['aboutText'],
                  style: TextStyle(
                    color: palette.textWeak,
                    fontSize: 12.5,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Text(
                      'Arcode Mobile 1.0.4',
                      style: TextStyle(color: palette.text, fontSize: 12.5),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          const ClipboardData(text: kRepoUrl),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(s['copied'])),
                        );
                      },
                      icon: const Icon(Icons.link, size: 16),
                      label: Text(s['github']),
                    ),
                  ],
                ),
                Text(
                  s['disclaimer'],
                  style: TextStyle(
                    color: palette.textWeak,
                    fontSize: 11.5,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
