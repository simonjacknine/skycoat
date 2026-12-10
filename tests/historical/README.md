# Historical contour renderer tests

The production driver binds prepared weather profiles. The component tests in this directory still exercise the earlier contour geometry, material transport, collision masks, pooling and draw cadence. They instantiate the checked-in source modules directly using an isolated namespace. The normal `python tests/run.py` command runs them after the current addon tests.

The full mixed-renderer integration suite and its original benchmark fixtures are preserved at commit `a656028479320fd90991d432f812e94382e7dfe6`. Those cases require the old driver's painted surfaces, procedural target scans, brush routing, per-site physics, or procedural render scheduling. Run them with the matching client fixture and source in a separate checkout.

```sh
git worktree add --detach ../skycoat-contour-reference a656028479320fd90991d432f812e94382e7dfe6
python ../skycoat-contour-reference/tests/run.py
```

The pinned suite contains 133 standalone Lua programs. The current top-level tests cover packaged entry points, weather input and storage, bounded catch-up, climate lookups, independent clocks, settings and prepared-profile playback. Both suites require Python and Lupa with Lua 5.1 support.
