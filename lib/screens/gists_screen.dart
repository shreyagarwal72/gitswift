import 'package:flutter/widgets.dart';
import '../services/github_service.dart';
import '../widgets/common.dart';
import 'create_gist_dialog.dart';
import 'gist_screen.dart';
import '../ui/colors.dart';
import '../ui/components.dart';
import '../ui/motion.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../ui/icons.dart';

class GistsScreen extends StatefulWidget {
  final GitHubService github;

  const GistsScreen({super.key, required this.github});

  @override
  State<GistsScreen> createState() => _GistsScreenState();
}

class _GistsScreenState extends State<GistsScreen> {
  final _gists = <Map<String, dynamic>>[];
  int _page = 0;
  bool _more = false;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final page = reset ? 1 : _page + 1;
    try {
      final items = await widget.github.getUserGists(page: page);
      if (!mounted) return;
      setState(() {
        if (reset) _gists.clear();
        _gists.addAll(items);
        _page = page;
        _more = items.length == GitHubService.gistsPerPage;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(String id) async {
    await Navigator.push(
        context, gsRoute(GistScreen(github: widget.github, id: id)));
    // It may have been deleted there.
    if (mounted) await _load(reset: true);
  }

  Future<void> _create() async {
    if (await showCreateGistDialog(context, widget.github) && mounted) {
      await _load(reset: true);
    }
  }

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: 'My Gists',
        actions: [
          GsIconButton(GsGlyph.add,
              label: 'New gist', color: Colors.white, onTap: _create),
        ],
        body: GsRefresh(
          onRefresh: () => _load(reset: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(Gs.l),
            children: _rows(),
          ),
        ),
      );

  List<Widget> _rows() {
    if (_loading && _gists.isEmpty) {
      return const [
        GsSkeleton(height: 64),
        SizedBox(height: 10),
        GsSkeleton(height: 64),
        SizedBox(height: 10),
        GsSkeleton(height: 64),
      ];
    }
    return [
      if (_error != null) ...[
        GsState(friendlyError(_error),
            onRetry: () => _load(reset: _gists.isEmpty)),
        const SizedBox(height: 10),
      ] else if (_gists.isEmpty)
        const GsState('No gists found'),
      for (final g in _gists) ...[
        _row(g),
        const SizedBox(height: 10),
      ],
      if (_more && _error == null)
        GsButton('Load more',
            primary: false, loading: _loading, onTap: () => _load()),
    ];
  }

  Widget _row(Map<String, dynamic> g) {
    final names = (g['files'] as Map?)?.keys.join(', ') ?? '';
    final desc = (g['description'] ?? '').toString().trim();
    final kind = g['public'] == true ? 'Public' : 'Secret';
    return GsRow(
      card: true,
      glyph: GsGlyph.gist,
      iconColor: Gs.accent,
      title: names.isEmpty ? 'Untitled gist' : names,
      subtitle: '$kind · ${desc.isEmpty ? 'No description' : desc}',
      mono: true,
      onTap: () => _open(g['id'].toString()),
    );
  }
}
