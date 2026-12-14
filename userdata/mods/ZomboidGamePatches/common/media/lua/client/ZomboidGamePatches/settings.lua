require "PZAPI/ModOptions"

local options = PZAPI.ModOptions:create("ZomboidGamePatches", "UI_ZGP_Title")
options:addTickBox("enabled", "UI_ZGP_EnableAll", true)
options:addTickBox("lemons-and-limes", "UI_ZGP_LemonsAndLimes", true, "UI_ZGP_LemonsAndLimesTooltip")
options:addTickBox("farm-carcass-decay", "UI_ZGP_FarmCarcassDecay", true, "UI_ZGP_FarmCarcassDecayTooltip")
options:addTickBox("comfy-grid-smarter-storage-names", "UI_ZGP_ComfyGridSmarterStorageNames", true)
options:addTitle("UI_ZGP_FarmCarcassOdds")
options:addDescription("UI_ZGP_FarmCarcassOddsDescription")
options:addSlider("farm-fresh", "UI_ZGP_FarmFresh", 0, 100, 1, 5)
options:addSlider("farm-stale", "UI_ZGP_FarmStale", 0, 100, 1, 10)
options:addSlider("farm-skeleton", "UI_ZGP_FarmSkeleton", 0, 100, 1, 75)

PZAPI.ModOptions:load()
