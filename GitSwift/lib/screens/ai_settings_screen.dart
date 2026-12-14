import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import '../services/ai_summary_service.dart';
import '../services/link_router.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';

/// Pick a provider, paste a key, choose a model, test it, save it.
class AiSettingsScreen extends StatefulWidget {
  final AiSummaryService? service;
  const AiSettingsScreen({super.key, this.service});

  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  late final AiSummaryService _svc = widget.service ?? AiSummaryService.instance;
  final _key = TextEditingController();
  final _model = TextEditingController();
  final _url = TextEditingController();
  AiProvider _provider = AiProvider.gemini;
  bool _loading = true;
  bool _show = false;
  bool _testing = false;
  bool _hadKey = false;
  String? _testResult;
  bool _testOk = false;
  CancelToken? _cancel;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _cancel?.cancel();
    _key.dispose();
    _model.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _load([AiProvider? p]) async {
    final provider = p ?? await _svc.activeProvider();
    final cfg = await _svc.getConfigFor(provider);
    if (!mounted) return;
    setState(() {
      _provider = provider;
      _key.text = cfg.apiKey;
      _model.text = cfg.model;
      _url.text = cfg.baseUrl;
      _hadKey = cfg.hasKey;
      _show = false;
      _testResult = null;
      _loading = false;
    });
  }

  AiConfig _current() => AiConfig(
        provider: _provider,
        apiKey: _key.text.trim(),
        baseUrl: _provider.isCustom ? _url.text.trim() : _provider.baseUrl,
        model: _model.text.trim(),
      );

  Future<void> _pickProvider() async {
    final picked = await showGsSheet<AiProvider>(
      context,
      Padding(
        padding: const EdgeInsets.all(Gs.l),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('AI provider', style: Gs.of(context).heading),
              const SizedBox(height: Gs.m),
              for (final p in AiProvider.values)
                GsRow(
                  glyph: p == _provider ? GsGlyph.check : null,
                  iconColor: Gs.accent,
                  title: p.label,
                  onTap: () => Navigator.pop(context, p),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && picked != _provider) await _load(picked);
  }

  Future<void> _test() async {
    final cfg = _current();
    _cancel?.cancel();
    final token = _cancel = CancelToken();
    setState(() {
      _testing = true;
      _testResult = null;
    });
    try {
      await _svc.test(cfg, cancel: token);
      if (!mounted) return;
      setState(() {
        _testOk = true;
        _testResult = 'Connected. ${cfg.provider.label} · ${cfg.model}';
      });
    } on AiException catch (e) {
      if (!mounted || e.kind == AiErrorKind.cancelled) return;
      setState(() {
        _testOk = false;
        _testResult = e.message;
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    final cfg = _current();
    if (cfg.provider.isCustom && !AiConfig.isValidEndpoint(cfg.baseUrl)) {
      showGsToast(context, 'Endpoint must start with https://', error: true);
      return;
    }
    await _svc.saveConfig(cfg);
    if (!mounted) return;
    showGsToast(context, 'AI settings saved');
    Navigator.pop(context, true);
  }

  Future<void> _removeKey() async {
    await _svc.clearKey(_provider);
    if (!mounted) return;
    setState(() {
      _key.clear();
      _hadKey = false;
      _testResult = null;
    });
    showGsToast(context, '${_provider.label} key removed');
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: 'AI Summary',
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(Gs.l), child: GsSkeleton(height: 160))
          : ListView(
              padding: EdgeInsets.fromLTRB(Gs.l, 0, Gs.l,
                  MediaQuery.of(context).viewInsets.bottom + Gs.l),
              children: [
                Text(
                    'Bring your own key. It stays on this device, in secure '
                    'storage, and is sent only to the provider you pick.',
                    style: g.caption),
                const SizedBox(height: Gs.m),
                GsGroupCard(children: [
                  GsRow(
                    title: 'Provider',
                    subtitle: _provider.label,
                    onTap: _pickProvider,
                  ),
                ]),
                const SizedBox(height: Gs.l),
                Row(
                  children: [
                    Expanded(child: Text('API key', style: g.heading)),
                    GsTextButton(_show ? 'Hide' : 'Show',
                        onTap: () => setState(() => _show = !_show)),
                    if (_provider.keyUrl.isNotEmpty)
                      GsTextButton('Get a key',
                          onTap: () => openLink(_provider.keyUrl)),
                  ],
                ),
                GsInput(
                  controller: _key,
                  hint: _provider.keyRequired ? 'Paste your key' : 'Optional',
                  obscure: !_show,
                ),
                if (_provider.isCustom) ...[
                  const SizedBox(height: Gs.l),
                  Text('Endpoint', style: g.heading),
                  const SizedBox(height: Gs.s),
                  GsInput(
                      controller: _url, hint: 'https://host/v1 (OpenAI style)'),
                ],
                const SizedBox(height: Gs.l),
                Text('Model', style: g.heading),
                const SizedBox(height: Gs.s),
                GsInput(controller: _model, hint: 'Model name'),
                if (_provider.models.isNotEmpty)
                  Wrap(
                    children: [
                      for (final m in _provider.models)
                        GsTextButton(m,
                            onTap: () => setState(() => _model.text = m)),
                    ],
                  ),
                const SizedBox(height: Gs.l),
                if (_testResult != null) ...[
                  Text(_testResult!,
                      style: g.caption.copyWith(
                          color: _testOk ? g.accentText : g.text)),
                  const SizedBox(height: Gs.m),
                ],
                GsButton('Test connection',
                    primary: false,
                    loading: _testing,
                    onTap: _testing ? null : _test),
                const SizedBox(height: Gs.s),
                GsButton('Save', onTap: _save),
                if (_hadKey)
                  Center(child: GsTextButton('Remove key', onTap: _removeKey)),
              ],
            ),
    );
  }
}
