/// Pure logic for the pull request status card: CI checks, review state and
/// merge readiness. No Flutter or network code, so it is easy to test.
library;

enum CheckState { success, failure, pending, neutral }

enum CheckOverall { none, success, failure, pending }

class CheckItem {
  final String name;
  final CheckState state;

  /// Where to open the check: the run's details page or a status target.
  final String? url;

  /// Set when the check is a GitHub Actions job, so it can open the run logs.
  final int? actionsRunId;

  const CheckItem(this.name, this.state, {this.url, this.actionsRunId});
}

class PrChecks {
  final List<CheckItem> items;
  const PrChecks(this.items);

  static const empty = PrChecks([]);

  int count(CheckState s) => items.where((i) => i.state == s).length;

  CheckOverall get overall {
    if (items.isEmpty) return CheckOverall.none;
    if (count(CheckState.failure) > 0) return CheckOverall.failure;
    if (count(CheckState.pending) > 0) return CheckOverall.pending;
    return CheckOverall.success;
  }

  /// "3 of 4 checks passed", "1 failing, 2 passed", and so on.
  String get summary {
    if (items.isEmpty) return 'No checks';
    final failed = count(CheckState.failure);
    final pending = count(CheckState.pending);
    final passed = count(CheckState.success) + count(CheckState.neutral);
    final parts = <String>[
      if (failed > 0) '$failed failing',
      if (pending > 0) '$pending in progress',
      if (passed > 0) '$passed passed',
    ];
    return parts.join(', ');
  }

  /// Merges `check-runs` and the legacy combined `status` of one commit.
  /// A name that shows up twice keeps its first entry.
  static PrChecks parse(List<Map<String, dynamic>> runs, [Map<String, dynamic> combined = const {}]) {
    final items = <CheckItem>[];
    final seen = <String>{};
    for (final run in runs) {
      final name = (run['name'] ?? 'check').toString();
      if (!seen.add(name)) continue;
      final details = run['details_url']?.toString();
      items.add(CheckItem(
        name,
        runState(run['status']?.toString(), run['conclusion']?.toString()),
        url: details ?? run['html_url']?.toString(),
        actionsRunId: actionsRunIdOf(details),
      ));
    }
    final statuses = combined['statuses'];
    if (statuses is List) {
      for (final s in statuses) {
        if (s is! Map) continue;
        final name = (s['context'] ?? 'status').toString();
        if (!seen.add(name)) continue;
        items.add(CheckItem(name, statusState(s['state']?.toString()),
            url: s['target_url']?.toString()));
      }
    }
    return PrChecks(items);
  }
}

/// One check run: anything not completed is still pending.
CheckState runState(String? status, String? conclusion) {
  if (status != 'completed') return CheckState.pending;
  switch (conclusion) {
    case 'success':
      return CheckState.success;
    case 'neutral':
    case 'skipped':
      return CheckState.neutral;
    default:
      // failure, timed_out, cancelled, action_required, startup_failure, stale
      return CheckState.failure;
  }
}

/// One legacy commit status.
CheckState statusState(String? state) {
  switch (state) {
    case 'success':
      return CheckState.success;
    case 'failure':
    case 'error':
      return CheckState.failure;
    default:
      return CheckState.pending;
  }
}

final _runIdPattern = RegExp(r'/actions/runs/(\d+)');

/// `https://github.com/o/r/actions/runs/123/job/456` gives 123.
int? actionsRunIdOf(String? url) {
  if (url == null) return null;
  final m = _runIdPattern.firstMatch(url);
  return m == null ? null : int.tryParse(m.group(1)!);
}

/// Latest decisive review per person. A plain comment never overrides an
/// approval or a change request, and pending drafts are ignored, as on GitHub.
Map<String, String> reviewStates(List<Map<String, dynamic>> reviews) {
  final out = <String, String>{};
  for (final r in reviews) {
    final login = (r['user'] is Map ? r['user']['login'] : null)?.toString();
    final state = r['state']?.toString();
    if (login == null || state == null) continue;
    if (state == 'PENDING') continue;
    if (state == 'COMMENTED' && out.containsKey(login)) continue;
    out[login] = state;
  }
  return out;
}

/// The merge methods the repository allows, in GitHub's own order.
List<String> allowedMergeMethods(Map<String, dynamic>? repo) {
  if (repo == null) return const ['merge', 'squash', 'rebase'];
  final out = [
    if (repo['allow_merge_commit'] != false) 'merge',
    if (repo['allow_squash_merge'] != false) 'squash',
    if (repo['allow_rebase_merge'] != false) 'rebase',
  ];
  return out.isEmpty ? const ['merge'] : out;
}

String mergeMethodLabel(String m) => switch (m) {
      'squash' => 'Squash and merge',
      'rebase' => 'Rebase and merge',
      _ => 'Create a merge commit',
    };

enum MergeReadiness { ready, blocked, behind, conflicts, draft, closed, unknown }

/// Reads `mergeable_state` and friends from a pull request payload.
MergeReadiness mergeReadiness(Map<String, dynamic> pull) {
  if (pull['merged'] == true || pull['state'] == 'closed') {
    return MergeReadiness.closed;
  }
  if (pull['draft'] == true) return MergeReadiness.draft;
  switch (pull['mergeable_state']?.toString()) {
    case 'dirty':
      return MergeReadiness.conflicts;
    case 'behind':
      return MergeReadiness.behind;
    case 'blocked':
      return MergeReadiness.blocked;
    case 'clean':
    case 'unstable':
    case 'has_hooks':
      return MergeReadiness.ready;
    default:
      return pull['mergeable'] == false
          ? MergeReadiness.conflicts
          : MergeReadiness.unknown;
  }
}

/// Why a merge deserves a second look, or null when nothing is in the way.
/// [checks] is what the card shows right now.
String? mergeWarning(MergeReadiness readiness, CheckOverall checks) {
  if (readiness == MergeReadiness.conflicts) {
    return 'This branch has conflicts that must be resolved.';
  }
  if (readiness == MergeReadiness.behind) {
    return 'This branch is behind its base branch.';
  }
  if (checks == CheckOverall.failure) return 'Some checks are failing.';
  if (checks == CheckOverall.pending) return 'Some checks are still running.';
  if (readiness == MergeReadiness.blocked) {
    return 'Branch protection is blocking this merge.';
  }
  return null;
}
