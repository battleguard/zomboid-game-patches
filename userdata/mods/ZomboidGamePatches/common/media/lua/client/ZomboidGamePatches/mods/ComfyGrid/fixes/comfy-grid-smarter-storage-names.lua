local mods = getActivatedMods()
if not mods:contains("ComfyGrid") or not mods:contains("SmarterStorageV2") then return end

require "ZomboidGamePatches/settings"
require "ComfyGrid/Model/ContainerName"
local ContainerData = require "SmarterStorageContainerData"
if not ContainerData or not ContainerData.get then return end

local names = ComfyGrid.Model.ContainerName
local options = PZAPI.ModOptions:getOptions("ZomboidGamePatches")
local master = options:getOption("enabled")
local enabled = options:getOption("comfy-grid-smarter-storage-names")
local titleFor = names.titleFor

function names.titleFor(inventory)
    if inventory and master:getValue() and enabled:getValue() then
        local data = ContainerData.get(inventory, false)
        local name = data and data.SmarterStorage_Name
        if type(name) == "string" and name ~= "" then return name end
    end
    return titleFor(inventory)
end

for _, option in ipairs({ master, enabled }) do
    local onChangeApply = option.onChangeApply
    option.onChangeApply = function(self, value)
        if onChangeApply then onChangeApply(self, value) end
        names.invalidateNames()
    end
end
