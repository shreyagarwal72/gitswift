<img src="assets/banner.png" width="100%" alt="GitSwift: an unofficial GitHub client for Android" />

# GitSwift

An unofficial GitHub client for Android, built with Flutter.

## Highlights

- **Custom Design System**: Obsidian & orange (`#FF6B00`) UI with custom `GsHtml` / `GsMarkdown` rendering.
- **Android 16+ Live Actions**: Uses `POST_PROMOTED_NOTIFICATIONS` and `Notification.ProgressStyle` to show live progress chips for APK downloads/installs and active GitHub Actions CI runs.
- **Direct APK Installer & Explore Store**: Install APKs directly from any Release or the Explore Store, with optional Shizuku silent install.
- **Seamless GitHub Link Routing**: Opens `github.com`, `www.github.com`, `gist.github.com`, and `raw.githubusercontent.com` links—including repos, issues, PRs, commits, `/compare`, `/explore`, `/trending`, wikis, and releases.
- **Full GitHub Workflow**:
  - Home dashboard with pinned/starred shortcuts & Needs You triage
  - PR & Issue management (create PRs, compare refs, merge strategy picker, reviews, reactions)
  - Notifications with swipe-to-save / swipe-to-mark-read
  - Profile with real GitHub avatar, tappable Repos/Followers/Following lists, and in-app Edit Profile
  - Biometric/PIN app lock, offline queue, and multi-account support

## Building

64-bit Android (`arm64-v8a`) release APKs are built automatically via GitHub Actions on `main` and `v*` tags.
