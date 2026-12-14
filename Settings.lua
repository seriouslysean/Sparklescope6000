local addonName, ns = ...
local L = ns.L

function ns.InitSettings()
	local toolkit = ns.toolkit
	local module = toolkit:RegisterModule(addonName)
	-- True of every sparkle row, so each carries it (kit docs/options.md, "Notes"). Use Blizzard's names for
	-- the setting and the professions, so the game translates them.
	local INTERACT_NOTE = L["With keyboard and mouse, sparkles need \"%s\" on."]:format(ENABLE_INTERACT_TEXT)
	local sections = {
		{ heading = L["Sparkles"], place = "features", rows = {
			{ kind = "checkbox", key = "nodes", label = L["Herbs and Ore"], default = true, onChange = ns.Refresh,
				tooltip = L["Shows sparkles on herbs when you know %s, and on ore when you know %s."]:format(HERBALISM, MINING),
				note = INTERACT_NOTE },
			{ kind = "checkbox", key = "chests", label = L["Chests and Containers"], default = true, onChange = ns.Refresh,
				tooltip = L["Shows sparkles on chests and containers. Opening a new kind adds it."], note = INTERACT_NOTE },
			{ kind = "checkbox", key = "bobber", label = L["Fishing Bobber"], default = true, onChange = ns.Refresh,
				tooltip = L["Shows sparkles on your fishing bobber."], note = INTERACT_NOTE },
			{ kind = "checkbox", key = "holdInteract", label = L["Auto Enable Interact Key"], default = false, onChange = ns.Refresh,
				tooltip = L["Automatically turns on \"%s\" while sparkles are on. Unchecking \"%s\" turns this off."]:format(
					ENABLE_INTERACT_TEXT, ENABLE_INTERACT_TEXT) },
		} },
		{ heading = L["Container Finds"], place = "features", rows = {
			toolkit:ShareRow(module, {
				shareTooltip = L["Shares containers you open with your group, raid, guild and friends."],
				shareNote = L["Others can tell your characters are one player."] }),
			{ kind = "checkbox", key = "announceChests", label = L["Show Chat Alerts"], default = true,
				tooltip = L["Shows a message in chat when a new container is found."] },
		} },
	}
	-- The kit's state line has the options only at world load, so trace each change.
	for _, section in ipairs(sections) do
		for _, row in ipairs(section.rows) do
			local own = row.onChange
			row.onChange = function(value)
				if own then own(value) end
				-- Not "name": a tester build reads that key as a player's name and numbers it.
				toolkit:Trace(module, "setting changed", "key", row.key, "value", value)
			end
		end
	end
	ns.settings = toolkit:BuildOptions(module, ns.db, sections)
	-- Drives the chat help and the Commands rows; the kit adds "open the options" and help.
	toolkit:RegisterCommands(module, ns.commands or {})
	toolkit:FinishModule(module)
end
