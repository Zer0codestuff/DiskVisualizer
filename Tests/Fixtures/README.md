# DiskVisualizer Test Fixtures

These fixtures are intentionally small and deterministic. Use temp directories inside tests for permission changes, symlink cycles, and large performance trees.

Expected committed fixture behavior:

- `SmallTree` contains 4 files totalling 80 bytes.
- `SortingSearch` contains names and extensions chosen for case-insensitive search, stable sorting, and path display checks.
