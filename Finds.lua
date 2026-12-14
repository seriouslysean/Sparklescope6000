-- The chests this account opened, shared through the toolkit (toolkit docs/sharing.md). Row shape:
-- docs/data.md, "Sharing".
local _, ns = ...
local wire = ns.toolkit.wire

ns.share = ns.toolkit:NewShare(ns.module, {
	prefix = "Sparkle", -- the addon's name fills the kit's 16-character prefix limit (Share.lua, MAX_PREFIX_LENGTH)
	protocol = 1,
	kinds = { chest = true },
	wire = function(_, context) return { k = "chest", o = context.id } end,
	validate = function(row)
		if not wire.ID(row.o) then return false, "object ID" end
		return true
	end,
	merge = function(rows)
		local shared, changed = ns.account.shared.chests, false
		for _, row in ipairs(rows) do
			-- This client ships the list, so keep only what it lacks.
			if not ns.chestList[row.o] and not shared[row.o] then
				shared[row.o] = true
				changed = true
			end
		end
		return changed
	end,
	options = function() return ns.db end, -- sent while the account's Share My Finds is on; always taken in
	-- A shared chest changes only which picks sparkle, never the plates setting.
	changed = function() ns.UpdateLater() end,
})

function ns.InitFinds()
	ns.share:Load(ns.account, function(add)
		for id, entry in pairs(ns.account.found.chests) do add(entry, { id = id }) end
	end)
end

-- Keep a chest learned from its loot and offer it to peers.
function ns.FoundChest(id)
	local entry = {}
	ns.account.found.chests[id] = entry
	ns.share:Mark(entry, { id = id })
end

-- Drop a quest object taken for a chest, here or by a friend, and stop sending our own. Returns whether one was kept.
function ns.ForgetChest(id)
	local found, shared = ns.account.found.chests, ns.account.shared.chests
	if not found[id] and not shared[id] then return false end
	if found[id] then ns.share:Forget(found[id]) end
	found[id], shared[id] = nil, nil
	return true
end

-- Every known chest sparkles, whoever found it: no source level to choose. The list is on for everyone, an
-- exception to kit rule 11 (docs/design.md, "How each kind is recognized").
function ns.KnownChest(id)
	return ns.chestList[id] ~= nil or ns.account.found.chests[id] ~= nil or ns.account.shared.chests[id] ~= nil
end
