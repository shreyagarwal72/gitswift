import 'package:flutter/material.dart';
import '../install/presentation/library_screen.dart';
import '../services/auth_service.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';
import 'gists_screen.dart';
import 'my_work_screen.dart';
import '../ui/shell.dart';
import '../ui/icons.dart';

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
                  glyph: GsGlyph.apps,
                  iconColor: Gs.accent,
                  title: 'Apps',
                  onTap: () {
                    Navigator.push(
                      context,
                      gsRoute(const LibraryScreen()),
                    );
                  },
                ),
                const SizedBox(height: Gs.s),
                GsRow(
                  card: true,
                  glyph: GsGlyph.work,
                  iconColor: Gs.accent,
                  title: 'My Work',
                  onTap: () {
                    Navigator.push(
                      context,
                      gsRoute(MyWorkScreen(github: github)),
                    );
                  },
                ),
                const SizedBox(height: Gs.s),
                GsRow(
                  card: true,
                  glyph: GsGlyph.code,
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
                    return GsGroupCard(
                      children: [
                        GsToggleRow(
                          glyph: GsGlyph.moon,
                          title: 'Obsidian Dark Mode',
                          value: mode == ThemeMode.dark,
                          onChanged: AppTheme.setDark,
                        ),
                      ],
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
                            glyph: GsGlyph.switchAccount,
                            title: 'Switch to ${a.username}',
                            onTap: () => onSwitchAccount(a),
                          ),
                          const SizedBox(height: Gs.s),
                        ],
                      GsRow(
                        card: true,
                        glyph: GsGlyph.userAdd,
                        title: 'Add account',
                        onTap: onAddAccount,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Gs.s),
                GsRow(
                  card: true,
                  glyph: GsGlyph.logout,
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
