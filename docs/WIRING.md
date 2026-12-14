# GitSwift — Wiring Map (`docs/WIRING.md`)

Generated in **Phase 0** on branch `features-v2` (based on `main` `59b2eae`, which includes `readme-preview`, `profile-features` domain, and `install-library` domain/data/platform/UI).

## 1. Dock Tabs (`lib/main.dart` → `MainShell`)
| Tab | Icon | Handler / Screen |
| :--- | :--- | :--- |
| Home | `GsGlyph.home` | `HomeScreen(github)` |
| Explore | `GsGlyph.search` | `ExploreScreen(github)` |
| Quick Create (`+`) | `GsGlyph.add` | `_showCreateRepoDialog()` / `_showCreateGistDialog()` |
| Notifications | `GsGlyph.bell` | `NotificationsScreen(github)` |
| Profile | `GsGlyph.person` | `ProfileScreen(github, onSignOut)` |

## 2. Screens & Routes
| Screen | File | Entry Points |
| :--- | :--- | :--- |
| `LoginScreen` | `lib/screens/login_screen.dart` | Unauthenticated root |
| `HomeScreen` | `lib/screens/home_screen.dart` | Dock Tab 0 |
| `ExploreScreen` | `lib/screens/explore_screen.dart` | Dock Tab 1 |
| `NotificationsScreen` | `lib/screens/notifications_screen.dart` | Dock Tab 2 |
| `ProfileScreen` | `lib/screens/profile_screen.dart` | Dock Tab 3 |
| `RepoDetailScreen` | `lib/screens/repo_detail_screen.dart` | Home/Explore repo card, Deep link `github.com/{owner}/{repo}` |
| `CodeViewerScreen` | `lib/screens/code_viewer_screen.dart` | `RepoDetailScreen` file tap |
| `PrDetailScreen` | `lib/screens/pr_detail_screen.dart` | `RepoDetailScreen` PR tap |
| `ActionsScreen` | `lib/screens/actions_screen.dart` | `RepoDetailScreen` Actions tab |
| `GistsScreen` | `lib/screens/gists_screen.dart` | `ProfileScreen` → My Gists |
| `MyWorkScreen` | `lib/screens/my_work_screen.dart` | Assigned / Review Requests / Open PRs |
| `MyReposScreen` | `lib/screens/home_lists.dart` | Home → Your repositories → See all (pin / unpin) |
| Issue, PR and failed build lists | `lib/screens/home_lists.dart` | Home → Needs you, Shortcuts |
| Home editor sheet | `lib/widgets/home_edit.dart` | Home → Edit home page |
| `LibraryScreen` | `lib/install/presentation/library_screen.dart` | `ProfileScreen` → Apps. Lists apps installed through GitSwift (`TrackedApps`) with update checks |

## 3. Settings & Toggles
| Setting | Location | Handler |
| :--- | :--- | :--- |
| Obsidian Dark Mode | `ProfileScreen` (`GsToggleRow`) | `AppTheme.setDark` / `AppTheme.themeMode.value` |
| Sign Out | `ProfileScreen` | `AuthService.signOut()` |

## 4. UI Design System (`lib/ui/`)
| Piece | Widget | File | Used by |
| :--- | :--- | :--- | :--- |
| Icons (duotone, path-drawn) | `GsIcon`, `GsGlyph` | `icons.dart` | Every screen, dock, `GsRow`, `GsIconButton` |
| Capsule toggle / row / group | `GsToggle`, `GsToggleRow`, `GsGroupCard` | `controls.dart` | `ProfileScreen` (dark mode) |
| Segmented pill | `GsSegmented` | `controls.dart` | `ExploreScreen` |
| Scrollable segmented pill | `GsTabs` | `components.dart` | `RepoDetailScreen` |
| Stepped slider | `GsSlider`, `GsSliderField` | `controls.dart` | Not wired to a setting yet |
| Header + filter chips | `GsHeader`, `GsHeaderChips` | `header.dart` | `NotificationsScreen` |
| Search field / expandable card | `GsSearchField`, `GsExpandable` | `components.dart` | `ExploreScreen`, `LibraryScreen`, `MyWorkScreen` |
| Spinner | `GsSpinner` | `components.dart` | `GsButton`, `MainShell` auth check, code viewer |
| Mascot | `GsOctoMascot` | `octo_mascot.dart` | `LoginScreen`, `NotificationsScreen` empty state |
| Colour tokens | `Gs` | `tokens.dart` | All of the above (`AppColors` remains only in `app_theme.dart`) |


