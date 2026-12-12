import 'package:flutter/material.dart';
import '../install/presentation/library_screen.dart';
import '../services/auth_service.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
import '../ui/components.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import 'gists_screen.dart';
import 'my_work_screen.dart';
import '../ui/shell.dart';

class ProfileScreen extends StatelessWidget {
  final GitHubService github;
  final VoidCallback onSignOut;
  final VoidCallback onAddAccount;
  final ValueChanged<AuthAccount> onSwitchAccount;

  const ProfileScreen({
    super.key,
    required this.github,
    required this.onSignOut,
    required this.onAddAccount,
    required this.onSwitchAccount,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Scaffold(
      backgroundColor: g.bg,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<Map<String, dynamic>>(
          future: github.getAuthenticatedUser(),
          builder: (context, snapshot) {
            final user = snapshot.data ?? {};
            final login = (user['login'] ?? 'Developer').toString();
            final bio = (user['bio'] ??
                    (snapshot.hasError ? friendlyError(snapshot.error) : ''))
                .toString();
            final followers = user['followers'] ?? 0;
            final following = user['following'] ?? 0;
            final repos = user['public_repos'] ?? 0;

            return ListView(
              padding: const EdgeInsets.fromLTRB(Gs.l, Gs.l, Gs.l, 120),
              children: [
                GsCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: Gs.accent,
                            child: Text(
                              login.isNotEmpty ? login[0].toUpperCase() : 'D',
                              style: const TextStyle(
                                color: Gs.onAccent,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: Gs.m),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(login, style: g.title),
                                Text(bio,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: g.caption),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Gs.l),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _stat(g, 'Repos', '$repos'),
                          _stat(g, 'Followers', '$followers'),
                          _stat(g, 'Following', '$following'),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Gs.m),
                GsRow(
                  card: true,
                  icon: Icons.apps_rounded,
                  iconColor: Gs.accent,
                  title: 'Apps',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const LibraryScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: Gs.s),
                GsRow(
                  card: true,
                  icon: Icons.work_outline_rounded,
                  iconColor: Gs.accent,
                  title: 'My Work',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => MyWorkScreen(github: github),
                      ),
                    );
                  },
                ),
                const SizedBox(height: Gs.s),
                GsRow(
                  card: true,
                  icon: Icons.code_rounded,
                  iconColor: Gs.accent,
                  title: 'My Gists',
                  onTap: () {
                    Navigator.push(
                      context,
                      gsRoute(GistsScreen(github: github)),
                    );
                  },
                ),
                const SizedBox(height: Gs.s),
                ValueListenableBuilder<ThemeMode>(
                  valueListenable: AppTheme.themeMode,
                  builder: (_, mode, __) {
                    final isDark = mode == ThemeMode.dark;
                    return Pressable(
                      label: 'Dark mode',
                      onTap: () => AppTheme.setDark(!isDark),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 52),
                        padding: const EdgeInsets.symmetric(
                            horizontal: Gs.m, vertical: 6),
                        decoration: BoxDecoration(
                          color: g.surface,
                          borderRadius: BorderRadius.circular(Gs.radius),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.dark_mode_rounded,
                                color: g.muted, size: 22),
                            const SizedBox(width: Gs.m),
                            Expanded(
                              child: Text('Obsidian Dark Mode',
                                  style: g.body
                                      .copyWith(fontWeight: FontWeight.w600)),
                            ),
                            Switch(
                              activeColor: Gs.accent,
                              value: isDark,
                              onChanged: (val) {
                                AppTheme.setDark(val);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: Gs.s),
                FutureBuilder<List<AuthAccount>>(
                  future: AuthService().getAccounts(),
                  builder: (context, accounts) => Column(
                    children: [
                      for (final a in accounts.data ?? <AuthAccount>[])
                        if (a.username != user['login']) ...[
                          GsRow(
                            card: true,
                            icon: Icons.switch_account_rounded,
                            title: 'Switch to ${a.username}',
                            onTap: () => onSwitchAccount(a),
                          ),
                          const SizedBox(height: Gs.s),
                        ],
                      GsRow(
                        card: true,
                        icon: Icons.person_add_rounded,
                        title: 'Add account',
                        onTap: onAddAccount,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Gs.s),
                GsRow(
                  card: true,
                  icon: Icons.logout_rounded,
                  iconColor: Gs.danger,
                  title: 'Sign Out',
                  onTap: onSignOut,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _stat(Gs g, String label, String value) {
    return Column(
      children: [
        Text(value, style: g.title.copyWith(fontSize: 18)),
        Text(label, style: g.caption),
      ],
    );
  }
}
