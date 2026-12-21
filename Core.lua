local addonName, ns = ...
ns.L = LibStub("AceLocale-3.0"):GetLocale(addonName)

-- Every file names the module to the kit with ns.module. The class gives the name its chat color.
ns.module = ns.toolkit:NewModule(addonName, "PALADIN", "sparklescope")
ns.module.short = "sc" -- the working build's version line

-- Saved data: docs/data.md. Every beta saved at layout 7 or later, so no older step is kept.
local SCHEMA = 8
local MIGRATIONS = {
	-- Finds and friends' finds saved so far hold books and quest objects nothing tells apart, and sharing is gone.
	[8] = function(db)
		db.found, db.shared, db.exchange, db.shareFinds = nil, nil, nil, nil
		if db.newCharacter then db.newCharacter.shareFinds = nil end
	end,
}
local CHARACTER_MIGRATIONS = {
	[8] = function(db) db.shareFinds = nil end,
}
local DEFAULTS = { found = { chests = {} } }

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
	ns.InitSettings()
	-- Defined inside Troubleshooting.lua's debug markers, which a tagged build keeps (kit docs/rules.md, "Tester build").
	if ns.StartWorkingLog then ns.StartWorkingLog() end
	ns.StartSparkles()
end)
