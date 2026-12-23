local addonName, ns = ...
ns.L = LibStub("AceLocale-3.0"):GetLocale(addonName)

-- Every file names the module to the kit with ns.module. The class gives the name its chat color.
ns.module = ns.toolkit:NewModule(addonName, "PALADIN", "sparklescope")
ns.module.short = "sc" -- the working build's version line

-- Saved data: docs/data.md. Every beta saved at layout 7 or later.
local SCHEMA, OLDEST = 9, 7
local OPTIONS = { "nodes", "chests", "bobber", "holdInteract", "announceChests" }
local MIGRATIONS = {
	-- Finds and friends' finds saved so far hold books and quest objects nothing tells apart, and sharing is gone.
	[8] = function(db)
		db.found, db.shared, db.exchange, db.shareFinds = nil, nil, nil, nil
	end,
	-- Options save on the account (toolkit decision 0139): the first character's answers, or for one with none, those the
	-- account held before options moved to each character.
	[9] = function(db, characterDb)
		local older = db.newCharacter or {}
		for _, key in ipairs(OPTIONS) do
			db[key] = characterDb[key]
			if db[key] == nil then db[key] = older[key] end
		end
		db.newCharacter = nil
	end,
}
local CHARACTER_MIGRATIONS = {
	[9] = function(db)
		for _, key in ipairs(OPTIONS) do db[key] = nil end
		db.shareFinds = nil
	end,
}
local DEFAULTS = { found = { chests = {} } }

-- Read saved data here only, once the game has loaded it.
EventUtil.ContinueOnAddOnLoaded(addonName, function()
	ns.db = ns.toolkit:LoadSaved(ns.module, addonName .. "DB", { schema = SCHEMA, oldest = OLDEST, migrations = MIGRATIONS,
		defaults = DEFAULTS, character = addonName .. "CharDB", characterMigrations = CHARACTER_MIGRATIONS })
	-- The set of options in use, the account's or this character's own (toolkit decision 0144). The rest stays in ns.db.
	ns.options = ns.toolkit:CharacterSettings(ns.module, ns.db)
	ns.InitSettings()
	ns.toolkit:StartLog(ns.module, ns.db, {})
	ns.StartSparkles()
end)
