# Voice

Voiced lines show the Sparklescope at work. Each opens "Boltgrip's Sparklescope 6000", then its noise, then its report (kit `docs/rules.md`, "Voice").

## Lines

Every line lives in `Voice.lua`.

- "flickers. Lens array online! Sparkle resonance monitored, marking objects in reach!": object plates were turned on for a player whose own setting was off. Once per account.
- "flickers. Sparkle activated! Initializing F.I.R.E.F.L.Y.!": the first sparkle ever shown. Once per account.
- "sputters. Lens array offline! Sparkle resonance lost!", ended in light gray by `("Enable Interact Key" must be enabled to see sparkles.)`: login on keyboard with the Interact Key off and a sparkle kind on. Each login, since a once-only line is missed. It waits until the game has loaded its settings, which can come after world entry (toolkit docs/game.md, "Temporary CVars"). Never with Auto Enable Interact Key checked, since the key is held on then. The game setting's name is Blizzard's `ENABLE_INTERACT_TEXT`.
- "sputters. Dungeon interference detected! Lens array unable to attune containers!": the first dungeon entered with Chests and Containers on, since no chest sparkles there (docs/design.md, "Known limits"). Once per account. Herbs and ore still sparkle there. Required, so it speaks with Show Chat Alerts off: nothing else tells the player why.
- "flickers. Container of unknown origin detected! Sparkle resonance harnessed in the lens array, F.I.R.E.F.L.Y. calibrated!": a chest neither on the list nor found before was opened and learned. Never for a quest object, whose loot holds a quest item: that is only logged. Said only with Chests and Containers on, since it promises a sparkle; the chest is learned either way. Behind Show Chat Alerts (kit decision 0079).

## Rules

- Say a line only when the device has done something the player wants to know: three lines are said once, the Interact Key line at each login, and the chest line has its own checkbox.
- Name settings and professions by Blizzard's global strings, so they are translated with the game.
- Let the device speak only of the world, never of a setting. Light gray parentheses end the line with the game's side where the player needs it (toolkit decision 0146).
