local addonName, ns = ...
local L = ns.L

function ns.InitSettings()
	local toolkit = ns.toolkit
	local module = toolkit:RegisterModule(addonName)
	-- True of every sparkle row, so each carries it (kit docs/options.md, "Notes"). Use Blizzard's names for
	-- the setting and the professions, so the game translates them.
	local INTERACT_NOTE = L["With keyboard and mouse, sparkles need %s on."]:format(ENABLE_INTERACT_TEXT)
	local sections = {
		{ heading = L["Sparkles"], place = "features", rows = {
			{ kind = "checkbox", key = "nodes", label = L["Herbs and Ore"], default = true, onChange = ns.Refresh,
				tooltip = L["Shows sparkles on herbs while you know %s, and on ore while you know %s."]:format(HERBALISM, MINING),
				note = INTERACT_NOTE },
			{ kind = "checkbox", key = "chests", label = L["Chests"], default = true, onChange = ns.Refresh,
				tooltip = L["Shows sparkles on chests and crates, and on a new kind once one is opened."], note = INTERACT_NOTE },
			{ kind = "checkbox", key = "bobber", label = L["Fishing Bobber"], default = true, onChange = ns.Refresh,
				tooltip = L["Shows sparkles on your fishing bobber."], note = INTERACT_NOTE },
			{ kind = "checkbox", key = "holdInteract", label = L["Turn On Interact Key"], default = false, onChange = ns.Refresh,
				tooltip = L["Turns on %s while sparkles are on, with keyboard and mouse."]:format(ENABLE_INTERACT_TEXT),
				note = L["Unchecking %s turns this off."]:format(ENABLE_INTERACT_TEXT) },
		} },
		{ heading = L["Chest Finds"], place = "features", rows = {
			toolkit:ShareRow(module, {
				shareTooltip = L["Sends chests you open to your group or raid (dungeon-finder and battleground included), guild and friends."] }),
			{ kind = "checkbox", key = "announceChests", label = L["Show Chat Alerts"], default = true,
				tooltip = L["Prints a message in chat when you open a chest Sparklescope 6000 did not know yet."] },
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
