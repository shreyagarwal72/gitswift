import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'tokens.dart';

/// Selection handles: a plain accent circle under the end of the selection.
class GsSelectionControls extends TextSelectionControls {
  static const double _size = 22;

  @override
  Size getHandleSize(double textLineHeight) => const Size(_size, _size);

  @override
  Offset getHandleAnchor(TextSelectionHandleType type, double textLineHeight) =>
      switch (type) {
        TextSelectionHandleType.left => const Offset(_size, 0),
        TextSelectionHandleType.right => Offset.zero,
        TextSelectionHandleType.collapsed => const Offset(_size / 2, 0),
      };

  @override
  Widget buildHandle(
    BuildContext context,
    TextSelectionHandleType type,
    double textLineHeight, [
    VoidCallback? onTap,
  ]) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onTap: onTap,
    child: SizedBox(
      width: _size,
      height: _size,
      child: CustomPaint(painter: _HandlePainter(Gs.accent)),
    ),
  );

  // The Cut / Copy / Paste bar comes from the context menu builder below.
  @override
  Widget buildToolbar(
    BuildContext context,
    Rect globalEditableRegion,
    double textLineHeight,
    Offset selectionMidpoint,
    List<TextSelectionPoint> endpoints,
    TextSelectionDelegate delegate,
    ValueListenable<ClipboardStatus>? clipboardStatus,
    Offset? lastSecondaryTapDownPosition,
  ) => const SizedBox.shrink();
}

class _HandlePainter extends CustomPainter {
  final Color color;
  _HandlePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      size.center(Offset.zero),
      size.width / 2 - 1,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_HandlePainter old) => old.color != color;
}

final GsSelectionControls gsSelectionControls = GsSelectionControls();

String _menuLabel(ContextMenuButtonItem item) {
  final label = item.label;
  if (label != null) return label;
  return switch (item.type) {
    ContextMenuButtonType.cut => 'Cut',
    ContextMenuButtonType.copy => 'Copy',
    ContextMenuButtonType.paste => 'Paste',
    ContextMenuButtonType.selectAll => 'Select all',
    ContextMenuButtonType.delete => 'Delete',
    ContextMenuButtonType.lookUp => 'Look up',
    ContextMenuButtonType.searchWeb => 'Search',
    ContextMenuButtonType.share => 'Share',
    _ => '',
  };
}

/// Pill with Cut / Copy / Paste above or below the selection.
class GsContextMenu extends StatelessWidget {
  final TextSelectionToolbarAnchors anchors;
  final List<ContextMenuButtonItem> items;
  const GsContextMenu({super.key, required this.anchors, required this.items});

