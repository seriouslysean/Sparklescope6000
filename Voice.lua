-- GPL-3.0 with additional terms under section 7: README.md, "License".

local _, ns = ...
local L = ns.L

-- The library prints "Boltgrip's Sparklescope 6000 <noise>. <report>". The noise has no end mark; each beat
-- of the report ends in "!".
ns.voice = {
	-- Once per account: object plates turned on for a player whose own setting is off.
	platesOn = { noise = L["flickers"], report = L["Lens array online! Glitter resonance monitored, marking objects in reach!"] },
	-- Once per account: the first sparkle ever shown.
	firstSparkle = { noise = L["flickers"], report = L["Calibration complete! Hyper-radiant sparkle emitters online!"] },
	-- Each login on keyboard with the Interact Key off: nothing is picked, and the setting stays the player's
	-- own (toolkit decision 0072).
	interactOff = { noise = L["sputters"],
		report = L["Unable to augment object visual glitter factor! Please enable the \"%s\" setting!"]:format(ENABLE_INTERACT_TEXT) },
	-- A chest on no list, found or shared, was opened and learned. Only with Chests on, behind Show Chat Alerts.
	chestLearned = { noise = L["flickers"], report = L["Container of unknown origin detected! Glitter resonance harnessed in the lens array, sparkle emitters calibrated!"] },
}
