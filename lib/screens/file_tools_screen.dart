import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/diff_parser.dart';
import '../utils/find_lines.dart';
import '../widgets/common.dart';

/// Find, go to line, history and blame for one committed file.
class FileToolsScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final String path;
  final String? branch;
  final String content;

  const FileToolsScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    required this.path,
    required this.content,
    this.branch,
  });

  @override
  State<FileToolsScreen> createState() => _FileToolsScreenState();
}

class _FileToolsScreenState extends State<FileToolsScreen> {
  late final List<String> _lines = widget.content.split('\n');
  final _scroll = ScrollController();
  List<int> _matches = const [];
  int _at = 0;
  double _rowHeight = 20;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _jump(int index) {
    if (!_scroll.hasClients) return;
    _scroll.jumpTo(
        (index * _rowHeight).clamp(0.0, _scroll.position.maxScrollExtent));
  }

  void _find(String query) {
    setState(() {
      _matches = findLines(_lines, query);
      _at = 0;
    });
    if (_matches.isNotEmpty) _jump(_matches.first);
  }

  void _next() {
    if (_matches.isEmpty) return;
    setState(() => _at = (_at + 1) % _matches.length);
    _jump(_matches[_at]);
  }

  Future<void> _goToLine() async {
    var text = '';
    final go = await showGsDialog<bool>(
      context,
      title: 'Go to line (1 to ${_lines.length})',
      content: GsInput(hint: 'Line number', onChanged: (v) => text = v),
      actions: (ctx) => [
        GsButton('Go', onTap: () => Navigator.pop(ctx, true)),
        GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
      ],
    );
    final line = int.tryParse(text.trim());
    if (go != true || line == null || !mounted) return;
    _jump(line.clamp(1, _lines.length) - 1);
  }

  void _show(Widget screen) => Navigator.push(context, gsRoute(screen));

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final style = g.code.copyWith(fontSize: Gs.fsSmall);
    final scaler = MediaQuery.textScalerOf(context);
    _rowHeight = scaler.scale(12) * 1.7;
    final longest =
        _lines.fold<int>(0, (m, l) => l.length > m ? l.length : m);
    final width = 56 + longest * scaler.scale(12) * 0.65;
    final current = _matches.isEmpty ? -1 : _matches[_at];
    return GsScaffold(
      title: widget.path.split('/').last,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gs.l),
            child: GsInput(hint: 'Find in file', onChanged: _find),
          ),
          Padding(
            padding: const EdgeInsets.all(Gs.s),
            child: Wrap(spacing: Gs.s, runSpacing: Gs.s, children: [
              GsButton(
                  _matches.isEmpty
                      ? 'No matches'
                      : 'Next ${_at + 1}/${_matches.length}',
                  primary: false,
                  onTap: _matches.isEmpty ? null : _next),
              GsButton('Line', primary: false, onTap: _goToLine),
              GsButton('History',
                  primary: false,
                  onTap: () => _show(FileHistoryScreen(file: widget))),
              GsButton('Blame',
                  primary: false,
                  onTap: () => _show(_BlameScreen(file: widget))),
            ]),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: width > box.maxWidth ? width : box.maxWidth,
                  child: ListView.builder(
                    controller: _scroll,
                    itemExtent: _rowHeight,
                    itemCount: _lines.length,
                    itemBuilder: (_, i) => Container(
                      color: i == current
                          ? g.muted.withValues(alpha: 0.25)
                          : null,
                      padding: const EdgeInsets.symmetric(horizontal: Gs.s),
                      child: Row(children: [
                        SizedBox(
                            width: 44,
                            child: Text('${i + 1}',
                                style: style.copyWith(color: g.muted))),
                        Expanded(
                            child: Text(_lines[i],
                                style: style, maxLines: 1, softWrap: false)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A list screen for one request, with spinner, error and empty states.
Widget _listScreen<T>(String title, Future<List<T>> future,
        Widget Function(BuildContext, T) row) =>
    GsScaffold(
      title: title,
      body: FutureBuilder<List<T>>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: GsSpinner(size: 32));
          }
          if (snapshot.hasError || snapshot.data!.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(Gs.l),
              child: GsState(snapshot.hasError
                  ? friendlyError(snapshot.error)
                  : 'Nothing to show'),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(Gs.l),
            itemCount: snapshot.data!.length,
            itemBuilder: (context, i) => row(context, snapshot.data![i]),
          );
        },
      ),
    );

/// Commits that touched one file; each opens that commit's patch of it.
class FileHistoryScreen extends StatefulWidget {
  final FileToolsScreen file;
  const FileHistoryScreen({super.key, required this.file});

  @override
  State<FileHistoryScreen> createState() => _FileHistoryScreenState();
}

class _FileHistoryScreenState extends State<FileHistoryScreen> {
  late final _commits = widget.file.github.getFileHistory(widget.file.owner,
      widget.file.repo, widget.file.path, ref: widget.file.branch);

  @override
  Widget build(BuildContext context) => _listScreen<Map<String, dynamic>>(
        'History',
        _commits,
        (context, c) => GsRow(
          title: c['commit']['message'].toString().split('\n').first,
          subtitle: '${c['commit']['author']['name']}, '
              '${c['commit']['author']['date'].toString().split('T').first}',
          onTap: () => Navigator.push(
            context,
            gsRoute(_DiffScreen(file: widget.file, sha: c['sha'].toString())),
          ),
        ),
      );
}

class _DiffScreen extends StatefulWidget {
  final FileToolsScreen file;
  final String sha;
  const _DiffScreen({required this.file, required this.sha});

  @override
  State<_DiffScreen> createState() => _DiffScreenState();
}

class _DiffScreenState extends State<_DiffScreen> {
  late final _diff = widget.file.github
      .getCommitPatch(
          widget.file.owner, widget.file.repo, widget.sha, widget.file.path)
      .then(parsePatch);

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return _listScreen<DiffLine>(
      'Changes',
      _diff,
      (context, l) => Text(
        l.text,
        style: g.code.copyWith(
          fontSize: Gs.fsCode,
          color: l.text.startsWith('+')
              ? Gs.success
              : l.text.startsWith('-')
                  ? Gs.danger
                  : g.muted,
        ),
      ),
    );
  }
}

class _BlameScreen extends StatefulWidget {
  final FileToolsScreen file;
  const _BlameScreen({required this.file});

  @override
  State<_BlameScreen> createState() => _BlameScreenState();
}

class _BlameScreenState extends State<_BlameScreen> {
  late final _ranges = widget.file.github.getBlame(widget.file.owner,
      widget.file.repo, widget.file.path, ref: widget.file.branch);

  @override
  Widget build(BuildContext context) => _listScreen<Map<String, dynamic>>(
        'Blame',
        _ranges,
        (context, r) => GsRow(
          title: 'Lines ${r['startingLine']} to ${r['endingLine']}: '
              '${r['commit']['messageHeadline']}',
          subtitle: '${r['commit']['author']?['name'] ?? 'Unknown'}, '
              '${r['commit']['abbreviatedOid']}',
          onTap: () => Navigator.push(
            context,
            gsRoute(_DiffScreen(
                file: widget.file, sha: r['commit']['oid'].toString())),
          ),
        ),
      );
}
