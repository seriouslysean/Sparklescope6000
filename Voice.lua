-- GPL-3.0 with additional terms under section 7: README.md, "License".

local _, ns = ...
local L = ns.L

-- Every chat line as a noise and a report; the library prints "Boltgrip's Sparklescope 6000 <noise>. <report>".
-- The noise has no end mark; each beat of the report ends in "!".
ns.voice = {
	-- The first time object plates are turned on for a player whose own setting is off, said once.
	platesOn = { noise = L["flickers"], report = L["Lens array online! Marking objects in reach, monitoring glitter resonance!"] },
	-- The first sparkle ever shown, said once per install, as the device starting up.
	firstSparkle = { noise = L["flickers"], report = L["Calibration complete! Hyper-radiant sparkle emitters online!"] },
	-- On keyboard with the Interact Key off nothing is picked, so nothing sparkles; said once, since the
	-- setting stays the player's own (toolkit decision 0072).
	interactOff = { noise = L["sputters"],
		report = L["Unable to augment object visual glitter factor! Please enable the \"%s\" setting!"]:format(ENABLE_INTERACT_TEXT) },
	-- A chest opened that was on no list yet: learned, and sparkled from now on. Behind Show Chat Alerts.
	chestLearned = { noise = L["flickers"], report = L["Container of unknown origin detected! Glitter resonance harnessed in the lens array, sparkle emitters calibrated!"] },
}
