import 'package:dio/dio.dart';
import 'github_service.dart';

typedef Json = Map<String, dynamic>;

/// Calls for the repository, account and organisation tools. Each one is a
/// thin wrapper over a GitHub REST or GraphQL endpoint.
extension GitHubTools on GitHubService {
  Future<List<Json>> _list(String path,
      {Map<String, dynamic>? query, String? key}) async {
    final res = await http.get(path,
        queryParameters: {'per_page': 50, ...?query});
    final data = key == null ? res.data : res.data[key];
    if (data is! List) return [];
    return [for (final e in data) Json.from(e as Map)];
  }

  String _e(String s) => Uri.encodeComponent(s);

  // ---- Repository ---------------------------------------------------------

  Future<List<Json>> getLabels(String o, String r) =>
      _list('/repos/$o/$r/labels');

  Future<void> createLabel(String o, String r, String name, String color,
          String description) =>
      http.post('/repos/$o/$r/labels', data: {
        'name': name,
        'color': color.replaceFirst('#', ''),
        'description': description,
      });

  Future<void> deleteLabel(String o, String r, String name) =>
      http.delete('/repos/$o/$r/labels/${_e(name)}');

  Future<List<Json>> getTags(String o, String r) => _list('/repos/$o/$r/tags');

  Future<List<Json>> getForks(String o, String r) =>
      _list('/repos/$o/$r/forks');

  Future<void> createBranchFromDefault(String o, String r, String name) async {
    final repo = await getRepo(o, r);
    final base = (repo['default_branch'] ?? 'main').toString();
    final ref = await http.get('/repos/$o/$r/git/ref/heads/${_e(base)}');
    await http.post('/repos/$o/$r/git/refs', data: {
      'ref': 'refs/heads/$name',
      'sha': ref.data['object']['sha'],
    });
  }

  Future<void> deleteBranch(String o, String r, String name) =>
      http.delete('/repos/$o/$r/git/refs/heads/$name');

  Future<List<Json>> getCollaborators(String o, String r) =>
      _list('/repos/$o/$r/collaborators');

  Future<void> addCollaborator(String o, String r, String user,
          {String permission = 'push'}) =>
      http.put('/repos/$o/$r/collaborators/${_e(user)}',
          data: {'permission': permission});

  Future<void> removeCollaborator(String o, String r, String user) =>
      http.delete('/repos/$o/$r/collaborators/${_e(user)}');

  Future<List<String>> getTopics(String o, String r) async {
    final res = await http.get('/repos/$o/$r/topics');
    return [for (final t in res.data['names'] as List? ?? []) t.toString()];
  }

  Future<void> setTopics(String o, String r, List<String> names) =>
      http.put('/repos/$o/$r/topics', data: {'names': names});

  Future<Map<String, int>> getLanguages(String o, String r) async {
    final res = await http.get('/repos/$o/$r/languages');
    return {
      for (final e in (res.data as Map).entries)
        e.key.toString(): (e.value as num).toInt()
    };
  }

  /// Description, homepage, default branch, feature switches, visibility.
  Future<void> updateRepoFields(String o, String r, Json fields) =>
      http.patch('/repos/$o/$r', data: fields);

  Future<void> deleteRepo(String o, String r) => http.delete('/repos/$o/$r');

  /// Null when the branch has no protection.
  Future<Json?> getBranchProtection(String o, String r, String branch) async {
    try {
      final res = await http.get('/repos/$o/$r/branches/${_e(branch)}/protection');
      return Json.from(res.data as Map);
    } catch (_) {
      return null;
    }
  }

  Future<void> protectBranch(String o, String r, String branch,
          {int approvals = 1, bool enforceAdmins = false}) =>
      http.put('/repos/$o/$r/branches/${_e(branch)}/protection', data: {
        'required_status_checks': null,
        'enforce_admins': enforceAdmins,
        'required_pull_request_reviews': {
          'required_approving_review_count': approvals
        },
        'restrictions': null,
      });

  Future<void> unprotectBranch(String o, String r, String branch) =>
      http.delete('/repos/$o/$r/branches/${_e(branch)}/protection');

  /// Null when Pages is not turned on.
  Future<Json?> getPages(String o, String r) async {
    try {
      final res = await http.get('/repos/$o/$r/pages');
      return Json.from(res.data as Map);
    } catch (_) {
      return null;
    }
  }

