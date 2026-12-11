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

In Build 42.22.2, the shared seasoning code can push a partially used ingredient
past zero. Positive Hunger gives the fruit negative calculated weight. Any recipe
that uses this code can hit the bug when it asks for more than the ingredient
has left. For both lemon and lime, hot drinks ask for 2 Hunger points, stir-fry
asks for 5, and soup asks for 10.

The patch covers lemon and lime across recipes that use the normal
add-ingredient action in single-player. It lets the action season the dish,
sets an invalid remainder to zero, and removes the depleted fruit if it is
still in inventory. The recordings and regression cases use stir-fry as a
repeatable example.

## See the tooltip change

Both clips use a lemon with 1 Hunger point left and the normal stir-fry
timed action in Build 42.22.2. The replay pins the game's inventory tooltip
and shows the item's raw values above it.

### Vanilla

The lemon starts at **−1 Hunger**. After seasoning, the same item stays in
inventory with red **+3 Hunger** and negative encumbrance. The tooltip shows
**−0.05** encumbrance and the raw weight is about **−0.06**.

<video controls playsinline preload="none" width="680" poster="media/lemons-and-limes/vanilla-before.png" aria-label="Vanilla lemon tooltip before and after seasoning">
  <source src="media/lemons-and-limes/vanilla.mp4" type="video/mp4">
  <a href="media/lemons-and-limes/vanilla.mp4">Download the vanilla replay</a>
</video>

![Before seasoning, the lemon tooltip shows green −1 Hunger and 0.02 encumbrance](media/lemons-and-limes/vanilla-before.png)

![After seasoning, the same lemon tooltip shows red +3 Hunger and −0.05 encumbrance](media/lemons-and-limes/vanilla-after.png)

### Patched

The same action seasons the stir-fry. The lemon reaches zero Hunger and zero
weight, then disappears from inventory.

<video controls playsinline preload="none" width="680" poster="media/lemons-and-limes/patched-after.png" aria-label="Patched lemon is removed after seasoning">
  <source src="media/lemons-and-limes/patched.mp4" type="video/mp4">
  <a href="media/lemons-and-limes/patched.mp4">Download the patched replay</a>
</video>

![The depleted lemon is removed and the stir-fry keeps the seasoning](media/lemons-and-limes/patched-after.png)

## How the code works

The game stores Hunger in hundredths. A stir-fry asks for `0.05` from a
lemon with `-0.01` left. Vanilla caps how much nutrition it transfers, but
uses the full recipe portion when updating the fruit. This simplified trace
shows the value crossing zero before the engine tries to consume it.

```lua
local hunger = -0.01
local portion = 0.05
hunger = hunger + portion -- +0.04 before vanilla's final use step
```

The final use step still sees a positive value with uses remaining. In this
replay the lemon ends up at `+0.03`. The mod wraps the normal action and
checks whether it changed the lemon or lime to a depleted or invalid state.
This is the cleanup from the Lua patch, with the settings and item checks
omitted for brevity.

```lua
local before = fruit:getHungChange()
local completed = complete(self) -- season the dish through the normal action
local after = fruit:getHungChange()

-- A value unequal to itself is NaN, an invalid numeric result.
if completed and after ~= before and (after >= 0 or after ~= after) then
    fruit:setHungChange(0)
    local container = fruit:getContainer()
    if container then
        self.character:removeFromHands(fruit)
        container:Remove(fruit)
    end
end
```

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

## Player reports

- A player reproduced a **−1 to +2 Hunger** change and negative encumbrance
  with a lemon in an unmodded Build 42.21.0 stir-fry and posted before and
  after screenshots. [Steam Bug Reports](https://steamcommunity.com/app/108600/discussions/6/586188069723600362/)
- A player reported that depleted seasoning remained usable in unmodded
  Build 42.14.1 and that a lemon's weight went negative. The thread also reports
  the issue when seasoning soup. [The Indie Stone forums](https://theindiestone.com/forums/topic/92421-42141-food-as-seasoning-not-vanish-when-all-used/)

[Lua patch][patch] · [Lua regression test][lua-test] · [In-game test fixture][native-test]

[patch]: https://github.com/battleguard/zomboid-game-patches/blob/main/userdata/mods/ZomboidGamePatches/common/media/lua/client/ZomboidGamePatches/fixes/lemons-and-limes.lua
[lua-test]: https://github.com/battleguard/zomboid-game-patches/blob/main/tests/fixes/lemons-and-limes.lua
[native-test]: https://github.com/battleguard/zomboid-game-patches/blob/main/tests/native/lemons-and-limes.lua
