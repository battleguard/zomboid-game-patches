require "TimedActions/ISAddItemInRecipe"
require "ZomboidGamePatches/settings"

local options = PZAPI.ModOptions:getOptions("ZomboidGamePatches")
local enabled = options:getOption("enabled")
local fixEnabled = options:getOption("lemons-and-limes")
local citrus = { ["Base.Lemon"] = true, ["Base.Lime"] = true }
local complete = ISAddItemInRecipe.complete

function ISAddItemInRecipe:complete()
    local fruit = self.usedItem
    if isClient() or isServer() or not enabled:getValue() or not fixEnabled:getValue()
        or not fruit or not citrus[fruit:getFullType()] or not fruit:isSpice() then
        return complete(self)
    end

    local before = fruit:getHungChange()
    local completed = complete(self)
    local after = fruit:getHungChange()

    -- Vanilla can overshoot zero or produce NaN when consuming the last use.
    if completed and after ~= before and (after >= 0 or after ~= after) then
        fruit:setHungChange(0)
        local container = fruit:getContainer()
        if container then
            self.character:removeFromHands(fruit)
            container:Remove(fruit)
        end
    end
    return completed
end
