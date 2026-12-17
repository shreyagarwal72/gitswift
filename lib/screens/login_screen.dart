import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import '../ui/text_input.dart';
import '../ui/surface.dart';
import '../ui/gs_app.dart';
import '../ui/colors.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/auth_service.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/login_backdrop.dart';
import '../ui/net_image.dart';
import '../ui/octo_mascot.dart';
import '../ui/shell.dart';
import '../ui/controls.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import '../ui/icons.dart';
import 'guest_screen.dart';

class LoginScreen extends StatefulWidget {
  final void Function(String token, Map<String, dynamic> user) onAuthenticated;

  /// Extra permission labels already switched on when the screen opens.
  final Set<String> initialExtras;

  const LoginScreen(
      {super.key,
      required this.onAuthenticated,
      this.initialExtras = const {}});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _tokenController = TextEditingController();
  final _extras = <String>{};
  bool _showExtras = false;
  final _auth = AuthService();
  final _serverController = TextEditingController();
  bool _loading = false;
  String? _error;
  bool _showServer = false;
  bool _showToken = false;
  DeviceCode? _device;
  int _attempt = 0;
  bool _useToken = false;
  List<AuthAccount> _accounts = const [];

  @override
  void initState() {
    super.initState();
    _extras.addAll(widget.initialExtras);
    _showExtras = _extras.isNotEmpty;
    _tokenController.addListener(_onTokenChanged);
    _loadAccounts();
  }

  String _lastToken = '';

  void _onTokenChanged() {
    if (_tokenController.text == _lastToken) return;
    _lastToken = _tokenController.text;
    setState(() => _error = null);
  }

  Future<void> _loadAccounts() async {
    try {
      final accounts = await _auth.getAccounts();
      if (mounted) setState(() => _accounts = accounts);
    } catch (_) {
      // The list is only a reminder; sign-in works without it.
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      showGsToast(context, 'The clipboard is empty.');
      return;
    }
    _tokenController.text = text;
  }

  /// A hint only: other servers may use other token shapes.
  String? get _tokenWarning {
    final t = _tokenController.text.trim();
    if (t.isEmpty || _serverController.text.trim().isNotEmpty) return null;
    final known = RegExp(r'^(gh[pousr]_|github_pat_|[0-9a-f]{40}$)');
    return known.hasMatch(t)
        ? null
        : 'This does not look like a GitHub token. '
            'It usually starts with ghp_ or github_pat_.';
  }

  @override
  void dispose() {
    _attempt++; // stops polling
    _tokenController.dispose();
    _serverController.dispose();
    super.dispose();
  }

  Future<void> _signInWithPat() async {
    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      setState(() => _error = 'Please enter a GitHub Personal Access Token.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });

    // Blank means github.com. Only HTTPS hosts are accepted.
    var apiBase = GitHubService.defaultApi;
    final server = _serverController.text.trim();
    if (server.isNotEmpty) {
      final uri =
          Uri.tryParse(server.contains('://') ? server : 'https://$server');
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        setState(() {
          _loading = false;
          _error = 'Enter a valid https server address.';
        });
        return;
      }
      apiBase = '${uri.origin}/api/v3';
    }

    await _finish(token, apiBase);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _finish(String token,
      [String apiBase = GitHubService.defaultApi]) async {
    try {
      final user =
          await GitHubService(token: token, apiBase: apiBase)
              .getAuthenticatedUser(refresh: true);
      final username = (user['login'] ?? '').toString();
      await _auth.saveSession(
          token: token,
          username: username,
          avatarUrl: (user['avatar_url'] ?? '').toString(),
          apiBase: apiBase);
      if (mounted) widget.onAuthenticated(token, user);
    } catch (e) {
      if (mounted) setState(() => _error = _signInError(e));
    }
  }

  String _signInError(Object e) {
    if (e is DioException && e.response?.statusCode == 401) {
      return 'GitHub rejected this token. It may be expired or copied '
          'only partly. Create a new one and paste it here.';
    }
    return friendlyError(e);
  }

  Future<void> _signInWithBrowser({String? customClientId}) async {
    final attempt = ++_attempt;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final device = await _auth.requestDeviceCode(
        extras: _extras,
        customClientId: customClientId,
      );
      if (!mounted || attempt != _attempt) return;
      setState(() => _device = device);
      final token = await _auth.waitForToken(
        device,
        isCancelled: () => !mounted || attempt != _attempt,
        customClientId: customClientId,
      );
      if (token != null) await _finish(token);
    } catch (e) {
      if (mounted && attempt == _attempt) {
        setState(() =>
            _error = e is AuthException ? e.message : friendlyError(e));
      }
    }
    if (mounted && attempt == _attempt) {
      setState(() {
        _loading = false;
        _device = null;
      });
    }
  }

