import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import '../services/ai_summary_service.dart';
import '../ui/components.dart';
import '../ui/tokens.dart';
import 'common.dart';

/// Shows a bottom sheet with an AI-generated summary using the user's BYOK key.
Future<void> showAiSummarySheet(
  BuildContext context, {
  required String kind,
  required String title,
  required String body,
}) {
  return showGsSheet<void>(
    context,
    Padding(
      padding: const EdgeInsets.all(Gs.l),
      child: FutureBuilder<String>(
        future: AiSummaryService.instance
            .summarize(kind: kind, title: title, body: body),
        builder: (ctx, snap) {
          final g = Gs.of(ctx);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('AI Summary', style: g.heading),
              const SizedBox(height: Gs.m),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: Gs.l),
                  child: GsSkeleton(height: 80),
                )
              else if (snap.hasError)
                Text(_aiError(snap.error), style: g.body)
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: SingleChildScrollView(
                    child: Text(snap.data ?? '', style: g.body),
                  ),
                ),
              const SizedBox(height: Gs.l),
              GsButton('Close', onTap: () => Navigator.pop(ctx)),
            ],
          );
        },
      ),
    ),
  );
}

String _aiError(Object? error) {
  if (error is DioException) {
    final code = error.response?.statusCode;
    final data = error.response?.data;
    final msg = data is Map
        ? (data['error'] is Map
                ? data['error']['message']
                : data['message'])
            ?.toString()
        : data?.toString();
    return 'AI error ${code ?? 'network'}: ${msg ?? error.message ?? error}';
  }
  return friendlyError(error);
}
