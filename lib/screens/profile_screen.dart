import 'account_tools_screen.dart';
import 'project_screen.dart';
import 'package:flutter/material.dart';
import '../install/presentation/install_settings_screen.dart';
import '../install/presentation/library_screen.dart';
import '../services/auth_service.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
import '../ui/components.dart';
import '../widgets/profile_activity.dart';
import '../widgets/settings_extras.dart';
import '../widgets/update_row.dart';
import '../ui/header.dart';
import '../ui/controls.dart';
import '../ui/tokens.dart';
import '../widgets/account_sheet.dart';
import '../widgets/common.dart';
import 'gists_screen.dart';
import 'my_work_screen.dart';
import 'support_screen.dart';
import 'token_screen.dart';
import 'user_screen.dart';
import '../ui/shell.dart';
import '../ui/icons.dart';

class ProfileScreen extends StatelessWidget {
  final GitHubService github;
  final VoidCallback onSignOut;
  final VoidCallback onAddAccount;
  final ValueChanged<AuthAccount> onSwitchAccount;
  final Future<void> Function(AuthAccount) onRemoveAccount;

  const ProfileScreen({
    super.key,
    required this.github,
    required this.onSignOut,
    required this.onAddAccount,
    required this.onSwitchAccount,
    required this.onRemoveAccount,
  });

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return Scaffold(
      backgroundColor: g.bg,
      body: Column(
        children: [
          const GsHeader(title: 'Profile', titleSize: 32),
          Expanded(
            child: FutureBuilder<Map<String, dynamic>>(
          future: github.getAuthenticatedUser(),
          builder: (context, snapshot) {
            final user = snapshot.data ?? {};
            final login = (user['login'] ?? 'Developer').toString();
            final avatarUrl = (user['avatar_url'] ?? '').toString();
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
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: avatarUrl.isNotEmpty
                                ? Image.network(
                                    avatarUrl,
                                    width: 56,
                                    height: 56,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      width: 56,
                                      height: 56,
                                      alignment: Alignment.center,
                                      color: Gs.accent,
                                      child: Text(
                                        login.isNotEmpty
                                            ? login[0].toUpperCase()
                                            : 'D',
                                        style: const TextStyle(
                                          color: Gs.onAccent,
                                          fontSize: Gs.fsTitle,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  )
                                : Container(
                                    width: 56,
                                    height: 56,
                                    alignment: Alignment.center,
                                    color: Gs.accent,
                                    child: Text(
                                      login.isNotEmpty
                                          ? login[0].toUpperCase()
                                          : 'D',
                                      style: const TextStyle(
                                        color: Gs.onAccent,
                                        fontSize: Gs.fsTitle,
                                        fontWeight: FontWeight.bold,
                                      ),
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
                          _stat(g, 'Repos', '$repos',
                              onTap: () => Navigator.of(context).push(gsRoute(
                                  UserScreen(github: github, username: login)))),
                          _stat(g, 'Followers', '$followers',
                              onTap: () => Navigator.of(context).push(gsRoute(
                                  UserScreen(github: github, username: login)))),
                          _stat(g, 'Following', '$following',
                              onTap: () => Navigator.of(context).push(gsRoute(
                                  UserScreen(github: github, username: login)))),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Gs.m),
                ProfileActivity(github: github),
                GsGroup(
                  label: 'Your work',
                  children: [
                    GsRow(
                      glyph: GsGlyph.work,
                      iconColor: Gs.accent,
                      title: 'Projects',
                      onTap: () => Navigator.push(
                        context,
                        gsRoute(ProjectsScreen(github: github)),
                      ),
                    ),
                    GsRow(
                      glyph: GsGlyph.code,
                      iconColor: Gs.accent,
                      title: 'GitHub tools',
                      onTap: () => Navigator.push(
                        context,
                        gsRoute(AccountToolsScreen(github: github)),
                      ),
                    ),
                GsRow(
                  glyph: GsGlyph.key,
                  iconColor: Gs.accent,
                  title: 'Installer',
                  subtitle: 'Normal or Shizuku, installed by',
                  onTap: () => Navigator.push(
                    context,
                    gsRoute(const InstallSettingsScreen()),
                  ),
                ),
                GsRow(
                  glyph: GsGlyph.apps,
                  iconColor: Gs.accent,
                  title: 'Apps',
                  onTap: () {
                    Navigator.push(
                      context,
                      gsRoute(LibraryScreen(github: github)),
                    );
                  },
                ),
                GsRow(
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
                GsRow(
                  glyph: GsGlyph.file,
                  title: 'API and token',
                  onTap: () => Navigator.push(
                    context,
                    gsRoute(TokenScreen(github: github)),
                  ),
                ),
                GsRow(
                  glyph: GsGlyph.file,
                  title: 'Backup and logs',
                  onTap: () => Navigator.push(
                    context,
                    gsRoute(const SupportScreen()),
                  ),
                ),
                GsRow(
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
                  ],
                ),
                const SizedBox(height: Gs.l),
                GsGroup(
                    label: 'Settings',
                    children: [
                      ValueListenableBuilder<ThemeMode>(
                        valueListenable: AppTheme.themeMode,
                        builder: (_, mode, __) => Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: Gs.m, vertical: Gs.s),
                          child: GsSegmented(
                            options: const ['Light', 'Dark', 'System'],
                            selectedIndex: const [
                              ThemeMode.light,
                              ThemeMode.dark,
                              ThemeMode.system,
                            ].indexOf(mode),
                            onChanged: (i) => AppTheme.setThemeMode(const [
                              ThemeMode.light,
                              ThemeMode.dark,
                              ThemeMode.system,
                            ][i]),
                          ),
                        ),
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: AppTheme.amoled,
                        builder: (_, on, __) => GsToggleRow(
                          glyph: GsGlyph.moon,
                          title: 'AMOLED black (dark mode)',
                          value: on,
                          onChanged: AppTheme.setAmoled,
                        ),
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: AppTheme.systemFont,
                        builder: (_, on, __) => GsToggleRow(
                          glyph: GsGlyph.code,
                          title: 'Use system font',
                          value: on,
                          onChanged: AppTheme.setSystemFont,
                        ),
                      ),
                      const AlertsToggle(),
                      const BuildAlertsToggle(),
                      const AppLockToggle(),
                      const AppPinRow(),
                      const ReduceMotionToggle(),
                      const PullStyleToggle(),
                      const HapticsToggle(),
                      const SyncStatusRow(),
                      const OfflineCacheRow(),
                      UpdateRow(github: github),
                      const AccentPicker(),
                      GsRow(
                        glyph: GsGlyph.switchAccount,
                        title: 'Accounts',
                        subtitle: 'Switch, add or remove',
                        onTap: () => showAccountSheet(context,
                            onSwitch: onSwitchAccount,
                            onAdd: onAddAccount,
                            onRemove: onRemoveAccount),
                      ),
                      GsRow(
                        glyph: GsGlyph.logout,
                        iconColor: Gs.danger,
                        title: 'Sign Out',
                        onTap: onSignOut,
                      ),
                    ],
                ),
              ],
            );
          },
        ),
      ),
        ],
      ),
    );
  }

  Widget _stat(Gs g, String label, String value, {VoidCallback? onTap}) {
    final col = Column(
      children: [
        Text(value, style: g.title.copyWith(fontSize: Gs.fsStat)),
        Text(label, style: g.caption),
      ],
    );
    if (onTap == null) return col;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: col,
      ),
    );
  }
}
