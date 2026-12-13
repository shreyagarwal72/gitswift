import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/auth_service.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../theme/app_theme.dart';
import '../ui/login_backdrop.dart';
import '../ui/octo_mascot.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import '../ui/icons.dart';
import 'guest_screen.dart';

class LoginScreen extends StatefulWidget {
  final void Function(String token, Map<String, dynamic> user) onAuthenticated;

  const LoginScreen({super.key, required this.onAuthenticated});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _tokenController = TextEditingController();
  final _auth = AuthService();
  final _serverController = TextEditingController();
  bool _loading = false;
  String? _error;
  bool _showServer = false;
  bool _showToken = false;
  DeviceCode? _device;
  int _attempt = 0;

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
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  Future<void> _signInWithBrowser() async {
    final attempt = ++_attempt;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final device = await _auth.requestDeviceCode();
      if (!mounted || attempt != _attempt) return;
      setState(() => _device = device);
      final token = await _auth.waitForToken(
        device,
        isCancelled: () => !mounted || attempt != _attempt,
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
      return _bigButton(
        'Continue with GitHub',
        filled: true,
        mark: true,
        busy: _loading,
        onTap: _loading ? null : _signInWithBrowser,
      );
    }
    return GsCard(
      child: Column(
        children: [
          Text('Enter this code on GitHub', style: g.caption),
          const SizedBox(height: Gs.s),
          SelectableText(
            device.userCode,
            style: g.title.copyWith(fontSize: 30, letterSpacing: 3),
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
              Text(title, style: g.heading.copyWith(fontSize: 14)),
              const SizedBox(height: 2),
              Text(desc, style: g.caption.copyWith(fontSize: 12.5)),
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
      child: Theme(
        data: AppTheme.darkTheme,
        child: Builder(builder: _screen),
      ),
    );
  }

  Widget _screen(BuildContext context) {
    final g = Gs.of(context);
    final browser = AuthService.clientId.isNotEmpty;
    final media = MediaQuery.of(context);
    final mascot = (media.size.height * 0.22).clamp(130.0, 200.0).toDouble();
    return Scaffold(
      backgroundColor: LoginBackdrop.background,
      body: CustomPaint(
        painter: LoginBackdrop(),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                  horizontal: Gs.l, vertical: Gs.m),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _brandBar(context, g),
                    const SizedBox(height: Gs.s),
                    SizedBox(
                      height: mascot + 12,
                      child: CustomPaint(
                        painter: MascotStage(),
                        child: GsOctoMascot(size: mascot, glow: true),
                      ),
                    ),
                    Text.rich(
                      const TextSpan(text: 'Welcome ', children: [
                        TextSpan(
                            text: 'back.',
                            style: TextStyle(color: LoginBackdrop.orange)),
                      ]),
                      textAlign: TextAlign.center,
                      style: g.title.copyWith(fontSize: 34, letterSpacing: -1),
                    ),
                    const SizedBox(height: 4),
                    Text('Your GitHub workflow, all in one place.',
                        textAlign: TextAlign.center,
                        style: g.body.copyWith(color: g.muted)),
                    const SizedBox(height: Gs.l),
                    if (browser) ...[
                      _buildBrowserSignIn(context),
                      _divider(g),
                    ],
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
                    if (_error != null) ...[
                      const SizedBox(height: Gs.s),
                      Text(_error!,
                          textAlign: TextAlign.center,
                          style: g.caption.copyWith(
                              color: const Color(0xFFFF8A80),
                              fontWeight: FontWeight.w600)),
                    ],
                    const SizedBox(height: Gs.s),
                    _bigButton('Sign in with token',
                        filled: !browser,
                        busy: _loading && _device == null,
                        onTap: _loading ? null : _signInWithPat),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        _link('How to get a token', _showBeginnerGuide),
                        _link(
                            _showServer ? 'Use github.com' : 'Enterprise server',
                            () {
                          setState(() {
                            _showServer = !_showServer;
                            // A hidden address must not be used.
                            if (!_showServer) _serverController.clear();
                          });
                        }),
                      ],
                    ),
                    if (!Navigator.canPop(context))
                      _link(
                          'Browse without signing in',
                          () => Navigator.push(
                              context, gsRoute(const GuestScreen())),
                          color: g.text),
                    const SizedBox(height: Gs.s),
                    Text('Your token is stored encrypted on this device.',
                        textAlign: TextAlign.center, style: g.caption),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _brandBar(BuildContext context, Gs g) {
    const green = Color(0xFF2FD07A);
    return Row(
      children: [
        if (Navigator.canPop(context))
          BackButton(color: g.text, onPressed: () => Navigator.pop(context)),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.asset('assets/icon.png', width: 40, height: 40),
        ),
        const SizedBox(width: 10),
        Text('GitSwift', style: g.title.copyWith(fontSize: 20)),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: g.surface,
            borderRadius: BorderRadius.circular(Gs.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GsIcon(GsGlyph.checkCircle, size: 16, color: green),
              const SizedBox(width: 6),
              Text('Secure', style: g.caption.copyWith(color: green)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _divider(Gs g) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Gs.m),
        child: Row(
          children: [
            Expanded(child: Divider(color: g.line)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gs.m),
              child: Text('OR', style: g.caption),
            ),
            Expanded(child: Divider(color: g.line)),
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
        border: Border.all(color: g.line),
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
                TextField(
                  controller: controller,
                  obscureText: secret && !_showToken,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: secret ? null : TextInputType.url,
                  onSubmitted: (_) {
                    if (!_loading) _signInWithPat();
                  },
                  style: g.body.copyWith(fontSize: 16),
                  cursorColor: LoginBackdrop.orange,
                  decoration: InputDecoration.collapsed(
                      hintText: hint,
                      hintStyle: g.caption.copyWith(fontSize: 16)),
                ),
              ],
            ),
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
            color: filled ? LoginBackdrop.orange : null,
            border: Border.all(color: LoginBackdrop.orange, width: 1.5),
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
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: color)),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _link(String text, VoidCallback onTap,
          {Color color = LoginBackdrop.orange}) =>
      Pressable(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 13),
          child: Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700, color: color)),
        ),
      );
}
