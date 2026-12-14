import 'account_tools_screen.dart';
import 'api_list_screen.dart';
import 'project_screen.dart';
import 'package:flutter/widgets.dart';
import '../ui/surface.dart';
import '../install/presentation/install_settings_screen.dart';
import '../install/presentation/library_screen.dart';
import '../services/ai_summary_service.dart';
import '../services/auth_service.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
import '../ui/components.dart';
import '../widgets/profile_activity.dart';
import '../widgets/settings_extras.dart';
import '../widgets/update_row.dart';
import '../ui/header.dart';
import '../ui/controls.dart';
import '../ui/floating_text.dart';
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

class ProfileScreen extends StatefulWidget {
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
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<Map<String, dynamic>> _future =
      widget.github.getAuthenticatedUser();

  GitHubService get github => widget.github;
  VoidCallback get onSignOut => widget.onSignOut;
  VoidCallback get onAddAccount => widget.onAddAccount;
  ValueChanged<AuthAccount> get onSwitchAccount => widget.onSwitchAccount;
  Future<void> Function(AuthAccount) get onRemoveAccount =>
      widget.onRemoveAccount;

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsPage(
      backgroundColor: g.bg,
      body: Column(
        children: [
          const GsHeader(title: 'Profile', titleSize: 32),
          Expanded(
            child: FutureBuilder<Map<String, dynamic>>(
          future: _future,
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
                                FloatingText(login, style: g.title),
                                Text(bio,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: g.caption),
                              ],
                            ),
                          ),
                          GsIconButton(
                            GsGlyph.edit,
                            label: 'Edit profile',
                            onTap: () => _editProfile(context, user),
                          ),
                        ],
                      ),
                      const SizedBox(height: Gs.l),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _stat(g, 'Repos', '$repos',
                              onTap: () => Navigator.of(context).push(gsRoute(
                                  UserScreen(github: github, login: login)))),
                          _stat(
                            g,
                            'Followers',
                            '$followers',
                            onTap: () => Navigator.of(context).push(
                              gsRoute(
                                ApiListScreen(
                                  title: 'Followers',
                                  loadPage: (p) => github.getUserList(
                                      '/users/$login/followers',
                                      page: p),
                                  row: (ctx, item) {
                                    final u = (item['login'] ?? '').toString();
                                    return (
                                      title: u,
                                      subtitle: null,
                                      glyph: GsGlyph.person,
                                      onTap: () => Navigator.of(ctx).push(
                                          gsRoute(UserScreen(
                                              github: github, login: u))),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                          _stat(
                            g,
                            'Following',
                            '$following',
                            onTap: () => Navigator.of(context).push(
                              gsRoute(
                                ApiListScreen(
                                  title: 'Following',
                                  loadPage: (p) => github.getUserList(
                                      '/users/$login/following',
                                      page: p),
                                  row: (ctx, item) {
                                    final u = (item['login'] ?? '').toString();
                                    return (
                                      title: u,
                                      subtitle: null,
                                      glyph: GsGlyph.person,
                                      onTap: () => Navigator.of(ctx).push(
                                          gsRoute(UserScreen(
                                              github: github, login: u))),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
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
                  glyph: GsGlyph.sparkle,
                  title: 'AI Summary Key (BYOK)',
                  onTap: () => _editAiKey(context),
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
                      ValueListenableBuilder<GsThemeMode>(
                        valueListenable: AppTheme.themeMode,
                        builder: (_, mode, __) => Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: Gs.m, vertical: Gs.s),
                          child: GsSegmented(
                            options: const ['Light', 'Dark', 'System'],
                            selectedIndex: const [
                              GsThemeMode.light,
                              GsThemeMode.dark,
                              GsThemeMode.system,
                            ].indexOf(mode),
                            onChanged: (i) => AppTheme.setThemeMode(const [
                              GsThemeMode.light,
                              GsThemeMode.dark,
                              GsThemeMode.system,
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

  Future<void> _editAiKey(BuildContext context) async {
    final existing = await AiSummaryService.instance.getApiKey() ?? '';
    if (!context.mounted) return;
    final ctrl = TextEditingController(text: existing);
    await showGsSheet<void>(
      context,
      Padding(
        padding: EdgeInsets.fromLTRB(
            Gs.l, Gs.l, Gs.l, MediaQuery.of(context).viewInsets.bottom + Gs.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('AI Summary Key (BYOK)', style: Gs.of(context).heading),
            const SizedBox(height: Gs.s),
            Text('Paste a Gemini API key to summarize PRs, Issues, and Releases.',
                style: Gs.of(context).caption),
            const SizedBox(height: Gs.m),
            GsInput(controller: ctrl, hint: 'AIza...'),
            const SizedBox(height: Gs.l),
            GsButton(
              'Save',
              onTap: () async {
                await AiSummaryService.instance.setApiKey(ctrl.text);
                if (context.mounted) {
                  Navigator.pop(context);
                  showGsToast(context, 'AI key saved');
                }
              },
            ),
          ],
        ),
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

  Future<void> _editAiKey(BuildContext context) async {
    final existing = await AiSummaryService.instance.getApiKey() ?? '';
    if (!context.mounted) return;
    final ctrl = TextEditingController(text: existing);
    await showGsSheet<void>(
      context,
      Padding(
        padding: EdgeInsets.fromLTRB(
            Gs.l, Gs.l, Gs.l, MediaQuery.of(context).viewInsets.bottom + Gs.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('AI Summary Key (BYOK)', style: Gs.of(context).heading),
            const SizedBox(height: Gs.s),
            Text('Paste a Gemini API key to summarize PRs, Issues, and Releases.',
                style: Gs.of(context).caption),
            const SizedBox(height: Gs.m),
            GsInput(controller: ctrl, hint: 'AIza...'),
            const SizedBox(height: Gs.l),
            GsButton(
              'Save',
              onTap: () async {
                await AiSummaryService.instance.setApiKey(ctrl.text);
                if (context.mounted) {
                  Navigator.pop(context);
                  showGsToast(context, 'AI key saved');
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editProfile(
      BuildContext context, Map<String, dynamic> user) async {
    final nameCtrl =
        TextEditingController(text: (user['name'] ?? '').toString());
    final bioCtrl =
        TextEditingController(text: (user['bio'] ?? '').toString());
    final companyCtrl =
        TextEditingController(text: (user['company'] ?? '').toString());
    final locationCtrl =
        TextEditingController(text: (user['location'] ?? '').toString());
    final blogCtrl =
        TextEditingController(text: (user['blog'] ?? '').toString());
    var saving = false;

    await showGsSheet<void>(
      context,
      StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              Gs.l, Gs.l, Gs.l, MediaQuery.of(ctx).viewInsets.bottom + Gs.l),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Edit profile', style: Gs.of(ctx).heading),
                const SizedBox(height: Gs.m),
                GsInput(controller: nameCtrl, hint: 'Name'),
                const SizedBox(height: Gs.s),
                GsInput(controller: bioCtrl, hint: 'Bio', maxLines: 3),
                const SizedBox(height: Gs.s),
                GsInput(controller: companyCtrl, hint: 'Company'),
                const SizedBox(height: Gs.s),
                GsInput(controller: locationCtrl, hint: 'Location'),
                const SizedBox(height: Gs.s),
                GsInput(controller: blogCtrl, hint: 'Website / Blog'),
                const SizedBox(height: Gs.l),
                GsButton(
                  saving ? 'Saving...' : 'Save',
                  onTap: saving
                      ? null
                      : () async {
                          setSheet(() => saving = true);
                          try {
                            await github.updateAuthenticatedUser(
                              name: nameCtrl.text.trim(),
                              bio: bioCtrl.text.trim(),
                              company: companyCtrl.text.trim(),
                              location: locationCtrl.text.trim(),
                              blog: blogCtrl.text.trim(),
                            );
                            if (ctx.mounted) {
                              Navigator.pop(ctx);
                              if (mounted) {
                                setState(() {
                                  _future = widget.github
                                      .getAuthenticatedUser(refresh: true);
                                });
                              }
                              showGsToast(context, 'Profile updated');
                            }
                          } catch (e) {
                            setSheet(() => saving = false);
                            if (ctx.mounted) {
                              showGsToast(ctx, friendlyError(e), error: true);
                            }
                          }
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editAiKey(BuildContext context) async {
    final existing = await AiSummaryService.instance.getApiKey() ?? '';
    if (!context.mounted) return;
    final ctrl = TextEditingController(text: existing);
    await showGsSheet<void>(
      context,
      Padding(
        padding: EdgeInsets.fromLTRB(
            Gs.l, Gs.l, Gs.l, MediaQuery.of(context).viewInsets.bottom + Gs.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('AI Summary Key (BYOK)', style: Gs.of(context).heading),
            const SizedBox(height: Gs.s),
            Text('Paste a Gemini API key to summarize PRs, Issues, and Releases.',
                style: Gs.of(context).caption),
            const SizedBox(height: Gs.m),
            GsInput(controller: ctrl, hint: 'AIza...'),
            const SizedBox(height: Gs.l),
            GsButton(
              'Save',
              onTap: () async {
                await AiSummaryService.instance.setApiKey(ctrl.text);
                if (context.mounted) {
                  Navigator.pop(context);
                  showGsToast(context, 'AI key saved');
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
