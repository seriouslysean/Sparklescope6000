-- GPL-3.0 with additional terms under section 7: README.md, "License".

local addonName, ns = ...
ns.L = LibStub("AceLocale-3.0"):GetLocale(addonName)

-- The module's record, from file load on: every file names the module to the kit with ns.module. The class
-- is the one whose color the name takes in chat.
ns.module = ns.toolkit:NewModule(addonName, "PALADIN", "sparklescope")
ns.module.short = "sc" -- the working build's version line

-- Saved data: chests by game object ID, found and shared kept apart (docs/data.md). Each migration takes
-- the saved data one schema step forward.
local SCHEMA = 7
-- The options page's settings; everything else in the saved data is the account's (docs/data.md).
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
	-- Options move to each character (toolkit decision 0090); the account's options become the start for every
	-- character's first load.
	[4] = function(db)
		db.newCharacter = db.newCharacter or {}
		for _, key in ipairs(OPTIONS) do
			db.newCharacter[key], db[key] = db[key], nil
		end
	end,
	-- Every known chest sparkles, so the source level goes, here and from each character.
	[5] = function(db)
		db.sourceLevel = nil
		if db.newCharacter then db.newCharacter.sourceLevel = nil end
	end,
	-- Share My Finds is the account's (toolkit decision 0103): left in the new character's start, an old "off" would
	-- turn it off again at each new character's first login.
	[6] = function(db)
		if not db.newCharacter then return end
		if db.newCharacter.shareFinds == false then db.shareFinds = false end
		db.newCharacter.shareFinds = nil
	end,
	-- The Interact Key line is said at each login, so its once-only flag goes.
	[7] = function(db)
		db.interactOffTold = nil
		if db.onceKeys then db.onceKeys.interactOffTold = nil end
	end,
}
local CHARACTER_MIGRATIONS = {
	[5] = function(db) db.sourceLevel = nil end,
}
local DEFAULTS = { found = { chests = {} }, shared = { chests = {} } }

-- Saved data is read here only, once the game has loaded it: the kit runs the migrations and fills the defaults.
EventUtil.ContinueOnAddOnLoaded(addonName, function()
	local firstLoad = _G[addonName .. "CharDB"] == nil
	-- ns.account holds the chests, the share, the once-only lines and the working log; ns.db is this character's
	-- options.
	ns.account, ns.db = ns.toolkit:LoadSaved(ns.module, addonName .. "DB", { schema = SCHEMA, migrations = MIGRATIONS,
		defaults = DEFAULTS, character = addonName .. "CharDB", characterDefaults = {},
		characterMigrations = CHARACTER_MIGRATIONS })
	if firstLoad then
		for key, value in pairs(ns.account.newCharacter or {}) do ns.db[key] = value end
	end
	ns.InitFinds()
	ns.InitSettings()
	-- Defined inside Troubleshooting.lua's debug markers, which a tagged build keeps as a tester build (kit docs/rules.md, "Tester build").
	if ns.StartWorkingLog then ns.StartWorkingLog() end
	ns.StartSparkles()
end)