  Future<void> _promptCustomClientId() async {
    final saved = await _auth.savedCustomClientId();
    if (!mounted) return;
    final ctrl = TextEditingController(text: saved ?? '');
    final g = Gs.of(context);
    final chosen = await showGsSheet<String>(
      context,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sign in with Client ID', style: g.title),
          const SizedBox(height: Gs.s),
          Text(
            'Enter the Client ID of your GitHub OAuth App (with Device Flow enabled).',
            style: g.caption,
          ),
          const SizedBox(height: Gs.m),
          GsTextInput(
            controller: ctrl,
            hint: 'Ov23li...',
            autofocus: true,
          ),
          const SizedBox(height: Gs.m),
          SizedBox(
            width: double.infinity,
            child: GsButton(
              'Continue',
              onTap: () => Navigator.of(context).pop(ctrl.text.trim()),
            ),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (chosen == null || chosen.isEmpty || !mounted) return;
    await _auth.saveCustomClientId(chosen);
    await _signInWithBrowser(customClientId: chosen);
  }

  void _cancelBrowser() {
    _attempt++;
    setState(() {
      _loading = false;
      _device = null;
    });
  }

  Future<void> _openGitHub(DeviceCode device) async {
    await Clipboard.setData(ClipboardData(text: device.userCode));
    final opened = await launchUrl(
      Uri.parse(device.verificationUri),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      setState(() => _error = 'Open ${device.verificationUri} in a browser.');
    }
  }

  Widget _buildBrowserSignIn(BuildContext context) {
    final g = Gs.of(context);
    final device = _device;
    if (device == null) {
      return Column(
        children: [
          _bigButton(
            'Continue with GitHub',
            filled: true,
            mark: true,
            busy: _loading,
            onTap: _loading ? null : _signInWithBrowser,
          ),
          const SizedBox(height: Gs.s),
          _bigButton(
            'Sign in with Client ID',
            filled: false,
            onTap: _loading ? null : _promptCustomClientId,
          ),
        ],
      );
    }
    return GsCard(
      child: Column(
        children: [
          Text('Enter this code on GitHub', style: g.caption),
          const SizedBox(height: Gs.s),
          GsSelectable(
            child: Text(
              device.userCode,
              style: g.title.copyWith(fontSize: Gs.fsBrand, letterSpacing: 3),
            ),
          ),
          const SizedBox(height: Gs.m),
          SizedBox(
            width: double.infinity,
            child: GsButton('Copy code and open GitHub',
                onTap: () => _openGitHub(device)),
          ),
          const SizedBox(height: Gs.s),
          SizedBox(
            width: double.infinity,
            child: GsButton('Cancel', primary: false, onTap: _cancelBrowser),
          ),
        ],
      ),
    );
  }

  void _showBeginnerGuide() {
    final g = Gs.of(context);
    showGsSheet(
      context,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('How to get a GitHub Token (30s)', style: g.title),
          const SizedBox(height: Gs.m),
          _guideStep('1', 'Open GitHub Settings',
              'Go to github.com/settings/tokens/new in your browser.'),
          const SizedBox(height: Gs.m),
          _guideStep('2', 'Select Permissions',
              'Check: repo, workflow, notifications, read:user, read:org, and gist. '
              'Add admin:org to manage organization members.'),
          const SizedBox(height: Gs.m),
          _guideStep('3', 'Generate & Paste',
              'Tap "Generate token", copy it, and paste it here.'),
          const SizedBox(height: Gs.l),
          SizedBox(
            width: double.infinity,
            child: GsButton('Copy Token Setup Link', onTap: () {
              Clipboard.setData(const ClipboardData(
                  text: 'https://github.com/settings/tokens/new'));
              Navigator.pop(context);
              showGsToast(context, 'Token URL copied to clipboard!');
            }),
          ),
        ],
      ),
    );
  }

