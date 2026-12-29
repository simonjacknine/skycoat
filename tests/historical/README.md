# Historical tests

## Next! integration

The [last integrated revision](https://github.com/simonjacknine/skycoat/tree/23240a556660cc8f88e229b61e7ad2f88b528dda) preserves the adapter, weather palettes, artwork and compatibility tests for a future standalone add-on. Use that revision for the original `tests/next_integration.py` workflow. The current [loader test](../integrations/addon_modules.lua) verifies that Skycoat leaves third-party frames alone.

## Contour renderer

The active add-on uses the prepared palette renderer. For historical contour components, the legacy artwork, and their test runner, use the last pre-cleanup snapshot in a separate checkout:

```sh
git worktree add --detach ../skycoat-contour-reference f58a6c5e0c8d0bf561677a5f4b7ef45b69699cde
python ../skycoat-contour-reference/tests/run.py
```

For the older mixed-renderer integration suite and its matching benchmark fixtures, use `e0f08cbb49a7a331b380c7f0a199a5d8ba2d42cf` instead. Both suites require Python and Lupa with Lua 5.1 support.
