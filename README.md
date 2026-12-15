<img src="assets/banner.png" width="100%" alt="GitSwift: an unofficial GitHub client for Android" />

<div align="center">

<img src="assets/icon.png" width="96" alt="GitSwift app icon" />

# GitSwift

**Your GitHub work, built for a phone.**

Review, merge, watch builds and install releases without opening a browser.

<a href="https://github.com/shreyagarwal72/gitswift/releases/latest"><img src="assets/readme/download.svg" width="220" alt="Download APK"></a>
<a href="https://gitswift.pages.dev"><img src="assets/readme/website.svg" width="220" alt="Visit Website"></a>

[![Get it on Orion Store](https://raw.githubusercontent.com/RookieEnough/Orion-Store/main/assets/orion-badge.png)](https://rookieenough.github.io/Orion-Data/app/?id=gitswift)

For Android phones (Universal, arm64-v8a, armeabi-v7a, x86_64)

</div>

## What makes it different

<table>
<tr>
<td width="50%" valign="top">
<img src="assets/readme/review.svg" width="40" alt="">
<br><b>Review inbox</b>
<br>Pull requests that need you, with comments, reactions and a merge method picker.
</td>
<td width="50%" valign="top">
<img src="assets/readme/install.svg" width="40" alt="">
<br><b>App store from releases</b>
<br>Find Android apps on GitHub and install the APK. Silent install with Shizuku.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<img src="assets/readme/live.svg" width="40" alt="">
<br><b>Live progress</b>
<br>On Android 16+, downloads and Actions runs show as live notification chips.
</td>
<td width="50%" valign="top">
<img src="assets/readme/ai.svg" width="40" alt="">
<br><b>AI summaries, your key</b>
<br>Gemini, OpenAI, Anthropic, Groq, OpenRouter, DeepSeek and more.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<img src="assets/readme/link.svg" width="40" alt="">
<br><b>Opens GitHub links</b>
<br>Repositories, issues, pull requests, commits, releases and gists open in the app.
</td>
<td width="50%" valign="top">
<img src="assets/readme/lock.svg" width="40" alt="">
<br><b>App lock</b>
<br>Fingerprint, face or PIN. Sign-in tokens are kept in Android secure storage.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<img src="assets/readme/motion.svg" width="40" alt="">
<br><b>Back gesture previews</b>
<br>See where you are going before you let go.
</td>
<td width="50%" valign="top">
<img src="assets/readme/offline.svg" width="40" alt="">
<br><b>Works with weak signal</b>
<br>Cached screens, and a queue that sends some actions when you are back online.
</td>
</tr>
</table>

## Screenshots

<img src="assets/readme/gitswift-1-home.png" width="100%" alt="GitSwift Home screen" />

<img src="assets/readme/gitswift-2-pull-request.png" width="100%" alt="GitSwift Pull Request screen" />

<img src="assets/readme/gitswift-3-explore.png" width="100%" alt="GitSwift Explore screen" />

<img src="assets/readme/gitswift-4-notifications.png" width="100%" alt="GitSwift Notifications screen" />

## Everything you can do

| Area | Features |
| --- | --- |
| **Repositories** | Browse, search code, edit and upload files, history, compare, wiki, releases, download ZIP |
| **Pull requests** | Create, review files, comment on lines, request reviewers, merge, auto-merge |
| **Issues and planning** | Issues, labels, milestones, discussions, projects |
| **Actions** | Workflow runs, job logs, artifacts, environments |
| **Security** | Dependabot alerts and pull requests, code scanning, advisories |
| **You** | Notifications, My Work, gists, organizations, profile editing |
| **Accounts** | Several accounts, GitHub Enterprise servers, guest mode |

Some actions need extra token permissions. GitHub allows a few things only on its website, and GitSwift tells you when that happens.

## Get started

1. Download the APK from [Releases](https://github.com/shreyagarwal72/gitswift/releases/latest).
2. Open it and allow your browser to install apps when Android asks.
3. Sign in through your browser or with a personal access token. You can also look around as a guest.

For a classic token, use these scopes: `repo`, `workflow`, `notifications`, `read:user`, `read:org`, `gist`.

Each release includes a `.sha256` file so you can check the download.

## Privacy

- GitSwift has no server of its own. The app talks to GitHub directly.
- No analytics or ad libraries are included.
- AI summaries are off until you add your own key. When you use one, the content being summarised goes to the provider you chose.

## Build from source

GitHub Actions builds the APK on every push to `main` and on `v*` tags. The workflow in [`build_android.yml`](.github/workflows/build_android.yml) creates the Android project, applies `scripts/patch_android.py` and runs the tests. You can fork the repository and run it from your phone.

## Feedback

Found a bug or want a feature? [Open an issue](https://github.com/shreyagarwal72/gitswift/issues/new).

## Credits

Built with Flutter. Third-party code is credited in [NOTICE](NOTICE).

GitSwift is an independent project. It is not affiliated with or endorsed by GitHub, Inc.
