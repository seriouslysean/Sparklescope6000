-- The chests this account learned by opening them (docs/data.md).
local _, ns = ...

function ns.FoundChest(id)
	ns.account.found.chests[id] = true
end

-- Drop a quest object or a book taken for a chest. Returns whether it was known.
function ns.ForgetChest(id)
	local found = ns.account.found.chests
	if not found[id] then return false end
	found[id] = nil
	return true
end

-- Every known chest sparkles. The list is on for everyone, an exception to kit rule 11 (docs/design.md, "How each kind is
-- recognized").
function ns.KnownChest(id)
	return ns.chestList[id] ~= nil or ns.account.found.chests[id] ~= nil
end
