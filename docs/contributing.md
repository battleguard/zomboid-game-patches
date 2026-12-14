---
title: Adding a fix
---

[Fix catalog](./)

Give the Lua fix, test and documentation page the same filename stem, such as
`lemons-and-limes`.

| File | Contents |
| --- | --- |
| `userdata/mods/ZomboidGamePatches/common/media/lua/<context>/ZomboidGamePatches/fixes/<slug>.lua` | One fix. Choose the client, server or shared context. |
| `tests/fixes/<slug>.lua` | Assertions that reproduce the bug and verify the corrected behavior. |
| `docs/fixes/<slug>.md` | Symptom, reproduction steps, fix, game build and verification. |

## Fixes for other mods

Place a patch for another mod at
`userdata/mods/ZomboidGamePatches/common/media/lua/<context>/ZomboidGamePatches/mods/<mod-id>/fixes/<slug>.lua`.
Use the target's mod ID from `mod.info`. Check that it is active before loading
its modules or installing the patch. Keep the fix slug unique and use the same
`tests/fixes/<slug>.lua` and `docs/fixes/<slug>.md` layout.

## Tests and options

Each Lua regression runs in a fresh Lua 5.1 runtime. Use `require` to load the fix,
for example `require("ZomboidGamePatches/fixes/lemons-and-limes")`.
Define only the game API substitutes the test needs. Check engine-dependent
behavior separately in an isolated Build 42 game and record the result.

Give each gameplay fix its own checkbox under **Options → Mods → Zomboid Game
Patches**. Client fixes use the options registered in `ZomboidGamePatches/settings.lua`.
Check the master switch and the fix's checkbox when the action runs so players
can apply changes in game. Verify that disabling either switch restores vanilla
behavior. Document where the setting applies if the fix is single-player only.

Keep new logic with its fix. When a second fix needs the same behavior, move
that code to a helper in `ZomboidGamePatches/helpers/` under the appropriate Lua context.

Update the fix catalog after the fix and regression test are ready.
