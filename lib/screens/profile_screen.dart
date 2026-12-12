import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/github_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'gists_screen.dart';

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
    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: FutureBuilder<Map<String, dynamic>>(
        future: github.getAuthenticatedUser(),
        builder: (context, snapshot) {
          final user = snapshot.data ?? {};
          final login = (user['login'] ?? 'Developer').toString();
          final bio = (user['bio'] ?? (snapshot.hasError ? friendlyError(snapshot.error) : '')).toString();
          final followers = user['followers'] ?? 0;
          final following = user['following'] ?? 0;
          final repos = user['public_repos'] ?? 0;

          return ListView(
            padding: EdgeInsets.zero,
            children: [
              Container(
                padding: EdgeInsets.fromLTRB(
                  20,
                  MediaQuery.of(context).padding.top + 18,
                  20,
                  24,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.obsidian,
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(28),
                    bottomRight: Radius.circular(28),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: AppColors.orange,
                          child: Text(
                            login.isNotEmpty ? login[0].toUpperCase() : 'D',
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                login,
                                style: const TextStyle(
                                  color: AppColors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                bio,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF9CA3AF),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _stat('Repos', '$repos'),
                        _stat('Followers', '$followers'),
                        _stat('Following', '$following'),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      tileColor: AppColors.surface(context),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      leading: const Icon(Icons.code_rounded,
                          color: AppColors.orange),
                      title: const Text(
                        'My Gists',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => GistsScreen(github: github),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    ValueListenableBuilder<ThemeMode>(
                      valueListenable: AppTheme.themeMode,
                      builder: (_, mode, __) {
                        return SwitchListTile(
                          tileColor: AppColors.surface(context),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          secondary: const Icon(Icons.dark_mode_rounded,
                              color: AppColors.obsidian),
                          title: const Text(
                            'Obsidian Dark Mode',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          activeColor: AppColors.orange,
                          value: mode == ThemeMode.dark,
                          onChanged: (val) {
                            AppTheme.setDark(val);
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    FutureBuilder<List<AuthAccount>>(
                      future: AuthService().getAccounts(),
                      builder: (context, accounts) => Column(
                        children: [
                          for (final a in accounts.data ?? <AuthAccount>[])
                            if (a.username != user['login'])
                              ListTile(
                                leading:
                                    const Icon(Icons.switch_account_rounded),
                                title: Text('Switch to ${a.username}'),
                                onTap: () => onSwitchAccount(a),
                              ),
                          ListTile(
                            leading: const Icon(Icons.person_add_rounded),
                            title: const Text('Add account'),
                            onTap: onAddAccount,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    ListTile(
                      tileColor: AppColors.surface(context),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      leading: const Icon(Icons.logout_rounded,
                          color: Colors.redAccent),
                      title: const Text(
                        'Sign Out',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.redAccent,
                        ),
                      ),
                      onTap: onSignOut,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: AppColors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12),
        ),
      ],
    );
  }
}
