# Design

One job: a sparkle on the herb, ore, chest or fishing bobber the Interact Key has picked, one checkbox per kind. Quest items and corpses keep the game's own sparkle. Decisions are on the work item in the owner's tracker.

## How each kind is recognized

The game picks one object at a time (`softinteract`, `PLAYER_SOFT_INTERACT_CHANGED`), within about 15 yards. Its kind comes from the cursor the game would show for it (`SetUnitCursorTexture`, asked for the kind's cursor rather than the gamepad button with `preferGamepadIcon` false), measured in game on 2026-11-25 and 2026-11-26:

| Kind | Recognized by | Also needs |
|---|---|---|
| Herbs | `GatherHerbs` cursor, or `UnableGatherHerbs` | Herbalism known (skill line 182) |
| Ore | `Mine` cursor, or `UnableMine` | Mining known (skill line 186) |
| Fishing bobber | Game object ID 35591 | |
| Chests | `Interact` cursor, or `UnableInteract`, and an object ID learned from loot | |

Chests show the same cursor as chairs and benches, the client's data has no list of them (they are server objects; the client's `GameObjects` table holds none), object tooltips return no lines, and no vignette marks them. So a chest is learned the first time loot opens from it: the object the Interact Key picked when `LOOT_OPENED` fired, if its cursor was the plain interact one. The first chest of each kind does not sparkle.

## Game settings

On keyboard it holds object plates (`SoftTargetIconGameObject 1`) as a temporary value while any kind is on, so the picked object has a plate to draw on; set again if another addon clears it, released when every kind is off. With the gamepad interface on it holds nothing: the game holds the same value itself (`Blizzard_Gamepad_Core.lua`, `SetupCVarsForInputMode`). The first time it turns plates on for a player whose own value is off, one line says so. It never turns the Interact Key on: with its keyboard part off there is nothing to sparkle on keyboard, and the options page says so.

Blizzard's interact icon on the picked object follows the player's own `SoftTargetIconInteract`; it is left alone.

## Drawing

An addon cannot attach an effect to a world object or read where its base is on screen: the game gives only the picked object's nameplate, a screen frame it keeps over the object's top (no API gives an object's base; `nameplateOtherAtBase` is a secure setting; `ClosestGameObjectPosition` is secret). So the sparkle is one of Blizzard's effects used as it is, the game's loot effect (`particles/lootfx.m2`, file 165434), in a `ModelScene` of the module's own parented to `UIParent`, centered on the plate and sized by the plate's effective scale at each pick (the game shrinks plates with distance: 1.15 near to 0.17 far, measured 2026-11-26). It is not parented to the plate, which would follow its scale for free, because parenting into Blizzard's frames taints the gamepad interface. The game animates the effect; no code of ours runs per frame and the camera zoom is not read. The game's own loot sparkle (`outlineModeShowLootEffectWhenDisabled` with outlines off) was tested on 2026-11-26 and does not cover herbs. It is hidden whenever a plate is removed and the picked object read again (plates are pooled, `Blizzard_NamePlates.lua`, `OnNamePlateRemoved`). Blizzard's frames are never written to.

## Known limits

- One object at a time, about 15 yards: the game picks one target.
- Needs the Interact Key on.
- The first chest of each kind does not sparkle until it has been opened once.
