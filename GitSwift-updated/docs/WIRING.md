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
| `LibraryScreen` | `lib/install/presentation/library_screen.dart` | `ProfileScreen` → Apps |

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
| Segmented pill | `GsSegmented` | `controls.dart` | `HomeScreen`, `ExploreScreen` |
| Scrollable segmented pill | `GsTabs` | `components.dart` | `RepoDetailScreen` |
| Stepped slider | `GsSlider`, `GsSliderField` | `controls.dart` | Not wired to a setting yet |
| Header + filter chips | `GsHeader`, `GsHeaderChips` | `header.dart` | `NotificationsScreen` |
| Search field / expandable card | `GsSearchField`, `GsExpandable` | `components.dart` | `ExploreScreen`, `LibraryScreen`, `MyWorkScreen` |
| Spinner | `GsSpinner` | `components.dart` | `GsButton`, `MainShell` auth check, code viewer |
| Mascot | `GsOctoMascot` | `octo_mascot.dart` | `LoginScreen`, `NotificationsScreen` empty state |
| Colour tokens | `Gs` | `tokens.dart` | All of the above (`AppColors` remains only in `app_theme.dart`) |
