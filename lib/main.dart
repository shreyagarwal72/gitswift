import 'dart:async' show Completer, StreamSubscription, unawaited;
import 'dart:ui' show PlatformDispatcher;
import 'package:app_links/app_links.dart';
import 'package:flutter/widgets.dart';
import 'ui/gs_app.dart';
import 'ui/surface.dart';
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
import 'services/net_util.dart';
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
import 'ui/controls.dart';
import 'ui/tokens.dart';
import 'widgets/common.dart';
import 'ui/motion.dart';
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
  AuthAccount? _account;
  bool _checkingAuth = true;
  GitHubService? _github;
  StreamSubscription<Uri>? _linkSub;
  final _router = LinkRouter.instance;
  Uri? _pendingLink;
  bool _pendingExternal = false;
  String? _pendingThread;
  String? _pendingAccount;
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
    AlertsService.listenForTaps((url, thread, account) {
      final uri = Uri.tryParse(url);
      if (uri == null) return;
      _pendingThread = thread;
      _pendingAccount = account;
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

  /// Opens the waiting link once the app is signed in and on screen. A
  /// notification of another account switches to that account first.
  Future<void> _openPendingLink() async {
    final uri = _pendingLink;
    final current = _account;
    if (uri == null || current == null || !_router.ready) return;
    final owner = _pendingAccount;
    if (owner != null && !current.matches(owner)) {
      final matches =
          (await _auth.getAccounts()).where((a) => a.matches(owner));
      if (matches.isNotEmpty) {
        // The link stays pending and opens once the switch is on screen.
        await _switchAccount(matches.first);
      } else {
        _pendingLink = null;
        _pendingThread = null;
        _pendingAccount = null;
        final context = _navKey.currentContext;
        if (context != null && context.mounted) {
          showGsToast(context, 'That account is no longer signed in.');
        }
      }
      return;
    }
    final external = _pendingExternal;
    final thread = _pendingThread;
    _pendingLink = null;
    _pendingThread = null;
    _pendingAccount = null;
    _router.open(uri, external: external);
    // A tapped notification is read once its page is open.
    if (thread != null) {
      _router.github?.markNotificationRead(thread).catchError((_) {});
    }
  }

  /// Makes [account] the one the app works with; null shows the sign-in
  /// screen. Nothing held for the previous account is carried over.
  Future<void> _activate(AuthAccount? account, {bool startup = false}) async {
    if (!mounted) return;
    // Screens of the previous account hold its client.
    _navKey.currentState?.popUntil((r) => r.isFirst);
    _github?.clearCache();
    offlineNow.value = false;
    unawaited(OfflineSync.instance.detach());
    GitHubService? github;
    if (account != null) {
      late final GitHubService created;
      created = GitHubService(
          token: account.token,
          apiBase: account.apiBase,
          onUnauthorized: () => _expired(account, created));
      github = created;
    }
    setState(() {
      _account = account;
      _github = github;
      _checkingAuth = false;
    });
    _router.github = github;
    if (!startup) {
      await clearWidgetData();
      await AlertsService.restart(signedIn: account != null);
    } else if (account != null) {
      await scheduleWidgetUpdates();
    } else {
      await clearWidgetData();
    }
    // Ignore the rest if the account changed in the meantime.
    if (account == null || !mounted || !identical(_github, github)) return;
    unawaited(OfflineSync.instance
        .attach(github!, account.id, login: account.username));
    unawaited(updateWidgetData(github,
        stillCurrent: () async => identical(_github, github)));
    unawaited(_refreshProfile(account, github));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openPendingLink();
      _openIncoming();
    });
  }

  /// A migrated account has no avatar yet.
  Future<void> _refreshProfile(
      AuthAccount account, GitHubService github) async {
    if (account.avatarUrl.isNotEmpty && account.username.isNotEmpty) return;
    try {
      final user = await github.getAuthenticatedUser();
      final next = await _auth.updateProfile(account.id,
          username: (user['login'] ?? account.username).toString(),
          avatarUrl: (user['avatar_url'] ?? '').toString());
      if (next != null && mounted && identical(_github, github)) {
        setState(() => _account = next);
      }
    } catch (e, stack) {
      ErrorLog.add(e, stack);
    }
  }

  bool _handlingExpiry = false;

  /// GitHub rejected the token. A late answer for an account that was
  /// already left must not sign out the current one.
  Future<void> _expired(AuthAccount account, GitHubService github) async {
    if (_handlingExpiry || !identical(_github, github)) return;
    _handlingExpiry = true;
    await _removeAccount(account, expired: true);
    _handlingExpiry = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _navKey.currentContext;
      if (context == null || !context.mounted) return;
      showGsToast(context,
          'The login of ${account.username} expired. Sign in again.',
          error: true);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Removes one account. If it was the active one, another takes over.
  Future<void> _removeAccount(AuthAccount account,
      {bool expired = false}) async {
    final wasActive = _account?.id == account.id;
    if (wasActive) await OfflineSync.instance.detach();
    // An expired token keeps its queued writes so they can be sent after
    // signing in again.
    if (!expired) {
      await OfflineSync.instance.forget(account.id);
      await _auth.forgetData(account);
      await DiskCache.instance.clearScope(
          DiskCache.scopeOf('${account.apiBase}|${account.token}'));
    }
    final next = await _auth.removeAccount(account.id);
    await AlertsService.clearShown();
    if (wasActive) {
      await _activate(next);
    } else {
      await AlertsService.restart(signedIn: next != null);
    }
  }

  Future<void> _signOut() async {
    final account = _account;
    if (account != null) await _removeAccount(account);
  }

  void _addAccount([Set<String> extras = const {}]) {
    _navKey.currentState?.push(
      gsRoute(LoginScreen(
          initialExtras: extras,
          onAuthenticated: (_, __) async =>
              _activate(await _auth.activeAccount()),
        ),
      ),
    );
  }

  Future<void> _switchAccount(AuthAccount account) async {
    await _auth.switchAccount(account);
    await _activate(account);
  }

  Future<void> _restoreSession() async {
    await AppTheme.load();
    await loadReduceMotion();
    final account = await _auth.activeAccount();
    await _activate(account, startup: true);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(
          [
        AppTheme.themeMode,
        AppTheme.amoled,
        AppTheme.accent,
        AppTheme.systemFont,
        reduceMotion
      ]),
      builder: (_, __) {
        final mode = AppTheme.themeMode.value;
        return GsApp(
          navigatorKey: _navKey,
          title: 'GitSwift',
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
              builder: (ctx) => GsPage(
                backgroundColor: Gs.of(ctx).bg,
                body: const Center(child: GsSpinner(size: 32)),
              ),
            )
          : _account == null
              ? LoginScreen(
                  onAuthenticated: (_, __) async =>
                      _activate(await _auth.activeAccount()),
                )
              : MainShell(
                  key: ObjectKey(_github),
                  github: _github!,
                  onSignOut: _signOut,
                  onRemoveAccount: _removeAccount,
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
  final void Function([Set<String> extras]) onAddAccount;
  final ValueChanged<AuthAccount> onSwitchAccount;
  final Future<void> Function(AuthAccount) onRemoveAccount;

  const MainShell({
    super.key,
    required this.github,
    required this.onSignOut,
    required this.onAddAccount,
    required this.onSwitchAccount,
    required this.onRemoveAccount,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;
  int _reloads = 0;
  bool _dockVisible = true;
  bool _unread = false;

  void _selectTab(int index) {
    if (!mounted) return;
    setState(() {
      _currentIndex = index;
      _dockVisible = true;
    });
  }

  Future<void> _checkUnread() async {
    try {
      final items = await widget.github.getNotifications();
      final unread = items.any((n) => n['unread'] == true);
      if (mounted) setState(() => _unread = unread);
    } catch (_) {
      // The Inbox tab shows its own errors.
    }
  }

  @override
  void initState() {
    super.initState();
    LinkRouter.instance.selectTab = _selectTab;
    _quietUpdateCheck();
    _checkUnread();
  }

  @override
  void dispose() {
    // After an account switch the new shell registers before the old one is
    // disposed, so only remove our own handler.
    if (LinkRouter.instance.selectTab == _selectTab) {
      LinkRouter.instance.selectTab = null;
    }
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
      HomeScreen(github: widget.github, onNewRepo: _showCreateRepoDialog),
      ExploreScreen(github: widget.github),
      NotificationsScreen(github: widget.github),
      ProfileScreen(
        github: widget.github,
        onSignOut: widget.onSignOut,
        onAddAccount: widget.onAddAccount,
        onSwitchAccount: widget.onSwitchAccount,
        onRemoveAccount: widget.onRemoveAccount,
      ),
    ];

    // Back from another tab goes to Home before it leaves the app.
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _currentIndex = 0);
      },
      child: GsPage(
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
            child: TweenAnimationBuilder<double>(
              key: ValueKey(_currentIndex),
              tween: Tween(begin: 0.0, end: 1.0),
              duration: GsMotion.of(context, GsMotion.base),
              curve: GsMotion.standard,
              builder: (_, v, child) => Opacity(
                opacity: 0.35 + (0.65 * v),
                child: Transform.scale(
                  scale: 0.985 + (0.015 * v),
                  child: child,
                ),
              ),
              child: IndexedStack(
                key: ValueKey('tabs-$_reloads'),
                index: _currentIndex,
                children: screens,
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
              duration: GsMotion.of(context, GsMotion.base),
              curve: GsMotion.standard,
              offset: _dockVisible ? Offset.zero : const Offset(0, 2),
              child: AnimatedOpacity(
                duration: GsMotion.of(context, GsMotion.fast),
                opacity: _dockVisible ? 1 : 0,
                child: _buildFloatingBottomBar(),
              ),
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
        unread: _unread,
        onChanged: (i) {
          setState(() {
            _currentIndex = i;
            _dockVisible = true;
          });
          _checkUnread();
        },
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
    var isPrivate = true;
    showGsDialog<void>(
      context,
      title: 'New Repository',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GsInput(controller: nameCtrl, hint: 'Repository name'),
          const SizedBox(height: Gs.s),
          GsInput(controller: descCtrl, hint: 'Description'),
          const SizedBox(height: Gs.s),
          StatefulBuilder(
            builder: (_, setLocal) => GsToggleRow(
              title: 'Private repository',
              value: isPrivate,
              onChanged: (v) => setLocal(() => isPrivate = v),
            ),
          ),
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
                  isPrivate: isPrivate,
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
