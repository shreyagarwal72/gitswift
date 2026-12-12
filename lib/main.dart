import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'models/github_models.dart';
import 'screens/explore_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/repo_detail_screen.dart';
import 'services/auth_service.dart';
import 'services/github_service.dart';
import 'theme/app_theme.dart';
import 'ui/components.dart';
import 'ui/tokens.dart';
import 'widgets/common.dart';

void main() {
  runApp(const GitSwiftApp());
}

class GitSwiftApp extends StatefulWidget {
  const GitSwiftApp({super.key});

  @override
  State<GitSwiftApp> createState() => _GitSwiftAppState();
}

class _GitSwiftAppState extends State<GitSwiftApp> {
  final _auth = AuthService();
  final _navKey = GlobalKey<NavigatorState>();
  final _appLinks = AppLinks();
  String? _token;
  bool _checkingAuth = true;
  GitHubService? _github;
  Uri? _pendingLink;

  @override
  void initState() {
    super.initState();
    _restoreSession();
    _initDeepLinks();
  }

  void _initDeepLinks() {
    _appLinks.uriLinkStream.listen((uri) {
      _pendingLink = uri;
      _openPendingLink();
    });
  }

  void _openPendingLink() {
    final uri = _pendingLink;
    final github = _github;
    final nav = _navKey.currentState;
    if (uri == null || github == null || nav == null) return;
    _pendingLink = null;
    final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (uri.host != 'github.com' || segs.length < 2) return;
    nav.push(
      MaterialPageRoute(
        builder: (_) => RepoDetailScreen(
          repo: RepoItem(
            name: segs[1],
            owner: segs[0],
            description: 'Opened from GitHub link',
            language: 'Code',
            stars: 0,
          ),
          github: github,
        ),
      ),
    );
  }

  void _setToken(String? token) {
    setState(() {
      _token = token;
      _github = token == null
          ? null
          : GitHubService(token: token, onUnauthorized: _expired);
      _checkingAuth = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _openPendingLink());
  }

  bool _handlingExpiry = false;

  /// GitHub rejected the token: drop it and return to sign-in.
  Future<void> _expired() async {
    if (_handlingExpiry || _token == null) return;
    _handlingExpiry = true;
    await _removeCurrent();
    _handlingExpiry = false;
  }

  Future<void> _removeCurrent() async {
    final username = await _auth.getUsername();
    final next =
        username == null ? null : await _auth.removeAccount(username);
    if (username == null) await _auth.signOut();
    if (!mounted) return;
    _navKey.currentState?.popUntil((r) => r.isFirst);
    _setToken(next?.token);
  }

  void _addAccount() {
    _navKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => LoginScreen(
          onAuthenticated: (token, _) {
            _navKey.currentState?.popUntil((r) => r.isFirst);
            _setToken(token);
          },
        ),
      ),
    );
  }

  Future<void> _switchAccount(AuthAccount account) async {
    await _auth.switchAccount(account);
    if (mounted) _setToken(account.token);
  }

  Future<void> _restoreSession() async {
    await AppTheme.load();
    final token = await _auth.getToken();
    if (mounted) _setToken(token);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppTheme.themeMode,
      builder: (_, mode, __) {
        return MaterialApp(
          navigatorKey: _navKey,
          title: 'GitSwift',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: mode,
          home: _checkingAuth
          ? const Scaffold(
              backgroundColor: AppColors.obsidian,
              body: Center(
                child: CircularProgressIndicator(color: AppColors.orange),
              ),
            )
          : _token == null
              ? LoginScreen(
                  onAuthenticated: (token, _) => _setToken(token),
                )
              : MainShell(
                  key: ValueKey(_token),
                  github: _github!,
                  onSignOut: _removeCurrent,
                  onAddAccount: _addAccount,
                  onSwitchAccount: _switchAccount,
                ),
        );
      },
    );
  }
}

class MainShell extends StatefulWidget {
  final GitHubService github;
  final VoidCallback onSignOut;
  final VoidCallback onAddAccount;
  final ValueChanged<AuthAccount> onSwitchAccount;

  const MainShell({
    super.key,
    required this.github,
    required this.onSignOut,
    required this.onAddAccount,
    required this.onSwitchAccount,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;
  int _reloads = 0;

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(github: widget.github),
      ExploreScreen(github: widget.github),
      NotificationsScreen(github: widget.github),
      ProfileScreen(
        github: widget.github,
        onSignOut: widget.onSignOut,
        onAddAccount: widget.onAddAccount,
        onSwitchAccount: widget.onSwitchAccount,
      ),
    ];

    return Scaffold(
      body: Stack(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.98, end: 1.0).animate(anim),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey('$_currentIndex-$_reloads'),
              child: screens[_currentIndex],
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: MediaQuery.of(context).padding.bottom + 14,
            child: _buildFloatingBottomBar(),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingBottomBar() {
    return GsDock(
      selected: _currentIndex,
      onChanged: (i) => setState(() => _currentIndex = i),
      onAdd: _showQuickCreate,
    );
  }

  void _showQuickCreate() {
    showGsSheet<void>(
      context,
      Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Quick create', style: Gs.of(sheet).heading),
            const SizedBox(height: Gs.m),
            GsButton('New repository', onTap: () {
              Navigator.pop(sheet);
              _showCreateRepoDialog();
            }),
            const SizedBox(height: Gs.s),
            GsButton('New gist', primary: false, onTap: () {
              Navigator.pop(sheet);
              _showCreateGistDialog();
            }),
          ],
        ),
      ),
    );
  }

  void _showCreateRepoDialog() {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Repository'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(hintText: 'Repository name'),
            ),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(hintText: 'Description'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final ok = await runAction(
                context,
                () => widget.github.createRepo(
                  nameCtrl.text.trim(),
                  descCtrl.text.trim(),
                ),
                success: 'Repository created!',
              );
              if (!ok) return;
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) setState(() => _reloads++);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  void _showCreateGistDialog() {
    final fileCtrl = TextEditingController(text: 'snippet.dart');
    final codeCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Gist'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: fileCtrl,
              decoration: const InputDecoration(hintText: 'Filename'),
            ),
            TextField(
              controller: codeCtrl,
              maxLines: 4,
              decoration: const InputDecoration(hintText: 'Code snippet...'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (codeCtrl.text.trim().isEmpty) return;
              final ok = await runAction(
                context,
                () => widget.github.createGist(
                  fileCtrl.text.trim(),
                  codeCtrl.text,
                  'Created with GitSwift',
                ),
                success: 'Gist created!',
              );
              if (ok && ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }
}
