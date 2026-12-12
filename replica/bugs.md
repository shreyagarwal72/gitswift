# GitSwift — Bug Report (`replica/bugs.md`)

## High Severity
1. **Binary file upload crash (`lib/screens/repo_detail_screen.dart` → `_uploadFile`)**
   - **Steps to reproduce:** Tap Upload File and pick a binary file (e.g., `.png` or `.apk`).
   - **Cause:** `_uploadFile` calls `file.readAsString()`, which throws `FormatException` on non-UTF8 bytes.
   - **Suggested fix:** Read bytes via `file.readAsBytes()` and base64-encode directly.
2. **Missing `notifications` scope / 403 shown on Home (`lib/screens/home_screen.dart`)**
   - **Steps to reproduce:** Sign in with a fine-grained PAT lacking `notifications` permission.
   - **Cause:** `HomeScreen` shows raw 403 error card in Recent Activity.
   - **Suggested fix:** Detect 403/401 on `/notifications` and show a friendly "Grant `notifications` scope" card.
3. **Upload overwrites without SHA (`lib/screens/repo_detail_screen.dart` → `_uploadFile`)**
   - **Steps to reproduce:** Upload a file with the same name as an existing file.
   - **Cause:** Passes `sha: ''` instead of omitting `sha` for new files or fetching existing `sha`.
   - **Suggested fix:** Omit `sha` when empty in `GitHubService.updateFileContent`.

## Medium Severity
4. **Unused `GitHubService` methods** (`addReaction`, `searchCode`, `addPrLineComment`, `getRepoTrafficViews`, `getRepoContributors`, `getUserOrgs`, `getBranches`, `createPullRequest`, `deleteFile`, `updateRepoSettings`, `getLatestRelease`) have no UI callers yet.
5. **Kotlin `InstallerChannel` missing** (`lib/install/platform/installer_channel.dart` calls `dev.gitswift.app/installer`, which has no Kotlin handler in `android/` yet).
