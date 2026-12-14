---
title: Farm carcass decay
layout: fix
---

## Build 42.22.2 behavior

In a world more than 60 days past the start of the apocalypse, the generator
can create ranch livestock with zero health. The animal dies when the ranch
loads, and `IsoDeadBody` records the current world time as the time of death.
This makes a carcass discovered on an old world start at zero hours of decay.
Freshly killed animals use the same corpse constructor.

Vanilla ground butchering already reads the carcass's age and rot stage. It
reduces the meat yield after 12 hours and produces rotten meat once the
carcass has reached a rotten stage. A non-rotten older carcass can produce
fresh, stale, or rotten meat depending on the cut's shelf life and the age roll.

## When ranch animals spawn dead

This roll runs when an unvisited ranch first generates livestock. Its clock is
the time since the apocalypse, including the sandbox setting of the same name.
Each configured starting month contributes 30 days. **Animal Spawn Chance**
controls whether livestock spawn in the first place.

| Days since the apocalypse | Females and their accompanying young | Males |
| --- | --- | --- |
| Up to and including 60 days | 0% from this roll | 0% from this roll |
| Day 61 | 1 in 129 | 1 in 189 |
| Day 189 | Always dead | 1 in 61 |
| Day 249 onward | Always dead | Always dead |

`RandomizedRanchBase.randomizeRanch` rolls one chance in `190 - wholeDays`
for females and `250 - wholeDays` for males, with the denominators clamped
at zero. The random draw returns zero whenever the denominator is 1 or less,
so the guarantees start on days **189** and **249**.

## Vanilla decay after death

The table uses the default **216-hour Corpse Removal** setting. The animal
decay stage advances every `Corpse Removal ÷ 4` game hours. Its clock starts
when the corpse is created.

| Time since death | Animal carcass when picked up |
| --- | --- |
| 0–24 hours | Fresh |
| Over 24 to under 54 hours | Stale |
| 54 to under 108 hours | Rotten |
| 108 hours | Becomes a skeleton and loses its butcherable parts |

Ground butchering has a separate meat-age roll. Chicken, steak, pork chops,
and mutton chops are stale at 2 days of item age and rotten at 4 days. The
game rolls an integer item age from zero up to, but excluding, the whole
number of carcass hours divided by 10.

| Time since death | Ground-butchering result for those cuts |
| --- | --- |
| Over 12 hours | Meat yield starts dropping |
| 30 hours | Earliest stale roll |
| 50 hours | Earliest rotten roll |
| 54 hours | The carcass reaches stage 1 and the rotten-meat path takes over |

Skeletons use **Gather Bones**. Each recovered bone item awards the animal's
normal per-item Butchering XP. The skull is added separately and awards no XP.

These thresholds come from `IsoDeadBody.updateAnimalRotting`,
`IsoDeadBody.getInitialItemAge`, and `ButcheringUtil` in Build 42.22.2.

## Patch

Keep the ranch generator's live/dead roll. For an animal known to have spawned
dead, roll its time since death once and let the engine age the carcass.
The following odds apply after the vanilla death roll. Carcass condition
uses the default Corpse Removal setting. The game still rolls meat age
separately, so a stale carcass can yield fresh meat.

| Days since the apocalypse | Fresh carcass (default) | Stale carcass (default) | Rotten carcass (default) | Skeleton (default) |
| --- | ---: | ---: | ---: | ---: |
| Day 61 | 30% | 45% | 25% | 0% |
| Day 189 | 13% | 21% | 34% | 32% |
| Day 249 | 5% | 10% | 38% | 47% |
| Day 360 onward | 5% | 10% | 10% | 75% |

Fresh and stale odds taper until day 249. Skeleton odds rise to 75% at
one year (day 360) and stay there. Rotten carcasses take the remaining share.
For an overall outcome, multiply its share by the vanilla chance of spawning
dead. On day 189, females have a 32% skeleton chance. Males have a 1-in-61
chance of spawning dead, so they have about a 0.52% skeleton chance and a
98.36% chance of spawning alive.

