---
title: Smarter Storage names in Comfy Grid
layout: fix
---

With Smarter Storage V2 and Comfy Grid enabled, right-click a nearby storage
container's icon, choose **Edit**, enter a **Name**, and apply it. The container
can still show its default type in Comfy Grid after Smarter Storage saves the name.

The patch reads existing and newly saved names through Smarter Storage V2's
container accessor, including separate names for compartments in the same
piece of furniture. Comfy Grid's normal inventory refresh updates the title
after an edit or reset. Unlabeled containers use the original title lookup.
Comfy Grid gives a vanilla custom name priority when one already exists.

Both mods must be active. The patch is enabled by default and can be turned off
under **Options → Mods → Zomboid Game Patches**.

## Code snippets

Check the active mod IDs before loading either mod's Lua modules.
[View the Lua implementation on GitHub][patch].

```lua
local mods = getActivatedMods()
if not mods:contains("ComfyGrid") or not mods:contains("SmarterStorageV2") then return end
```

Read the saved name through Smarter Storage's accessor. Passing `false`
requests a read without creating compartment data.

```lua
local titleFor = names.titleFor

function names.titleFor(inventory)
    if inventory and master:getValue() and enabled:getValue() then
        local data = ContainerData.get(inventory, false)
        local name = data and data.SmarterStorage_Name
        if type(name) == "string" and name ~= "" then return name end
    end
    return titleFor(inventory)
end
```

## Verification

In an isolated Build 42.22.2 world with Comfy Grid 1.12.0, a native probe used
a two-compartment container and real Comfy Grid headers. The unpatched header
showed **Fridge**. With the patch active, it showed the existing label
**Saved Produce**, then **Fresh Produce** after a Smarter Storage write and
loot inventory refresh. Clearing the label and refreshing the loot inventory
restored **Fridge**. The freezer retained **Saved Produce**. The probe invoked
the write and clear operations through Lua.
Separate isolated starts with only Comfy Grid or only Smarter Storage V2
confirmed that the compatibility code stayed inactive.

The [Lua 5.1 regression][lua-test] checks each mod on its own, saved names,
compartment lookup, rename, reset, fallback, and both options.

[patch]: https://github.com/battleguard/zomboid-game-patches/blob/main/userdata/mods/ZomboidGamePatches/common/media/lua/client/ZomboidGamePatches/mods/ComfyGrid/fixes/comfy-grid-smarter-storage-names.lua
[lua-test]: https://github.com/battleguard/zomboid-game-patches/blob/main/tests/fixes/comfy-grid-smarter-storage-names.lua
