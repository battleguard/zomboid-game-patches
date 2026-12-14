# Zomboid Game Patches

- Put each fix in its own Lua file at `userdata/mods/ZomboidGamePatches/common/media/lua/<context>/ZomboidGamePatches/fixes/<slug>.lua`. Choose `client`, `server` or `shared` based on where the fix runs.
- Put fixes for another mod at `userdata/mods/ZomboidGamePatches/common/media/lua/<context>/ZomboidGamePatches/mods/<mod-id>/fixes/<slug>.lua`. Use the target mod's ID and install the fix only when the target mod is active. Keep fix slugs unique across both layouts.
- Add `tests/fixes/<slug>.lua` and `docs/fixes/<slug>.md` with each fix. Link completed fixes from `docs/index.md`.
- Add shared helpers when two fixes need the same behavior. Keep them in a sibling `helpers/` directory under the narrowest Lua context that works.
- Document the symptom, reproduction steps, change, tested game build and regression coverage. Check vanilla behavior before changing it.
- Run the suite in the README. Validate engine-dependent behavior against an isolated Build 42 game and record what was observed.
- Keep game binaries, saves, credentials and local configuration out of the repository.
