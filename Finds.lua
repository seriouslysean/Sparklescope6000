-- GPL-3.0 with additional terms under section 7: README.md, "License".

local _, ns = ...
local wire = ns.toolkit.wire

-- Chests this player opened are one collection; the toolkit's share keeps it and runs the exchange with
-- party, guild and friends (toolkit docs/sharing.md). This file is the row shape (docs/data.md, "Sharing").

local KINDS = { chest = true }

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
			if not ns.account.shared.chests[row.o] then
				ns.account.shared.chests[row.o] = true
				changed = true
			end
		end
		return changed
	end,
	options = function() return ns.db end, -- the kit's rules: sent while the account's Share My Finds is on, always taken in with no source level
	changed = function() ns.Refresh() end,
})

function ns.InitFinds()
	ns.share:Load(ns.account, function(add)
		for id, entry in pairs(ns.account.found.chests) do add(entry, { id = id }) end
	end)
end

-- A chest learned from its loot: kept as found and offered to peers.
function ns.FoundChest(id)
	local entry = { t = GetServerTime() }
	ns.account.found.chests[id] = entry
	ns.share:Mark(entry, { id = id })
end

-- A quest object learned by mistake: dropped, and no longer sent to peers.
function ns.ForgetChest(id)
	ns.share:Forget(ns.account.found.chests[id])
	ns.account.found.chests[id] = nil
end

-- On the shipped list, found, or shared: there is no source level to choose. The list is on for
-- everyone, an exception to kit standards rule 11 (docs/design.md, "Chests").
function ns.KnownChest(id)
	return ns.chestList[id] ~= nil or ns.account.found.chests[id] ~= nil or ns.account.shared.chests[id] ~= nil
end