  Widget _guideStep(String num, String title, String desc) {
    final g = Gs.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration:
              BoxDecoration(color: g.sunken, shape: BoxShape.circle),
          child: Text(num,
              style: g.caption
                  .copyWith(color: g.accentText, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: g.heading.copyWith(fontSize: Gs.fsBody)),
              const SizedBox(height: 2),
              Text(desc, style: g.caption.copyWith(fontSize: Gs.fsMono)),
            ],
          ),
        ),
      ],
    );
  }

  /// The sign-in screen is always dark, whatever the app theme is.
  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light
          .copyWith(statusBarColor: Colors.transparent),
      child: GsBrightnessScope(
        brightness: Brightness.dark,
        child: Builder(builder: _screen),
      ),
    );
  }

  Widget _screen(BuildContext context) {
    final g = Gs.of(context);
    final browser = AuthService.clientId.isNotEmpty;
    final media = MediaQuery.of(context);
    final mascot = (media.size.height * 0.22).clamp(130.0, 200.0).toDouble();
    final adding = Navigator.canPop(context);
    // With no browser sign-in the token box is the only way in.
    final tokenOpen = !browser || _useToken;
    return GsPage(
      backgroundColor: LoginBackdrop.background,
      body: CustomPaint(
        painter: LoginBackdrop(),
        child: SafeArea(
          // The header stays at the top; only the form below it is centred.
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Gs.l, Gs.m, Gs.l, 0),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: _brandBar(context, g),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: Gs.l, vertical: Gs.s),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: mascot + 12,
                            child: CustomPaint(
                              painter: MascotStage(),
                              child: _entry(
                                  media,
                                  GsOctoMascot(
                                    size: mascot,
                                    glow: true,
                                    coverEyes: tokenOpen &&
                                        !_showToken &&
                                        _tokenController.text.isNotEmpty,
                                  )),
                            ),
                          ),
                          // Shrinks to stay on one line on narrow phones.
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text.rich(
                              TextSpan(
                                  text: adding ? 'Add ' : 'Welcome to ',
                                  children: [
                                    TextSpan(
                                        text: adding ? 'account.' : 'GitSwift.',
                                        style: const TextStyle(
                                            color: LoginBackdrop.orange)),
                                  ]),
                              style: g.title
                                  .copyWith(fontSize: Gs.fsDisplay, letterSpacing: -1),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text('Your GitHub workflow, all in one place.',
                              textAlign: TextAlign.center,
                              style: g.body.copyWith(color: g.muted)),
                          if (adding && _accounts.isNotEmpty) ...[
                            const SizedBox(height: Gs.m),
                            _accountStrip(g),
                          ],
                          const SizedBox(height: Gs.l),
                          _entry(
                              media,
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: _actions(g, browser, adding, tokenOpen),
                              )),
                          const SizedBox(height: Gs.s),
                          Text('Your token is stored encrypted on this device.',
                              textAlign: TextAlign.center, style: g.caption),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Fades and lifts [child] in once, unless motion is reduced.
  Widget _entry(MediaQueryData media, Widget child) =>
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: media.disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        child: child,
        builder: (_, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
              offset: Offset(0, 16 * (1 - t)), child: child),
        ),
      );

  Widget _accountStrip(Gs g) => Column(children: [
        Text('Already added', style: g.caption),
        const SizedBox(height: Gs.s),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Gs.m,
          runSpacing: Gs.s,
          children: [
            for (final a in _accounts)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 24,
                  height: 24,
                  clipBehavior: Clip.antiAlias,
                  decoration:
                      BoxDecoration(color: g.surface, shape: BoxShape.circle),
                  child: a.avatarUrl.isEmpty
                      ? GsIcon(GsGlyph.person, size: 14, color: g.muted)
                      : GsNetImage(a.avatarUrl, fit: BoxFit.cover),
                ),
                const SizedBox(width: 6),
                Flexible(child: Text(a.username, style: g.caption)),
              ]),
          ],
        ),
      ]);

  List<Widget> _actions(Gs g, bool browser, bool adding, bool tokenOpen) => [
        if (browser) _buildBrowserSignIn(context),
        if (browser && _device == null) ..._permissions(g),
        // Without the token box, browser errors still need a place.
        if (!tokenOpen) ...[
          if (_error != null) _errorText(g, _error!),
          _link('Use a token instead', () {
            setState(() {
              _useToken = true;
              _error = null;
            });
          }),
        ] else ...[
          if (browser) _divider(g),
          if (_showServer) ...[
            _field(g,
                label: 'Enterprise server URL',
                hint: 'https://github.company.com',
                icon: GsGlyph.apps,
                controller: _serverController),
            const SizedBox(height: Gs.s),
          ],
          _field(g,
              label: 'Personal Access Token',
              hint: 'ghp_••••••••••••••••',
              icon: GsGlyph.key,
              controller: _tokenController,
              secret: true),
          if (_error != null)
            _errorText(g, _error!)
          else if (_tokenWarning != null)
            _errorText(g, _tokenWarning!),
          const SizedBox(height: Gs.s),
          _bigButton('Sign in with token',
              filled: !browser,
              busy: _loading && _device == null,
              onTap: _loading ? null : _signInWithPat),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              _link('How to get a token', _showBeginnerGuide),
              _link(_showServer ? 'Use github.com' : 'Enterprise server', () {
                setState(() {
                  _showServer = !_showServer;
                  // A hidden address must not be used.
                  if (!_showServer) _serverController.clear();
                });
              }),
            ],
          ),
        ],
        if (!adding) ...[
          const SizedBox(height: Gs.s),
          Pressable(
            onTap: () =>
                Navigator.push(context, gsRoute(const GuestScreen())),
            child: Container(
              constraints: const BoxConstraints(minHeight: 50),
              padding: const EdgeInsets.all(12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: g.surface,
                borderRadius: BorderRadius.circular(Gs.pill),
              ),
              child: Text('Browse without signing in',
                  textAlign: TextAlign.center,
                  style: g.body.copyWith(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ];

  List<Widget> _permissions(Gs g) => [
        _link(_showExtras ? 'Hide extra permissions' : 'Extra permissions',
            () => setState(() => _showExtras = !_showExtras)),
        if (_showExtras)
          Container(
            decoration: BoxDecoration(
                color: g.surface,
                borderRadius: BorderRadius.circular(Gs.radius)),
            child: Column(children: [
              for (final name in AuthService.extraScopes.keys)
                GsToggleRow(
                  title: name,
                  value: _extras.contains(name),
                  onChanged: (on) => setState(
                      () => on ? _extras.add(name) : _extras.remove(name)),
                ),
            ]),
          ),
      ];

  Widget _errorText(Gs g, String text) => Padding(
        padding: const EdgeInsets.only(top: Gs.s),
        child: Semantics(
          liveRegion: true,
          child: Text(text,
              textAlign: TextAlign.center,
              style: g.caption.copyWith(
                  color: const Color(0xFFFF8A80),
                  fontWeight: FontWeight.w600)),
        ),
      );

  Widget _brandBar(BuildContext context, Gs g) {
    return Row(
      children: [
        if (Navigator.canPop(context))
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: GsIconButton(GsGlyph.back,
              label: 'Back',
              color: g.text,
              onTap: () => Navigator.pop(context),
            ),
          ),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.asset('assets/icon.png', width: 40, height: 40),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text('GitSwift',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: g.title.copyWith(fontSize: Gs.fsLarge)),
        ),
      ],
    );
  }

  Widget _divider(Gs g) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Gs.m),
        child: Row(
          children: [
            Expanded(child: Container(height: 1, color: g.line)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gs.m),
              child: Text('OR', style: g.caption),
            ),
            Expanded(child: Container(height: 1, color: g.line)),
          ],
        ),
      );

  Widget _field(
    Gs g, {
    required String label,
    required String hint,
    required GsGlyph icon,
    required TextEditingController controller,
    bool secret = false,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 11, 8, 11),
      decoration: BoxDecoration(
        color: g.surface,
        borderRadius: BorderRadius.circular(Gs.radius),
      ),
      child: Row(
        children: [
          GsIcon(icon, color: g.muted),
          const SizedBox(width: Gs.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: g.caption),
                const SizedBox(height: 4),
                GsTextInput(
                  controller: controller,
                  obscureText: secret && !_showToken,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: secret ? null : TextInputType.url,
                  onSubmitted: (_) {
                    if (!_loading) _signInWithPat();
                  },
                  style: g.body.copyWith(fontSize: Gs.fsHeading),
                  cursorColor: LoginBackdrop.orange,
                  hint: hint,
                  hintStyle: g.caption.copyWith(fontSize: Gs.fsHeading),
                ),
              ],
            ),
          ),
          if (secret)
            GsTextButton('Paste',
              onTap: _paste,
              style: const TextStyle(
                  color: LoginBackdrop.orange, fontWeight: FontWeight.w700),
            ),
          if (secret)
            GsIconButton(GsGlyph.eye,
                label: _showToken ? 'Hide token' : 'Show token',
                color: _showToken ? LoginBackdrop.orange : g.muted,
                onTap: () => setState(() => _showToken = !_showToken)),
        ],
      ),
    );
  }

  Widget _bigButton(String text,
      {required bool filled,
      bool busy = false,
      bool mark = false,
      VoidCallback? onTap}) {
    final color = filled ? Gs.onAccent : LoginBackdrop.orange;
    return Pressable(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.6 : 1,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled ? LoginBackdrop.orange : Gs.of(context).surface,
            borderRadius: BorderRadius.circular(Gs.pill),
          ),
          child: busy
              ? GsSpinner(size: 22, color: color)
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Shows nothing until the official file is added.
                    if (mark)
                      Image.asset(
                        'assets/brand/github-mark.png',
                        height: 22,
                        excludeFromSemantics: true,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        frameBuilder: (_, child, frame, __) => frame == null
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.only(right: 10),
                                child: child,
                              ),
                      ),
                    Text(text,
                        style: TextStyle(
                            fontSize: Gs.fsHeading,
                            fontWeight: FontWeight.w800,
                            color: color)),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _link(String text, VoidCallback onTap) => Pressable(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 13),
          child: Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: Gs.fsSub,
                  fontWeight: FontWeight.w700,
                  color: LoginBackdrop.orange)),
        ),
      );
}
