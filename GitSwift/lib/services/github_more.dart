import 'dart:convert';
import 'package:pinenacl/x25519.dart';
import 'github_service.dart';
import 'github_tools.dart';

/// Encrypts [value] as a libsodium sealed box for the repository public key,
/// which is the only form GitHub accepts for Actions secrets.
String sealSecret(String base64Key, String value) {
  final box = SealedBox(PublicKey(base64.decode(base64Key)));
  return base64.encode(box.encrypt(Uint8List.fromList(utf8.encode(value))));
}

/// Review, secrets, rulesets, environments, Pages, organisation and project
/// calls.
extension GitHubMore on GitHubService {
  String _e(String s) => Uri.encodeComponent(s);

  Future<List<Json>> _items(String path,
      {Map<String, dynamic>? query, String? key}) async {
    final res = await http.get(path,
        queryParameters: {'per_page': 50, ...?query});
    final data = key == null ? res.data : res.data[key];
    if (data is! List) return [];
    return [for (final e in data) Json.from(e as Map)];
  }

  // ---- Reviews ------------------------------------------------------------

  Future<List<Json>> getReviewRequests() => _items('/search/issues',
      query: {'q': 'review-requested:@me is:open is:pr'}, key: 'items');

  Future<List<Json>> getDependabotPrs() => _items('/search/issues',
      query: {'q': 'is:open is:pr author:app/dependabot user:@me'},
      key: 'items');

  Future<Json> getPull(String o, String r, int n) async {
    final res = await http.get('/repos/$o/$r/pulls/$n');
    return Json.from(res.data as Map);
  }

  // ---- Secrets ------------------------------------------------------------

  Future<void> saveSecret(String o, String r, String name, String value) async {
    final key = await http.get('/repos/$o/$r/actions/secrets/public-key');
    await http.put('/repos/$o/$r/actions/secrets/${_e(name)}', data: {
      'encrypted_value': sealSecret(key.data['key'].toString(), value),
      'key_id': key.data['key_id'],
    });
  }

  // ---- Rulesets and environments -----------------------------------------

  Future<List<Json>> getRulesets(String o, String r) =>
      _items('/repos/$o/$r/rulesets');

  Future<void> setRulesetEnforcement(
          String o, String r, Object id, String enforcement) =>
      http.put('/repos/$o/$r/rulesets/$id',
          data: {'enforcement': enforcement});

  Future<List<Json>> getEnvironments(String o, String r) =>
      _items('/repos/$o/$r/environments', key: 'environments');

  Future<List<Json>> getWaitingRuns(String o, String r) => _items(
      '/repos/$o/$r/actions/runs',
      query: {'status': 'waiting'},
      key: 'workflow_runs');

  Future<List<Json>> getPendingDeployments(String o, String r, Object run) =>
      _items('/repos/$o/$r/actions/runs/$run/pending_deployments');

  Future<void> reviewDeployment(
          String o, String r, Object run, Object environmentId,
          {required bool approve}) =>
      http.post('/repos/$o/$r/actions/runs/$run/pending_deployments', data: {
        'environment_ids': [environmentId],
        'state': approve ? 'approved' : 'rejected',
        'comment': 'Reviewed in GitSwift',
      });

  // ---- Pages --------------------------------------------------------------

  Future<void> enablePages(String o, String r, String branch, String path) =>
      http.post('/repos/$o/$r/pages', data: {
        'source': {'branch': branch, 'path': path}
      });

  Future<void> setPagesSource(String o, String r, String branch, String path) =>
      http.put('/repos/$o/$r/pages', data: {
        'source': {'branch': branch, 'path': path}
      });

  Future<void> disablePages(String o, String r) =>
      http.delete('/repos/$o/$r/pages');

  // ---- Organisation admin -------------------------------------------------

  /// [who] is a username or an email address.
  Future<void> inviteOrgMember(String org, String who) async {
    if (who.contains('@')) {
      await http.post('/orgs/${_e(org)}/invitations', data: {'email': who});
    } else {
      await http.put('/orgs/${_e(org)}/memberships/${_e(who)}',
          data: {'role': 'member'});
    }
  }

  Future<void> removeOrgMember(String org, String user) =>
      http.delete('/orgs/${_e(org)}/memberships/${_e(user)}');

  Future<void> setOrgRole(String org, String user, String role) =>
      http.put('/orgs/${_e(org)}/memberships/${_e(user)}',
          data: {'role': role});

  Future<List<Json>> getTeamMembers(String org, String team) =>
      _items('/orgs/${_e(org)}/teams/${_e(team)}/members');

  Future<void> addTeamMember(String org, String team, String user) =>
      http.put('/orgs/${_e(org)}/teams/${_e(team)}/memberships/${_e(user)}');

  Future<void> removeTeamMember(String org, String team, String user) =>
      http.delete('/orgs/${_e(org)}/teams/${_e(team)}/memberships/${_e(user)}');

  // ---- Projects v2 --------------------------------------------------------

  Future<void> createProject(String title) async {
    final me = await graphql('query { viewer { id } }');
    await graphql(r'''
      mutation($o: ID!, $t: String!) {
        createProjectV2(input: { ownerId: $o, title: $t }) {
          projectV2 { id }
        }
      }''', {'o': me['viewer']['id'], 't': title});
  }

  Future<void> addDraftItem(String projectId, String title) => graphql(r'''
      mutation($p: ID!, $t: String!) {
        addProjectV2DraftIssue(input: { projectId: $p, title: $t }) {
          projectItem { id }
        }
      }''', {'p': projectId, 't': title});

  Future<void> addIssueToProject(
      String projectId, String o, String r, int number) async {
    final res = await http.get('/repos/$o/$r/issues/$number');
    await graphql(r'''
      mutation($p: ID!, $c: ID!) {
        addProjectV2ItemById(input: { projectId: $p, contentId: $c }) {
          item { id }
        }
      }''', {'p': projectId, 'c': res.data['node_id']});
  }

  /// Fields that can be edited: text, number, date and single select.
  Future<List<Json>> getProjectFields(String projectId) async {
    final data = await graphql(r'''
      query($id: ID!) { node(id: $id) { ... on ProjectV2 {
        fields(first: 50) { nodes {
          ... on ProjectV2FieldCommon { id name dataType }
          ... on ProjectV2SingleSelectField { options { id name } }
        } }
      } } }''', {'id': projectId});
    return [
      for (final n in data['node']['fields']['nodes'] as List)
        if (const ['TEXT', 'NUMBER', 'DATE', 'SINGLE_SELECT']
            .contains(n['dataType']))
          Json.from(n as Map)
    ];
  }

  /// [value] is a GraphQL ProjectV2FieldValue, for example {'text': 'x'}.
  Future<void> setProjectField(
          String projectId, String itemId, String fieldId, Json value) =>
      graphql(r'''
        mutation($p: ID!, $i: ID!, $f: ID!, $v: ProjectV2FieldValue!) {
          updateProjectV2ItemFieldValue(input: {
            projectId: $p, itemId: $i, fieldId: $f, value: $v
          }) { projectV2Item { id } }
        }''', {'p': projectId, 'i': itemId, 'f': fieldId, 'v': value});
}
