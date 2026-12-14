import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../screens/ai_settings_screen.dart';
import '../services/ai_summary_service.dart';
import '../ui/components.dart';
import '../ui/gs_markdown.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';

/// Opens a bottom sheet with an AI summary made with the user's own key.
Future<void> showAiSummarySheet(
  BuildContext context, {
  required String kind,
  required String title,
  String body = '',
  Future<String> Function()? loadBody,
  AiSummaryService? service,
}) {
  return showGsSheet<void>(
    context,
    _AiSummaryBody(
      kind: kind,
      title: title,
      body: body,
      loadBody: loadBody,
      service: service ?? AiSummaryService.instance,
    ),
  );
}

enum _Phase { loading, streaming, done, error }

class _AiSummaryBody extends StatefulWidget {
  final String kind;
  final String title;
  final String body;
  final Future<String> Function()? loadBody;
  final AiSummaryService service;
  const _AiSummaryBody({
    required this.kind,
    required this.title,
    required this.body,
    required this.loadBody,
    required this.service,
  });

  @override
  State<_AiSummaryBody> createState() => _AiSummaryBodyState();
}

class _AiSummaryBodyState extends State<_AiSummaryBody> {
  _Phase _phase = _Phase.loading;
  String _text = '';
  AiException? _error;
  CancelToken? _cancel;
  String? _loadedBody;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _cancel?.cancel();
    super.dispose();
  }

  Future<void> _run({bool fresh = false}) async {
    _cancel?.cancel();
    final token = _cancel = CancelToken();
    setState(() => _phase = _Phase.loading);
    try {
      final body =
          _loadedBody ??= await widget.loadBody?.call() ?? widget.body;
      if (!mounted || token.isCancelled) return;
      await for (final t in widget.service.summarizeStream(
        kind: widget.kind,
        title: widget.title,
        body: body,
        fresh: fresh,
        cancel: token,
      )) {
        if (!mounted || token.isCancelled) return;
        setState(() {
          _text = t;
          _phase = _Phase.streaming;
        });
      }
      if (!mounted || token.isCancelled) return;
      setState(() => _phase = _Phase.done);
    } catch (e) {
      if (!mounted || token.isCancelled) return;
      final err = e is AiException ? e : aiErrorFrom(e);
      if (err.kind == AiErrorKind.cancelled) return;
      setState(() {
        _error = err;
        _phase = _Phase.error;
      });
    }
  }

  Future<void> _openSettings() async {
    final saved = await Navigator.push<bool>(
        context, gsRoute(const AiSettingsScreen()));
    if (saved == true && mounted) _run();
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final needsSetup = _error?.kind == AiErrorKind.missingKey ||
        _error?.kind == AiErrorKind.auth ||
        _error?.kind == AiErrorKind.badEndpoint ||
        _error?.kind == AiErrorKind.modelNotFound;
    return Padding(
      padding: const EdgeInsets.all(Gs.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('AI Summary', style: g.heading),
          const SizedBox(height: Gs.m),
          if (_phase == _Phase.loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: Gs.l),
              child: GsSkeleton(height: 80),
            )
          else if (_phase == _Phase.error) ...[
            Text(_error?.message ?? 'Something went wrong.', style: g.body),
            const SizedBox(height: Gs.l),
            if (needsSetup ||
                (_error?.message.contains('401') ?? false) ||
                (_error?.message.contains('404') ?? false)) ...[
              GsButton('Open AI settings', onTap: _openSettings),
              const SizedBox(height: Gs.s),
              GsButton('Try again',
                  primary: false, onTap: () => _run(fresh: true)),
            ] else
              GsButton('Try again', onTap: () => _run(fresh: true)),
          ] else ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: SingleChildScrollView(
                child: GsMarkdown(data: _text, selectable: true),
              ),
            ),
            const SizedBox(height: Gs.l),
            if (_phase == _Phase.done)
              Row(
                children: [
                  Expanded(
                    child: GsButton('Copy', primary: false, onTap: () async {
                      await Clipboard.setData(ClipboardData(text: _text));
                      if (context.mounted) showGsToast(context, 'Copied');
                    }),
                  ),
                  const SizedBox(width: Gs.s),
                  Expanded(
                    child: GsButton('Redo',
                        primary: false, onTap: () => _run(fresh: true)),
                  ),
                ],
              ),
          ],
          const SizedBox(height: Gs.s),
          GsButton('Close',
              primary: _phase == _Phase.done,
              onTap: () => Navigator.pop(context)),
        ],
      ),
    );
  }
}