  static const double _edge = 8;

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final buttons = [
      for (final item in items)
        if (item.onPressed != null && _menuLabel(item).isNotEmpty) item,
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();

    final top = MediaQuery.paddingOf(context).top + _edge;
    final shift = Offset(_edge, top);
    final below = anchors.secondaryAnchor ?? anchors.primaryAnchor;

    return TextFieldTapRegion(
      child: Padding(
        padding: EdgeInsets.fromLTRB(_edge, top, _edge, _edge),
        child: CustomSingleChildLayout(
          delegate: TextSelectionToolbarLayoutDelegate(
            anchorAbove: anchors.primaryAnchor - shift,
            anchorBelow: below - shift,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: g.text,
              borderRadius: BorderRadius.circular(Gs.pill),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 16,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in buttons)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: item.onPressed,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Text(
                        _menuLabel(item),
                        style: TextStyle(
                          fontSize: Gs.fsBody,
                          fontWeight: FontWeight.w600,
                          color: g.bg,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A text box without Material: [EditableText] plus tap, drag and
/// long-press selection, a hint, and the app's own selection handles and
/// Cut / Copy / Paste bar. It has no frame or padding of its own; wrap it in
/// the container that gives it its look.
class GsTextInput extends StatefulWidget {
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final UndoHistoryController? undoController;
  final String? hint;
  final TextStyle? style;
  final TextStyle? hintStyle;
  final Color? cursorColor;
  final int? minLines;
  final int? maxLines;
  final bool expands;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final bool obscureText;
  final bool autocorrect;
  final bool enableSuggestions;
  final bool autofocus;
  final bool readOnly;
  final EdgeInsetsGeometry padding;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  const GsTextInput({
    super.key,
    this.controller,
    this.focusNode,
    this.undoController,
    this.hint,
    this.style,
    this.hintStyle,
    this.cursorColor,
    this.minLines,
    this.maxLines = 1,
    this.expands = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.obscureText = false,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.autofocus = false,
    this.readOnly = false,
    this.padding = EdgeInsets.zero,
    this.onChanged,
    this.onSubmitted,
  });

  @override
  State<GsTextInput> createState() => _GsTextInputState();
}

class _GsTextInputState extends State<GsTextInput>
    implements TextSelectionGestureDetectorBuilderDelegate {
  final GlobalKey<EditableTextState> _editableKey =
      GlobalKey<EditableTextState>();
  late final TextSelectionGestureDetectorBuilder _gestures =
      TextSelectionGestureDetectorBuilder(delegate: this);
  TextEditingController? _ownController;
  FocusNode? _ownFocus;

  TextEditingController get _controller =>
      widget.controller ?? (_ownController ??= TextEditingController());
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  GlobalKey<EditableTextState> get editableTextKey => _editableKey;
  @override
  bool get forcePressEnabled => false;
  @override
  bool get selectionEnabled => !widget.obscureText;

  @override
  void dispose() {
    _ownController?.dispose();
    _ownFocus?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final style = widget.style ?? g.body;
    final cursor = widget.cursorColor ?? Gs.accent;
    final multiline = widget.maxLines != 1;

    final editable = EditableText(
      key: _editableKey,
      controller: _controller,
      focusNode: _focus,
      style: style,
      cursorColor: cursor,
      backgroundCursorColor: g.muted,
      selectionColor: cursor.withOpacity(0.3),
      selectionControls: gsSelectionControls,
      contextMenuBuilder: (context, state) => GsContextMenu(
        anchors: state.contextMenuAnchors,
        items: state.contextMenuButtonItems,
      ),
      keyboardType:
          widget.keyboardType ??
          (multiline ? TextInputType.multiline : TextInputType.text),
      textInputAction: widget.textInputAction,
      textCapitalization: widget.textCapitalization,
      keyboardAppearance: g.dark ? Brightness.dark : Brightness.light,
      minLines: widget.minLines,
      maxLines: widget.obscureText ? 1 : widget.maxLines,
      expands: widget.expands,
      obscureText: widget.obscureText,
      autocorrect: widget.autocorrect,
      enableSuggestions: widget.enableSuggestions,
      autofocus: widget.autofocus,
      readOnly: widget.readOnly,
      undoController: widget.undoController,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      rendererIgnoresPointer: true,
    );

    final field = _gestures.buildGestureDetector(
      behavior: HitTestBehavior.translucent,
      child: editable,
    );

    final hint = widget.hint;
    return Padding(
      padding: widget.padding,
      child: hint == null
          ? field
          : ValueListenableBuilder<TextEditingValue>(
              valueListenable: _controller,
              builder: (context, value, _) => Stack(
                fit: StackFit.passthrough,
                children: [
                  if (value.text.isEmpty)
                    IgnorePointer(
                      child: Text(hint, style: widget.hintStyle ?? g.caption),
                    ),
                  field,
                ],
              ),
            ),
    );
  }
}

/// Text the reader can select and copy.
class GsSelectable extends StatelessWidget {
  final Widget child;
  const GsSelectable({super.key, required this.child});

  @override
  Widget build(BuildContext context) => SelectableRegion(
    selectionControls: gsSelectionControls,
    contextMenuBuilder: (context, state) => GsContextMenu(
      anchors: state.contextMenuAnchors,
      items: state.contextMenuButtonItems,
    ),
    child: child,
  );
}
