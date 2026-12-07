# Design

One job: a sparkle on the herb, ore, chest or fishing bobber the Interact Key has picked. Three checkboxes: Herbs and Ore (each shown only with its gathering profession, so one box serves herbalists and miners alike), Chests, Fishing Bobber. Quest items and corpses keep the game's own sparkle. Decisions are in the toolkit's docs/decisions.

## How each kind is recognized

The game picks one object at a time (`softinteract`, `PLAYER_SOFT_INTERACT_CHANGED`), within its interact range: 20 yards in gamepad mode (`Blizzard_Gamepad/Core.lua`), the player's own `SoftTargetInteractRange` otherwise; where inside that range the pick drops is not measured here. Its kind comes from the cursor the game would show for it (`SetUnitCursorTexture`, asked for the kind's cursor rather than the gamepad button with `preferGamepadIcon` false), measured in game on 2026-11-25 and 2026-11-26:

| Kind | Recognized by | Also needs |
|---|---|---|
| Herbs | `GatherHerbs` cursor, or `UnableGatherHerbs` | Herbalism known (skill line 182) |
| Ore | `Mine` cursor, or `UnableMine` | Mining known (skill line 186) |
| Fishing bobber | Game object ID 35591 | |
| Chests | `Interact` cursor, or `UnableInteract`, and an object ID learned from loot | |

Chests show the same cursor as chairs and benches, the client's data has no list of them (they are server objects; the client's `GameObjects` table holds none; the shipped list comes from an emulator's database), object tooltips return no lines, and no vignette marks them. So a chest is learned the first time loot opens from it: the object the Interact Key picked when `LOOT_OPENED` fired, if its cursor was the plain interact one. Loot that holds a quest item is a quest object's, so it teaches nothing, and a quest object learned before that check is forgotten when it is opened again: a quest crate such as Flintfire's Shipment drops only quest items (it was learned and sparkled until 2026-11-27), and one such as Mathystra Relic drops ordinary loot beside its quest item (learned until 2026-12-07). Such an object opens only for a player on its quest, and the game sparkles it for that player (docs/data.md, "Chest list"). Every object looted leaves one `object looted` line in the log, in tester builds too: its ID and name, what it dropped (each item's ID, `q` after a quest item, the count past one, `coin`), what that meant (`learned`, `known`, `quest_object`, `forgotten`, `herbs`, `ore`, `other_cursor`, `source_mismatch`), and the map and spot where the player stood, so the chest list can grow from players' logs. The first chest of each kind does not sparkle, except the 241 on a shipped list of known chests (docs/data.md, "Chest list"). The list is on for everyone: an exception to kit standards rule 11 (public data opt-in), decided 2026-11-27, because it lists fixed world objects, not what other players found, so there is nothing to opt into. Found and shared chests cover what the list lacks: chests Forever added. Every known chest sparkles, whoever found it; there is no source level to choose, as Tackletron has none. No in-game signal tells a chest before it is opened: tested 2026-11-27, the cursor (chests share the plain interact one with chairs), tooltips, vignettes, the Opening spell's range, world-loot and loot checks, objects coming into range, the object's model (a game object's model does not load by unit, by actor or by player model), and on 2026-11-27 a second sweep from three reviewers (the cursor with low-priority objects left out and in its other style, loot by GUID, the active-quest check, interact range, selection type, classification, level, the world and link tooltips) all came back the same for a chest, a chair, a mailbox and a quest object.

## Game settings

On keyboard it holds object plates (`SoftTargetIconGameObject 1`) as a temporary value while any kind is on, so the picked object has a plate to draw on; set again if another addon clears it, released when every kind is off. With the gamepad interface on it holds nothing: the game holds the same value itself (`Blizzard_Gamepad/Core.lua`, `SetupCVarsForInputMode`). The first time it turns plates on for a player whose own value is off, one line says so. It never turns the Interact Key on: with its keyboard part off there is nothing to sparkle on keyboard; the options page says so, and one line says so once, to a character with any kind on (toolkit decision 0072). The value is read at world entry: at addon load it is not the player's own yet (Deck, 2026-11-28 18:01, build a375cf5: off at load, 3 one second later at world entry).

Blizzard's interact icon on the picked object follows the player's own `SoftTargetIconInteract`; it is left alone.

## Drawing

