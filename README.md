# DiskVisualizer

DiskVisualizer is a native macOS disk usage visual analyzer built with SwiftUI and SwiftPM.

## Features

- Choose a local folder, disk, mounted volume, or external volume with `NSOpenPanel`.
- Persist recent roots and scan history with security-scoped bookmarks when available.
- Scan recursively off the main thread with progress updates and cancellation.
- Handle hidden files, package folders, symlinks, permission-denied paths, and per-entry scan issues.
- Visualize results with a treemap, folder tree, largest files table, category and extension breakdowns, recent large files, duplicate candidates, breadcrumbs, filters, search, and inspector details.
- Reveal scanned files and folders in Finder.

## Run

```sh
./script/build_and_run.sh
```

The script builds the SwiftPM executable, stages `dist/DiskVisualizer.app`, and launches it as a real macOS app bundle. The Codex Run action is wired to the same script through `.codex/environments/environment.toml`.

## Test

```sh
swift test
```

