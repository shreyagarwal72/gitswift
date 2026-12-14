import '../ui/code_theme.dart';
import '../ui/merge_celebration.dart';
import 'package:flutter/widgets.dart';
import '../ui/colors.dart';
import '../ui/extra_components.dart';
import '../ui/motion.dart';
import '../services/github_pr.dart';
import '../services/github_service.dart';
import '../services/github_tools.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../services/error_log.dart';
import '../ui/icons.dart';
import 'detail_screen.dart' show openUrl;
import 'diff_screen.dart';
import 'issue_screen.dart';
import 'review_threads_screen.dart';
import 'run_logs_screen.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/diff_parser.dart';
import '../utils/pr_ai_context.dart';
import '../utils/pr_checks.dart';
import '../utils/share_urls.dart';
import '../widgets/ai_summary_sheet.dart';
import '../widgets/common.dart';
import '../widgets/share_actions.dart';

class PrDetailScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final int number;
  final String title;

  const PrDetailScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    required this.number,
    required this.title,
  });

  @override
  State<PrDetailScreen> createState() => _PrDetailScreenState();
}

class _PrDetailScreenState extends State<PrDetailScreen> {
  late Future<List<Map<String, dynamic>>> _filesFuture;
  bool _merging = false;
  bool _submitting = false;

  /// Line comments waiting to be sent with the review, keyed by position.
  final Map<String, Map<String, dynamic>> _drafts = {};

  /// Head commit the shown diff belongs to.
  String? _headSha;

  /// Pull request payload, CI checks and reviews for the status card.
  Map<String, dynamic>? _pull;
  PrChecks? _checks;
  bool _checksFailed = false;
  Map<String, String> _reviews = {};
  bool _metaLoading = true;

  /// Files marked as viewed, kept by GitHub for this account.
  Set<String> _viewed = {};

  static const _green = Gs.success;

  @override
  void initState() {
    super.initState();
    _filesFuture = _load();
    _loadMeta();
    _loadViewed();
  }

  Future<void> _loadViewed() async {
    try {
      final viewed = await widget.github
          .getViewedFiles(widget.owner, widget.repo, widget.number);
      if (mounted) setState(() => _viewed = viewed);
    } catch (e, stack) {
      // Some tokens cannot use GraphQL. The diff still works.
      ErrorLog.add(e, stack);
    }
  }

  Future<void> _toggleViewed(String path) async {
    final id = _pull?['node_id']?.toString();
    if (id == null) return;
    final viewed = !_viewed.contains(path);
    final ok = await runAction(context,
        () => widget.github.setFileViewed(id, path, viewed: viewed));
    if (!ok || !mounted) return;
    setState(() => _viewed =
        viewed ? {..._viewed, path} : _viewed.difference({path}));
  }

  Future<List<Map<String, dynamic>>> _load() async {
    _headSha = await widget.github
        .getPrHeadSha(widget.owner, widget.repo, widget.number);
    return widget.github
        .getPullRequestFiles(widget.owner, widget.repo, widget.number);
  }

