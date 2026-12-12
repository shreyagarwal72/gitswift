import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/auth_service.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  final void Function(String token, Map<String, dynamic> user) onAuthenticated;

  const LoginScreen({super.key, required this.onAuthenticated});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _tokenController = TextEditingController();
  final _auth = AuthService();
  bool _loading = false;
  String? _error;
  DeviceCode? _device;
  int _attempt = 0;

  @override
  void dispose() {
    _attempt++; // stops polling
    _tokenController.dispose();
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

    await _finish(token);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _finish(String token) async {
    try {
      final user =
          await GitHubService(token: token).getAuthenticatedUser(refresh: true);
      final username = (user['login'] ?? '').toString();
      await _auth.saveSession(token: token, username: username);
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
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Token URL copied to clipboard!')),
              );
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
                  .copyWith(color: Gs.accent, fontWeight: FontWeight.w800)),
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
    return Scaffold(
      backgroundColor: g.bg,
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            Gs.l, MediaQuery.of(context).padding.top + 48, Gs.l, Gs.l),
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
                color: Gs.accent, shape: BoxShape.circle),
            child: const Icon(Icons.code_rounded, color: Gs.onAccent, size: 28),
          ),
          const SizedBox(height: Gs.l),
          Text('Welcome to GitSwift',
              style: g.title.copyWith(fontSize: 28)),
          const SizedBox(height: 6),
          Text('Fast, focused GitHub client for Android.', style: g.caption),
          const SizedBox(height: 36),
          if (AuthService.clientId.isNotEmpty) ...[
            _buildBrowserSignIn(),
            const SizedBox(height: Gs.l + 4),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Sign in with Token', style: g.heading),
              Pressable(
                onTap: _showBeginnerGuide,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text('How to get one?',
                      style: g.caption.copyWith(
                          color: Gs.accent, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Paste your GitHub Personal Access Token. Stored encrypted on device.',
            style: g.caption.copyWith(fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: Gs.m),
          GsInput(
            controller: _tokenController,
            hint: 'github_pat_... or ghp_...',
            obscure: true,
          ),
          if (_error != null) ...[
            const SizedBox(height: Gs.s + 2),
            Text(_error!,
                style: g.caption.copyWith(
                    color: Gs.danger,
                    fontSize: 13,
                    fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: Gs.l),
          GsButton(
            'Continue',
            loading: _loading,
            onTap: _loading ? null : _signInWithPat,
          ),
        ],
      ),
    );
  }
}
