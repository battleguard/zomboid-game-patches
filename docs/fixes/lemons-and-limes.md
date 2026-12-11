---
title: Lemons and limes
layout: fix
---

**Build tested:** Project Zomboid 42.22.2, single-player.

A lemon or lime can stay in inventory after its last use as seasoning. Its
Hunger turns positive and its encumbrance goes negative. With the mod enabled,
the recipe keeps the seasoning and the depleted fruit disappears.

## In-game comparison

Both clips use a lemon with 1 Hunger point left and the normal stir-fry
timed action in Build 42.22.2. Watch the lemon in the inventory on the left.

### Vanilla

The lemon starts at **−1 Hunger**. After seasoning, the same item stays in
inventory with red **+3 Hunger** and negative encumbrance. The tooltip shows
**−0.05** encumbrance and the raw weight is about **−0.06**.

<video controls playsinline preload="none" width="1600" height="900" poster="media/lemons-and-limes/vanilla-before.png?v=gameplay" aria-label="Vanilla lemon tooltip before and after seasoning">
  <source src="media/lemons-and-limes/vanilla.mp4?v=gameplay" type="video/mp4">
  <a href="media/lemons-and-limes/vanilla.mp4?v=gameplay">Download the vanilla replay</a>
</video>

<figure>
  <a href="media/lemons-and-limes/vanilla-before.png?v=gameplay"><img src="media/lemons-and-limes/vanilla-before.png?v=gameplay" width="1600" height="900" loading="lazy" alt="Vanilla gameplay with the unspent lemon selected in the inventory"></a>
  <figcaption><strong>Before seasoning.</strong> The selected lemon shows green −1 Hunger and 0.02 encumbrance.</figcaption>
</figure>

<figure>
  <a href="media/lemons-and-limes/vanilla-after.png?v=gameplay"><img src="media/lemons-and-limes/vanilla-after.png?v=gameplay" width="1600" height="900" loading="lazy" alt="Vanilla gameplay with the depleted lemon still in the inventory"></a>
  <figcaption><strong>After seasoning in vanilla.</strong> The same lemon remains in inventory with red +3 Hunger and negative encumbrance.</figcaption>
</figure>

### Patched

The same action seasons the stir-fry. The lemon reaches zero Hunger and zero
weight, then disappears from inventory.

<video controls playsinline preload="none" width="1600" height="900" poster="media/lemons-and-limes/patched-after.png?v=gameplay" aria-label="Patched lemon is removed after seasoning">
  <source src="media/lemons-and-limes/patched.mp4?v=gameplay" type="video/mp4">
  <a href="media/lemons-and-limes/patched.mp4?v=gameplay">Download the patched replay</a>
</video>

<figure>
  <a href="media/lemons-and-limes/patched-after.png?v=gameplay"><img src="media/lemons-and-limes/patched-after.png?v=gameplay" width="1600" height="900" loading="lazy" alt="Patched gameplay showing the seasoned stir-fry in the inventory with the lemon gone"></a>
  <figcaption><strong>After seasoning with the patch.</strong> The stir-fry lists lemon as seasoning and the depleted fruit is gone from the inventory.</figcaption>
</figure>

## Affected recipes

The shared seasoning code can push any partially used seasoning past zero when
a recipe asks for more than the ingredient has left. For lemon and lime, hot
drinks request 2 Hunger points, stir-fry requests 5, and soup requests 10.

The patch covers lemon and lime across recipes that use the normal
add-ingredient action in single-player. It lets the action season the dish,
sets an invalid remainder to zero, and removes the depleted fruit if it is
still in inventory. Stir-fry is the example used in the clips and regression
cases.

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

### Proposed Java fix for the game

In `zombie.scripting.objects.EvolvedRecipe.useSpice(Food, ...)`, check the
remaining Hunger before adding the spice to the dish. Clamp both the amount
removed from the ingredient and the amount credited to the dish. This keeps
the existing rotten-food and cooking-skill adjustments within the amount
actually consumed. Use the existing item-removal and sync path at depletion.

```java
// Before recording the spice on the dish.
float remaining = -usedSpice.getHungChange();
if (!(remaining > 0.0f)) return;

// After the existing rotten-food adjustment to usedHunger.
realUsedHunger = Math.min(realUsedHunger, remaining);
usedHunger = Math.min(usedHunger, realUsedHunger);
// Existing nutrition and mood calculations use these clamped values.

// Replace the final Hunger update and depletion check.
usedSpice.setHungChange(realUsedHunger - remaining);
if (realUsedHunger == remaining) {
    usedSpice.UseAndSync();
}
```

`UseAndSync()` calls `Food.setCurrentUses()`. When raw Hunger is already zero,
the current food branch can pass `0.0f` to `consumeHunger()`, which divides by
raw Hunger. Guard that branch so the existing item-use code can remove the
zero-use item normally.

```java
// Food.setCurrentUses(int newUses), after clamping newUses to zero or higher.
if (getBaseHunger() == 0.0f) {
    super.setCurrentUses(newUses);
} else if (getHungChange() != 0.0f) {
    consumeHunger((getCurrentUses() - newUses) / 100.0f);
}
```

This is a proposed upstream change. The recordings and test results below
verify the Lua mod on the released game build.

## Reproduction and regression test

1. In single-player, prepare two separate stir-fries with a regular ingredient.
2. Use a fresh lemon to season a hot drink, then the first stir-fry. The recipe
   portions should leave 3 Hunger points of lemon.
3. Add the remainder to the other stir-fry. Repeat with a lime.

For the exact recording case, start with a partially used lemon at
`getHungChange() == -0.01` and add it to a fresh prepared stir-fry. The
[in-game regression test][native-test] sets that value directly for a
repeatable run.

The regression test checks both fruits at their full
Hunger value and with 3, 1, and half a point left. A full fruit should have
5 points left and stay in inventory. Each smaller remainder should reach
zero and disappear, while the dish keeps the seasoning.

## Observed on Build 42.22.2

Both full-fruit cases passed in the unpatched game. All six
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
