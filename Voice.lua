local _, ns = ...
local L = ns.L

-- The library prints "Boltgrip's Sparklescope 6000 <noise>. <report>". The noise has no end mark; each beat
-- of the report ends in "!".
ns.voice = {
	-- Once per account: object plates turned on for a player whose own setting is off.
	platesOn = { noise = L["flickers"], report = L["Lens array online! Sparkle resonance monitored, marking objects in reach!"] },
	-- Once per account: the first sparkle ever shown.
	firstSparkle = { noise = L["flickers"], report = L["Sparkle activated! Initializing F.I.R.E.F.L.Y.!"] },
	-- Each login on keyboard with both the Interact Key and Auto Enable Interact Key off: nothing is picked.
	interactOff = { noise = L["sputters"],
		report = L["Lens array offline! \"%s\" disabled! Activate \"%s\" or Sparklescope setting \"%s\"!"]:format(
			ENABLE_INTERACT_TEXT, ENABLE_INTERACT_TEXT, L["Auto Enable Interact Key"]) },
	-- Once per account: the first dungeon entered with Chests and Containers on, where no chest sparkles.
	chestsHidden = { noise = L["sputters"], report = L["Hostile area detected, F.I.R.E.F.L.Y. performance degraded! Lens array scrambled and unable to attune containers!"] },
	-- A chest neither on the list nor found before was opened and learned. Only with Chests and Containers on, behind Show Chat Alerts.
	chestLearned = { noise = L["flickers"], report = L["Container of unknown origin detected! Sparkle resonance harnessed in the lens array, F.I.R.E.F.L.Y. calibrated!"] },
}
