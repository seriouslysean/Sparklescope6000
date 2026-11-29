-- GPL-3.0 with additional terms under section 7: README.md, "License".

local addonName, ns = ...
local L = ns.L

-- One table drives the chat help and the Commands rows; the kit adds the "open the options" entry and help.
ns.commands = {}

function ns.InitSettings()
	-- True of every sparkle row, so each carries it (kit docs/options.md, "Notes"). Blizzard's own names for
	-- the setting and the professions, so they are translated with the game.
	local INTERACT_NOTE = L["With keyboard and mouse, sparkles need %s on."]:format(ENABLE_INTERACT_TEXT)
	local toolkit = ns.toolkit
	local module = toolkit:RegisterModule(addonName)
	-- The kit's two source rows (kit docs/standards.md, "Options").
	local level, shareFinds = toolkit:SourceRows(module, ns.db, { label = L["Track Chests From"],
		self = L["Tracks only the chests you open yourself."], friends = true, openings = false,
		shareTooltip = L["Sends the chests you open to party, guild and friends who use Sparklescope 6000."],
		onChange = ns.Refresh })
	local sections = {
		{ heading = L["Chest Sources"], place = "sources", rows = {
			level, shareFinds,
			{ kind = "checkbox", key = "announceChests", label = L["Show Chat Alerts"], default = true,
				tooltip = L["Prints a message in chat when you open a chest Sparklescope 6000 did not know yet."] },
		} },
		{ heading = L["Sparkles"], place = "features", rows = {
			{ kind = "checkbox", key = "nodes", label = L["Herbs and Ore"], default = true, onChange = ns.Refresh,
				tooltip = L["Shows sparkles on herbs while you know %s, and on ore while you know %s."]:format(HERBALISM, MINING),
				note = INTERACT_NOTE },
			{ kind = "checkbox", key = "chests", label = L["Chests"], default = true, onChange = ns.Refresh,
				tooltip = L["Shows sparkles on chests and crates."], note = INTERACT_NOTE },
			{ kind = "checkbox", key = "bobber", label = L["Fishing Bobber"], default = true, onChange = ns.Refresh,
				tooltip = L["Shows sparkles on your fishing bobber."], note = INTERACT_NOTE },
		} },
	}
	toolkit:BuildOptions(module, ns.db, sections)
	toolkit:RegisterCommands(module, ns.commands)
	toolkit:FinishModule(module)
end