  // ---- Actions ------------------------------------------------------------

  Future<List<Json>> getWorkflows(String o, String r) =>
      _list('/repos/$o/$r/actions/workflows', key: 'workflows');

  Future<void> dispatchWorkflow(String o, String r, Object id, String ref,
          [Map<String, String> inputs = const {}]) =>
      http.post('/repos/$o/$r/actions/workflows/$id/dispatches',
          data: {'ref': ref, if (inputs.isNotEmpty) 'inputs': inputs});

  Future<void> setWorkflowEnabled(String o, String r, Object id, bool on) =>
      http.put('/repos/$o/$r/actions/workflows/$id/${on ? 'enable' : 'disable'}');

  Future<List<Json>> getArtifacts(String o, String r) =>
      _list('/repos/$o/$r/actions/artifacts', key: 'artifacts');

  Future<void> deleteArtifact(String o, String r, Object id) =>
      http.delete('/repos/$o/$r/actions/artifacts/$id');

  /// Names only: GitHub never returns secret values.
  Future<List<Json>> getSecrets(String o, String r) =>
      _list('/repos/$o/$r/actions/secrets', key: 'secrets');

  Future<void> deleteSecret(String o, String r, String name) =>
      http.delete('/repos/$o/$r/actions/secrets/${_e(name)}');

  Future<List<Json>> getVariables(String o, String r) =>
      _list('/repos/$o/$r/actions/variables', key: 'variables');

  Future<void> saveVariable(String o, String r, String name, String value,
      {required bool exists}) {
    if (exists) {
      return http.patch('/repos/$o/$r/actions/variables/${_e(name)}',
          data: {'name': name, 'value': value});
    }
    return http.post('/repos/$o/$r/actions/variables',
        data: {'name': name, 'value': value});
  }

  Future<void> deleteVariable(String o, String r, String name) =>
      http.delete('/repos/$o/$r/actions/variables/${_e(name)}');

  // ---- Security -----------------------------------------------------------

  Future<List<Json>> getDependabotAlerts(String o, String r) =>
      _list('/repos/$o/$r/dependabot/alerts', query: {'state': 'open'});

  Future<List<Json>> getCodeScanningAlerts(String o, String r) =>
      _list('/repos/$o/$r/code-scanning/alerts', query: {'state': 'open'});

  Future<List<Json>> getSecretScanningAlerts(String o, String r) =>
      _list('/repos/$o/$r/secret-scanning/alerts', query: {'state': 'open'});

  Future<List<Json>> getAdvisories(String o, String r) =>
      _list('/repos/$o/$r/security-advisories');

  // ---- Insights -----------------------------------------------------------

  /// Weekly commit totals for the last year. Empty while GitHub is still
  /// computing the numbers.
  Future<List<int>> getCommitActivity(String o, String r) async {
    final res = await http.get('/repos/$o/$r/stats/commit_activity');
    final data = res.data;
    if (data is! List) return [];
    return [for (final w in data) ((w as Map)['total'] as num).toInt()];
  }

  /// Weekly additions and deletions: (additions, deletions) per week.
  Future<List<(int, int)>> getCodeFrequency(String o, String r) async {
    final res = await http.get('/repos/$o/$r/stats/code_frequency');
    final data = res.data;
    if (data is! List) return [];
    return [
      for (final w in data)
        (((w as List)[1] as num).toInt(), (w[2] as num).abs().toInt())
    ];
  }

  Future<Json> getClones(String o, String r) async {
    final res = await http.get('/repos/$o/$r/traffic/clones');
    return Json.from(res.data as Map);
  }

  Future<List<Json>> getReferrers(String o, String r) =>
      _list('/repos/$o/$r/traffic/popular/referrers');

  Future<List<Json>> getPopularPaths(String o, String r) =>
      _list('/repos/$o/$r/traffic/popular/paths');

  // ---- Account ------------------------------------------------------------

  Future<List<Json>> getEmails() => _list('/user/emails');

  Future<void> addEmail(String email) =>
      http.post('/user/emails', data: {'emails': [email]});

  Future<void> deleteEmail(String email) =>
      http.delete('/user/emails', data: {'emails': [email]});

  Future<List<Json>> getSshKeys() => _list('/user/keys');

