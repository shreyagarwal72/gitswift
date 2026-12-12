import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/auth_service.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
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
    final device = _device;
    if (device == null) {
      return SizedBox(
        width: double.infinity,
        height: 52,
        child: FilledButton.icon(
          onPressed: _loading ? null : _signInWithBrowser,
          icon: const Icon(Icons.open_in_browser_rounded),
          label: const Text('Sign in with GitHub'),
        ),
      );
    }
    return Column(
      children: [
        const Text('Enter this code on GitHub'),
        const SizedBox(height: 8),
        SelectableText(
          device.userCode,
          style: const TextStyle(
              fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 3),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () => _openGitHub(device),
          child: const Text('Copy code and open GitHub'),
        ),
        TextButton(onPressed: _cancelBrowser, child: const Text('Cancel')),
        const LinearProgressIndicator(),
      ],
    );
  }

  void _showBeginnerGuide() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'How to get a GitHub Token (30s)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            _guideStep('1', 'Open GitHub Settings',
                'Go to github.com/settings/tokens/new in your browser.'),
            const SizedBox(height: 10),
            _guideStep('2', 'Select Permissions',
                'Check: repo, workflow, notifications, read:user, read:org, and gist.'),
            const SizedBox(height: 10),
            _guideStep('3', 'Generate & Paste',
                'Tap "Generate token", copy it, and paste it here.'),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: () {
                  Clipboard.setData(
                    const ClipboardData(
                        text: 'https://github.com/settings/tokens/new'),
                  );
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Token URL copied to clipboard!')),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.orange,
                  foregroundColor: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(23),
                  ),
                ),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copy Token Setup Link',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _guideStep(String num, String title, String desc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: AppColors.orangeSoft,
          child: Text(
            num,
            style: const TextStyle(
              color: AppColors.orange,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 14)),
              Text(desc,
                  style: TextStyle(
                      color: AppColors.subtext(context), fontSize: 12.5)),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              24,
              MediaQuery.of(context).padding.top + 40,
              24,
              36,
            ),
            decoration: const BoxDecoration(
              color: AppColors.obsidian,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(32),
                bottomRight: Radius.circular(32),
              ),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.orange,
                  child: Icon(Icons.code_rounded,
                      color: AppColors.white, size: 28),
                ),
                SizedBox(height: 18),
                Text(
                  'Welcome to GitSwift',
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Fast, focused GitHub client for Android.',
                  style: TextStyle(
                    color: Color(0xFF9CA3AF),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                if (AuthService.clientId.isNotEmpty) ...[
                  _buildBrowserSignIn(),
                  const SizedBox(height: 24),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Sign in with Token',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text(context),
                      ),
                    ),
                    TextButton(
                      onPressed: _showBeginnerGuide,
                      child: const Text(
                        'How to get one?',
                        style: TextStyle(
                          color: AppColors.orange,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Paste your GitHub Personal Access Token. Stored encrypted on device.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.subtext(context),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _tokenController,
                  obscureText: true,
                  decoration: InputDecoration(
                    hintText: 'github_pat_... or ghp_...',
                    filled: true,
                    fillColor: AppColors.surface(context),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: AppColors.borderCol(context)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: AppColors.borderCol(context)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                          color: AppColors.orange, width: 1.5),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _signInWithPat,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.obsidian,
                      foregroundColor: AppColors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(26),
                      ),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : const Text(
                            'Continue',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
