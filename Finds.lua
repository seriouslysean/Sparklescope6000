-- The chests this account learned by opening them (docs/data.md).
local _, ns = ...

-- Food and drink set out at feasts, holidays and taverns. The game opens them like a chest, but they hold only themselves
-- (docs/data.md, "Chest list").
local SET_OUT = {
	[21145] = true, [21146] = true, [21147] = true, [21148] = true, -- Feast Boar, Fish, Fruit and Goblet
	[165738] = true, [165739] = true, -- Dark Iron Ale Mug, Grim Guzzler Boar
	[180370] = true, [180371] = true, [180372] = true, [180373] = true, [180374] = true, -- Harvest Fruit, Fish, Boar and Nectar
	[180392] = true, [180523] = true, [180754] = true, [180905] = true, -- Full Jug, Apple Bob, Toasting Goblet, Festive Mug
}

function ns.IsSetOut(id) return SET_OUT[id] ~= nil end

function ns.FoundChest(id)
	ns.db.found.chests[id] = true
end

-- Drop a quest object or a book taken for a chest. Returns whether it was known.
function ns.ForgetChest(id)
	local found = ns.db.found.chests
	if not found[id] then return false end
	found[id] = nil
	return true
end

-- Every known chest sparkles. The list is on for everyone, an exception to kit rule 13 (docs/design.md, "How each kind is
-- recognized").
function ns.KnownChest(id)
	return not SET_OUT[id] and (ns.chestList[id] ~= nil or ns.db.found.chests[id] ~= nil)
end
