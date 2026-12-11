require "PZAPI/ModOptions"

local options = PZAPI.ModOptions:create("ZomboidGamePatches", "UI_ZGP_Title")
options:addTickBox("enabled", "UI_ZGP_EnableAll", true)
options:addTickBox("lemons-and-limes", "UI_ZGP_LemonsAndLimes", true, "UI_ZGP_LemonsAndLimesTooltip")

PZAPI.ModOptions:load()
