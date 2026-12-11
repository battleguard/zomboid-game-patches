---
title: Lemons and limes
---

[Fix catalog](../)

## Settings

In **Options → Mods → Zomboid Game Patches**, use **Lemons and limes** to
enable or disable this fix. **Enable game patches** switches all fixes off
without changing their individual settings. Both settings default to on.
Apply the change before cooking again. The fix runs in single-player.

## Symptom

Build 42.22.2 requests 5 Hunger points when adding lemon or lime to stir-fry.
The seasoning code can push a partially used fruit past zero. Positive Hunger
gives the fruit negative calculated weight. A depleted fruit should disappear
from inventory, and the dish should still record it as seasoning. The patch
runs the normal cooking action, sets an invalid remainder to zero, and removes
the depleted fruit if the action left it in inventory.

## Reproduction and regression test

1. In single-player, prepare two separate stir-fries with a regular ingredient.
2. Use a fresh lemon to season a hot drink, then the first stir-fry. The recipe
   portions should leave 3 Hunger points of lemon.
3. Add the remainder to the other stir-fry. Repeat with a lime.

The native fixture at `tests/native/lemons-and-limes.lua` seeds the remaining
Hunger on each fruit, then calls the normal add-ingredient completion routine
in an isolated game. It checks a full fruit and remainders of 3, 1, and half a
point for both fruits. The full fruit should have 5 points left and stay in
inventory. Each smaller remainder should reach zero and disappear, while the
dish keeps the seasoning. The half-point case catches an overshoot even if a
patch reduces the recipe portion to 1 point.

For a controller run, place the fixture under
`CitrusRegression/common/media/lua/client/` in the run's mods directory and
give it a `common/mod.info` with `name=Citrus Regression` and
`id=CitrusRegression`. Use **Build a mod**, **Main menu**, and `-nosound -debug`.
Enable `CitrusRegression` alone for the baseline, then enable the patch mod
alongside it to compare both modes in the same run. After **Click to Start**,
the fixture opens **Debug Menu → Dev → Unit Tests → Lemons and Limes**.
Use **Mode: Vanilla / Patched**, then **Run** on a case or **Run All Tests**.
The test temporarily sets the patch options for each case and restores them
afterwards. Each mode retains its results. The game also logs them in
`console.txt` under `[CitrusRegression]`.

## Observed on Build 42.22.2

Both full-fruit cases passed in the controller's isolated game. All six
partial-fruit cases produced positive Hunger and negative weight, and the fruit
stayed in inventory. For example, a lemon with 3 points left ended at +1 Hunger
and −0.02 weight. In all eight cases, the stir-fry recorded the seasoning.

All eight passed with the patch enabled in the same profile. All six partial
fruits reached zero and were removed. The two whole fruits kept five Hunger
points each. All eight dishes kept their seasoning.

[Lua patch][patch] · [Lua regression test][lua-test] · [In-game test fixture][native-test]

[patch]: https://github.com/battleguard/zomboid-game-patches/blob/main/userdata/mods/ZomboidGamePatches/common/media/lua/client/ZomboidGamePatches/fixes/lemons-and-limes.lua
[lua-test]: https://github.com/battleguard/zomboid-game-patches/blob/main/tests/fixes/lemons-and-limes.lua
[native-test]: https://github.com/battleguard/zomboid-game-patches/blob/main/tests/native/lemons-and-limes.lua
