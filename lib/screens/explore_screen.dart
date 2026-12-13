import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../install/domain/asset_selector.dart';
import '../install/domain/release_apk.dart';
import '../install/platform/installer_channel.dart';
import '../install/presentation/install_sheet.dart';
import '../models/github_models.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/header.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/explore_query.dart';
import '../utils/share_urls.dart';
import '../widgets/common.dart';
import '../widgets/paged_list.dart';
import '../widgets/share_actions.dart';
import 'repo_detail_screen.dart';
import 'search_screen.dart';

typedef _Json = Map<String, dynamic>;
typedef _Apk = ({String tag, ReleaseAsset asset});

const _categories = <String, String?>{
  'All': null,
  'Privacy': 'privacy',
  'Media': 'media',
  'Utilities': 'utilities',
  'Tools': 'tools',
  'Games': 'game',
};

const _languages = <String>['Any', 'Kotlin', 'Java', 'Dart', 'C++', 'TypeScript'];

class ExploreScreen extends StatefulWidget {
  final GitHubService? github;

  const ExploreScreen({super.key, this.github});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  static const _storage = FlutterSecureStorage();
  static const _hiddenKey = 'gitswift_hidden_repos';

  late final GitHubService _gh = widget.github ?? GitHubService();
  final _search = TextEditingController();
  var _tab = ExploreTab.trending;
  var _category = 'All';
  var _language = 'Any';
  var _android = true;
  var _grid = false;
  var _text = '';
  var _hidden = <String>{};

  /// One lookup per repository while this page is open.
  final _releases = <String, Future<_Apk?>>{};

  @override
  void initState() {
    super.initState();
    _storage.read(key: _hiddenKey).then((raw) {
      if (raw != null && mounted) {
        setState(() => _hidden = {...(jsonDecode(raw) as List).cast<String>()});
      }
    }).ignore();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setHidden(Set<String> next) {
    setState(() => _hidden = next);
    _storage.write(key: _hiddenKey, value: jsonEncode(next.toList()));
  }

  Future<_Apk?> _apkOf(String owner, String repo) =>
      _releases.putIfAbsent('$owner/$repo', () async {
        try {
          final release = await _gh.fetchLatestRelease(owner, repo);
          if (release == null) return null;
          final asset = AssetSelector.selectBest(releaseAssets(release),
              await InstallerChannel().getSupportedAbis());
          if (asset == null) return null;
          return (tag: (release['tag_name'] ?? '').toString(), asset: asset);
        } catch (_) {
          return null;
        }
      });

  RepoItem _item(_Json raw) => RepoItem(
        name: (raw['name'] ?? '').toString(),
        owner: (raw['owner']?['login'] ?? '').toString(),
        description: (raw['description'] ?? 'No description').toString(),
        language: (raw['language'] ?? 'Code').toString(),
        stars: (raw['stargazers_count'] ?? 0) as int,
        forks: (raw['forks_count'] ?? 0) as int,
      );

  Future<void> _menu(RepoItem repo) async {
    final choice = await showGsSheet<String>(
      context,
      Builder(
        builder: (sheet) => GsGroup(children: [
          GsRow(
              glyph: GsGlyph.star,
              title: 'Star',
              onTap: () => Navigator.pop(sheet, 'star')),
          GsRow(
              glyph: GsGlyph.northEast,
              title: 'Share',
              onTap: () => Navigator.pop(sheet, 'share')),
          GsRow(
              glyph: GsGlyph.close,
              title: 'Hide from Explore',
              onTap: () => Navigator.pop(sheet, 'hide')),
        ]),
      ),
      title: repo.name,
    );
    if (!mounted) return;
    switch (choice) {
      case 'star':
        await runQueued(
            context,
            'star',
            {'owner': repo.owner, 'repo': repo.name, 'star': true},
            () => _gh.starRepo(repo.owner, repo.name),
            success: 'Starred ${repo.fullName}');
      case 'share':
        await showShareSheet(
            context, GitHubUrls(_gh.apiBase).repo(repo.owner, repo.name),
            title: repo.name);
      case 'hide':
        _setHidden({..._hidden, repo.fullName});
    }
  }

  Widget _chips(List<String> labels, String selected,
          ValueChanged<String> onPick) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: GsTabs(
          labels: labels,
          selected: labels.indexOf(selected),
          onChanged: (i) => onPick(labels[i]),
        ),
      );