  Future<void> addSshKey(String title, String key) =>
      http.post('/user/keys', data: {'title': title, 'key': key});

  Future<void> deleteSshKey(Object id) => http.delete('/user/keys/$id');

  Future<List<Json>> getGpgKeys() => _list('/user/gpg_keys');

  Future<void> deleteGpgKey(Object id) => http.delete('/user/gpg_keys/$id');

  Future<List<Json>> getFollowers() => _list('/user/followers');

  Future<List<Json>> getFollowing() => _list('/user/following');

  Future<void> unfollowUser(String login) =>
      http.delete('/user/following/${_e(login)}');

  Future<List<Json>> getBlockedUsers() => _list('/user/blocks');

  Future<void> blockUser(String login) => http.put('/user/blocks/${_e(login)}');

  Future<void> unblockUser(String login) =>
      http.delete('/user/blocks/${_e(login)}');

  Future<List<Json>> getRepoInvitations() =>
      _list('/user/repository_invitations');

  Future<void> answerInvitation(Object id, {required bool accept}) => accept
      ? http.patch('/user/repository_invitations/$id')
      : http.delete('/user/repository_invitations/$id');

  Future<List<Json>> getPackages() async {
    final all = <Json>[];
    for (final type in ['container', 'npm', 'maven', 'nuget', 'rubygems']) {
      try {
        all.addAll(await _list('/user/packages',
            query: {'package_type': type}));
      } catch (_) {
        // A type the token cannot read is skipped.
      }
    }
    return all;
  }

  Future<List<Json>> getCodespaces() =>
      _list('/user/codespaces', key: 'codespaces');

  Future<void> setCodespaceRunning(String name, bool on) =>
      http.post('/user/codespaces/${_e(name)}/${on ? 'start' : 'stop'}');

  Future<void> deleteCodespace(String name) =>
      http.delete('/user/codespaces/${_e(name)}');

  Future<bool> isGistStarred(String id) async {
    try {
      await http.get('/gists/${_e(id)}/star');
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return false;
      rethrow;
    }
  }

  Future<void> deleteGist(String id) => http.delete('/gists/${_e(id)}');

  Future<void> starGist(String id, bool on) => on
      ? http.put('/gists/${_e(id)}/star')
      : http.delete('/gists/${_e(id)}/star');

  // ---- Organisations ------------------------------------------------------

  Future<List<Json>> getOrgMembers(String org) =>
      _list('/orgs/${_e(org)}/members');

  Future<List<Json>> getOrgTeams(String org) =>
      _list('/orgs/${_e(org)}/teams');

  // ---- Sponsors and star lists (GraphQL) ----------------------------------

  Future<List<Json>> getSponsoring() async {
    final data = await graphql(r'''
      query { viewer { sponsoring(first: 50) { nodes {
        ... on User { login name url }
        ... on Organization { login name url }
      } } } }''');
    return [
      for (final n in data['viewer']['sponsoring']['nodes'] as List)
        if (n is Map) Json.from(n)
    ];
  }

  Future<List<Json>> getSponsors() async {
    final data = await graphql(r'''
      query { viewer { sponsorshipsAsMaintainer(first: 50) { nodes {
        sponsorEntity {
          ... on User { login name url }
          ... on Organization { login name url }
        }
      } } } }''');
    return [
      for (final n in data['viewer']['sponsorshipsAsMaintainer']['nodes']
          as List)
        if (n['sponsorEntity'] is Map) Json.from(n['sponsorEntity'] as Map)
    ];
  }

  Future<List<Json>> getStarLists() async {
    final data = await graphql(r'''
      query { viewer { lists(first: 50) { nodes {
        id name description items(first: 1) { totalCount }
      } } } }''');
    return [
      for (final n in data['viewer']['lists']['nodes'] as List)
        Json.from(n as Map)
    ];
  }

  Future<List<Json>> getStarListRepos(String listId) async {
    final data = await graphql(r'''
      query($id: ID!) { node(id: $id) { ... on UserList {
        items(first: 50) { nodes { ... on Repository {
          nameWithOwner description stargazerCount url
        } } }
      } } }''', {'id': listId});
    return [
      for (final n in data['node']['items']['nodes'] as List)
        if (n is Map && n.isNotEmpty) Json.from(n)
    ];
  }

