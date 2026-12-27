import 'package:flutter/material.dart';

import '../i18n.dart';
import '../main.dart';
import '../models.dart';
import '../net/arcode_server.dart';
import '../net/providers.dart';
import '../store.dart';
import '../theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.store});

  final AppStore store;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final TextEditingController _apiKey;
  late final TextEditingController _baseUrl;
  late final TextEditingController _model;
  late final TextEditingController _serverUrl;
  late final TextEditingController _serverKey;
  late final TextEditingController _projectDir;

  bool _busy = false;
  bool _obscure = true;
  bool _loadingModels = false;
  String? _status;
  bool _statusOk = false;
  List<String> _models = <String>[];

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
  }

  @override
  void dispose() {
    _apiKey.dispose();
    _baseUrl.dispose();
    _model.dispose();
    _serverUrl.dispose();
    _serverKey.dispose();
    _projectDir.dispose();
    super.dispose();
  }

  bool get _canStart {
    if (_store.mode == ClientMode.server) {
      return _store.serverUrl.trim().isNotEmpty;
    }
    return _store.baseUrl.trim().isNotEmpty && _store.model.trim().isNotEmpty;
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
        final ArcodeServerClient client = _store.serverClient;
        final String version = await client.engineVersion();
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

  Future<void> _fetchModels() async {
    setState(() => _loadingModels = true);
    try {
      final List<String> models =
          await DirectChatClient().listModels(_store.directConfig);
      if (!mounted) return;
      setState(() {
        _models = models;
        if (models.isNotEmpty && !models.contains(_model.text)) {
          _model.text = models.first;
          _store.setModel(models.first);
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _status = error.toString();
        _statusOk = false;
      });
    } finally {
      if (mounted) setState(() => _loadingModels = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Strings s = _store.t;
    final ArcodePalette palette = context.palette;
    final bool direct = _store.mode == ClientMode.direct;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 26, 18, 40),
          children: <Widget>[
            const Center(child: ArcodeMark(size: 58)),
            const SizedBox(height: 16),
            Text(
              s['welcome'],
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.text,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              s['welcomeSub'],
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textWeak, fontSize: 14, height: 1.6),
            ),
            const SizedBox(height: 24),
            _Section(
              title: s['chooseMode'],
              child: Column(
                children: <Widget>[
                  _ModeCard(
                    title: s['modeDirect'],
                    subtitle: s['modeDirectSub'],
                    icon: Icons.key_outlined,
                    selected: direct,
                    onTap: () => setState(() => _store.setMode(ClientMode.direct)),
                  ),
                  const SizedBox(height: 10),
                  _ModeCard(
                    title: s['modeServer'],
                    subtitle: s['modeServerSub'],
                    icon: Icons.dns_outlined,
                    selected: !direct,
                    onTap: () => setState(() => _store.setMode(ClientMode.server)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (direct) _directForm(s, palette) else _serverForm(s, palette),
            const SizedBox(height: 16),
            if (_status != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (_statusOk ? palette.accent : palette.colorError)
                      .withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: (_statusOk ? palette.accent : palette.colorError)
                        .withOpacity(0.45),
                  ),
                ),
                child: Text(
                  _status!,
                  style: TextStyle(
                    color: _statusOk ? palette.text : palette.colorError,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _test,
                    icon: _busy
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.wifi_tethering, size: 18),
                    label: Text(_busy ? s['testing'] : s['testConnection']),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(color: palette.border),
                      foregroundColor: palette.text,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _canStart
                  ? () => _store.setOnboarded(true)
                  : null,
              style: FilledButton.styleFrom(
                backgroundColor: palette.accent,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                s['start'],
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              s['disclaimer'],
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textWeak, fontSize: 11.5, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }

  Widget _directForm(Strings s, ArcodePalette palette) {
    return _Section(
      title: s['provider'],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: providerPresets.map((ProviderPreset preset) {
              final bool selected = _store.providerPresetId == preset.id;
              return ChoiceChip(
                label: Text(preset.label),
                selected: selected,
                onSelected: (bool _) {
                  setState(() {
                    _store.setProviderPreset(preset.id);
                    _baseUrl.text = _store.baseUrl;
                    _model.text = _store.model;
                    _models = <String>[];
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _apiKey,
            obscureText: _obscure,
            onChanged: _store.setApiKey,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: s['apiKey'],
              hintText: s['pasteKey'],
              helperText: s['apiKeyHint'],
              helperStyle: TextStyle(color: palette.textWeak, fontSize: 11),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  size: 19,
                  color: palette.textWeak,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _baseUrl,
            onChanged: _store.setBaseUrl,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.url,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: s['baseUrl'],
              hintText: s['baseUrlHint'],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _model,
            onChanged: _store.setModel,
            autocorrect: false,
            enableSuggestions: false,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: s['model'],
              hintText: s['modelHint'],
              suffixIcon: IconButton(
                tooltip: s['fetchModels'],
                icon: _loadingModels
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_outlined, size: 19),
                onPressed: _loadingModels ? null : _fetchModels,
              ),
            ),
          ),
          if (_models.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _models.take(40).map((String name) {
                return ChoiceChip(
                  label: Text(name, style: const TextStyle(fontSize: 12)),
                  selected: _model.text == name,
                  onSelected: (bool _) => setState(() {
                    _model.text = name;
                    _store.setModel(name);
                  }),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            s['directNote'],
            style: TextStyle(color: palette.textWeak, fontSize: 11.5, height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _serverForm(Strings s, ArcodePalette palette) {
    return _Section(
      title: s['connection'],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _serverUrl,
            onChanged: _store.setServerUrl,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.url,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: s['serverUrl'],
              hintText: s['serverUrlHint'],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _serverKey,
            onChanged: _store.setServerKey,
            autocorrect: false,
            enableSuggestions: false,
            obscureText: true,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: '${s['serverKey']} (${s['optional']})',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _projectDir,
            onChanged: _store.setProjectDir,
            autocorrect: false,
            enableSuggestions: false,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: '${s['projectDir']} (${s['optional']})',
              hintText: s['projectDirHint'],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            s['serverNote'],
            style: TextStyle(color: palette.textWeak, fontSize: 11.5, height: 1.6),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ArcodePalette palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              color: palette.text,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ArcodePalette palette = context.palette;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? palette.accent.withOpacity(0.12)
              : palette.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? palette.accent : palette.border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: selected ? palette.accent : palette.textWeak),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: palette.textWeak,
                      fontSize: 11.5,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            if (selected) Icon(Icons.check_circle, size: 18, color: palette.accent),
          ],
        ),
      ),
    );
  }
}
