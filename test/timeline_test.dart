import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'gs_test_app.dart';
import 'package:gitswift/ui/surface.dart';
import 'package:gitswift/ui/timeline_view.dart';
import 'package:gitswift/utils/timeline.dart';

const _repo = 'https://github.com/o/r';
const _me = {'login': 'ann'};

Map<String, dynamic> _e(String event, [Map<String, dynamic> more = const {}]) =>
    {'event': event, 'actor': _me, 'created_at': '2026-01-02T10:00:00Z', ...more};

Widget _wrap(List<TimelineEntry> entries, [void Function(String)? open]) =>
    gsTestApp(
      home: GsPage(
        body: ListView(children: [
          for (final e in entries) TimelineEntryView(e, onOpen: open),
        ]),
      ),
    );

void main() {
  testWidgets('every event type renders a row', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    addTearDown(tester.view.reset);
    final entries = parseTimeline([
      _e('labeled', {'label': {'name': 'bug'}}),
      _e('unlabeled', {'label': {'name': 'old'}}),
      _e('assigned', {'assignee': _me}),
      _e('referenced', {'commit_id': 'abcdef1234'}),
      _e('cross-referenced', {
        'source': {
          'issue': {'number': 9, 'title': 'Fix', 'pull_request': {}}
        }
      }),
      _e('closed', {'commit_id': '1234567890'}),
      _e('reopened'),
      _e('renamed', {'rename': {'from': 'a', 'to': 'b'}}),
      _e('head_ref_force_pushed'),
      _e('review_requested', {'requested_reviewer': {'login': 'bo'}}),
      _e('merged', {'commit_id': 'fedcba9876'}),
      _e('subscribed'),
    ], repoUrl: _repo);
    await tester.pumpWidget(_wrap(entries));
    for (final text in [
      'added the bug label',
      'removed the old label',
      'self-assigned this',
      'referenced this in abcdef1',
      'mentioned this in pull request #9: Fix',
      'closed this in 1234567',
      'reopened this',
      'renamed this from "a" to "b"',
      'force-pushed the branch',
      'requested a review from bo',
      'merged commit fedcba9',
    ]) {
      expect(find.textContaining('ann $text'), findsOneWidget, reason: text);
    }
    expect(entries.length, 11);
  });

  testWidgets('comments and commit lists stay in order and open', (tester) async {
    String? opened;
    final entries = parseTimeline([
      {'event': 'committed', 'sha': 'aaaaaaaaaa', 'message': 'One\n\nbody'},
      {'event': 'committed', 'sha': 'bbbbbbbbbb', 'message': 'Two'},
      {'event': 'commented', 'user': _me, 'body': 'Looks good'},
    ], repoUrl: _repo);
    expect(entries.first, isA<CommitsEntry>());
    expect(entries.last, isA<CommentEntry>());
    await tester.pumpWidget(_wrap(entries, (u) => opened = u));
    expect(find.text('Looks good'), findsOneWidget);
    await tester.tap(find.text('aaaaaaa  One'));
    expect(opened, '$_repo/commit/aaaaaaaaaa');
  });

  test('a close is attributed to the pull request that did it', () {
    final out = parseTimeline([_e('closed')], repoUrl: _repo, closers: [
      (
        label: 'pull request #4',
        url: '$_repo/pull/4',
        at: DateTime.parse('2026-01-02T10:00:01Z')
      )
    ]);
    expect((out.single as EventEntry).text, 'ann closed this in pull request #4');
  });
}