  Future<void> createStarList(String name, String description) =>
      graphql(r'''
        mutation($name: String!, $desc: String) {
          createUserList(input: { name: $name, description: $desc }) {
            list { id }
          }
        }''', {'name': name, 'desc': description});

  Future<void> deleteStarList(String id) => graphql(r'''
        mutation($id: ID!) { deleteUserList(input: { listId: $id }) { clientMutationId } }''',
      {'id': id});

  // ---- Discussions (GraphQL) ----------------------------------------------

  Future<Json> getDiscussionList(String o, String r) async {
    final data = await graphql(r'''
      query($o: String!, $r: String!) { repository(owner: $o, name: $r) {
        id
        hasDiscussionsEnabled
        discussionCategories(first: 20) { nodes { id name } }
        discussions(first: 30, orderBy: { field: UPDATED_AT, direction: DESC }) {
          nodes {
            number title url isAnswered
            category { name }
            author { login }
            comments { totalCount }
          }
        }
      } }''', {'o': o, 'r': r});
    return Json.from(data['repository'] as Map);
  }

  Future<Json> getDiscussion(String o, String r, int number) async {
    final data = await graphql(r'''
      query($o: String!, $r: String!, $n: Int!) {
        repository(owner: $o, name: $r) { discussion(number: $n) {
          id number title body url isAnswered
          category { name }
          author { login }
          comments(first: 50) { nodes {
            id body isAnswer
            author { login }
            replies(first: 20) { nodes { id body author { login } } }
          } }
        } }
      }''', {'o': o, 'r': r, 'n': number});
    return Json.from(data['repository']['discussion'] as Map);
  }

  Future<void> addDiscussionComment(String discussionId, String body,
          {String? replyTo}) =>
      graphql(r'''
        mutation($id: ID!, $body: String!, $reply: ID) {
          addDiscussionComment(input: {
            discussionId: $id, body: $body, replyToId: $reply
          }) { comment { id } }
        }''', {'id': discussionId, 'body': body, 'reply': replyTo});

  Future<void> createDiscussion(
          String repoId, String categoryId, String title, String body) =>
      graphql(r'''
        mutation($repo: ID!, $cat: ID!, $title: String!, $body: String!) {
          createDiscussion(input: {
            repositoryId: $repo, categoryId: $cat, title: $title, body: $body
          }) { discussion { id } }
        }''', {'repo': repoId, 'cat': categoryId, 'title': title, 'body': body});

  Future<void> markDiscussionAnswer(String commentId) => graphql(r'''
        mutation($id: ID!) {
          markDiscussionCommentAsAnswer(input: { id: $id }) {
            discussion { id }
          }
        }''', {'id': commentId});

  // ---- Projects v2 (GraphQL) ----------------------------------------------

  Future<List<Json>> getProjectList() async {
    final data = await graphql(r'''
      query { viewer { projectsV2(first: 50) { nodes {
        id number title shortDescription url closed
      } } } }''');
    return [
      for (final n in data['viewer']['projectsV2']['nodes'] as List)
        Json.from(n as Map)
    ];
  }

  /// The project with its items and its "Status" field options.
  Future<Json> getProject(String id) async {
    final data = await graphql(r'''
      query($id: ID!) { node(id: $id) { ... on ProjectV2 {
        id title url
        field(name: "Status") { ... on ProjectV2SingleSelectField {
          id options { id name }
        } }
        items(first: 100) { nodes {
          id
          content {
            ... on Issue { title number url repository { nameWithOwner } }
            ... on PullRequest { title number url repository { nameWithOwner } }
            ... on DraftIssue { title }
          }
          status: fieldValueByName(name: "Status") {
            ... on ProjectV2ItemFieldSingleSelectValue { name optionId }
          }
        } }
      } } }''', {'id': id});
    return Json.from(data['node'] as Map);
  }

  Future<void> moveProjectItem(String projectId, String itemId,
          String fieldId, String optionId) =>
      graphql(r'''
        mutation($p: ID!, $i: ID!, $f: ID!, $o: String!) {
          updateProjectV2ItemFieldValue(input: {
            projectId: $p, itemId: $i, fieldId: $f,
            value: { singleSelectOptionId: $o }
          }) { projectV2Item { id } }
        }''', {'p': projectId, 'i': itemId, 'f': fieldId, 'o': optionId});
}
