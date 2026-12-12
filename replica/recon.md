# GitSwift — Recon Map (`replica/recon.md`)

**Target:** GitHub Mobile (Android) + GitHub.com public documentation  
**Sources (public only):**
- GitHub Mobile docs & Google Play listing
- GitHub REST API docs (`2026-03-10`)

## Core Flows
- **F01 Sign In:** PAT / OAuth Device Flow → validate `GET /user` → store token in `flutter_secure_storage`.
- **F02 Home & Feed:** Load user, repos, notifications/activity.
- **F03 Explore & Search:** Search repositories by query or language/topic filter.
- **F04 Notifications:** View inbox, filter (`All`, `Participating`), swipe-to-read.
- **F05 Repo Browser:** Browse files/folders, view code, render `README.md`, edit/upload files.
- **F06 Pull Requests:** View PRs, inspect file diffs, Approve, Merge.
- **F07 GitHub Actions:** View workflow runs, re-run failed jobs.
- **F08 Profile & Gists:** View profile, gists, dark mode, multi-account.