  /// Everything on the status card. Each part fails on its own, so a token
  /// without checks access still gets the reviewers and merge state.
  Future<void> _loadMeta() async {
    final gh = widget.github;
    Map<String, dynamic>? pull;
    try {
      pull = await gh.getPull(widget.owner, widget.repo, widget.number);
    } catch (e, stack) {
      ErrorLog.add(e, stack);
    }
    if (pull == null) {
      if (mounted) setState(() => _metaLoading = false);
      return;
    }
    final sha = (pull['head']?['sha'] ?? _headSha)?.toString();
    PrChecks? checks;
    var checksFailed = false;
    if (sha != null) {
      try {
        checks = await gh.getPrChecks(widget.owner, widget.repo, sha);
      } catch (_) {
        checksFailed = true;
      }
    }
    var reviews = <String, String>{};
    try {
      reviews = reviewStates(
          await gh.getPrReviews(widget.owner, widget.repo, widget.number));
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _pull = pull;
      _checks = checks;
      _checksFailed = checksFailed;
      _reviews = reviews;
      _metaLoading = false;
    });
  }

  /// After the branch moved: new diff, new head, new checks.
  void _reloadAll() {
    setState(() {
      _metaLoading = true;
      _filesFuture = _load();
    });
    _loadMeta();
    _loadViewed();
  }

  Map<String, dynamic>? get _baseRepo =>
      _pull?['base']?['repo'] is Map
          ? Map<String, dynamic>.from(_pull!['base']['repo'] as Map)
          : null;

  Future<void> _mergePr() async {
    setState(() => _merging = true);
    try {
      final pull = _pull ??
          await widget.github.getPull(widget.owner, widget.repo, widget.number);
      final readiness = mergeReadiness(pull);
      if (readiness == MergeReadiness.draft) {
        if (mounted) {
          showGsToast(context, 'This is a draft. Mark it ready for review first.',
              error: true);
        }
        return;
      }
      if (readiness == MergeReadiness.closed) {
        if (mounted) showGsToast(context, 'This pull request is closed.', error: true);
        return;
      }
      final overall = _checks?.overall ?? CheckOverall.none;
      final warning = mergeWarning(readiness, overall);
      final repo = _baseRepo;
      final methods = allowedMergeMethods(repo);
      // Auto-merge only makes sense while something still blocks the merge.
      final canAuto = repo?['allow_auto_merge'] == true &&
          warning != null &&
          readiness != MergeReadiness.conflicts &&
          pull['auto_merge'] == null &&
          pull['node_id'] != null;
      if (!mounted) return;
      final choice = await showGsSheet<String>(
        context,
        GsGroup(
          children: [
            for (final m in methods)
              GsRow(
                glyph: GsGlyph.merge,
                title: mergeMethodLabel(m),
                onTap: () => Navigator.pop(context, m),
              ),
            if (canAuto)
              for (final m in methods)
                GsRow(
                  glyph: GsGlyph.refresh,
                  title: 'Auto-merge when ready: ${mergeMethodLabel(m)}',
                  onTap: () => Navigator.pop(context, 'auto:$m'),
                ),
          ],
        ),
        title: 'Merge pull request',
      );
      if (choice == null || !mounted) return;
      if (choice.startsWith('auto:')) {
        final ok = await runAction(
          context,
          () => widget.github
              .enableAutoMerge(pull['node_id'].toString(), choice.substring(5)),
          success: 'Auto-merge enabled',
        );
        if (ok) _reloadAll();
        return;
      }
      final go = await showGsSheet<bool>(
        context,
        Builder(
          builder: (sheet) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (warning != null) ...[
                Text(warning,
                    style: Gs.of(context).body.copyWith(color: Colors.white)),
                const SizedBox(height: Gs.m),
              ],
              GsHoldButton(
                  warning == null ? 'Hold to merge' : 'Hold to merge anyway',
                  onConfirmed: () => Navigator.pop(sheet, true)),
            ],
          ),
        ),
        title: mergeMethodLabel(choice),
      );
      if (go != true || !mounted) return;
      await widget.github.mergePullRequest(
        widget.owner,
        widget.repo,
        widget.number,
        method: choice,
        sha: pull['head']?['sha']?.toString() ?? _headSha,
      );
      if (mounted) {
        showMergeCelebration(context);
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        showGsToast(context, friendlyError(e), error: true);
      }
    } finally {
      if (mounted) setState(() => _merging = false);
    }
  }

  // ---- Status card --------------------------------------------------------

  Color _checkColor(CheckState s) => switch (s) {
        CheckState.success => _green,
        CheckState.failure => Gs.danger,
        CheckState.pending => Gs.accent,
        CheckState.neutral => Gs.of(context).muted,
      };

  GsGlyph _checkGlyph(CheckState s) => switch (s) {
        CheckState.success => GsGlyph.check,
        CheckState.failure => GsGlyph.close,
        CheckState.pending => GsGlyph.refresh,
        CheckState.neutral => GsGlyph.check,
      };

  Future<void> _showChecks() async {
    final checks = _checks;
    if (checks == null || checks.items.isEmpty) return;
    final picked = await showGsSheet<CheckItem>(
      context,
      ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.6),
        child: SingleChildScrollView(
          child: GsGroup(
            children: [
              for (final c in checks.items)
                GsRow(
                  glyph: _checkGlyph(c.state),
                  iconColor: _checkColor(c.state),
                  title: c.name,
                  subtitle: switch (c.state) {
                    CheckState.success => 'Passed',
                    CheckState.failure => 'Failed',
                    CheckState.pending => 'In progress',
                    CheckState.neutral => 'Skipped',
                  },
                  onTap: () => Navigator.pop(context, c),
                ),
            ],
          ),
        ),
      ),
      title: 'Checks',
    );
    if (picked == null || !mounted) return;
    final runId = picked.actionsRunId;
    if (runId != null) {
      try {
        final res = await widget.github.http
            .get('/repos/${widget.owner}/${widget.repo}/actions/runs/$runId');
        if (!mounted) return;
        await Navigator.push(
          context,
          gsRoute(RunLogsScreen(
            github: widget.github,
            owner: widget.owner,
            repo: widget.repo,
            run: Map<String, dynamic>.from(res.data as Map),
          )),
        );
        return;
      } catch (_) {
        // Fall through to the browser.
      }
    }
    final url = picked.url;
    if (url != null) await openUrl(url);
  }

  String get _reviewerSummary {
    final requested = _requested;
    final approved = _reviews.values.where((v) => v == 'APPROVED').length;
    final changes =
        _reviews.values.where((v) => v == 'CHANGES_REQUESTED').length;
    final parts = <String>[
      if (approved > 0) '$approved approved',
      if (changes > 0) '$changes requested changes',
      if (requested.isNotEmpty) '${requested.length} awaiting review',
    ];
    return parts.isEmpty ? 'No reviewers yet' : parts.join(', ');
  }

  List<String> get _requested => [
        for (final u in (_pull?['requested_reviewers'] as List? ?? const []))
          if (u is Map && u['login'] != null) u['login'].toString(),
      ];

  Future<void> _manageReviewers() async {
    final requested = _requested;
    final others = {
      for (final e in _reviews.entries)
        if (!requested.contains(e.key)) e.key: e.value,
    };
    final choice = await showGsSheet<String>(
      context,
      ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.6),
        child: SingleChildScrollView(
          child: GsGroup(
            children: [
              for (final u in requested)
                GsRow(
                  glyph: GsGlyph.person,
                  title: u,
                  subtitle: 'Review requested. Tap to remove',
                  onTap: () => Navigator.pop(context, 'remove:$u'),
                ),
              for (final e in others.entries)
                GsRow(
                  glyph: GsGlyph.person,
                  iconColor: e.value == 'APPROVED'
                      ? _green
                      : e.value == 'CHANGES_REQUESTED'
                          ? Gs.danger
                          : null,
                  title: e.key,
                  subtitle: '${switch (e.value) {
                    'APPROVED' => 'Approved',
                    'CHANGES_REQUESTED' => 'Requested changes',
                    'DISMISSED' => 'Review dismissed',
                    _ => 'Commented',
                  }}. Tap to ask again',
                  onTap: () => Navigator.pop(context, 'again:${e.key}'),
                ),
              GsRow(
                glyph: GsGlyph.userAdd,
                title: 'Request a reviewer',
                onTap: () => Navigator.pop(context, 'add'),
              ),
            ],
          ),
        ),
      ),
      title: 'Reviewers',
    );
    if (choice == null || !mounted) return;
    final gh = widget.github;
    if (choice.startsWith('remove:')) {
      final ok = await runAction(
          context,
          () => gh.removeReviewers(widget.owner, widget.repo, widget.number,
              [choice.substring(7)]),
          success: 'Review request removed');
      if (ok) _loadMeta();
    } else if (choice.startsWith('again:')) {
      final ok = await runAction(
          context,
          () => gh.requestReviewers(widget.owner, widget.repo, widget.number,
              [choice.substring(6)]),
          success: 'Review requested');
      if (ok) _loadMeta();
    } else if (choice == 'add') {
      await _addReviewer();
    }
  }

  Future<void> _addReviewer() async {
    final gh = widget.github;
    final author = (_pull?['user']?['login'] ?? '').toString();
    var people = <String>[];
    var listed = false;
    try {
      final all = await gh.getCollaborators(widget.owner, widget.repo);
      people = [
        for (final c in all)
          if (c['login'] != null &&
              c['login'] != author &&
              !_requested.contains(c['login']))
            c['login'].toString(),
      ];
      listed = true;
    } catch (_) {
      // Listing collaborators needs push access; ask for a name instead.
    }
    if (!mounted) return;
    String? login;
    if (listed && people.isNotEmpty) {
      login = await showGsSheet<String>(
        context,
        ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.6),
          child: SingleChildScrollView(
            child: GsGroup(
              children: [
                for (final u in people)
                  GsRow(
                    glyph: GsGlyph.person,
                    title: u,
                    onTap: () => Navigator.pop(context, u),
                  ),
              ],
            ),
          ),
        ),
        title: 'Request a reviewer',
      );
    } else {
      var typed = '';
      final ok = await showGsDialog<bool>(
        context,
        title: 'Request a reviewer',
        content: GsInput(
            hint: 'GitHub username', onChanged: (v) => typed = v),
        actions: (ctx) => [
          GsButton('Request', onTap: () => Navigator.pop(ctx, true)),
          GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
        ],
      );
      if (ok == true) login = typed.trim().replaceFirst('@', '');
    }
    if (login == null || login.isEmpty || !mounted) return;
    final who = login;
    final ok = await runAction(
        context,
        () => gh.requestReviewers(
            widget.owner, widget.repo, widget.number, [who]),
        success: 'Review requested from $who');
    if (ok) _loadMeta();
  }

  String _readinessText(MergeReadiness r) => switch (r) {
        MergeReadiness.ready => 'Ready to merge',
        MergeReadiness.blocked => 'Merging is blocked',
        MergeReadiness.behind => 'Branch is behind the base branch',
        MergeReadiness.conflicts => 'Has merge conflicts',
        MergeReadiness.draft => 'Draft pull request',
        MergeReadiness.closed =>
          _pull?['merged'] == true ? 'Merged' : 'Closed',
        MergeReadiness.unknown => 'Checking mergeability',
      };

  Future<void> _mergeActions() async {
    final pull = _pull;
    if (pull == null) return;
    final readiness = mergeReadiness(pull);
    if (readiness == MergeReadiness.closed) return;
    final nodeId = pull['node_id']?.toString();
    final isDraft = pull['draft'] == true;
    final autoOn = pull['auto_merge'] != null;
    final choice = await showGsSheet<String>(
      context,
      GsGroup(
        children: [
          if (readiness == MergeReadiness.conflicts)
            GsRow(
              glyph: GsGlyph.merge,
              title: 'Resolve conflicts on GitHub',
              subtitle: 'Opens the web conflict editor',
              onTap: () => Navigator.pop(context, 'conflicts'),
            ),
          if (readiness == MergeReadiness.behind)
            GsRow(
              glyph: GsGlyph.refresh,
              title: 'Update branch',
              subtitle: 'Merge the base branch into this one',
              onTap: () => Navigator.pop(context, 'update'),
            ),
          if (nodeId != null)
            GsRow(
              glyph: isDraft ? GsGlyph.check : GsGlyph.edit,
              title: isDraft ? 'Ready for review' : 'Convert to draft',
              onTap: () => Navigator.pop(context, isDraft ? 'ready' : 'draft'),
            ),
          if (autoOn && nodeId != null)
            GsRow(
              glyph: GsGlyph.close,
              title: 'Disable auto-merge',
              onTap: () => Navigator.pop(context, 'noauto'),
            ),
        ],
      ),
      title: 'Pull request',
    );
    if (choice == null || !mounted) return;
    final gh = widget.github;
    var ok = false;
    switch (choice) {
      case 'conflicts':
        await openUrl('${pull['html_url']}/conflicts');
      case 'update':
        ok = await runAction(
            context,
            () => gh.updatePrBranch(widget.owner, widget.repo, widget.number,
                expectedHeadSha: pull['head']?['sha']?.toString()),
            success: 'Updating branch. This can take a moment');
      case 'ready':
        ok = await runAction(
            context, () => gh.setPrDraft(nodeId!, draft: false),
            success: 'Marked ready for review');
      case 'draft':
        ok = await runAction(context, () => gh.setPrDraft(nodeId!, draft: true),
            success: 'Converted to draft');
      case 'noauto':
        ok = await runAction(context, () => gh.disableAutoMerge(nodeId!),
            success: 'Auto-merge disabled');
    }
    if (ok) _reloadAll();
  }

  Widget _statusCard() {
    final pull = _pull;
    if (pull == null) {
      return _metaLoading
          ? const Padding(
              padding: EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, Gs.m),
              child: GsSkeleton(height: 90),
            )
          : const SizedBox.shrink();
    }
    final readiness = mergeReadiness(pull);
    final checks = _checks;
    final overall = checks?.overall ?? CheckOverall.none;
    final checkColor = switch (overall) {
      CheckOverall.success => _green,
      CheckOverall.failure => Gs.danger,
      CheckOverall.pending => Gs.accent,
      CheckOverall.none => Gs.of(context).muted,
    };
    final readyColor = switch (readiness) {
      MergeReadiness.ready => _green,
      MergeReadiness.conflicts || MergeReadiness.blocked => Gs.danger,
      MergeReadiness.behind => Gs.accent,
      _ => Gs.of(context).muted,
    };
    final auto = pull['auto_merge'] != null ? ' • auto-merge on' : '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, Gs.m),
      child: GsGroup(
        children: [
          GsRow(
            glyph: GsGlyph.checkAll,
            iconColor: checkColor,
            title: _checksFailed ? 'Checks unavailable' : (checks?.summary ?? 'No checks'),
            subtitle: 'CI checks',
            onTap: checks == null || checks.items.isEmpty ? null : _showChecks,
          ),
          GsRow(
            glyph: GsGlyph.person,
            title: _reviewerSummary,
            subtitle: 'Reviewers',
            onTap: readiness == MergeReadiness.closed ? null : _manageReviewers,
          ),
          GsRow(
            glyph: GsGlyph.addComment,
            title: 'Review conversations',
            subtitle: 'Resolve or reopen',
            onTap: () => Navigator.push(
              context,
              gsRoute(ReviewThreadsScreen(
                github: widget.github,
                owner: widget.owner,
                repo: widget.repo,
                number: widget.number,
              )),
            ),
          ),
          GsRow(
            glyph: GsGlyph.merge,
            iconColor: readyColor,
            title: _readinessText(readiness),
            subtitle: 'Merge status$auto',
            onTap: readiness == MergeReadiness.closed ? null : _mergeActions,
          ),
        ],
      ),
    );
  }

  static String _key(String path, int line, String side) => '$side:$line:$path';

  /// Adds, edits or (when emptied) removes the draft on one line.
  Future<void> _lineComment(String path, int line, String side) async {
    final key = _key(path, line, side);
    var text = (_drafts[key]?['body'] ?? '').toString();
    final controller = TextEditingController(text: text);
    final save = await showGsDialog<bool>(
      context,
      title: 'Comment on line $line',
      content: GsInput(
          controller: controller,
          hint: 'Empty removes the draft',
          maxLines: 5,
          onChanged: (v) => text = v),
      actions: (ctx) => [
        GsButton('Save draft', onTap: () => Navigator.pop(ctx, true)),
        GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
      ],
    );
    controller.dispose();
    if (save != true || !mounted) return;
    setState(() {
      if (text.trim().isEmpty) {
        _drafts.remove(key);
      } else {
        _drafts[key] = {
          'path': path,
          'line': line,
          'side': side,
          'body': text.trim(),
        };
      }
    });
  }

  Future<void> _review() async {
    var summary = '';
    final count = _drafts.length;
    final event = await showGsDialog<String>(
      context,
      title: count == 0 ? 'Review' : 'Review ($count line comments)',
      content: GsInput(
          hint: 'Summary (required except to approve)',
          maxLines: 5,
          onChanged: (v) => summary = v),
      actions: (ctx) => [
        GsButton('Approve', onTap: () => Navigator.pop(ctx, 'APPROVE')),
        GsButton('Request changes',
            primary: false,
            onTap: () => Navigator.pop(ctx, 'REQUEST_CHANGES')),
        GsButton('Comment',
            primary: false, onTap: () => Navigator.pop(ctx, 'COMMENT')),
        GsButton('Cancel', primary: false, onTap: () => Navigator.pop(ctx)),
      ],
    );
    if (event == null || !mounted) return;
    if (event != 'APPROVE' && summary.trim().isEmpty) {
      showGsToast(context, 'Write a summary first.', error: true);
      return;
    }
    setState(() => _submitting = true);
    final ok = await runAction(
      context,
      () => widget.github.submitPrReview(
        owner: widget.owner,
        repo: widget.repo,
        prNumber: widget.number,
        event: event,
        body: summary.trim(),
        commitId: _headSha,
        comments: _drafts.values.toList(),
      ),
      success: 'Review submitted',
    );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (ok) _drafts.clear();
    });
  }

  Future<void> _confirmDiscard() async {
    final leave = await showGsDialog<bool>(
      context,
      title: 'Discard draft comments?',
      content: Text('${_drafts.length} not yet submitted.'),
      actions: (ctx) => [
        GsButton('Discard', onTap: () => Navigator.pop(ctx, true)),
        GsButton('Keep', primary: false, onTap: () => Navigator.pop(ctx)),
      ],
    );
    if (leave == true && mounted) {
      setState(_drafts.clear);
      // Wait for PopScope to rebuild before popping.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context);
      });
    }
  }

  /// Summarizes the PR from its description, commits, checks and diff.
  Future<void> _aiSummary() => showAiSummarySheet(
        context,
        kind: 'pull request',
        title: widget.title,
        loadBody: _aiContext,
      );

  /// Each part is optional: whatever fails to load is left out.
  Future<String> _aiContext() async {
    final gh = widget.github;
    Future<T?> attempt<T>(Future<T> Function() f) async {
      try {
        return await f();
      } catch (_) {
        return null;
      }
    }

    final files = await attempt(() => _filesFuture) ?? const [];
    final pull = _pull ??
        await attempt(
            () => gh.getPull(widget.owner, widget.repo, widget.number));
    final commits = await attempt(
            () => gh.getPrCommits(widget.owner, widget.repo, widget.number)) ??
        const [];
    final sha = (pull?['head']?['sha'] ?? _headSha)?.toString();
    final checks = _checks ??
        (sha == null
            ? null
            : await attempt(
                () => gh.getPrChecks(widget.owner, widget.repo, sha)));
    return buildPrContext(
      files: files,
      description: (pull?['body'] ?? '').toString(),
      commits: commits,
      checks: checks,
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return PopScope(
      canPop: _drafts.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: GsScaffold(
      title: 'PR #${widget.number}',
      actions: [
        ShareButton(GitHubUrls(widget.github.apiBase)
            .pull(widget.owner, widget.repo, widget.number)),
        GsIconButton(
          GsGlyph.code,
          label: 'AI summary',
          onTap: _aiSummary,
        ),
        GsIconButton(
          GsGlyph.file,
          label: 'Diff viewer',
          onTap: () async {
            try {
              final files = await _filesFuture;
              if (!context.mounted || files.isEmpty) return;
              await Navigator.push(
                  context,
                  gsRoute(DiffScreen(
                    files: files,
                    github: widget.github,
                    owner: widget.owner,
                    repo: widget.repo,
                    prNumber: widget.number,
                  )));
            } catch (_) {
              // The list below already shows the error.
            }
          },
        ),
        GsIconButton(
          GsGlyph.addComment,
          label: 'Conversation',
          onTap: () => Navigator.push(
            context,
            gsRoute(IssueScreen(
              github: widget.github,
              owner: widget.owner,
              repo: widget.repo,
              number: widget.number,
            )),
          ),
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, Gs.m),
            child: SizedBox(
              width: double.infinity,
              child: GsCard(child: Text(widget.title, style: g.heading)),
            ),
          ),
          _statusCard(),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _filesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return ListView(
                    padding: const EdgeInsets.symmetric(horizontal: Gs.l),
                    children: const [
                      GsSkeleton(height: 120),
                      SizedBox(height: 12),
                      GsSkeleton(height: 120),
                    ],
                  );
                }
                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(Gs.l),
                    child: GsState(friendlyError(snapshot.error)),
                  );
                }
                final files = snapshot.data ?? [];
                if (files.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(Gs.l),
                    child: GsState('No changed files'),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 100),
                  itemCount: files.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    return _DiffFile(
                        file: files[index],
                        drafted: _drafts.keys.toSet(),
                        viewed: _viewed.contains(files[index]['filename']),
                        onViewed: _toggleViewed,
                        onComment: _lineComment);
                  },
                );
              },
            ),
          ),
        ],
      ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(Gs.l, Gs.s, Gs.l, Gs.m),
        child: Row(
          children: [
            Expanded(
              child: GsButton(
                _submitting
                    ? 'Sending...'
                    : _drafts.isEmpty
                        ? 'Review'
                        : 'Review (${_drafts.length})',
                primary: false,
                onTap: _merging || _submitting ? null : _review,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GsButton(
                _merging ? 'Merging...' : 'Merge',
                onTap: _merging || _submitting || _drafts.isNotEmpty
                    ? null
                    : _mergePr,
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// One changed file as a slab that folds its diff away when tapped.
class _DiffFile extends StatefulWidget {
  final Map<String, dynamic> file;
  final void Function(String path, int line, String side) onComment;
  final Set<String> drafted;
  final bool viewed;
  final void Function(String path) onViewed;
  const _DiffFile(
      {required this.file,
      required this.drafted,
      required this.onComment,
      required this.viewed,
      required this.onViewed});

  @override
  State<_DiffFile> createState() => _DiffFileState();
}

class _DiffFileState extends State<_DiffFile>
    with AutomaticKeepAliveClientMixin {
  bool _open = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _open = !widget.viewed;
  }

  /// Marking a file as viewed folds it, unmarking opens it.
  @override
  void didUpdateWidget(_DiffFile old) {
    super.didUpdateWidget(old);
    if (old.viewed != widget.viewed) _open = !widget.viewed;
  }

  /// Diff lines; tapping one drafts a comment on it.
  List<Widget> _lines(Gs g, String patch) {
    final path = widget.file['filename'].toString();
    return [
      for (final l in parsePatch(patch))
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: l.line == null
              ? null
              : () => widget.onComment(path, l.line!, l.side),
          child: Container(
            color: widget.drafted.contains(
                    _PrDetailScreenState._key(path, l.line ?? -1, l.side))
                ? CodeColors.of(context).picked
                : null,
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: DiffText(l.text, path,
                tint: !widget.drafted.contains(
                    _PrDetailScreenState._key(path, l.line ?? -1, l.side)),
                style: g.code.copyWith(fontSize: Gs.fsCode)),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final g = Gs.of(context);
    final f = widget.file;
    final patch = (f['patch'] ?? '').toString();
    return Container(
      decoration: BoxDecoration(
        color: g.surface,
        borderRadius: BorderRadius.circular(Gs.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Pressable(
            label: '${_open ? 'Collapse' : 'Expand'} ${f['filename']}',
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.all(Gs.m),
              child: Row(
                children: [
                  Expanded(
                    child: Text((f['filename'] ?? '').toString(),
                        style: g.code.copyWith(fontWeight: FontWeight.w600)),
                  ),
                  Text('+${f['additions'] ?? 0}',
                      style: g.code.copyWith(color: const Color(0xFF16A34A))),
                  const SizedBox(width: Gs.s),
                  Text('-${f['deletions'] ?? 0}',
                      style: g.code.copyWith(color: Gs.danger)),
                  const SizedBox(width: Gs.s),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0.0,
                    duration: GsMotion.of(context, GsMotion.fast),
                    curve: GsMotion.standard,
                    child: GsIcon(GsGlyph.chevronDown, size: 18, color: g.muted),
                  ),
                ],
              ),
            ),
          ),
          GsToggleRow(
            title: 'Viewed',
            value: widget.viewed,
            onChanged: (_) => widget.onViewed(f['filename'].toString()),
          ),
          if (((f['additions'] as int? ?? 0) + (f['deletions'] as int? ?? 0)) >
              0)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gs.m, 0, Gs.m, Gs.s),
              child: GsDiffStatBar(
                additions: f['additions'] as int? ?? 0,
                deletions: f['deletions'] as int? ?? 0,
              ),
            ),
          AnimatedSize(
            duration: GsMotion.of(context, GsMotion.base),
            curve: GsMotion.standard,
            alignment: Alignment.topCenter,
            child: _open && patch.isNotEmpty
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(Gs.m, 0, Gs.m, Gs.m),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: _lines(g, patch),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
