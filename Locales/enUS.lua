-- English, the default and fallback (toolkit docs/rules.md, "Translations"). Each key is the English
-- text; translations go in their own Locales file. Working-build lines stay English and are not here.
local addonName = ...
local L = LibStub("AceLocale-3.0"):NewLocale(addonName, "enUS", true)

L["Sparkles"] = true
L["Container Finds"] = true
L["Herbs and Ore"] = true
L["Chests and Containers"] = true
L["Fishing Bobber"] = true
L["Display sparkles on herbs if you know %s, and on ore if you know %s."] = true
L["Display sparkles on chests and containers. New kinds are added when you open them."] = true
L["Display sparkles on your fishing bobber."] = true
L["With keyboard and mouse, \"%s\" must be enabled to see sparkles."] = true
L["Auto Enable Interact Key"] = true
L["Automatically turn on \"%s\" while sparkles are on. Unchecking \"%s\" also turns this off."] = true
L["Lens array online! Sparkle resonance monitored, marking objects in reach!"] = true
L["flickers"] = true
L["Sparkle activated! Initializing F.I.R.E.F.L.Y.!"] = true
L["sputters"] = true
L["Lens array offline! Sparkle resonance lost!"] = true
L["\"%s\" must be enabled to see sparkles."] = true
L["Container of unknown origin detected! Sparkle resonance harnessed in the lens array, F.I.R.E.F.L.Y. calibrated!"] = true
L["Dungeon interference detected! Lens array unable to attune containers!"] = true
L["Show Chat Alerts"] = true
L["Display a message in chat when you find a new kind of container."] = true