## Standalone features (branch `standalone-features`)
| Feature | Where | Notes |
| :--- | :--- | :--- |
| Biometric app lock | `lib/services/app_lock_service.dart`, `lib/widgets/lock_gate.dart` (wrapped in `GsApp.builder`), `AppLockToggle` in `settings_extras.dart` | Needs `MainActivity` to be a `FlutterFragmentActivity` and an AppCompat launch theme; both are applied by `scripts/patch_android.py` |
| Offline disk cache | `lib/services/disk_cache.dart`, used by `GitHubService._withDisk` for repos, contents, files, README, issues, comments, notifications | Scoped per token; cleared on sign-out; `OfflineCacheRow` in Settings |
| Offline write queue | `OfflineQueue` / `OfflineSync` in `offline_queue.dart`; `runQueued` in `widgets/common.dart` | Used by star (`repo_detail_screen`, `explore_screen`) and comment (`issue_screen`). Replays on app resume and every 30 s while pending. Attached in `main.dart` `_setToken` |
| Workflow run logs | `lib/screens/run_logs_screen.dart`, opened from `ActionsScreen` | `getRunJobs`, `getJobLogs`, `rerunFailedJobs` in `GitHubService` |
| In-app updater | `lib/services/update_service.dart`, `lib/widgets/update_row.dart` (Profile > Check for updates), quiet daily check in `MainShell` | Uses `DownloadManager` (manual redirect checks, SHA-256 verify) and the `dev.gitswift.app/installer` channel (Kotlin written by `scripts/patch_android.py`) |
| Release publishing | `.github/workflows/build_android.yml` | Pushing a `v*` tag builds a signed APK and creates the GitHub Release the updater reads. Needs the signing secrets |


## Link routing (`lib/services/link_router.dart`)
Every GitHub address goes through one parser (`parseGithubUrl` in `lib/utils/github_link.dart`) and one router (`LinkRouter`). Callers: Android app links and `gs_shortcut` intents and shared text (`main.dart`), notification taps (`AlertsService.listenForTaps`, payload built by `alertPayload`), notification rows (`openNotification`), and every link inside the app (`openLink`: markdown, README, search results, link lists, pinned repos).

| Address | Screen |
| :--- | :--- |
| `/{owner}/{repo}` | `RepoDetailScreen` (loaded through `LinkLoader`) |
| `/issues`, `/pulls` | `RepoDetailScreen`, Issues tab |
| `/issues/N` | `IssueScreen` |
| `/pull/N` | `PrDetailScreen` |
| `/commits[/ref]` | `RepoDetailScreen`, Commits tab |
| `/commit/sha` | `CommitScreen` |
| `/releases` | `RepoDetailScreen`, Releases tab |
| `/releases/tag/x`, `/releases/latest` | `ReleaseScreen` |
| `/tree/ref/path` | `RepoDetailScreen` at that branch and folder |
| `/blob/ref/path` | `CodeViewerScreen` |
| `/actions` | `RepoDetailScreen`, Actions tab |
| `/actions/runs/id` | `RunLogsScreen` |
| `/{user}`, `/orgs/{org}` | `UserScreen` |
| `gist.github.com/.../id` | `GistScreen` |
| `/search?q=`, `/topics/x` | `RepoSearchScreen` |
| `/notifications` | Notifications tab |
| anything else on GitHub | "Not in GitSwift yet" sheet with Open in browser |

Links wait in `main.dart` until the app is signed in and the navigator exists. GitHub Enterprise hosts are taken from the saved API address.

## GitHub tools
- `RepoToolsScreen` (repo page, More, Repository tools): labels, branches and protection, tags, collaborators, forks, topics, details, workflows (run, enable, disable), artifacts, secrets (names, delete), variables, Dependabot, code scanning, secret scanning, advisories, Pages, danger zone. Also reached from `/{owner}/{repo}/settings`, `/labels`, `/branches`, `/tags`, `/security`.
- `InsightsScreen`: commit activity, code frequency, languages, contributors, traffic. Also `/pulse` and `/graphs`.
- `DiscussionsScreen` and `DiscussionScreen`: list, start, comment, reply, mark answer. Also `/discussions` links.
- `ProjectsScreen` and `ProjectScreen`: Projects (v2) grouped by Status, move items.
- `AccountToolsScreen` (Profile, GitHub tools; `/settings` links): star lists, organizations, invitations, followers, following, blocked users, sponsoring, sponsors, emails, SSH keys, GPG keys, packages, codespaces.
- `ApiListScreen` is the shared list: tap opens, hold deletes, plus adds. Calls live in `lib/services/github_tools.dart`.
- No REST API, so not in the app: wiki, Copilot, billing, Marketplace. These open in the browser.

## Added on features-v3
| Screen | File | Entry points |
| :--- | :--- | :--- |
| `ReviewInboxScreen` | `lib/screens/review_screen.dart` | Home, My Work, `/pulls/review-requested` |
| `DependabotScreen` | `lib/screens/review_screen.dart` | My Work |
| `RulesetsScreen`, `EnvironmentsScreen` | `lib/screens/admin_screens.dart` | Repository tools |
| `OrgScreen` | `lib/screens/admin_screens.dart` | GitHub tools, Organizations |
| `CodeSearchScreen` | `lib/screens/code_search_screen.dart` | GitHub tools, `/search?type=code` |
| `DiffScreen` | `lib/screens/diff_screen.dart` | Pull request header |
| `EditorScreen`, `ConflictScreen` | `lib/screens/editor_screen.dart` | Repository tools, Edit files |
| Command palette | `lib/screens/palette.dart` | Home "Jump to", long-press dock |

