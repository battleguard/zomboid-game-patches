-- Run as a client-only fixture in a controller-owned debug profile.
if not getDebug() or isClient() or isServer() then return end
local marker = getFileReader("ZombiePrototype.enabled.txt", false)
if not marker then return end
marker:close()

require "DebugUIs/DebugScenarios"
require "DebugUIs/DebugMenu/UnitTests/UnitTestsDebug"
require "DebugUIs/DebugMenu/Base/ISDebugSubPanelBase"
require "TimedActions/ISAddItemInRecipe"

local cases = {}
local resultsByMode = { Vanilla = {}, Patched = {} }
local mode = "Vanilla"
local function patchOptions()
    return PZAPI.ModOptions:getOptions("ZomboidGamePatches")
end
for _, fruit in ipairs({ "Lemon", "Lime" }) do
    for _, portion in ipairs({
        { name = "whole", before = -0.10, after = -0.05 },
        { name = "3 points left", before = -0.03, after = 0 },
        { name = "1 point left", before = -0.01, after = 0 },
        { name = "0.5 points left", before = -0.005, after = 0 },
    }) do
        cases[#cases + 1] = {
            name = fruit .. ", " .. portion.name,
            fruitType = "Base." .. fruit,
            before = portion.before,
            after = portion.after,
        }
    end
end

local function log(message)
    print("[CitrusRegression] " .. message)
end

local function stirFryRecipe()
    local recipes = getScriptManager():getAllEvolvedRecipesList()
    for i = 0, recipes:size() - 1 do
        local recipe = recipes:get(i)
        if recipe:getBaseItem() == "Base.Pan" then return recipe end
    end
    error("Stir fry recipe missing")
end

local function checkPortion(case)
    local inventory, dish, fruit
    local ok, passed, detail = pcall(function()
        local player = assert(getPlayer(), "Test character was not created")
        local recipe = stirFryRecipe()
        inventory = player:getInventory()
        dish = inventory:AddItem("Base.PanFriedVegetables")
        fruit = inventory:AddItem(case.fruitType)
        fruit:setHungChange(case.before)
        assert(recipe:getItemsCanBeUse(player, dish, nil):contains(fruit), "Fruit unavailable to recipe")

        local action = ISAddItemInRecipe:new(player, recipe, dish, fruit)
        assert(action:complete(), "Add-ingredient action did not complete")
        local after = fruit:getHungChange()
        local weight = fruit:getActualWeight()
        local present = inventory:contains(fruit)
        local spices = action.baseItem:getSpices()
        local seasoned = spices and spices:contains(case.fruitType) or false
        local matches = math.abs(after - case.after) < 0.00001
            and weight >= 0 and present == (case.after < 0) and seasoned
        local observation = string.format("Hunger %+.1f (expected %+.1f), weight %.2f, %s, %s",
            after * 100, case.after * 100, weight, present and "retained" or "removed",
            seasoned and "seasoned" or "unseasoned")
        return matches, observation
    end)

    if fruit and inventory:contains(fruit) then inventory:Remove(fruit) end
    if dish and inventory:contains(dish) then inventory:Remove(dish) end
    if not ok then return "ERROR", tostring(passed) end
    return passed and "PASS" or "FAIL", detail
end

local function runOne(index)
    local options = patchOptions()
    local master = options and options:getOption("enabled")
    local citrus = options and options:getOption("lemons-and-limes")
    local previousMaster = master and master:getValue()
    local previousCitrus = citrus and citrus:getValue()
    if master then master:setValue(mode == "Patched") end
    if citrus then citrus:setValue(mode == "Patched") end

    local ok, status, detail = pcall(checkPortion, cases[index])
    if master then master:setValue(previousMaster) end
    if citrus then citrus:setValue(previousCitrus) end
    if not ok then status, detail = "ERROR", tostring(status) end
    resultsByMode[mode][index] = { status = status, detail = detail }
    log(mode .. " " .. status .. " " .. cases[index].name .. ": " .. detail)
end

