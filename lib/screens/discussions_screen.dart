import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../services/github_service.dart';
import '../services/github_tools.dart';
import '../services/link_router.dart';
import '../ui/composer_screen.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/emoji_map.dart';
import '../utils/markdown_helper.dart';
import '../widgets/common.dart';

/// A repository's discussions, with a button to start one.
class DiscussionsScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;

  const DiscussionsScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
  });

  @override
  State<DiscussionsScreen> createState() => _DiscussionsScreenState();
}

class _DiscussionsScreenState extends State<DiscussionsScreen> {
  late Future<Map<String, dynamic>> _future = _load();
  Map<String, dynamic>? _loaded;

  Future<Map<String, dynamic>> _load() async {
    final data =
        await widget.github.getDiscussionList(widget.owner, widget.repo);
    _loaded = data;
    return data;
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _create() async {
    final info = _loaded;
    if (info == null || info['hasDiscussionsEnabled'] != true) {
      showGsToast(context, 'Discussions is not turned on for this repository.');
      return;
    }
    final categories = [
      for (final c in (info['discussionCategories']['nodes'] as List))
        Map<String, dynamic>.from(c as Map)
    ];
    final category = await showGsSheet<Map<String, dynamic>>(
      context,
      Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Choose a category', style: Gs.of(sheet).heading),
            const SizedBox(height: Gs.m),
            for (final c in categories) ...[
              GsButton(c['name'].toString(),
                  primary: false, onTap: () => Navigator.pop(sheet, c)),
              const SizedBox(height: Gs.s),
            ],
          ],
        ),
      ),
    );
    if (category == null || !mounted) return;
    final ok = await openComposer(
      context,
      heading: 'New discussion',
      github: widget.github,
      repo: '${widget.owner}/${widget.repo}',
      draftKey: 'discussion:${widget.owner}/${widget.repo}:${category['id']}',
      withTitle: true,
      hint: 'Body',
      actions: const [(label: 'Post', value: 'post', needsBody: false)],
      onSubmit: (ctx, r) => runAction(
          ctx,
          () => widget.github.createDiscussion(info['id'].toString(),
              category['id'].toString(), r.title, r.body),
          success: 'Discussion posted'),
    );
    if (ok && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: 'Discussions',
        actions: [GsIconButton(GsGlyph.add, label: 'New', onTap: _create)],
        body: GsRefresh(
          onRefresh: () async => _reload(),
          child: FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snapshot) {
              const pad = EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40);
              if (snapshot.connectionState == ConnectionState.waiting) {
                return ListView(padding: pad, children: const [
                  GsSkeleton(height: 60),
                  SizedBox(height: Gs.s),
                  GsSkeleton(height: 60),
                ]);
              }
              if (snapshot.hasError) {
                return ListView(padding: pad, children: [
                  GsState(friendlyError(snapshot.error), onRetry: _reload),
                ]);
              }
              final data = snapshot.data!;
              if (data['hasDiscussionsEnabled'] != true) {
                return ListView(padding: pad, children: const [
                  GsState('Discussions is not turned on for this repository'),
                ]);
              }
              final items = (data['discussions']['nodes'] as List);
              if (items.isEmpty) {
                return ListView(
                    padding: pad,
                    children: const [GsState('No discussions yet')]);
              }
              return ListView(padding: pad, children: [
                GsGroup(children: [
                  for (final d in items)
                    GsRow(
                      glyph: GsGlyph.addComment,
                      title: d['title'].toString(),
                      subtitle:
                          '${d['category']?['name'] ?? ''} · ${d['author']?['login'] ?? 'ghost'} · '
                          '${d['comments']?['totalCount'] ?? 0} comments'
                          '${d['isAnswered'] == true ? ' · answered' : ''}',
                      onTap: () => Navigator.push(
                        context,
                        gsRoute(DiscussionScreen(
                            github: widget.github,
                            owner: widget.owner,
                            repo: widget.repo,
                            number: d['number'] as int)),
                      ),
                    ),
                ]),
              ]);
            },
          ),
        ),
      );
}

/// One discussion with its comments and replies.
class DiscussionScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final int number;

  const DiscussionScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    required this.number,
  });

  @override
  State<DiscussionScreen> createState() => _DiscussionScreenState();
}