The hour ranges scale with the corpse removal setting. Recent rolls stay
within the first 12 hours. Stale rolls stay before carcass rot and below
50 hours, the point where common cuts can roll rotten. Rotten rolls land in
decay stage 1. Skeleton rolls land in stage 2. With shorter corpse removal
times, the stale band can produce fresh carcasses.

The ranch generator changes an unvisited zone's state before the chunk's Lua
load event. The patch records those unvisited zones after loading the save's
map data. At the first generation of each ranch, it marks only livestock that
are already at zero health. It excludes animals marked by the slaughter action,
animals with an attacker, and roadkill. Later deaths and previously visited
ranches follow vanilla handling.

The corpse-spawn event fires before the constructor finishes assigning the time
of death. The patch records the rolled timestamp in the carcass's mod data and
applies it on the next game tick. It restores that timestamp when a marked
carcass streams back in. The game then computes decay and butchering yields.

In single-player, open **Options → Mods → Zomboid Game Patches**. Use
**Farm carcass decay** to toggle the patch and **Farm carcass odds at one year**
to tune fresh, stale, and skeleton odds for animals that spawn dead. Rotten
gets the remaining percentage. For example, 20% fresh, 30% stale, and 40%
skeleton leave 10% rotten. If the three values total more than 100, the game
scales them down proportionally and uses 0% rotten. Set all three to zero for
100% rotten at one year.

Fresh and stale reach their configured values on day 249 and skeleton reaches
its configured value on day 360, before any proportional scaling. Changes apply
to future spawns. The patch skips aging rolls when corpse removal is disabled,
since that setting also disables the vanilla decay update.

## Vanilla control and age probe

At the chicken ranch near `(13958, 3552)`, with the world set ten months after
the apocalypse and Animal Spawn Chance set to Always, three naturally spawned
carcasses started at zero hours since death. The probe kept one as a control
and backdated the other two. Corpse Removal was set to 240 hours.

| Assigned age | Engine decay stage | One chicken meat sample |
| --- | --- | --- |
| 0 hours | 0 | Fresh, age 0 days |
| 48 hours | 0 | Fresh, age 1 day |
| 90 hours | 1 | Rotten, age 6 days |

The probe used the game's meat-aging helper on a sample item. The 48-hour
sample shows why an older carcass can still yield fresh meat.

## Patched regression on Build 42.22.2

The isolated one-year run used an expanded 24-hen ranch at the same coordinates.
The age rolls produced 16 skeletons, 3 rotten carcasses, and 5 fresh carcasses.
Ground butchering the eight carcasses yielded three rotten and five fresh
poultry items. In the same pen, the normal slaughter action produced one
untagged carcass at zero hours of decay and yielded fresh poultry.

**Gather Bones** on a naturally aged skeleton awarded 1.75 Butchering XP.

In a separate one-year run, the fixture applied the in-game sliders and
reloaded them from the profile. With fresh and stale both set to 0% and
skeleton set to 100%, all 24 ranch carcasses were skeletons. The
player-slaughtered control still yielded fresh poultry.

The [native fixture][native-test] exercises ranch generation, normal slaughter,
and the ground-butcher completion routine. The [Lua regression][lua-test]
checks all 100 default rolls at several world ages, including the one-year cap,
and checks custom settings above and below a 100% total.
It also covers attacker-marked deaths, roadkill, already visited farms and
restoring a tagged carcass timestamp on chunk load. Save reload and the butcher
hook still need a native check.

[native-test]: https://github.com/battleguard/zomboid-game-patches/blob/main/tests/native/farm-carcass-decay.lua
[lua-test]: https://github.com/battleguard/zomboid-game-patches/blob/main/tests/fixes/farm-carcass-decay.lua
