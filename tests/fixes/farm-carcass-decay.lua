local function list(entries)
    return { size = function() return #entries end, get = function(_, i) return entries[i + 1] end }
end

Events = {}
local callbacks = {}
for _, name in ipairs({ "OnLoadedMapZones", "LoadGridsquare", "OnDeadBodySpawn", "OnTick" }) do
    Events[name] = { Add = function(callback) callbacks[name] = callback end }
end

local enabled = true
local weights = { ["farm-fresh"] = 5, ["farm-stale"] = 10, ["farm-skeleton"] = 75 }
local options = { getOption = function(_, id)
    return { getValue = function()
        if weights[id] ~= nil then return weights[id] end
        return enabled
    end }
end }
PZAPI = { ModOptions = { getOptions = function() return options end } }
package.preload["ZomboidGamePatches/settings"] = function() end
package.preload["Definitions/animal/ButcheringUtil"] = function()
    function setAnimalBodyData(_, data) data.vanilla = true end
end
package.preload["TimedActions/Animals/ISKillAnimal"] = function()
    ISKillAnimal = { kill = function(self) self.animal.health = 0 end }
end

local now, roll, worldDays = 2, 80, 61
local rolls = 0
function isClient() return false end
function isServer() return false end
function ZombRand(limit)
    assert(roll >= 0 and roll < limit)
    rolls = rolls + 1
    return roll
end
function ZombRandFloat(low, high) return (low + high) / 2 end
function getGameTime()
    return {
        getWorldAgeHours = function() return now end,
        getWorldAgeDaysSinceBegin = function() return worldDays end,
    }
end
function instanceof(body, name) return body.class == name end
SandboxVars = { HoursForCorpseRemoval = 240 }

local function ranch(x, seen)
    return {
        seen = seen,
        getType = function() return "Ranch" end,
        getX = function() return x end,
        getY = function() return 0 end,
        getZ = function() return 0 end,
        getWidth = function() return 16 end,
        getHeight = function() return 16 end,
        getHoursSinceLastSeen = function(self) return now - self.seen end,
    }
end

local unvisited, visited = ranch(0, 0), ranch(40, 2)
function getWorld()
    return { getMetaGrid = function() return { getZones = function() return list({ unvisited, visited }) end } end }
end

local function animal(x, health, attacker, roadKill)
    return {
        health = health,
        getX = function() return x end,
        getY = function() return 1 end,
        getZ = function() return 0 end,
        getHealth = function(self) return self.health end,
        getAttackedBy = function() return attacker end,
        isRoadKill = function() return roadKill end,
    }
end

local spawned = animal(1, 0)
local older = animal(2, 0)
local playerKill = animal(1, 0, {})
local slaughter = animal(1, 1)
local roadKill = animal(1, 0, nil, true)
local outside = animal(20, 0)
local oldFarm = animal(41, 0)
local lateDeath = animal(1, 1)
function getCell()
    return { getAnimals = function()
        return list({ spawned, older, playerKill, slaughter, roadKill, outside, oldFarm, lateDeath })
    end }
end

local function square(x, bodies)
    return {
        getX = function() return x end,
        getY = function() return 1 end,
        getZ = function() return 0 end,
        getStaticMovingObjects = function() return list(bodies or {}) end,
    }
end

require "ZomboidGamePatches/fixes/farm-carcass-decay"
local deathTimeKey = "ZomboidGamePatches.ranchDeathTime"
local function bodyData(source)
    local data = {}
    setAnimalBodyData(source, data)
    assert(data.vanilla)
    return data
end

callbacks.OnLoadedMapZones()
callbacks.LoadGridsquare(square(1))
assert(not bodyData(spawned)[deathTimeKey])
ISKillAnimal.kill({ animal = slaughter })
unvisited.seen = 2
callbacks.LoadGridsquare(square(1))
local data = bodyData(spawned)
assert(math.abs((now - data[deathTimeKey]) - 81) < 0.001)
roll = 40
assert(math.abs((now - bodyData(older)[deathTimeKey]) - 44) < 0.001)
assert(not bodyData(spawned)[deathTimeKey] and rolls == 2, "Roll once per ranch death")
callbacks.LoadGridsquare(square(41))
lateDeath.health = 0
callbacks.LoadGridsquare(square(1))
for _, source in ipairs({ playerKill, slaughter, roadKill, outside, oldFarm, lateDeath }) do
    assert(not bodyData(source)[deathTimeKey], "Only the initial ranch deaths should age")
end

local function sampleAge(days, result)
    worldDays, roll = days, result
    unvisited.seen = 0
    callbacks.OnLoadedMapZones()
    unvisited.seen = 2
    callbacks.LoadGridsquare(square(1))
    return now - bodyData(spawned)[deathTimeKey]
end

for _, expected in ipairs({
    { 61, 30, 45, 25, 0 }, { 170, 15, 25, 32, 28 }, { 189, 13, 21, 34, 32 }, { 249, 5, 10, 38, 47 },
    { 360, 5, 10, 10, 75 }, { 730, 5, 10, 10, 75 },
}) do
    local bands = { 0, 0, 0, 0 }
    for result = 0, 99 do
        local age = sampleAge(expected[1], result)
        local band = age < 12 and 1 or (age < 50 and 2 or (age < 120 and 3 or 4))
        assert(band ~= 3 or (age >= 60 and age < 120), "Rotten animals must still be butcherable")
        assert(band ~= 4 or (age >= 120 and age < 180), "Skeletons should spawn in the first skeleton stage")
        bands[band] = bands[band] + 1
    end
    for band = 1, 4 do
        assert(bands[band] == expected[band + 1], "Wrong carcass age weights for day " .. expected[1])
    end
end

weights["farm-fresh"], weights["farm-stale"], weights["farm-skeleton"] = 20, 30, 40
assert(sampleAge(360, 19) < 12)
assert(sampleAge(360, 20) == 44 and sampleAge(360, 49) == 44)
assert(sampleAge(360, 50) == 81 and sampleAge(360, 59) == 81)
assert(sampleAge(360, 60) > 120 and sampleAge(730, 99) > 120)

weights["farm-fresh"], weights["farm-stale"], weights["farm-skeleton"] = 60, 60, 60
assert(sampleAge(360, 59) < 12 and sampleAge(360, 60) == 44)
assert(sampleAge(360, 119) == 44 and sampleAge(360, 120) > 120)
assert(sampleAge(360, 179) > 120)

weights["farm-fresh"], weights["farm-stale"], weights["farm-skeleton"] = 0, 0, 0
assert(sampleAge(360, 0) == 81 and sampleAge(360, 99) == 81)

local body = {
    class = "IsoDeadBody", deathTime = now,
    isAnimal = function() return true end,
    getSquare = function() return square(1) end,
    getModData = function() return data end,
    setDeathTime = function(self, value) self.deathTime = value end,
}
callbacks.OnDeadBodySpawn(body)
assert(body.deathTime == now, "The constructor still owns the initial timestamp")
callbacks.OnTick()
assert(body.deathTime == data[deathTimeKey])
body.deathTime = now
callbacks.LoadGridsquare(square(1, { body }))
callbacks.OnTick()
assert(body.deathTime == data[deathTimeKey], "Restore the timestamp when a saved corpse streams in")
enabled = false
body.deathTime = now
callbacks.LoadGridsquare(square(1, { body }))
callbacks.OnTick()
assert(body.deathTime == now, "Disabling the setting preserves vanilla handling")
