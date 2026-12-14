local patch = "ZomboidGamePatches/mods/ComfyGrid/fixes/comfy-grid-smarter-storage-names"
local active = {}
function getActivatedMods()
    return { contains = function(_, id) return active[id] == true end }
end

package.preload["ComfyGrid/Model/ContainerName"] = function()
    error("Comfy Grid should not be loaded unless both mods are active")
end
package.preload["SmarterStorageContainerData"] = function()
    error("Smarter Storage should not be loaded unless both mods are active")
end

for _, id in ipairs({ "ComfyGrid", "SmarterStorageV2" }) do
    active = { [id] = true }
    require(patch)
    package.loaded[patch] = nil
end

active = { ComfyGrid = true, SmarterStorageV2 = true }
local master = { value = true, getValue = function(self) return self.value end }
local enabled = { value = true, getValue = master.getValue }
local settings = { enabled = master, ["comfy-grid-smarter-storage-names"] = enabled }
local generation = 0
local names = {
    titleFor = function(inventory) return inventory and inventory.defaultTitle end,
    invalidateNames = function() generation = generation + 1 end,
}
package.preload["ZomboidGamePatches/settings"] = function()
    PZAPI = { ModOptions = { getOptions = function()
        return { getOption = function(_, id) return settings[id] end }
    end } }
end
package.preload["ComfyGrid/Model/ContainerName"] = function()
    ComfyGrid = { Model = { ContainerName = names } }
end
package.preload["SmarterStorageContainerData"] = function()
    return { get = function(inventory, create)
        assert(create == false, "Display must not create or migrate data")
        return inventory.compartments and inventory.compartments[inventory.index]
    end }
end

local compartments = { { SmarterStorage_Name = "Produce" }, {} }
local fridge = { defaultTitle = "Fridge", compartments = compartments, index = 1 }
local freezer = { defaultTitle = "Freezer", compartments = compartments, index = 2 }
assert(names.titleFor(fridge) == "Fridge")
require(patch)
assert(names.titleFor(fridge) == "Produce")
assert(names.titleFor(freezer) == "Freezer")
assert(names.titleFor(nil) == nil)
assert(names.titleFor({ defaultTitle = "Floor" }) == "Floor")

compartments[2].SmarterStorage_Name = "Ice"
compartments[1].SmarterStorage_Name = "Vegetables"
assert(names.titleFor(freezer) == "Ice")
assert(names.titleFor(fridge) == "Vegetables")
compartments[1].SmarterStorage_Name = ""
assert(names.titleFor(fridge) == "Fridge")
compartments[1].SmarterStorage_Name = nil
assert(names.titleFor(fridge) == "Fridge")
assert(names.titleFor(freezer) == "Ice")

for _, option in ipairs({ master, enabled }) do
    local before = generation
    option:onChangeApply(false)
    option.value = false
    assert(generation == before + 1)
    assert(names.titleFor(freezer) == "Freezer")
    option:onChangeApply(true)
    option.value = true
    assert(generation == before + 2)
    assert(names.titleFor(freezer) == "Ice")
end
