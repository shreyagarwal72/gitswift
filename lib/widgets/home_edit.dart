import 'package:flutter/material.dart';
import '../services/home_data.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/icons.dart';
import '../ui/tokens.dart';

/// Sheet to show, hide and reorder the home screen sections.
Future<void> showHomeEditor(BuildContext context, HomeLayout layout,
        ValueChanged<HomeLayout> onChanged) =>
    showGsSheet<void>(
        context, _HomeEditor(layout: layout, onChanged: onChanged));

class _HomeEditor extends StatefulWidget {
  final HomeLayout layout;
  final ValueChanged<HomeLayout> onChanged;
  const _HomeEditor({required this.layout, required this.onChanged});

  @override
  State<_HomeEditor> createState() => _HomeEditorState();
}

class _HomeEditorState extends State<_HomeEditor> {
  late HomeLayout _layout = widget.layout;

  void _set(HomeLayout next) {
    setState(() => _layout = next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Edit home page', style: g.heading),
        const SizedBox(height: Gs.m),
        for (final (i, section) in _layout.order.indexed)
          Row(
            children: [
              Expanded(child: Text(section.label, style: g.body)),
              if (i > 0)
                RotatedBox(
                  quarterTurns: 2,
                  child: GsIconButton(GsGlyph.chevronDown,
                      label: 'Move ${section.label} up',
                      onTap: () => _set(_layout.move(section, -1))),
                )
              else
                const SizedBox(width: 44),
              if (i < _layout.order.length - 1)
                GsIconButton(GsGlyph.chevronDown,
                    label: 'Move ${section.label} down',
                    onTap: () => _set(_layout.move(section, 1)))
              else
                const SizedBox(width: 44),
              const SizedBox(width: Gs.s),
              GsToggle(
                value: !_layout.hidden.contains(section),
                semanticLabel: 'Show ${section.label}',
                onChanged: (on) => _set(_layout.copyWith(
                    hidden: on
                        ? ({..._layout.hidden}..remove(section))
                        : {..._layout.hidden, section})),
              ),
            ],
          ),
      ],
    );
  }
}
