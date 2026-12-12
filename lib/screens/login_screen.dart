import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/auth_service.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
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
          token: token, username: username, apiBase: apiBase);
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

  Widget _buildBrowserSignIn() {
    final g = Gs.of(context);
    final device = _device;
    if (device == null) {
      return GsButton(
        'Sign in with GitHub',
        loading: _loading,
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
              'Check: repo, workflow, notifications, read:user, read:org, and gist.'),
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

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: g.bg,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            _hero(context),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gs.l + 4, 40, Gs.l + 4, Gs.l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (AuthService.clientId.isNotEmpty) ...[
                    _buildBrowserSignIn(),
                    const SizedBox(height: Gs.l + 4),
                  ],
                  GsInput(
                      controller: _serverController,
                      hint: 'Enterprise server (blank for github.com)'),
                  const SizedBox(height: Gs.m),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Sign in with Token',
                          style: g.heading.copyWith(fontSize: 20)),
                      Pressable(
                        onTap: _showBeginnerGuide,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'How to get one?',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: g.accentText,
                                  decoration: TextDecoration.underline,
                                  decorationColor: g.accentText,
                                ),
                              ),
                              const SizedBox(width: 4),
                              GsIcon(GsGlyph.northEast,
                                  size: 16, color: g.accentText),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Gs.s),
                  _tokenField(g),
                  if (_error != null) ...[
                    const SizedBox(height: Gs.s + 2),
                    Text(_error!,
                        style: g.caption.copyWith(
                            color: Gs.danger,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                  ],
                  const SizedBox(height: 56),
                  _continueButton(g),
                  if (!Navigator.canPop(context)) ...[
                    const SizedBox(height: Gs.m),
                    GsButton('Browse without signing in',
                        primary: false,
                        onTap: () => Navigator.push(
                            context, gsRoute(const GuestScreen()))),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Obsidian hero with the mascot and a curved lower edge.
  Widget _hero(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return ClipPath(
      clipper: _CurvedBottomClipper(),
      child: Container(
        color: Gs.obsidian,
        padding: EdgeInsets.fromLTRB(Gs.l, top + 56, Gs.l, 96),
        child: Column(
          children: [
            const GsOctoMascot(size: 210),
            const SizedBox(height: Gs.m),
            const Text(
              'Welcome to GitSwift',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: Gs.s),
            const Text(
              'Fast, focused GitHub client for Android.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Color(0xFF9CA3AF)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tokenField(Gs g) {
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(Gs.m + 4),
          borderSide: BorderSide(color: c, width: w),
        );
    return TextField(
      controller: _tokenController,
      obscureText: true,
      autocorrect: false,
      enableSuggestions: false,
      style: g.body.copyWith(fontSize: 17),
      cursorColor: Gs.accent,
      decoration: InputDecoration(
        filled: true,
        fillColor: g.sunken,
        labelText: 'Personal Access Token',
        labelStyle: g.caption.copyWith(fontSize: 14),
        floatingLabelStyle: g.caption.copyWith(fontSize: 15),
        floatingLabelBehavior: FloatingLabelBehavior.always,
        hintText: 'ghp_xxxxxxxxxxxxxxxxxxxx',
        hintStyle: g.caption.copyWith(fontSize: 17),
        prefixIcon: GsIcon(GsGlyph.key, color: g.muted),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        enabledBorder: border(g.sunken, 1.5),
        focusedBorder: border(Gs.accent, 2),
      ),
    );
  }

  Widget _continueButton(Gs g) {
    return Pressable(
      onTap: _loading ? null : _signInWithPat,
      child: Opacity(
        opacity: _loading ? 0.6 : 1,
        child: Container(
          height: 60,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: g.text,
            borderRadius: BorderRadius.circular(Gs.pill),
          ),
          child: _loading
              ? GsSpinner(size: 22, color: g.bg)
              : Text('Continue',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: g.bg)),
        ),
      ),
    );
  }
}

class _CurvedBottomClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const dip = 44.0;
    return Path()
      ..lineTo(0, size.height - dip)
      ..quadraticBezierTo(
          size.width / 2, size.height + dip, size.width, size.height - dip)
      ..lineTo(size.width, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
