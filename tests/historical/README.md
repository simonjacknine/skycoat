# Historical contour renderer tests

The active add-on uses the prepared palette renderer. For historical contour components, the legacy artwork, and their test runner, use the last pre-cleanup snapshot in a separate checkout:

```sh
git worktree add --detach ../skycoat-contour-reference 488c1918755851f40168da9a1002f7dceb39935c
python ../skycoat-contour-reference/tests/run.py
```

For the older mixed-renderer integration suite and its matching benchmark fixtures, use `a656028479320fd90991d432f812e94382e7dfe6` instead. Both suites require Python and Lupa with Lua 5.1 support.
