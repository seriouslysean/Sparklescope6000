local _, ns = ...
local wire = ns.toolkit.wire

-- Chests this player opened are one collection; the toolkit's share keeps it and runs the exchange with
-- party, guild and friends (toolkit docs/sharing.md). This file is the row shape (docs/data.md, "Sharing").

local KINDS = { chest = true }
local LEVEL = ns.toolkit.SOURCE_LEVEL

local function Receiving()
	return (ns.db.sourceLevel or LEVEL.FRIENDS) >= LEVEL.FRIENDS
end

ns.share = ns.toolkit:NewShare(ns.module, {
	prefix = "Sparkle", -- the addon's name fills the 16 characters a prefix may have
	protocol = 1,
	kinds = KINDS,
	wire = function(_, context) return { k = "chest", o = context.id } end,
	validate = function(row)
		if not wire.ID(row.o) then return false, "object ID" end
		return true
	end,
	merge = function(rows)
		local changed = false
		for _, row in ipairs(rows) do
			if not ns.db.shared.chests[row.o] then
				ns.db.shared.chests[row.o] = true
				changed = true
			end
		end
		return changed
	end,
	sending = function() return ns.db.shareFinds ~= false end,
	receiving = Receiving,
	changed = function() ns.Refresh() end,
})

function ns.InitFinds()
	ns.share:Load(ns.db, function(add)
		for id, entry in pairs(ns.db.found.chests) do add(entry, { id = id }) end
	end)
end

-- A chest learned from its loot: kept as found and offered to peers.
function ns.FoundChest(id)
	local entry = { t = GetServerTime() }
	ns.db.found.chests[id] = entry
	ns.share:Mark(entry, { id = id })
end

-- Found; or, when the player takes others' finds, shared; or, at the Public level, on the shipped chest
-- list (Data/Chests.lua, generated from public data, so opt-in: kit standards, rule 11).
function ns.KnownChest(id)
	if ns.db.found.chests[id] ~= nil then return true end
	if Receiving() and ns.db.shared.chests[id] ~= nil then return true end
	return (ns.db.sourceLevel or LEVEL.FRIENDS) >= LEVEL.PUBLIC and ns.chestList[id] ~= nil
end