Settings: build failure alerts, reduce motion. App lock also sets FLAG_SECURE.
| `WikiScreen` (read; editing opens the browser) | `lib/screens/wiki_screen.dart` | Repository tools, `/{owner}/{repo}/wiki` |

## Phase 1: PR workflow
| Piece | File | Notes |
| :--- | :--- | :--- |
| Checks, reviews, merge-readiness logic | `lib/utils/pr_checks.dart` | Pure Dart, covered by `test/pr_checks_test.dart` |
| Check runs, reviewers, update-branch, auto-merge, draft | `lib/services/github_pr.dart` | `GitHubPr` extension on `GitHubService` |
| Merge method, message and expected sha | `GitHubService.mergePullRequest` | Named optional args; old callers unchanged |
| Status card, merge-method sheet, reviewer sheets | `lib/screens/pr_detail_screen.dart` | CI checks, reviewers and merge status rows |
| CI colour on PR rows | `lib/screens/repo_detail_screen.dart` | One GraphQL call (`getOpenPrRollups`) per repo |


## Install flow (Phase 1)
| Piece | File | Notes |
| :--- | :--- | :--- |
| One Install button | `ReleaseScreen` → `installFromRelease` in `install/presentation/install_sheet.dart` | Picks the APK with `AssetSelector.selectBest` and the phone's ABIs; tapping a single `.apk` file row installs that file |
| Download sheet | `InstallJob` + `_InstallSheet` (same file) | Progress, cancel, checksum check (`DownloadManager`) |
| Safety check | `install/domain/install_check.dart` (`InstallCheck.evaluate`) | Package name, version, signing key vs the installed app; warns on key change, downgrade, unsigned, unexpected package |
| Native side | `scripts/patch_android.py` (`getApkInfo`, `getInstalledApp`, `getAppIcon`) | Adds `QUERY_ALL_PACKAGES` so installed apps can be read on Android 11+ |
| Apps Library | `install/presentation/library_screen.dart` | Reads `tracked_apps.json` (`install/data/tracked_apps.dart`), asks GitHub for each repo's latest release, shows an Update button |

## Shizuku installer (Phase 2)
| Piece | File | Notes |
| :--- | :--- | :--- |
| Settings screen | `install/presentation/install_settings_screen.dart` | `ProfileScreen` → Installer. Normal (default) or Shizuku; Shizuku status and permission; "Installed by" choice (System default, Play Store, F-Droid, Obtainium, Custom) that is only active with Shizuku |
| Settings storage | `install/data/install_settings.dart` | `install_settings.json`; custom package names are validated before they reach a shell command |
| Silent install | `InstallJob.install` in `install_sheet.dart` | In Shizuku mode and when Shizuku is ready it installs silently; any failure falls back to the normal installer |
| Native side | `ShizukuInstaller.kt` written by `scripts/patch_android.py` | Pipes the APK into `pm install -r -S <size> [-i <installer>]` through Shizuku. Adds the Shizuku `api` and `provider` dependencies, `ShizukuProvider` in the manifest and a ProGuard keep rule |

## Explore (Phase 3)
| Piece | File | Notes |
| :--- | :--- | :--- |
| Page | `screens/explore_screen.dart` | Tabs Trending / New releases / Most popular, category chips, filter sheet (language, sort, Android apps only), list or grid, endless scroll, long-press sheet (share, copy, star, hide) |
| Query rules | `explore/explore_query.dart` | Pure functions: builds the GitHub search query per tab and filters, and decides which cards stay visible once their latest release is known |
| Hidden repos | `explore/hidden_repos.dart` | `hidden_repos.json`; "Show N hidden repositories" in the filter sheet |
| Search paging | `GitHubService.searchReposPage` | Page, sort and per-page parameters |
| Cards | `_RepoCard` | Owner picture, latest version and an Install button that opens `installFromRelease` |

## Material-free foundation

No file in `lib/` or `test/` imports `flutter/material.dart` (`scripts/check_material.sh` enforces it; the allowlist is empty).
App shell: `GsApp` (WidgetsApp), `GsPage` (replaces Scaffold), `GsSurface` (replaces Material), `GsBrightness` / `GsBrightnessScope` (replace `Theme.of(c).brightness`), `GsTextInput` (replaces TextField), `GsSelectable` (replaces SelectableText), `GsMarkdown` (token-styled markdown). Tests use `gsTestApp` from `test/gs_test_app.dart`.
