import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/explore_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/profile_screen.dart';
import 'services/auth_service.dart';
import 'services/github_service.dart';
import 'theme/app_theme.dart';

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
  String? _token;
  bool _checkingAuth = true;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final token = await _auth.getToken();
    if (mounted) {
      setState(() {
        _token = token;
        _checkingAuth = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppTheme.themeMode,
      builder: (_, mode, __) {
        return MaterialApp(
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
                  onAuthenticated: (token, _) {
                    setState(() => _token = token);
                  },
                )
              : MainShell(
                  github: GitHubService(token: _token),
                  onSignOut: () async {
                    await _auth.signOut();
                    setState(() => _token = null);
                  },
                ),
        );
      },
    );
  }
}

class MainShell extends StatefulWidget {
  final GitHubService github;
  final VoidCallback onSignOut;

  const MainShell({
    super.key,
    required this.github,
    required this.onSignOut,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(github: widget.github),
      ExploreScreen(github: widget.github),
      NotificationsScreen(github: widget.github),
      ProfileScreen(github: widget.github, onSignOut: widget.onSignOut),
    ];

    return Scaffold(
      body: Stack(
        children: [
          screens[_currentIndex],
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
    return ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          height: 66,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: AppColors.bg(context).withOpacity(0.88),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: AppColors.borderCol(context)),
            boxShadow: [
              BoxShadow(
                color: AppColors.obsidian.withOpacity(0.08),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _navItem(Icons.home_rounded, 0),
          _navItem(Icons.explore_rounded, 1),
          GestureDetector(
            onTap: () {
              showModalBottomSheet(
                context: context,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                builder: (ctx) => Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Quick Create',
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      ListTile(
                        leading: const Icon(Icons.book_rounded,
                            color: AppColors.orange),
                        title: const Text('New Repository'),
                        onTap: () => Navigator.pop(ctx),
                      ),
                      ListTile(
                        leading: const Icon(Icons.adjust_rounded,
                            color: AppColors.issuePurple),
                        title: const Text('New Issue'),
                        onTap: () => Navigator.pop(ctx),
                      ),
                      ListTile(
                        leading: const Icon(Icons.code_rounded,
                            color: AppColors.mergedGreen),
                        title: const Text('New Gist'),
                        onTap: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
              );
            },
            child: Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(
                color: AppColors.obsidian,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.add_rounded,
                  color: AppColors.white, size: 26),
            ),
          ),
          _navItem(Icons.notifications_none_rounded, 2),
          _navItem(Icons.person_outline_rounded, 3),
        ],
      ),
    ),
    ),
    );
  }

  Widget _navItem(IconData icon, int index) {
    final isActive = _currentIndex == index;
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        setState(() => _currentIndex = index);
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: isActive ? AppColors.obsidian : AppColors.textSecondary,
            size: 24,
          ),
          const SizedBox(height: 4),
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: isActive ? AppColors.orange : Colors.transparent,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }
}