  Widget _toggle(String label, bool on, VoidCallback onTap) {
    final g = Gs.of(context);
    return Pressable(
      label: label,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: Gs.m, vertical: 12),
        decoration: BoxDecoration(
          color: on ? Gs.accent : g.sunken,
          borderRadius: BorderRadius.circular(Gs.pill),
        ),
        child: Text(label,
            style: g.caption.copyWith(color: on ? Gs.onAccent : g.text)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    final query = exploreQuery(
      tab: _tab,
      now: DateTime.now(),
      text: _text,
      topic: _categories[_category],
      language: _language == 'Any' ? null : _language.toLowerCase(),
      android: _android,
    );
    final sort = _tab == ExploreTab.active ? 'updated' : 'stars';
    return Scaffold(
      backgroundColor: g.bg,
      body: Column(
        children: [
          GsHeader(
            title: 'Explore',
            titleSize: 28,
            trailing: GsIconButton(
              GsGlyph.search,
              label: 'Search people, code and issues',
              color: Colors.white,
              onTap: () =>
                  Navigator.push(context, gsRoute(SearchScreen(github: _gh))),
            ),
            bottom: GsSearchField(
              controller: _search,
              hint: 'Search repositories...',
              onSubmitted: (v) => setState(() => _text = v),
              onChanged: (v) {
                if (v.isEmpty && _text.isNotEmpty) setState(() => _text = '');
              },
            ),
          ),
          Expanded(
            child: PagedList<_Json>(
              // A new search starts again from page 1.
              key: ValueKey('$query/$sort'),
              pageSize: 20,
              endless: true,
              columns: _grid ? 2 : 1,
              spacing: Gs.s,
              padding: const EdgeInsets.fromLTRB(Gs.l, Gs.m, Gs.l, 120),
              fetch: (page, _) =>
                  _gh.searchReposPage(query, sort: sort, page: page),
              where: (r) => !_hidden.contains(r['full_name']),
              empty: 'No repositories found',
              header: [
                GsSegmented(
                  options: const ['Trending', 'Active', 'Popular'],
                  selectedIndex: _tab.index,
                  onChanged: (i) =>
                      setState(() => _tab = ExploreTab.values[i]),
                ),
                const SizedBox(height: Gs.s),
                _chips(_categories.keys.toList(), _category,
                    (v) => setState(() => _category = v)),
                const SizedBox(height: Gs.s),
                _chips(_languages, _language,
                    (v) => setState(() => _language = v)),
                const SizedBox(height: Gs.s),
                Wrap(
                  spacing: Gs.s,
                  runSpacing: Gs.s,
                  children: [
                    _toggle('Android only', _android,
                        () => setState(() => _android = !_android)),
                    _toggle('Grid', _grid,
                        () => setState(() => _grid = !_grid)),
                    if (_hidden.isNotEmpty)
                      _toggle('Show ${_hidden.length} hidden', false,
                          () => _setHidden({})),
                  ],
                ),
                const SizedBox(height: Gs.m),
              ],
              itemBuilder: (context, raw) => _card(g, raw),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(Gs g, _Json raw) {
    final repo = _item(raw);
    final avatar = (raw['owner']?['avatar_url'] ?? '').toString();
    return GestureDetector(
      onLongPress: () => _menu(repo),
      child: GsCard(
        onTap: () => Navigator.push(
            context, gsRoute(RepoDetailScreen(repo: repo, github: _gh))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipOval(
                  child: Image.network(
                    avatar,
                    width: 28,
                    height: 28,
                    cacheWidth: 84,
                    errorBuilder: (_, __, ___) =>
                        GsIcon(GsGlyph.repo, color: g.muted),
                  ),
                ),
                const SizedBox(width: Gs.s),
                Expanded(
                  child: Text(_grid ? repo.name : repo.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: g.heading),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(repo.description,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: g.caption),
            const SizedBox(height: Gs.s),
            Text('${repo.language}  ★ ${repo.stars}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: g.caption),
            // Release lookups cost API requests, so only for Android apps.
            if (_android)
              FutureBuilder<_Apk?>(
                future: _apkOf(repo.owner, repo.name),
                builder: (context, snap) {
                  final apk = snap.data;
                  if (apk == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: Gs.s),
                    child: GsButton(
                      'Install ${apk.tag}',
                      onTap: () => showInstallSheet(context,
                          owner: repo.owner,
                          repo: repo.name,
                          tag: apk.tag,
                          asset: apk.asset),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
