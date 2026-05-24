# DiskVisualizer QA Notes

Scope: native SwiftPM macOS app named DiskVisualizer. This document is intentionally implementation-neutral and should be updated as source targets appear.

## Current Repo State

- The repo now contains a SwiftPM macOS app with `DiskVisualizer` and `DiskVisualizerCore` targets.
- `script/build_and_run.sh` builds and launches a staged `dist/DiskVisualizer.app` bundle.
- `.codex/environments/environment.toml` exposes a Codex Run action for the app.
- Small deterministic fixture trees are available under `Tests/Fixtures/` for scanner, sorting, search, and filter tests.

## Verification Commands

Automated checks:

```sh
swift package describe
swift build
swift test
./script/build_and_run.sh --verify
```

For UI-level verification after the app launches:

Use the app to scan a real folder and `Tests/Fixtures/SmallTree` or another deterministic fixture path.

## Core QA Matrix

### Build and Launch

- `swift build` succeeds from a clean checkout.
- `swift test` succeeds without requiring Full Disk Access.
- `swift run DiskVisualizer` launches the app or clearly documents why an `.app` wrapper/Xcode launch path is required.
- App does not block the main thread during startup or first scan.
- App handles a missing recent-folder bookmark without crashing.

### Real Folder Scans

- Scan the repo root.
- Scan `Tests/Fixtures/SmallTree`.
- Scan `~/Downloads` or another real user folder with mixed file sizes.
- Verify total byte count equals the scanner model's sum, not rounded display values.
- Verify symlinks are either skipped or handled with cycle protection.
- Verify hidden files are included or excluded consistently with the UI setting.

### Permission-Denied Behavior

- Scanner should record unreadable paths as warnings, not fail the entire scan.
- UI should show partial results plus a concise error/warning surface.
- No repeated modal alerts for many denied children.
- Test with a temporary fixture whose child directory has `chmod 000`; restore permissions in test teardown.
- On macOS protected locations, the app should explain Full Disk Access only when relevant.

### Cancellation

- Start a scan of a large folder, cancel during enumeration, and verify:
  - scan task stops promptly;
  - progress state returns to idle/cancelled;
  - partial results are either cleared or explicitly labelled partial;
  - starting a second scan does not reuse stale progress or errors.

### Large-Directory Performance

- Create a synthetic tree with many small files in a temp directory during tests, not in the repo.
- Target checks:
  - 10k files enumerated without UI freeze;
  - progress updates are throttled;
  - memory usage does not grow with duplicate path copies more than necessary;
  - sorting large result sets remains responsive.

Suggested generator for local manual checks:

```sh
tmpdir="$(mktemp -d)"
for i in $(seq 1 10000); do
  mkdir -p "$tmpdir/dir-$((i % 100))"
  printf '%01024d' "$i" > "$tmpdir/dir-$((i % 100))/file-$i.dat"
done
echo "$tmpdir"
```

### Reveal In Finder

- Reveal selected file.
- Reveal selected folder.
- Reveal an item after it was deleted between scan and reveal; app should surface a non-crashing error.
- Reveal a path containing spaces.
- Reveal a symlink target according to the documented behavior.

### Sorting, Search, and Filtering

- Sort by name, size, kind/extension, and path.
- Verify sort stability when two items have the same size.
- Search should be case-insensitive unless UI says otherwise.
- Search should match names and, if supported, full paths.
- Filters should compose predictably with search and sort.
- Clearing search/filter restores the same full result set.

### Visual Correctness

- Empty state is useful and not a marketing page.
- Active scan state shows progress without layout shift.
- Cancel button remains reachable while scanning.
- Error/warning state does not obscure usable partial results.
- Table/list/tree columns keep readable widths on small windows.
- Dark mode and light mode both preserve contrast.
- Long paths truncate in the middle or tail without overlapping controls.
- Icons/images, if needed, should be generated with the `$imagegen` workflow per repo instruction, not hand-drawn SVG assets.

## Automated Test Suggestions

Add unit tests around scanner logic before UI tests:

- `DirectoryScannerTests.testFixtureTreeTotals`
  - Scan `Tests/Fixtures/SmallTree`.
  - Assert expected file count and exact total bytes.
- `DirectoryScannerTests.testPermissionDeniedIsWarning`
  - Create temp directory, add unreadable child, scan, assert partial success and warning.
- `DirectoryScannerTests.testCancellationStopsScan`
  - Use synthetic temp tree and cancel after first progress callback.
- `DirectoryScannerTests.testSymlinkCycleDoesNotLoop`
  - Create temp `a/b` and symlink back to `a`, assert scan finishes.
- `SortFilterTests.testSortBySizeDescendingIsStable`
  - Use in-memory model items with duplicate sizes.
- `SortFilterTests.testSearchCaseInsensitive`
  - Use `Alpha.txt`, `beta.TXT`, and `Gamma.log`.
- `FinderRevealTests.testMissingPathReturnsUserVisibleError`
  - Mock or wrap `NSWorkspace` so this stays deterministic.

Use temporary directories for permission, cancellation, symlink, and performance tests. Keep committed fixtures small.

## Manual Acceptance Checklist

- Build from clean checkout.
- Launch app.
- Scan fixture folder.
- Scan a real user folder.
- Cancel a long scan.
- Trigger and inspect permission-denied warning.
- Search and sort visible results.
- Reveal selected item in Finder.
- Resize window to compact width.
- Switch light/dark mode if possible.
