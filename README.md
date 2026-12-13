<img src="assets/banner.png" width="100%" alt="GitSwift: an unofficial GitHub client for Android" />

# GitSwift

An unofficial GitHub client for Android, built with Flutter.

> GitSwift is an independent project. It is not affiliated with, endorsed by or sponsored by GitHub, Inc.

## Features

- **Repositories:** browse folders, read README files, view commits and releases
- **Editing:** edit and commit files, or upload new text files
- **Pull requests:** preview changes, approve and merge
- **Actions:** check workflow runs and run them again
- **Notifications:** filter them and mark them as read
- **Sharing and downloads:** share or copy links, download a ZIP or a single file
- **Feed:** activity from people and repositories you follow
- **Search:** find repositories on GitHub
- **Appearance:** light and dark themes

## Sign in

GitSwift uses a GitHub personal access token. The login screen explains how to create one. The token is kept in encrypted storage on your device.

Only give the token the permissions you need.

## Build

You need the Flutter SDK. The Android project files are generated, so create them first:

```bash
git clone https://github.com/shreyagarwal72/gitswift.git
cd gitswift
flutter create --no-pub --platforms=android .
python3 scripts/patch_android.py
flutter pub get
flutter run
```

GitHub Actions also builds an APK on every push to `main`.
