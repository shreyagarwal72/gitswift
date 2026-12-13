import 'dart:async' show Completer, StreamSubscription;
import 'dart:ui' show PlatformDispatcher;
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'screens/explore_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/my_work_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/palette.dart';
import 'screens/profile_screen.dart';
import 'screens/review_screen.dart';
import 'services/auth_service.dart';
import 'services/alerts_service.dart';
import 'services/incoming.dart';
import 'services/link_router.dart';
import 'screens/search_screen.dart';
import 'services/device_prefs.dart';
import 'services/disk_cache.dart';
import 'services/error_log.dart';
import 'services/offline_queue.dart';
import 'services/update_service.dart';
import 'widgets/lock_gate.dart';
import 'widgets/offline_banner.dart';
import 'services/github_service.dart';
import 'theme/app_theme.dart';
import 'ui/components.dart';
import 'ui/tokens.dart';
import 'widgets/common.dart';
import 'ui/shell.dart';
import 'ui/splash/splash_gate.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    ErrorLog.add(details.exception, details.stack);
    previous?.call(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    ErrorLog.add(error, stack);
    return false;
  };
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
  StreamSubscription<Uri>? _linkSub;
  final _router = LinkRouter.instance;
  Uri? _pendingLink;
  bool _pendingExternal = false;
  String? _pendingThread;
  String? _lastLink;
  DateTime _lastLinkAt = DateTime.fromMillisecondsSinceEpoch(0);
  final _splashDone = Completer<void>();

  @override
  void initState() {
    super.initState();
    _router.navKey = _navKey;
    _restoreSession();
    _initDeepLinks();
    Incoming.listen((value) {
      _pendingIncoming = value;
      _openIncoming();
    });
    AlertsService.listenForTaps((url, thread) {
      final uri = Uri.tryParse(url);
      if (uri == null) return;
      _pendingThread = thread;
      _queueLink(uri);
    });
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    _router.navKey = null;
    _router.github = null;
    super.dispose();
  }

  String? _pendingIncoming;

  void _openIncoming() {
    final value = _pendingIncoming;
    final github = _github;
    final nav = _navKey.currentState;
    if (value == null || github == null || nav == null) return;
    _pendingIncoming = null;
    if (value == 'shortcut:search') {
      nav.push(gsRoute(SearchScreen(github: github)));
    } else if (value == 'shortcut:notifications') {
      nav.popUntil((r) => r.isFirst);
      _router.selectTab?.call(2);
    } else if (value == 'shortcut:reviews') {
      nav.push(gsRoute(ReviewInboxScreen(github: github)));
    } else if (value == 'shortcut:ci') {
      _openPinnedCi(github);
    } else if (value == 'shortcut:my_work') {
      nav.push(gsRoute(MyWorkScreen(github: github)));
    } else if (value == 'shortcut:new_issue') {
      newIssueDialog(nav.context, github);
    } else if (value.startsWith('share:')) {
      shareSheet(nav.context, github, value.substring(6), _queueLink);
    }
  }

  Future<void> _openPinnedCi(GitHubService github) async {
    try {
      final data = await github.getPinnedAndContributions();
      final pinned = data['pinnedItems']['nodes'] as List;
      if (pinned.isEmpty) return;
      _queueLink(Uri.parse(
          'https://github.com/${pinned.first['nameWithOwner']}/actions'));
    } catch (e, stack) {
      ErrorLog.add(e, stack);
    }
  }

  void _initDeepLinks() {
    _linkSub = _appLinks.uriLinkStream.listen((uri) {
      // Some Android versions deliver the launch link twice.
      final text = uri.toString();
      final now = DateTime.now();
      if (text == _lastLink && now.difference(_lastLinkAt).inSeconds < 2) {
        return;
      }
      _lastLink = text;
      _lastLinkAt = now;
      _queueLink(uri, external: true);
    });
  }

  void _queueLink(Uri uri, {bool external = false}) {
    _pendingLink = uri;
    _pendingExternal = external;
    _openPendingLink();
  }

  /// Opens the waiting link once the app is signed in and on screen.
  void _openPendingLink() {
    final uri = _pendingLink;
    if (uri == null || !_router.ready) return;
    final external = _pendingExternal;
    final thread = _pendingThread;
    _pendingLink = null;
    _pendingThread = null;
    _router.open(uri, external: external);
    // A tapped notification is read once its page is open.
    if (thread != null) {
      _router.github?.markNotificationRead(thread).catchError((_) {});
    }
  }

  Future<void> _setToken(String? token) async {
    final apiBase = await _auth.getApiBase();
    if (!mounted) return;
    setState(() {
      _token = token;
      _github = token == null
          ? null
          : GitHubService(
              token: token, apiBase: apiBase, onUnauthorized: _expired);
      _checkingAuth = false;
    });
    final github = _github;
    _router.github = github;
    if (github == null) {
      OfflineSync.instance.detach();
      clearWidgetData();
    } else {
      final username = await _auth.getUsername();
      // Ignore a slow answer if the account changed in the meantime.
      if (mounted && identical(_github, github)) {
        OfflineSync.instance.attach(github, username);
        updateWidgetData(github);
        scheduleWidgetUpdates();
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openPendingLink();
      _openIncoming();
    });
  }

  bool _handlingExpiry = false;

  /// GitHub rejected the token: drop it and return to sign-in.
  Future<void> _expired() async {
    if (_handlingExpiry || _token == null) return;
    _handlingExpiry = true;
    await _removeCurrent(expired: true);
    _handlingExpiry = false;
  }

  Future<void> _removeCurrent({bool expired = false}) async {
    // A signed-out account's saved offline data goes with it. An expired
    // token keeps its queued writes so they can be sent after signing in.
    if (!expired) {
      await OfflineSync.instance.detach(forgetPending: true);
      await DiskCache.instance.clear();
    }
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
      gsRoute(LoginScreen(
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
    await loadReduceMotion();
    final token = await _auth.getToken();
    if (mounted) _setToken(token);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(
          [
        AppTheme.themeMode,
        AppTheme.amoled,
        AppTheme.accent,
        reduceMotion
      ]),
      builder: (_, __) {
        final mode = AppTheme.themeMode.value;
        return MaterialApp(
          navigatorKey: _navKey,
          title: 'GitSwift',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: mode,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                disableAnimations: reduceMotion.value ||
                    MediaQuery.of(context).disableAnimations),
            child: SplashGate(
              ready: !_checkingAuth,
              onDone: _splashDone.complete,
              child: LockGate(
                ready: _splashDone.future,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
          home: _checkingAuth
          ? Builder(
              builder: (ctx) => Scaffold(
                backgroundColor: Gs.of(ctx).bg,
                body: const Center(child: GsSpinner(size: 32)),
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
  bool _dockVisible = true;

  @override
  void initState() {
    super.initState();
    LinkRouter.instance.selectTab = (i) {
      if (mounted) {
        setState(() {
          _currentIndex = i;
          _dockVisible = true;
        });
      }
    };
    _quietUpdateCheck();
  }

  @override
  void dispose() {
    LinkRouter.instance.selectTab = null;
    super.dispose();
  }

  /// At most once a day: tell the person a newer GitSwift is out.
  Future<void> _quietUpdateCheck() async {
    final info = await UpdateService().checkIfDue(widget.github);
    if (info == null || !mounted) return;
    showGsToast(context,
        'GitSwift ${info.tag} is available. Profile > Check for updates.');
  }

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

    // Back from another tab goes to Home before it leaves the app.
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _currentIndex = 0);
      },
      child: Scaffold(
      backgroundColor: Gs.of(context).bg,
      body: Stack(
        children: [
          // Hide the dock while reading down a list; bring it back on the
          // way up. Horizontal scrollers are ignored.
          NotificationListener<UserScrollNotification>(
            onNotification: (n) {
              if (n.metrics.axis != Axis.vertical) return false;
              final d = n.direction;
              if (d == ScrollDirection.idle) return false;
              final show = d == ScrollDirection.forward;
              if (show != _dockVisible) setState(() => _dockVisible = show);
              return false;
            },
            child: AnimatedSwitcher(
            duration: MediaQuery.of(context).disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 220),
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
          ),
          const Positioned(
              left: 20, right: 20, top: 0, child: OfflineBanner()),
          Positioned(
            left: 20,
            right: 20,
            bottom: MediaQuery.of(context).padding.bottom + 14,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              offset: _dockVisible ? Offset.zero : const Offset(0, 2),
              child: _buildFloatingBottomBar(),
            ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _buildFloatingBottomBar() {
    return GestureDetector(
      onLongPress: () => showCommandPalette(context, widget.github),
      child: GsDock(
        selected: _currentIndex,
        onChanged: (i) => setState(() {
          _currentIndex = i;
          _dockVisible = true;
        }),
        onAdd: _showQuickCreate,
      ),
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
    showGsDialog<void>(
      context,
      title: 'New Repository',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GsInput(controller: nameCtrl, hint: 'Repository name'),
          const SizedBox(height: Gs.s),
          GsInput(controller: descCtrl, hint: 'Description'),
        ],
      ),
      actions: (ctx) => [
          GsButton('Create',
            onTap: () async {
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
            }),
          GsButton('Cancel',
              primary: false, onTap: () => Navigator.pop(ctx)),
        ],
    );
  }

  void _showCreateGistDialog() {
    final fileCtrl = TextEditingController(text: 'snippet.dart');
    final codeCtrl = TextEditingController();
    showGsDialog<void>(
      context,
      title: 'New Gist',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GsInput(controller: fileCtrl, hint: 'Filename'),
          const SizedBox(height: Gs.s),
          GsInput(controller: codeCtrl, hint: 'Code snippet...', maxLines: 4),
        ],
      ),
      actions: (ctx) => [
          GsButton('Create',
            onTap: () async {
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
            }),
          GsButton('Cancel',
              primary: false, onTap: () => Navigator.pop(ctx)),
        ],
    );
  }
}
