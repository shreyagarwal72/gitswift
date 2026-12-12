import 'package:flutter/material.dart';
import '../services/alerts_service.dart';
import '../theme/app_theme.dart';
import '../ui/controls.dart';
import '../ui/icons.dart';
import '../ui/tokens.dart';
import 'common.dart';

class AlertsToggle extends StatefulWidget {
  const AlertsToggle({super.key});

  @override
  State<AlertsToggle> createState() => _AlertsToggleState();
}

class _AlertsToggleState extends State<AlertsToggle> {
  bool _on = false;

  @override
  void initState() {
    super.initState();
    AlertsService.isEnabled().then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  @override
  Widget build(BuildContext context) => GsToggleRow(
        glyph: GsGlyph.bell,
        title: 'Background alerts',
        value: _on,
        onChanged: (v) => runAction(context, () async {
          final state = await AlertsService.setEnabled(v);
          if (mounted) setState(() => _on = state);
        }),
      );
}

class AccentPicker extends StatelessWidget {
  const AccentPicker({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(Gs.m),
        child: GsSegmented(
          options: const ['Orange', 'Blue', 'Green', 'Purple'],
          selectedIndex: AppTheme.accent.value,
          onChanged: AppTheme.setAccent,
        ),
      );
}
