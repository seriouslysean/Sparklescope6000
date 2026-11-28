-- GPL-3.0 with additional terms under section 7: README.md, "License".

local addonName, ns = ...
-- The libraries, looked up once; every file uses these.
ns.toolkit = LibStub("JigBoltgripToolkit-1.0")
ns.L = LibStub("AceLocale-3.0"):GetLocale(addonName)

-- The module's record, from file load on: every file names the module to the kit with ns.module. The class
-- is the one whose color the name takes in chat.
ns.module = ns.toolkit:NewModule(addonName, "PALADIN", "sparklescope")
ns.module.short = "sc" -- the working build's version line

-- Saved data: chests by game object ID, found and shared kept apart (docs/data.md). Each migration takes
-- the saved data one schema step forward.
local SCHEMA = 3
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
}
local DEFAULTS = { found = { chests = {} }, shared = { chests = {} } }

-- Saved data is read here only, once the game has loaded it: the kit runs the migrations and fills the defaults.
EventUtil.ContinueOnAddOnLoaded(addonName, function()
	ns.db = ns.toolkit:LoadSaved(ns.module, addonName .. "DB", { schema = SCHEMA, migrations = MIGRATIONS, defaults = DEFAULTS })
	ns.InitFinds()
	ns.InitSettings()
	-- Working builds only: the module's Troubleshooting.lua defines it inside its debug markers (docs/standards.md, "Working build").
	if ns.StartWorkingLog then ns.StartWorkingLog() end
	ns.StartSparkles()
end)