An addon cannot attach an effect to a world object or read where its base is on screen: the game gives only the picked object's nameplate, a screen frame it keeps over the object's top (no API gives an object's base; `nameplateOtherAtBase` is a secure setting; `ClosestGameObjectPosition` is secret). So the sparkle is one of Blizzard's effects used as it is, the world's own drifting fireflies (`world/critter/fireflies/fireflies01.m2`, file 190731), in a `ModelScene` parented to the picked object's plate and centered a little under the plate's bottom, so the engine carries its place every frame. Its size cannot follow the distance to the object: the picked object's plate stays at full scale and alpha at every distance (measured walking toward and away from a herb, 2026-11-26), and no distance is readable for objects. Fireflies are small points of light, which look right at any distance where a larger burst looks too big far away. It is made with no parent and parented after, since with the gamepad interface on the game hooks `CreateFrame` and a frame made inside an open window taints it (`SetParent` is not hooked). The camera zoom scales it (see "Zoom"). Parenting to a Blizzard frame goes against the kit's gamepad lesson; the working build's blocked-action log on the Deck decides whether it stays. No per-object outline exists: Outline mode covers quest objectives, mouseover and target, never the Interact Key's pick (`InterfaceOverrides.lua`); tested on the Deck 2026-11-27 with every Outline value (0 to 3) and the engine's outline mode 1 and 2, each applied as logged, and nothing changed on the pick. It is hidden whenever a plate is removed and the picked object read again (plates are pooled, `Blizzard_NamePlates.lua`, `OnNamePlateRemoved`). Blizzard's frames are never written to.

The effect is loaded at world entry, behind the loading screen, not at the first sparkle: loaded with the first sparkle it made a 7.5 ms frame. On the Deck, 2026-11-28, build a375cf5, 24 session starts from 13:53 to 18:07: the load took 1.4 to 3.5 ms at world entry and 7.1 ms once, the sparkle's own work in the two sessions from 17:31 that showed a chest was at most 0.4 ms, and the addon's CPU peak was at most 4.4 ms with no frame over 5 ms. The log counts the addon's CPU time, not the time the game takes to draw.

The sparkle is the world's fireflies (file 190731). Tried against it in the working build and set aside (2026-11-27), because the fireflies read best: eleven other small effects (other fireflies, pollen, spore lights, embers) and the game's own loot glitter on quest objects with its variants (`particles/lootfx.m2` 165434, 1381346, 587634, and `spells/enchantments/sparkle_a.m2` 166027), each confirmed present in Forever 1.60.1.71139 by its m2 header from wago.tools. The glitter was also tried as the game draws it (one copy, its own speed and particle size) with a size and drop per kind; we kept the fireflies because camera angles break the glitter: the glitter sits on the object in the world, and ours, drawn in a frame over the plate, slides off it as the camera turns.

## Sizes

An object's size is in the game's own data, one step removed: Forever's `GameObjectDisplayInfo` table (build 1.60.1.71139) gives each display's bounding box (`GeoBox`, yards), but the step from an object ID to its display ID is in the server's object template, which the client lacks; the open-source emulator database (cmangos classic-db, `gameobject_template.displayId`) has it. Measured: Fishing Bobber 0.6 x 0.8, 0.8 high; Peacebloom 2.4 x 2.3, 3.0 high; Mageroyal 5.3 x 4.9, 4.5 high; Copper Vein 3.5 x 4.6, 6.6 high; Solid Chest 1.3 x 1.7, 1.3 high. The screen size still cannot be known, since the distance cannot, but the proportions can. Today only the bobber has its own look (no drop, 0.45 of the size), set from these proportions; a shipped object-to-height table would be public data, opt-in only (kit standards, rule 11), and needs its own decision first.

## Camera

The scene's camera sits behind and above the swarm and looks at it, placed the way Blizzard's own orbit camera is: the position is the target minus the forward vector times the distance, and the orientation is set by yaw, pitch and roll (`Blizzard_SharedXML/Shared/ModelSceneCameras/OrbitCameraMixin.lua:564,574-577`). Three numbers, each with its own reason (`Sparkles.lua`):

| Number | Value | Reason |
|---|---|---|
| Distance times tan(view / 2) | 9 x tan(0.39) = 3.70 | The framing: how large the swarm is in its window. It comes from our own Deck fixes: a wider window (200) so no firefly is cut off, with the camera moved back in step so each firefly is smaller (`3b113b0`, `a810f32`), then back again for a tighter swarm, with the particle scale keeping each firefly readable (`01a42a6`). Any distance and view with this product frame the swarm the same |
| View | 0.78 | Set with distance 9 to keep that framing (`6a86061`). No measurement stands behind the value itself |
| Pitch | 0.3 | The angle down onto the node. Set by us (`6a86061`), with no measurement behind it; tune it by eye in the Mac mouse-wheel session |

## Zoom

The sparkle grows and shrinks with the camera zoom the way an object does. Measured on the Mac, 2026-11-27, keyboard, from screen captures each matched by time to the working build's logged zoom (object widths in pixels, in a 0.64 scale crop):

| Object, distance | Zoom 15 | 10 | 5 | 2 or 1 | Fit |
|---|---|---|---|---|---|
| Earthroot (1619), standing close | 40 | 58 | 90 | 147 (zoom 2) | 1 / (zoom + 3) |
| Copper Vein (1731), at the edge of the pick | 59 | 70 | 88 | 112 (zoom 1) | 1 / (zoom + 15) |

One over the width rises in a straight line with the zoom in both runs, and the yards added are the object's distance ahead of the camera's pivot. That distance cannot be read, so the sparkle uses 6 yards, the value whose error is the same factor (about 1.7 from zoom 0 to 15) at both ends. Its size is anchored to the look approved on the Deck (scale 1.6 at zoom 5.55, the zoom every Deck session logged): 1.6 x 11.55 / (zoom + 6), no cap. Two objects and two characters; a different height of character moves the numbers a little.

The zoom has no event. The mouse wheel calls `CameraZoomIn` and `CameraZoomOut`, which are hooked, and the size is followed every frame until the camera has held still 0.3 seconds. Any other zoom change (a gamepad zoom that does not go through those calls) is picked up the next time a sparkle shows; not yet measured on the Deck.

## Known limits

- One object at a time, within the game's interact range (about 15 to 20 yards, not measured here): the game picks one target.
- Where the game hides unit identity (`UnitGUID` and `PLAYER_SOFT_INTERACT_CHANGED` are marked `SecretWhenUnitIdentityRestricted`, `UnitDocumentation.lua`), the pick reads as no object and the sparkle hides. Whether that happens in ordinary play is for the working log.
- The sparkle's size cannot follow distance: the picked object's plate stays at full scale and alpha, and no distance is readable for objects.
- Needs the Interact Key on.
- A chest on no list does not sparkle until one of its kind has been opened.
- An object anyone can open that also drops a quest item to players on that quest is learned only by a player not on it: no in-game signal tells it from a quest object, whose loot holds a quest item the same way.
