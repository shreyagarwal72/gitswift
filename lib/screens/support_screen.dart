import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import '../services/error_log.dart';
import '../theme/app_theme.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/log_and_backup.dart';

/// Settings backup through the clipboard, and the local error log.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  late Future<List<String>> _log = ErrorLog.read();

  Future<void> _copy(String text, String done) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) showGsToast(context, done);
  }

  Future<void> _import() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    try {
      final s = decodeBackup(data?.text ?? '');
      await AppTheme.setDark(s.dark);
      await AppTheme.setAmoled(s.amoled);
      await AppTheme.setAccent(s.accent);
      if (mounted) showGsToast(context, 'Settings restored');
    } on FormatException {
      if (mounted) {
        showGsToast(context, 'Clipboard has no GitSwift backup.', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GsScaffold(
      title: 'Backup and logs',
      body: ListView(
        padding: const EdgeInsets.all(Gs.l),
        children: [
          GsGroup(label: 'Settings backup', children: [
            GsRow(
              title: 'Copy backup',
              subtitle: 'Theme, AMOLED and accent. No accounts or tokens.',
              onTap: () => _copy(
                  encodeBackup(
                    dark: AppTheme.themeMode.value == GsThemeMode.dark,
                    amoled: AppTheme.amoled.value,
                    accent: AppTheme.accent.value,
                  ),
                  'Backup copied. Save it somewhere safe.'),
            ),
            GsRow(title: 'Restore from clipboard', onTap: _import),
          ]),
          const SizedBox(height: Gs.l),
          FutureBuilder<List<String>>(
            future: _log,
            builder: (context, snapshot) {
              final entries = snapshot.data ?? const <String>[];
              return GsGroup(label: 'Error log', children: [
                if (entries.isEmpty)
                  const GsRow(title: 'No errors recorded')
                else ...[
                  GsRow(
                    title: 'Copy log (${entries.length})',
                    subtitle: 'Check it for private names before sharing.',
                    onTap: () => _copy(entries.join('\n\n'), 'Log copied'),
                  ),
                  GsRow(
                    title: 'Clear log',
                    onTap: () async {
                      await ErrorLog.clear();
                      if (mounted) setState(() => _log = ErrorLog.read());
                    },
                  ),
                  for (final e in entries.reversed.take(20))
                    GsRow(title: e.split('\n').first, mono: true),
                ],
              ]);
            },
          ),
        ],
      ),
    );
  }
}
