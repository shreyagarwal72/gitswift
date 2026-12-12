<div align="center">
  <img src="assets/icon.jpg" width="96" height="96" alt="GitSwift App Icon" />
  <h1>GitSwift</h1>
  <p><strong>A fast, focused, custom GitHub client for Android.</strong></p>
  <p><code>dev.gitswift.app</code> • Built with Dart & Material 3 • Crisp White, Obsidian Black & Vibrant Orange</p>
</div>

---

## ✨ Key Features

- 🔐 **Secure Authentication:** Encrypted Personal Access Token (PAT) storage via `flutter_secure_storage`, OAuth Device Flow support, multi-account switching, and a built-in 30-second token setup guide.
- 🏠 **Live Home Dashboard:** Real-time user profile, repositories carousel, active notifications summary, and pull-to-refresh.
- 🔍 **Explore & Global Search:** Search GitHub repositories with quick language/topic filters (`Trending`, `Dart`, `Rust`, `Android`).
- 📂 **Full Repository Browser:** Navigate folders, preview `README.md` with clean GitHub-style Markdown rendering, view syntax-highlighted code, **edit & commit** files directly, and **upload files** from Android storage.
- 🔀 **Pull Requests & Code Review:** Inspect file-by-file `+`/`-` diffs, **Approve**, and **Merge** PRs directly from mobile.
- ⚙️ **GitHub Actions:** Monitor workflow runs, statuses, and trigger 1-tap re-runs on failed jobs.
- 🔔 **Notifications Inbox:** Filter by `All` or `Participating` and **swipe-to-read**.
- 🎨 **Obsidian Dark Mode & Custom Animations:** Instant Light/Obsidian Dark theme toggle, glassmorphic floating navigation bar, haptic feedback, and `SwiftPageRoute` transitions.
- 🔗 **GitHub Web Link Support:** Open `https://github.com/owner/repo` links directly in **GitSwift**.

---

## 🛠️ Tech Stack

- **UI & State:** Material 3, Custom Animations (`SwiftPageRoute`, `TactileScale`), `flutter_markdown_plus`
- **Networking & Caching:** `dio` (GitHub REST API `2026-03-10`) + in-memory TTL `CacheService`
- **Platform & Security:** `flutter_secure_storage`, `app_links`, `file_picker`, `local_auth`
- **CI/CD:** Automated Android APK builds with R8 shrinking, `--split-per-abi`, `--obfuscate`, and `flutter test`

---

## 🚀 Getting Started

```bash
git clone https://github.com/shreyagarwal72/gitswift.git
cd gitswift
flutter pub get
flutter run
```

To build release APKs locally:

```bash
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/debug-info
```
