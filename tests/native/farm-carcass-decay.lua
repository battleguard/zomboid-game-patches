if not getDebug() or isClient() or isServer() then return end
local marker = getFileReader("ZombiePrototype.enabled.txt", false)
if not marker then return end
marker:close()

require "DebugUIs/DebugScenarios"
require "Definitions/animal/ButcheringUtil"
require "TimedActions/Animals/ISKillAnimal"
require "TimedActions/Animals/ISGetAnimalBones"

local key = "ZomboidGamePatches.ranchDeathTime"
local ranchBodies = {}
local control
local controlName = "FarmProbePlayerKill"
local customOdds = false

local function log(message)
    print("[FarmCarcassProbe] " .. message)
end

local function observe(body)
    if not body:isAnimal() or body:getAnimalType() ~= "hen" then return end
    local sq = body:getSquare()
    if not sq or sq:getX() < 13952 or sq:getX() >= 13970 or sq:getY() < 3548 or sq:getY() >= 3566 then return end
    if body:getCustomName() == controlName then
        control = body
    else
        ranchBodies[#ranchBodies + 1] = body
    end
end

local function butcher(body, player)
    local items = player:getInventory():getItems()
    local existing = {}
    for index = 0, items:size() - 1 do existing[items:get(index)] = true end
    ButcheringUtil.butcherAnimalFromGround(body, player, true)
    local result = { fresh = 0, stale = 0, rotten = 0 }
    for index = 0, items:size() - 1 do
        local item = items:get(index)
        if not existing[item] and instanceof(item, "Food") and item:getFoodType() == "Poultry" then
            local freshness = item:isRotten() and "rotten" or (item:isFresh() and "fresh" or "stale")
            result[freshness] = result[freshness] + 1
        end
    end
    return result
end

local function run()
    local readyAt = getTimeInMillis() + 3500
    local deadline = readyAt + 12000
    local player = getPlayer()
    local function checkRanch()
        local now = getTimeInMillis()
        if (now < readyAt or #ranchBodies < 16) and now < deadline then return end
        Events.OnTickEvenPaused.Remove(checkRanch)
        local result = { fresh = 0, stale = 0, rotten = 0 }
        local counts = { recent = 0, older = 0, rotten = 0, skeleton = 0 }
        local eligible = 0
        local tagged = 0
        local skeletonCandidate
        for _, body in ipairs(ranchBodies) do
            local data = body:getModData()
            if data[key] then tagged = tagged + 1 end
            if data[key] and data.deathAge then
                if body:isAnimalSkeleton() then
                    counts.skeleton = counts.skeleton + 1
                    skeletonCandidate = skeletonCandidate or body
                    assert(not data.parts, "Skeleton still has butcherable meat")
                else
                    local band = data.animalRotStage == 1 and "rotten" or (data.deathAge >= 20 and "older" or "recent")
                    counts[band] = counts[band] + 1
                    local meat = butcher(body, player)
                    for k, v in pairs(meat) do result[k] = result[k] + v end
                end
                eligible = eligible + 1
            end
        end
        log(string.format("RANCH observed=%d tagged=%d aged=%d bands recent=%d older=%d rotten=%d skeleton=%d poultry fresh=%d stale=%d rotten=%d",
            #ranchBodies, tagged, eligible, counts.recent, counts.older, counts.rotten, counts.skeleton,
            result.fresh, result.stale, result.rotten))
        assert(#ranchBodies >= 16 and eligible == #ranchBodies and skeletonCandidate,
            "Ranch aging did not classify all spawned deaths and produce a skeleton")
        if customOdds then
            assert(counts.skeleton == #ranchBodies, "The 100% skeleton setting did not reach every ranch carcass")
        end

        local def = AnimalDefinitions.getDef("hen")
        local hen = addAnimal(getCell(), 13958, 3552, 0, "hen", def:getBreedByName("rhodeisland"), false)
        hen:setWild(false)
        hen:setCustomName(controlName)
        hen:addToWorld()
        assert(ISKillAnimal:new(player, hen):complete(), "Player slaughter did not complete")
        deadline = getTimeInMillis() + 12000
        local function checkControl()
            if (not control or control:getModData().animalRotStage == nil) and getTimeInMillis() < deadline then return end
            Events.OnTickEvenPaused.Remove(checkControl)
            assert(control, "No player-killed control carcass")
            local data = control:getModData()
            local age = getGameTime():getWorldAgeHours() - control:getDeathTime()
            assert(data[key] == nil and age < 1, "Player-killed carcass was backdated")
            assert(data.animalRotStage == 0, "Vanilla did not initialize the player-killed carcass")
            local meat = butcher(control, player)
            log(string.format("PLAYER age=%.3fh tagged=%s poultry fresh=%d stale=%d rotten=%d",
                age, tostring(data[key] ~= nil), meat.fresh, meat.stale, meat.rotten))
            assert(data[key] == nil and age < 1 and meat.fresh > 0 and meat.stale == 0 and meat.rotten == 0,
                "Player-killed animal lost freshness")
            local before = player:getXp():getXP(Perks.Butchering)
            assert(ISGetAnimalBones:new(player, skeletonCandidate):complete())
            local xp = player:getXp():getXP(Perks.Butchering) - before
            log(string.format("SKELETON butchering XP=%.2f", xp))
            assert(xp > 0, "Gathering bones did not award Butchering XP")
            log("DONE")
        end
        Events.OnTickEvenPaused.Add(checkControl)
    end
    Events.OnTickEvenPaused.Add(checkRanch)
end

local function start()
    Events.OnMainMenuEnter.Remove(start)
    local custom = getFileReader("FarmCarcassProbe.custom-odds.txt", false)
    if custom then
        custom:close()
        customOdds = true
        local values = { ["farm-fresh"] = 0, ["farm-stale"] = 0, ["farm-skeleton"] = 100 }
        local options = PZAPI.ModOptions:getOptions("ZomboidGamePatches")
        for id, value in pairs(values) do
            local option = MainOptions.instance.gameOptions:get("ZomboidGamePatches." .. id)
            assert(option and option.control, "Missing in-game slider " .. id)
            option.control:setCurrentValue(value)
            option:apply()
        end
        PZAPI.ModOptions:save()
        for id, value in pairs(values) do
            options:getOption(id):setValue(100 - value)
        end
        PZAPI.ModOptions:load()
        for id, value in pairs(values) do
            assert(options:getOption(id):getValue() == value, "Slider did not apply and reload " .. id)
        end
        log("OPTIONS applied and reloaded fresh=0 stale=0 skeleton=100")
    end
    ActiveMods.getById("currentGame"):copyFrom(ActiveMods.getById("default"))
    RanchZoneDefinitions.type.chicken.minFemaleNb = 24
    RanchZoneDefinitions.type.chicken.maxFemaleNb = 24
    RanchZoneDefinitions.type.chicken.chanceForBaby = -1
    doDebugScenarios()
    DebugScenarios.instance:launchScenario({
        name = "Farm Carcass Probe",
        startLoc = { x = 13958, y = 3552, z = 0 },
        setSandbox = function()
            SandboxVars.TimeSinceApo = 13
            SandboxVars.AnimalRanchChance = 7
            SandboxVars.HoursForCorpseRemoval = 240
            SandboxVars.Zombies = 6
            SandboxVars.ZombieConfig.PopulationMultiplier = 0
        end,
    })
end

Events.OnDeadBodySpawn.Add(observe)
Events.OnMainMenuEnter.Add(start)
Events.OnGameStart.Add(function()
    log("Now observing the chicken ranch")
    Events.OnTickEvenPaused.Add(function()
        if getGameSpeed() == 0 then setGameSpeed(1) end
    end)
    run()
end)