class _DiscussionScreenState extends State<DiscussionScreen> {
  late Future<Map<String, dynamic>> _future = _load();
  String? _id;
  final Set<String> _people = {};

  Future<Map<String, dynamic>> _load() async {
    final d = await widget.github
        .getDiscussion(widget.owner, widget.repo, widget.number);
    _id = d['id']?.toString();
    for (final dynamic c in <dynamic>[d, ...d['comments']['nodes'] as List]) {
      for (final dynamic x
          in <dynamic>[c, ...?(c['replies']?['nodes'] as List?)]) {
        final login = x['author']?['login'];
        if (login != null) _people.add('$login');
      }
    }
    return d;
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _comment({String? replyTo}) async {
    final id = _id;
    if (id == null) return;
    final ok = await openComposer(
      context,
      heading: replyTo == null ? 'Add comment' : 'Reply',
      github: widget.github,
      repo: '${widget.owner}/${widget.repo}',
      draftKey:
          'discussion:${widget.owner}/${widget.repo}#${widget.number}:${replyTo ?? ''}',
      participants: _people,
      actions: const [(label: 'Post', value: 'post', needsBody: true)],
      onSubmit: (ctx, r) => runAction(
          ctx,
          () => widget.github
              .addDiscussionComment(id, r.body, replyTo: replyTo),
          success: 'Posted'),
    );
    if (ok && mounted) _reload();
  }

  Future<void> _commentSheet(Map<String, dynamic> c) async {
    await showGsSheet<void>(
      context,
      Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GsButton('Reply', onTap: () {
              Navigator.pop(sheet);
              _comment(replyTo: c['id'].toString());
            }),
            const SizedBox(height: Gs.s),
            GsButton('Mark as answer', primary: false, onTap: () async {
              Navigator.pop(sheet);
              final ok = await runAction(context,
                  () => widget.github.markDiscussionAnswer(c['id'].toString()),
                  success: 'Marked as answer');
              if (ok && mounted) _reload();
            }),
          ],
        ),
      ),
    );
  }

  Widget _md(String body) => MarkdownBody(
        data: replaceEmoji(cleanGitHubMarkdown(body)),
        selectable: true,
        onTapLink: (_, href, __) => openLink(href ?? ''),
      );

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: 'Discussion #${widget.number}',
      actions: [
        GsIconButton(GsGlyph.addComment, label: 'Comment', onTap: _comment),
      ],
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          const pad = EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 40);
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView(padding: pad, children: const [
              GsSkeleton(height: 120),
              SizedBox(height: Gs.s),
              GsSkeleton(height: 60),
            ]);
          }
          if (snapshot.hasError) {
            return ListView(padding: pad, children: [
              GsState(friendlyError(snapshot.error), onRetry: _reload),
            ]);
          }
          final d = snapshot.data!;
          final comments = (d['comments']['nodes'] as List);
          return ListView(padding: pad, children: [
            GsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(d['title'].toString(), style: g.heading),
                  const SizedBox(height: Gs.s),
                  Text(
                      '${d['author']?['login'] ?? 'ghost'} · ${d['category']?['name'] ?? ''}'
                      '${d['isAnswered'] == true ? ' · answered' : ''}',
                      style: g.caption),
                  const SizedBox(height: Gs.m),
                  _md((d['body'] ?? '').toString()),
                ],
              ),
            ),
            const SizedBox(height: Gs.l),
            if (comments.isEmpty) const GsState('No comments yet'),
            for (final c in comments) ...[
              GestureDetector(
                onTap: () => _commentSheet(Map<String, dynamic>.from(c as Map)),
                child: GsCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '${c['author']?['login'] ?? 'ghost'}'
                          '${c['isAnswer'] == true ? ' · answer' : ''}',
                          style: g.caption),
                      const SizedBox(height: Gs.s),
                      _md((c['body'] ?? '').toString()),
                      for (final r in (c['replies']['nodes'] as List)) ...[
                        Container(
                            height: 1,
                            margin: const EdgeInsets.symmetric(vertical: 10),
                            color: g.line),
                        Text('${r['author']?['login'] ?? 'ghost'} replied',
                            style: g.caption),
                        const SizedBox(height: 4),
                        _md((r['body'] ?? '').toString()),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Gs.s),
            ],
          ]);
        },
      ),
    );
  }
}
