local _, ns = ...
local L = ns.L

-- Every chat line as a noise and a report; the library prints "Boltgrip's Sparklescope 6000 <noise>. <report>".
-- The noise has no end mark; each beat of the report ends in "!".
ns.voice = {
	-- The first time object plates are turned on for a player whose own setting is off, said once.
	platesOn = { noise = L["hums brightly"], report = L["Lens array online! Marking objects in reach!"] },
}
