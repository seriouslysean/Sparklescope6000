local _, ns = ...
local L = ns.L

-- Every chat line as a noise and a report; the library prints "Boltgrip's Sparklescope 6000 <noise>. <report>".
-- The noise has no end mark; each beat of the report ends in "!".
ns.voice = {
	-- The first time object plates are turned on for a player whose own setting is off, said once.
	platesOn = { noise = L["hums brightly"], report = L["Lens array online! Marking objects in reach!"] },
	-- A chest opened that was on no list yet: learned, and sparkled from now on. Behind Show Chat Alerts.
	chestLearned = { noise = L["chirps"], report = L["Unknown container logged! Added to the lens array!"] },
}
