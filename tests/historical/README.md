# Historical tests

## Next! integration

The [last integrated revision](https://github.com/simonjacknine/skycoat/tree/aa34a50d147e87c179642f7fec780130b592f64a) preserves the adapter, weather palettes, artwork and compatibility tests for a future standalone add-on. Use that revision for the original `tests/next_integration.py` workflow. The current [loader test](../integrations/addon_modules.lua) verifies that Skycoat leaves third-party frames alone.

## Contour renderer

The active add-on uses the prepared palette renderer. For historical contour components, the legacy artwork, and their test runner, use the last pre-cleanup snapshot in a separate checkout:

```sh
git worktree add --detach ../skycoat-contour-reference 488c1918755851f40168da9a1002f7dceb39935c
python ../skycoat-contour-reference/tests/run.py
```

For the older mixed-renderer integration suite and its matching benchmark fixtures, use `a656028479320fd90991d432f812e94382e7dfe6` instead. Both suites require Python and Lupa with Lua 5.1 support.
