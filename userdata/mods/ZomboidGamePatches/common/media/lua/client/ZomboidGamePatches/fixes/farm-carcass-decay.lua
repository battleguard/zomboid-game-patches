require "ZomboidGamePatches/settings"
require "Definitions/animal/ButcheringUtil"
require "TimedActions/Animals/ISKillAnimal"

local options = PZAPI.ModOptions:getOptions("ZomboidGamePatches")
local master = options:getOption("enabled")
local fix = options:getOption("farm-carcass-decay")
local freshChance = options:getOption("farm-fresh")
local staleChance = options:getOption("farm-stale")
local skeletonChance = options:getOption("farm-skeleton")
local deathTimeKey = "ZomboidGamePatches.ranchDeathTime"
local chunkSize = 8 -- Build 42's streamed chunk width in squares.
local ranchesByChunk = {}
local ranchDeaths = setmetatable({}, { __mode = "k" })
local slaughtered = setmetatable({}, { __mode = "k" })
local queued = {}

local function active()
    return not isClient() and not isServer() and master:getValue() and fix:getValue()
end

local function chunkKey(x, y)
    return x .. ":" .. y
end

local function seenCount(zone)
    return math.floor(getGameTime():getWorldAgeHours() - zone:getHoursSinceLastSeen() + 0.5)
end

local function indexUnvisitedRanches()
    ranchesByChunk = {}
    ranchDeaths = setmetatable({}, { __mode = "k" })
    slaughtered = setmetatable({}, { __mode = "k" })
    queued = {}
    if isClient() or isServer() then return end

    -- The save's zone history has been loaded, and tile streaming has not started.
    local zones = getWorld():getMetaGrid():getZones()
    for index = 0, zones:size() - 1 do
        local zone = zones:get(index)
        if zone:getType() == "Ranch" and seenCount(zone) == 0 then
            local r = { zone = zone, x = zone:getX(), y = zone:getY(), z = zone:getZ() }
            r.right = r.x + zone:getWidth()
            r.bottom = r.y + zone:getHeight()
            for x = math.floor(r.x / chunkSize), math.floor((r.right - 1) / chunkSize) do
                for y = math.floor(r.y / chunkSize), math.floor((r.bottom - 1) / chunkSize) do
                    local key = chunkKey(x, y)
                    local entries = ranchesByChunk[key] or {}
                    entries[#entries + 1] = r
                    ranchesByChunk[key] = entries
                end
            end
        end
    end
end

local function streamSquare(square)
    if not active() then return end

    local bodies = square:getStaticMovingObjects()
    for index = 0, bodies:size() - 1 do
        local body = bodies:get(index)
        if instanceof(body, "IsoDeadBody") and body:isAnimal() and body:getModData()[deathTimeKey] then
            queued[body] = true
        end
    end

    local entries = ranchesByChunk[chunkKey(math.floor(square:getX() / chunkSize), math.floor(square:getY() / chunkSize))]
    if not entries then return end
    for _, r in ipairs(entries) do
        if not r.checked and r.z == square:getZ() then
            local seen = seenCount(r.zone)
            if seen ~= 0 then
                r.checked = true
                -- In 42.22.2 the first ranch-generation attempt sets the count to two.
                if seen == 2 then
                    local animals = getCell():getAnimals()
                    for index = 0, animals:size() - 1 do
                        local animal = animals:get(index)
                        local x, y = animal:getX(), animal:getY()
                        if x >= r.x and x < r.right and y >= r.y and y < r.bottom and animal:getZ() == r.z
                            and animal:getHealth() <= 0 and not animal:getAttackedBy()
                            and not animal:isRoadKill() and not slaughtered[animal] then
                            ranchDeaths[animal] = true
                        end
                    end
                end
            end
        end
    end
end

local kill = ISKillAnimal.kill
function ISKillAnimal:kill()
    slaughtered[self.animal] = true
    return kill(self)
end

local function percent(option)
    return math.max(0, math.min(100, option:getValue()))
end

local function rollHours(stageHours, worldDays)
    -- Shift the odds from the start of ranch deaths to when every spawn is dead.
    local progress = math.max(0, math.min(1, (worldDays - 60) / (249 - 60)))
    local recent = math.floor(30 + (percent(freshChance) - 30) * progress + 0.5)
    local older = math.floor(45 + (percent(staleChance) - 45) * progress + 0.5)
    -- The game's twelve-month start adds 360 days.
    local skeletonDays = math.max(0, math.min(360 - 60, worldDays - 60))
    local skeleton = math.floor(skeletonDays * percent(skeletonChance) / (360 - 60) + 0.5)
    -- Rotten gets the remainder. If the other weights exceed 100, use their total.
    local rollTotal = math.max(100, recent + older + skeleton)
    local roll = ZombRand(rollTotal)
    if roll < recent then
        local maxHours = math.min(stageHours * 0.18, 12)
        return ZombRandFloat(maxHours / 3, maxHours)
    end
    if roll < recent + older then
        -- Common cuts can roll rotten once the corpse is 50 hours old.
        return ZombRandFloat(math.min(stageHours * 0.65, 48), math.min(stageHours * 0.95, 49))
    end
    if roll >= rollTotal - skeleton then return stageHours * ZombRandFloat(2.10, 2.75) end
    return stageHours * ZombRandFloat(1.15, 1.55)
end

local setBodyData = setAnimalBodyData
function setAnimalBodyData(animal, data)
    setBodyData(animal, data)
    if not ranchDeaths[animal] then return end
    ranchDeaths[animal] = nil
    if not active() or slaughtered[animal] or animal:getAttackedBy() or animal:isRoadKill() then return end
    local stageHours = SandboxVars.HoursForCorpseRemoval / 4
    if stageHours > 0 then
        local time = getGameTime()
        data[deathTimeKey] = time:getWorldAgeHours() - rollHours(stageHours, time:getWorldAgeDaysSinceBegin())
    end
end

local function queueBody(body)
    if active() and body:isAnimal() and body:getModData()[deathTimeKey] then queued[body] = true end
end

local function applyDeathTimes()
    for body in pairs(queued) do
        if active() and body:getSquare() then
            body:setDeathTime(body:getModData()[deathTimeKey])
        end
        queued[body] = nil
    end
end

Events.OnLoadedMapZones.Add(indexUnvisitedRanches)
Events.LoadGridsquare.Add(streamSquare)
Events.OnDeadBodySpawn.Add(queueBody)
Events.OnTick.Add(applyDeathTimes)
