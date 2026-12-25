local addonName, ns = ...
local L = ns.L

-- What a report of a missing or wrong sparkle needs (toolkit docs/rules.md, "What a report needs").
ns.module.stateCVars = { "SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetInteractArc",
	"SoftTargetIconGameObject", "SoftTargetIconInteract", "synchronizeConfig" }
function ns.module.state()
	local options = ns.options
	return "gamepad_ui", ns.toolkit.IsGamepadUI(), "nodes", options.nodes ~= false, "chests", options.chests ~= false,
		"bobber", options.bobber ~= false, "hold_interact", options.holdInteract == true, "announce", options.announceChests ~= false
end

function ns.InitSettings()
	local toolkit = ns.toolkit
	local module = toolkit:RegisterModule(addonName)
	-- True of every sparkle row, so each carries it (kit docs/options.md, "Notes"). Use Blizzard's names for
	-- the setting and the professions, so the game translates them.
	local INTERACT_NOTE = L["With keyboard and mouse, \"%s\" must be enabled to see sparkles."]:format(ENABLE_INTERACT_TEXT)
	local sections = {
		{ heading = L["Sparkles"], place = "features", rows = {
			{ kind = "checkbox", key = "nodes", label = L["Herbs and Ore"], default = true, onChange = ns.Refresh,
				tooltip = L["Display sparkles on herbs if you know %s, and on ore if you know %s."]:format(HERBALISM, MINING),
				note = INTERACT_NOTE },
			{ kind = "checkbox", key = "chests", label = L["Chests and Containers"], default = true, onChange = ns.Refresh,
				tooltip = L["Display sparkles on chests and containers. New kinds are added when you open them."], note = INTERACT_NOTE },
			{ kind = "checkbox", key = "bobber", label = L["Fishing Bobber"], default = true, onChange = ns.Refresh,
				tooltip = L["Display sparkles on your fishing bobber."], note = INTERACT_NOTE },
			{ kind = "checkbox", key = "holdInteract", label = L["Auto Enable Interact Key"], default = false, onChange = ns.Refresh,
				tooltip = L["Automatically turn on \"%s\" while sparkles are on. Unchecking \"%s\" also turns this off."]:format(
					ENABLE_INTERACT_TEXT, ENABLE_INTERACT_TEXT) },
		} },
		{ heading = L["Container Finds"], place = "features", rows = {
			{ kind = "checkbox", key = "announceChests", label = L["Show Chat Alerts"], default = true,
				tooltip = L["Display a message in chat when you find a new kind of container."] },
		} },
	}
	ns.settings = toolkit:BuildOptions(module, ns.options, sections)
	-- Drives the chat help and the Commands rows; the kit adds "open the options" and help.
	toolkit:RegisterCommands(module, {})
	toolkit:FinishModule(module)
end
