# GitSwift — Test Plan (`replica/test-plan.md`)

- **F01-H1 (Sign In):** Paste valid PAT → lands on HomeScreen; kill app & relaunch → session persists.
- **F01-N1 (Sign In):** Paste invalid PAT → shows friendly error, does not crash.
- **F02-H1 (Home):** Pull to refresh → updates repos and activity.
- **F03-H1 (Explore):** Search `flutter` → returns repo list; tap `View` → opens `RepoDetailScreen`.
- **F04-H1 (Notifications):** Swipe notification left → marks read.
- **F05-H1 (Repo):** Open folder → open `.md` file → toggles Preview/Raw.
- **F06-H1 (PRs):** Open PR → view `+`/`-` diff. (Do NOT test Merge/Edit/Delete on a real repo; use a disposable test repo only.)
