local addonName, ns = ...
-- The libraries, looked up once; every file uses these.
ns.toolkit = LibStub("JigBoltgripToolkit-1.0")
ns.L = LibStub("AceLocale-3.0"):GetLocale(addonName)

ns.title = C_AddOns.GetAddOnMetadata(addonName, "Title")
ns.device = { addon = addonName, title = ns.title, class = "PALADIN" } -- the class whose color the name takes in chat

-- Saved data: chests by game object ID, found and shared kept apart (docs/data.md). Each migration takes
-- the saved data one schema step forward.
local SCHEMA = 2
local MIGRATIONS = {
	-- Found chests become entries the share can number.
	[2] = function(db)
		for id, entry in pairs(db.found.chests) do
			if entry == true then db.found.chests[id] = { t = 0 } end
		end
	end,
}

-- Saved data is read here only, once the game has loaded it; option defaults live with the options.
EventUtil.ContinueOnAddOnLoaded(addonName, function()
	Sparklescope6000DB = Sparklescope6000DB or {}
	ns.db = Sparklescope6000DB
	ns.db.found = ns.db.found or {}
	ns.db.found.chests = ns.db.found.chests or {}
	ns.db.shared = ns.db.shared or {}
	ns.db.shared.chests = ns.db.shared.chests or {}
	for step = (ns.db.schema or 1) + 1, SCHEMA do MIGRATIONS[step](ns.db) end
	ns.db.schema = SCHEMA
	ns.InitFinds()
	ns.InitSettings()
	-- Working builds only: the module's Troubleshooting.lua defines it inside its debug markers (docs/standards.md, "Working build").
	if ns.StartWorkingLog then ns.StartWorkingLog() end
	ns.StartSparkles()
end)
