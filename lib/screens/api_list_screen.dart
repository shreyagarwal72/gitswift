import 'package:flutter/material.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import '../widgets/paged_list.dart';

typedef ApiRow = ({
  String title,
  String? subtitle,
  GsGlyph glyph,
  VoidCallback? onTap,
});

/// A list loaded from the API. Tap a row to open it, hold to delete, and
/// use the plus button to add. Used for most of the repository and account
/// tools.
class ApiListScreen extends StatefulWidget {
  final String title;
  final Future<List<Map<String, dynamic>>> Function()? load;

  /// Used instead of [load] for lists GitHub returns page by page.
  final Future<List<Map<String, dynamic>>> Function(int page)? loadPage;
  final int pageSize;
  final ApiRow Function(BuildContext context, Map<String, dynamic> item) row;

  /// Runs when a row is held and the person confirms.
  final Future<void> Function(Map<String, dynamic> item)? onDelete;
  final String deleteWord;

  /// Runs from the plus button; the list reloads afterwards.
  final Future<void> Function(BuildContext context)? onAdd;
  final String empty;

  const ApiListScreen({
    super.key,
    required this.title,
    this.load,
    this.loadPage,
    this.pageSize = 30,
    required this.row,
    this.onDelete,
    this.deleteWord = 'Delete',
    this.onAdd,
    this.empty = 'Nothing here yet',
  }) : assert(load != null || loadPage != null);

  @override
  State<ApiListScreen> createState() => _ApiListScreenState();
}

class _ApiListScreenState extends State<ApiListScreen> {
  final _paged = GlobalKey<PagedListState<Map<String, dynamic>>>();
  late Future<List<Map<String, dynamic>>> _future =
      widget.load?.call() ?? Future.value(const []);

  void _reload() {
    if (widget.loadPage != null) {
      _paged.currentState?.reload();
    } else {
      setState(() => _future = widget.load!());
    }
  }

  Future<void> _confirmDelete(
      BuildContext context, Map<String, dynamic> item, String name) async {
    final ok = await gsConfirm(context, '${widget.deleteWord} "$name"?',
        confirm: widget.deleteWord);
    if (!ok || !context.mounted) return;
    final done = await runAction(context, () => widget.onDelete!(item),
        success: 'Done');
    if (done && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: widget.title,
        actions: [
          if (widget.onAdd != null)
            GsIconButton(GsGlyph.add, label: 'Add', onTap: () async {
              await widget.onAdd!(context);
              if (mounted) _reload();
            }),
        ],
        body: GsRefresh(
          onRefresh: () async => _reload(),
          child: widget.loadPage != null
              ? PagedList<Map<String, dynamic>>(
                  key: _paged,
                  pageSize: widget.pageSize,
                  fetch: (page, _) => widget.loadPage!(page),
                  empty: widget.empty,
                  padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40),
                  spacing: Gs.s,
                  itemBuilder: (context, item) =>
                      GsGroup(children: [_row(context, item)]),
                )
              : FutureBuilder<List<Map<String, dynamic>>>(
            future: _future,
            builder: (context, snapshot) {
              const pad = EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40);
              if (snapshot.connectionState == ConnectionState.waiting) {
                return ListView(padding: pad, children: [
                  for (var i = 0; i < 4; i++) ...[
                    const GsSkeleton(height: 60),
                    const SizedBox(height: Gs.s),
                  ],
                ]);
              }
              if (snapshot.hasError) {
                return ListView(padding: pad, children: [
                  GsState(friendlyError(snapshot.error), onRetry: _reload),
                ]);
              }
              final items = snapshot.data ?? [];
              if (items.isEmpty) {
                return ListView(padding: pad, children: [GsState(widget.empty)]);
              }
              return ListView(padding: pad, children: [
                GsGroup(children: [
                  for (final item in items) _row(context, item),
                ]),
              ]);
            },
          ),
        ),
      );

  Widget _row(BuildContext context, Map<String, dynamic> item) {
    final r = widget.row(context, item);
    final tile = GsRow(
      glyph: r.glyph,
      title: r.title,
      subtitle: r.subtitle,
      onTap: r.onTap,
    );
    if (widget.onDelete == null) return tile;
    return GestureDetector(
      onLongPress: () => _confirmDelete(context, item, r.title),
      child: tile,
    );
  }
}

/// Asks for a few text values in one dialog. Null when cancelled.
Future<List<String>?> askFields(
  BuildContext context,
  String title,
  List<String> hints, {
  String action = 'Save',
  List<String>? initial,
  List<int>? lines,
}) {
  final controllers = [
    for (var i = 0; i < hints.length; i++)
      TextEditingController(
          text: initial != null && i < initial.length ? initial[i] : ''),
  ];
  return showGsDialog<List<String>>(
    context,
    title: title,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < hints.length; i++) ...[
          if (i > 0) const SizedBox(height: Gs.s),
          GsInput(
              controller: controllers[i],
              hint: hints[i],
              maxLines: lines != null && i < lines.length ? lines[i] : 1),
        ],
      ],
    ),
    actions: (ctx) => [
      GsButton(action,
          onTap: () => Navigator.pop(
              ctx, [for (final c in controllers) c.text.trim()])),
      GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
    ],
  );
}

ApiRow apiRow(String title,
        {String? subtitle,
        GsGlyph glyph = GsGlyph.file,
        VoidCallback? onTap}) =>
    (title: title, subtitle: subtitle, glyph: glyph, onTap: onTap);

/// The first 10 characters of an ISO date, or ''.
String shortDate(dynamic iso) {
  final s = (iso ?? '').toString();
  return s.length >= 10 ? s.substring(0, 10) : '';
}
