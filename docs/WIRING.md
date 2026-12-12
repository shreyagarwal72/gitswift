# GitSwift — Wiring Map (`docs/WIRING.md`)

Generated in **Phase 0** on branch `features-v2` (based on `main` `59b2eae`, which includes `readme-preview`, `profile-features` domain, and `install-library` domain/data/platform/UI).

## 1. Dock Tabs (`lib/main.dart` → `MainShell`)
| Tab | Icon | Handler / Screen |
| :--- | :--- | :--- |
| Home | `Icons.home_rounded` | `HomeScreen(github)` |
| Explore | `Icons.explore_rounded` | `ExploreScreen(github)` |
| Quick Create (`+`) | `Icons.add_rounded` | `_showCreateRepoDialog()` / `_showCreateGistDialog()` |
| Notifications | `Icons.notifications_none_rounded` | `NotificationsScreen(github)` |
| Profile | `Icons.person_outline_rounded` | `ProfileScreen(github, onSignOut)` |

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
| `LibraryScreen` | `lib/install/presentation/library_screen.dart` | `ProfileScreen` → Apps |

## 3. Settings & Toggles
| Setting | Location | Handler |
| :--- | :--- | :--- |
| Obsidian Dark Mode | `ProfileScreen` | `AppTheme.themeMode.value` |
| Sign Out | `ProfileScreen` | `AuthService.signOut()` |
