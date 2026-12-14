local options
local multiplayer = false
local dedicated = false

package.preload["PZAPI/ModOptions"] = function()
    PZAPI = { ModOptions = {} }
    function PZAPI.ModOptions:create()
        options = {}
        function options:addTickBox(id, _, value)
            self[id] = { getValue = function(option) return option.value end, value = value }
        end
        function options:addTitle() end
        function options:addDescription() end
        function options:addSlider(id, name, _, _, _, value)
            self:addTickBox(id, name, value)
        end
        function options:getOption(id) return self[id] end
        return options
    end
    function PZAPI.ModOptions:getOptions() return options end
    function PZAPI.ModOptions:load() end
end

package.preload["TimedActions/ISAddItemInRecipe"] = function()
    ISAddItemInRecipe = {
        complete = function(action)
            action.calls = action.calls + 1
            action.usedItem.hunger = action.after
            return action.succeeded
        end,
    }
end

function isClient() return multiplayer end
function isServer() return dedicated end
require "ZomboidGamePatches/fixes/lemons-and-limes"

local function check(case)
    local fruit = {
        hunger = case.before or -0.03,
        getFullType = function() return case.fruitType or "Base.Lemon" end,
        isSpice = function() return case.spice ~= false end,
        getHungChange = function(self) return self.hunger end,
        setHungChange = function(self, value) self.hunger = value end,
        getContainer = function(self) return self.container end,
    }
    local equipped = fruit
    if case.contained ~= false then
        fruit.container = { Remove = function(_, item)
            assert(item == fruit and not equipped)
            item.container = nil
        end }
    end
    local action = {
        usedItem = fruit, after = case.after, calls = 0, succeeded = case.succeeded ~= false,
        character = { removeFromHands = function(_, item) assert(item == equipped); equipped = nil end },
    }
    assert(ISAddItemInRecipe.complete(action) == action.succeeded)
    assert(action.calls == 1)
    assert(fruit.hunger == case.expected)
    assert((fruit.container ~= nil) == (case.retained == true))
end

check { after = 0.01, expected = 0 }
check { fruitType = "Base.Lime", after = 0.03, expected = 0 }
check { after = 0, expected = 0, contained = false }
check { after = 0/0, expected = 0, contained = false }
check { before = -0.10, after = -0.05, expected = -0.05, retained = true }
check { after = -0.03, expected = -0.03, retained = true }
check { fruitType = "Base.Salt", after = 0.01, expected = 0.01, retained = true }
check { spice = false, after = 0.01, expected = 0.01, retained = true }
check { succeeded = false, after = 0.01, expected = 0.01, retained = true }

options["lemons-and-limes"].value = false
check { after = 0.01, expected = 0.01, retained = true }
options["lemons-and-limes"].value = true
options.enabled.value = false
check { after = 0.01, expected = 0.01, retained = true }
options.enabled.value = true
check { after = 0.01, expected = 0 }

multiplayer = true
check { after = 0.01, expected = 0.01, retained = true }
multiplayer = false
dedicated = true
check { after = 0.01, expected = 0.01, retained = true }
