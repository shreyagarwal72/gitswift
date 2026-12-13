import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/utils/pr_checks.dart';

Map<String, dynamic> run(String name, String status, [String? conclusion]) => {
      'name': name,
      'status': status,
      'conclusion': conclusion,
      'details_url': 'https://github.com/o/r/actions/runs/123/job/9',
    };

void main() {
  group('runState', () {
    test('only a completed run has a verdict', () {
      expect(runState('queued', null), CheckState.pending);
      expect(runState('in_progress', null), CheckState.pending);
      expect(runState('completed', 'success'), CheckState.success);
      expect(runState('completed', 'skipped'), CheckState.neutral);
      expect(runState('completed', 'neutral'), CheckState.neutral);
      for (final c in [
        'failure',
        'timed_out',
        'cancelled',
        'action_required',
        'startup_failure',
        'stale'
      ]) {
        expect(runState('completed', c), CheckState.failure, reason: c);
      }
    });

    test('legacy statuses', () {
      expect(statusState('success'), CheckState.success);
      expect(statusState('failure'), CheckState.failure);
      expect(statusState('error'), CheckState.failure);
      expect(statusState('pending'), CheckState.pending);
    });
  });

  group('PrChecks.parse', () {
    test('no checks at all', () {
      final c = PrChecks.parse([]);
      expect(c.overall, CheckOverall.none);
      expect(c.summary, 'No checks');
    });

    test('a failure wins over pending, pending over success', () {
      expect(
          PrChecks.parse([run('a', 'completed', 'success'), run('b', 'completed', 'failure'), run('c', 'queued')])
              .overall,
          CheckOverall.failure);
      expect(
          PrChecks.parse([run('a', 'completed', 'success'), run('c', 'queued')])
              .overall,
          CheckOverall.pending);
      expect(
          PrChecks.parse([run('a', 'completed', 'success'), run('b', 'completed', 'skipped')])
              .overall,
          CheckOverall.success);
    });

    test('summary counts each state', () {
      final c = PrChecks.parse([
        run('a', 'completed', 'success'),
        run('b', 'completed', 'failure'),
        run('c', 'in_progress'),
        run('d', 'completed', 'success'),
      ]);
      expect(c.summary, '1 failing, 1 in progress, 2 passed');
    });

    test('merges legacy statuses and drops duplicate names', () {
      final c = PrChecks.parse([
        run('build', 'completed', 'success'),
      ], {
        'statuses': [
          {'context': 'build', 'state': 'failure'},
          {'context': 'ci/other', 'state': 'pending', 'target_url': 'https://x'},
        ]
      });
      expect(c.items.map((i) => i.name), ['build', 'ci/other']);
      expect(c.items.first.state, CheckState.success);
      expect(c.items.last.url, 'https://x');
      expect(c.overall, CheckOverall.pending);
    });

    test('finds the Actions run behind a check', () {
      final c = PrChecks.parse([run('build', 'completed', 'success')]);
      expect(c.items.single.actionsRunId, 123);
      expect(actionsRunIdOf('https://ci.example.com/build/5'), isNull);
      expect(actionsRunIdOf(null), isNull);
    });
  });

  group('reviewStates', () {
    Map<String, dynamic> rev(String user, String state) => {
          'user': {'login': user},
          'state': state,
        };

    test('latest decisive review wins; comments do not override', () {
      final s = reviewStates([
        rev('ann', 'CHANGES_REQUESTED'),
        rev('ann', 'APPROVED'),
        rev('ann', 'COMMENTED'),
        rev('bob', 'COMMENTED'),
        rev('cy', 'PENDING'),
      ]);
      expect(s, {'ann': 'APPROVED', 'bob': 'COMMENTED'});
    });
  });

  group('merge helpers', () {
    test('allowed methods follow the repository flags', () {
      expect(allowedMergeMethods(null), ['merge', 'squash', 'rebase']);
      expect(
          allowedMergeMethods({
            'allow_merge_commit': false,
            'allow_squash_merge': true,
            'allow_rebase_merge': false,
          }),
          ['squash']);
      expect(
          allowedMergeMethods({
            'allow_merge_commit': false,
            'allow_squash_merge': false,
            'allow_rebase_merge': false,
          }),
          ['merge']);
    });

    test('readiness from mergeable_state', () {
      MergeReadiness r(Map<String, dynamic> m) => mergeReadiness(m);
      expect(r({'merged': true}), MergeReadiness.closed);
      expect(r({'state': 'closed'}), MergeReadiness.closed);
      expect(r({'draft': true, 'mergeable_state': 'clean'}), MergeReadiness.draft);
      expect(r({'mergeable_state': 'dirty'}), MergeReadiness.conflicts);
      expect(r({'mergeable_state': 'behind'}), MergeReadiness.behind);
      expect(r({'mergeable_state': 'blocked'}), MergeReadiness.blocked);
      expect(r({'mergeable_state': 'clean'}), MergeReadiness.ready);
      expect(r({'mergeable_state': 'unstable'}), MergeReadiness.ready);
      expect(r({'mergeable_state': 'unknown'}), MergeReadiness.unknown);
      expect(r({'mergeable': false}), MergeReadiness.conflicts);
    });

    test('warnings', () {
      expect(mergeWarning(MergeReadiness.ready, CheckOverall.success), isNull);
      expect(mergeWarning(MergeReadiness.ready, CheckOverall.none), isNull);
      expect(mergeWarning(MergeReadiness.ready, CheckOverall.failure),
          contains('failing'));
      expect(mergeWarning(MergeReadiness.ready, CheckOverall.pending),
          contains('running'));
      expect(mergeWarning(MergeReadiness.conflicts, CheckOverall.success),
          contains('conflicts'));
      expect(mergeWarning(MergeReadiness.behind, CheckOverall.success),
          contains('behind'));
      expect(mergeWarning(MergeReadiness.blocked, CheckOverall.success),
          contains('protection'));
    });
  });
}