local function runAll()
    local passed = 0
    for index = 1, #cases do
        runOne(index)
        if resultsByMode[mode][index].status == "PASS" then passed = passed + 1 end
    end
    log(string.format("%s: completed %d cases, %d passed", mode, #cases, passed))
end

local CitrusPanel = ISDebugSubPanelBase:derive("CitrusRegressionPanel")

function CitrusPanel:refreshResults()
    for index, row in ipairs(self.rows) do
        local result = resultsByMode[mode][index]
        if result then
            local color = result.status == "PASS" and getCore():getGoodHighlitedColor() or getCore():getBadHighlitedColor()
            row.status.name = result.status
            row.status.r, row.status.g, row.status.b = color:getR(), color:getG(), color:getB()
            row.detail.name = result.detail
        else
            row.status.name = "Pending"
            row.status.r, row.status.g, row.status.b = 1, 1, 1
            row.detail.name = ""
        end
    end
end

function CitrusPanel:onRunOne(button)
    runOne(button.customData)
    self:refreshResults()
end

function CitrusPanel:onRunAll()
    runAll()
    self:refreshResults()
end

function CitrusPanel:onChangeMode(button)
    mode = mode == "Vanilla" and "Patched" or "Vanilla"
    button:setTitle("Mode: " .. mode)
    self:refreshResults()
end

function CitrusPanel:createChildren()
    ISPanel.createChildren(self)
    self.rows = {}
    local font = UIFont.Small
    local line = getTextManager():getFontHeight(font)
    local y = ISDebugUtils.addButton(self, "all", 10, 10, 140, line + 6,
        getText("IGUI_UnitTests_RunAllTests"), CitrusPanel.onRunAll) + 8
    local _, modeButton = ISDebugUtils.addButton(self, "mode", 160, 10, 145, line + 6,
        "Mode: " .. mode, CitrusPanel.onChangeMode)
    modeButton:setEnable(patchOptions() ~= nil)
    local runText = getText("IGUI_UnitTests_Run")
    local runWidth = getTextManager():MeasureStringX(font, runText) + 16
    for index, case in ipairs(cases) do
        ISDebugUtils.addButton(self, index, 10, y, runWidth, line + 6, runText, CitrusPanel.onRunOne)
        ISDebugUtils.addLabel(self, nil, 18 + runWidth, y + 3, case.name, font)
        local _, status = ISDebugUtils.addLabel(self, nil, 230, y + 3, "Pending", font)
        local bottom, detail = ISDebugUtils.addLabel(self, nil, 18 + runWidth, y + line + 7, "", font)
        self.rows[index] = { status = status, detail = detail }
        y = bottom + 8
    end
    self:setScrollHeight(y)
    self:refreshResults()
end

local initialiseUnitTests = UnitTestsDebug.initialise
function UnitTestsDebug:initialise()
    initialiseUnitTests(self)
    self:registerPanel("Lemons and Limes", CitrusPanel)
end

local function openPanel()
    Events.OnTickEvenPaused.Remove(openPanel)
    local window = UnitTestsDebug.OnOpenPanel()
    for _, entry in ipairs(window.panelInfo) do
        if entry.panelClass == CitrusPanel then
            window:onClick(entry.button)
            break
        end
    end
    log("Opened Lemons and Limes in Unit Tests")
end

local function start()
    Events.OnMainMenuEnter.Remove(start)
    ActiveMods.getById("currentGame"):copyFrom(ActiveMods.getById("default"))
    doDebugScenarios()
    DebugScenarios.instance:launchScenario({
        name = "Citrus Regression",
        startLoc = { x = 10654, y = 9371, z = 0 },
        setSandbox = function()
            SandboxVars.Zombies = 6
            SandboxVars.ZombieConfig.PopulationMultiplier = 0
            SandboxVars.ZombieConfig.RespawnHours = 0
        end,
    })
end

Events.OnMainMenuEnter.Add(start)
Events.OnGameTimeLoaded.Add(function()
    runAll()
    if patchOptions() then
        mode = "Patched"
        runAll()
    end
end)
Events.OnGameStart.Add(function() Events.OnTickEvenPaused.Add(openPanel) end)
