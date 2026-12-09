-- GPL-3.0 with additional terms under section 7: README.md, "License".

local addonName, ns = ...
ns.L = LibStub("AceLocale-3.0"):GetLocale(addonName)

-- Every file names the module to the kit with ns.module. The class gives the name its chat color.
ns.module = ns.toolkit:NewModule(addonName, "PALADIN", "sparklescope")
ns.module.short = "sc" -- the working build's version line

-- Saved data: docs/data.md. Each migration takes it one schema step forward.
local SCHEMA = 7
-- The options page's settings; everything else saved is the account's.
local OPTIONS = { "nodes", "chests", "bobber", "announceChests" }
local MIGRATIONS = {
	-- Found chests become entries the share can number.
	[2] = function(db)
		for id, entry in pairs(db.found and db.found.chests or {}) do
			if entry == true then db.found.chests[id] = { t = 0 } end
		end
	end,
	-- Herbs and ore become one checkbox, on if either was.
	[3] = function(db)
		if db.herbs == false and db.ore == false then db.nodes = false end
		db.herbs, db.ore = nil, nil
	end,
	-- Options move to each character (toolkit decision 0090); the account's become each character's start.
	[4] = function(db)
		db.newCharacter = db.newCharacter or {}
		for _, key in ipairs(OPTIONS) do
			db.newCharacter[key], db[key] = db[key], nil
		end
	end,
	-- Every known chest sparkles, so drop the source level, here and from each character.
	[5] = function(db)
		db.sourceLevel = nil
		if db.newCharacter then db.newCharacter.sourceLevel = nil end
	end,
	-- Share My Finds is the account's (toolkit decision 0103): left in the new character's start, an old "off"
	-- would turn it off again at each new character's first login.
	[6] = function(db)
		if not db.newCharacter then return end
		if db.newCharacter.shareFinds == false then db.shareFinds = false end
		db.newCharacter.shareFinds = nil
	end,
	-- The Interact Key line is said at each login, so drop its once-only flag.
	[7] = function(db)
		db.interactOffTold = nil
		if db.onceKeys then db.onceKeys.interactOffTold = nil end
	end,
}
local CHARACTER_MIGRATIONS = {
	[5] = function(db) db.sourceLevel = nil end,
}
local DEFAULTS = { found = { chests = {} }, shared = { chests = {} } }

-- Read saved data here only, once the game has loaded it.
EventUtil.ContinueOnAddOnLoaded(addonName, function()
	local firstLoad = _G[addonName .. "CharDB"] == nil
	-- ns.account is the account's data; ns.db is this character's options.
	ns.account, ns.db = ns.toolkit:LoadSaved(ns.module, addonName .. "DB", { schema = SCHEMA, migrations = MIGRATIONS,
		defaults = DEFAULTS, character = addonName .. "CharDB", characterDefaults = {},
		characterMigrations = CHARACTER_MIGRATIONS })
	if firstLoad then
		for key, value in pairs(ns.account.newCharacter or {}) do ns.db[key] = value end
	end
	ns.InitFinds()
	ns.InitSettings()
	-- Defined inside Troubleshooting.lua's debug markers, which a tagged build keeps (kit docs/rules.md, "Tester build").


	if ns.StartWorkingLog then ns.StartWorkingLog() end
	ns.StartSparkles()
end)
