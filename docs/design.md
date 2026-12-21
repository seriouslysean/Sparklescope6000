# Design

One job: a sparkle on the herb, ore, chest or fishing bobber the Interact Key has picked.

- Three checkboxes: Herbs and Ore, Chests and Containers, Fishing Bobber.
- Herbs show only with Herbalism and ore only with Mining, so one box serves herbalists and miners alike.
- Quest items and corpses keep the game's own sparkle.
- Decisions are in the toolkit's docs/decisions.

## How each kind is recognized

- The game picks one object at a time (`softinteract`, `PLAYER_SOFT_INTERACT_CHANGED`) within its interact range.
  - 20 yards in gamepad mode (`Blizzard_Gamepad/Core.lua`); the player's own `SoftTargetInteractRange` otherwise.
- The kind comes from the cursor the game would show for it: `SetUnitCursorTexture` with `preferGamepadIcon` false, so it gives the kind's cursor, not the gamepad button. Measured in game, 2026-11-25 and 2026-11-26.
- Settled from source (client 1.60.1.71346): the crosshair art exists at sizes other than 64. Blizzard's gamepad code sets `crosshair_inspect_32` (`Blizzard_GamepadActionBars/MainActionBarFrame.lua:611`) and `Crosshair_PVP_128` (`Blizzard_Gamepad/UI/Radials/GamepadRadial.lua:728`), and Cursor Size offers 32 to 128 (`cursorSizePreferred`, `Blizzard_SettingsDefinitions_Frame/Accessibility.lua:119-133`). Whether `SetUnitCursorTexture` ever gives a size other than `_64` is not in the UI source ("Open questions"), so a kind is matched without the size and the case.
- Settled from source (client 1.60.1.71346), by inference: nothing matched is translated text. The cursor names are art names, which Blizzard's code, the same for every language, sets by literal (`MainActionBarFrame.lua:611`), and none is a global string. The GUID's first field and the CVar names are identifiers; Blizzard's own code reads GUID fields by position (`Blizzard_PTRFeedback/Blizzard_PTRFeedback_Tooltips.lua:124`). Untested on a client in another language.

| Kind | Recognized by | Also needs |
|---|---|---|
| Herbs | `GatherHerbs` cursor, or `UnableGatherHerbs` | Herbalism known (skill line 182) |
| Ore | `Mine` cursor, or `UnableMine` | Mining known (skill line 186) |
| Fishing bobber | Game object ID 35591 | |
| Chests | `Interact` cursor, or `UnableInteract`, and an object ID learned from loot | |

Chests:

- Chests show the same cursor as chairs and benches. The client has no list of them: they are server objects, and its `GameObjects` table holds none. Object tooltips return no lines, and no vignette marks them.
- So a chest is learned the first time it is opened: the object the Interact Key picked when `LOOT_READY` or `LOOT_OPENED` fired, once per loot window: auto loot can raise `LOOT_READY` alone (kit docs/game.md, "Names, loot and places"), with the plain interact cursor.
- Loot that holds a quest item is a quest object's, so it teaches nothing, and one learned before, or shared by a friend, is forgotten when opened.
- Loot of only Reagent class items is a book's, so it teaches nothing, and one learned before is forgotten when opened. 40 of the 46 Reagent class items are the library's books, each found once (Forever ItemSparse, 1.60.1.71542). Mac, 2026-12-18: a Book (463214) and a Manual (423896) had been learned.
  - A quest crate drops only quest items (Flintfire's Shipment). Some quest objects drop ordinary loot beside the quest item (Mathystra Relic).
  - Either opens only for a player on its quest, and the game sparkles it for that player (docs/data.md, "Chest list").
- The looted object is the loot's own source (`GetLootSourceInfo`), not the pick, which can move on before the loot arrives. Deck, 2026-12-19: a library book's loot came with another object picked. So a quest object or a book is forgotten whatever is picked by then. Learning still needs the pick on the looted object, for its cursor.
- Each object looted leaves one `object looted` line in the log, in tester builds too, so the chest list can grow from players' logs. Loot from a bag item, a creature or the bobber, and a picked herb's or ore's own loot, leave none. `other_cursor` is a looted object with neither a herb's, an ore's nor the plain interact cursor. `source_mismatch` is ordinary loot from an object that is no longer the pick, which can be a herb or ore. Each line holds:
  - `id`, and `object_name`, `?` when the object is no longer the pick;
  - `loot`: each item's ID, `q` after a quest item, `x` and the count past one, `coin` for money;
  - `outcome`: `learned`, `known`, `quest_object`, `book`, `forgotten`, `other_cursor` or `source_mismatch`;
  - the map and the spot where the player stood.
- The first chest of each kind does not sparkle, except the 241 on the shipped list (docs/data.md, "Chest list").
- The list is on for everyone, an exception to kit rule 11 (public data opt-in). It lists fixed world objects, not what other players found, so there is nothing to opt into.
- Found and shared chests cover what the list lacks: chests Forever added. Every known chest sparkles, whoever found it; there is no source level to choose.
- No in-game signal tells a chest before it is opened. Tested 2026-11-27 on a chest, a chair, a mailbox and a quest object, all alike: the cursor in both styles and with low-priority objects left out, tooltips (world and link), vignettes, the Opening spell's range, world-loot and loot checks (by GUID too), the active-quest check, interact range, selection type, classification, level, objects coming into range, and the object's model (it does not load by unit, actor or player model).

## Game settings

- On keyboard, it holds three temporary values while any kind is on. Each is held only when the player's own value is lower.
  - Object plates (`SoftTargetIconGameObject 1`), so the picked object has a plate to draw on.
  - The interact range at the gamepad's 20 (`SoftTargetInteractRange 20`), so objects sparkle from as far as on gamepad ("Departs from Blizzard").
  - The interact arc at the gamepad's 1 (`SoftTargetInteractArc 1`), so objects a little to the side sparkle as on gamepad ("Departs from Blizzard").
  - It holds them through the kit (`HoldCVar`, toolkit decision 0127), as another of the toolkit's addons can want the same value: Tackletron does with a fishing pole on. A value goes when nobody wants it.
  - The kit sets a value again if another addon lowers it. Every kind off lets them go.
  - A reload keeps a temporary value, so the kit lets go at `PLAYER_LOGOUT`, which a reload fires too, and it is held again at world entry. Untested in game: whether a removal inside `PLAYER_LOGOUT` takes effect.
  - A removal raises no event (the toolkit's game notes, "Temporary CVars"), so it is noticed when a kind that is on is picked and has no plate.
  - The first time it turns plates on for a player whose own value is off, one line says so.
- With the gamepad interface on, it holds nothing: the game holds the same value itself (`Blizzard_Gamepad/Core.lua`, `SetupCVarsForInputMode`).
- It turns the Interact Key on only with Auto Enable Interact Key checked, which is off by default.
  - It holds `SoftTargetInteract` at Any (3) as a temporary value on keyboard while any kind is on, before the others, so they follow it.
  - Blizzard's checkbox writes only the saved value under a temporary one. Mac, 2026-12-11: with 3 held, unchecking Enable Interact Key left `GetCVar` at 3, the box reopened checked, and removing the hold gave 1.
  - So it listens to Blizzard's checkbox (`Settings.SetOnValueChangedCallback("PROXY_ENABLE_INTERACT")`). Unchecking it turns Auto Enable Interact Key off, held or not, which lets go and leaves the player's own value, unless another of the toolkit's addons still holds the key.
  - Known gap: the kit's letting go raises no event. When the last addon holding the key lets go and this addon's own option is off, the plates, range and arc stay held until a login, reload, the end of combat or an option change. Nothing is picked with the key off, so nothing shows. It matters if a held value is ever seen to do something then.
  - Untested in game: whether that callback taints the settings window.
  - With its keyboard part off, nothing sparkles on keyboard. The options page says so, and one line says so at each login, to a character with any kind on.
  - The value is read at world entry: at addon load it is not the player's own yet (Deck, build a375cf5: off at load, 3 one second later).
  - Blizzard's checkbox is checked only at 3, and unchecking it writes 1 (client 1.60.1.71346, `Blizzard_SettingsDefinitions_Frame/Controls.lua:73-80`).
  - The saved value is account-wide ([BlizzardInterfaceResources, `forever`](https://github.com/Ketho/BlizzardInterfaceResources/blob/forever/Resources/CVars.lua)), and account settings sync through the server while `synchronizeConfig` is on, its default ([Console variables](https://warcraft.wiki.gg/wiki/Console_variables)).
  - Not confirmed: that a 1 written on one machine is what unchecks the box on another ("Open questions").
  - The game can show its "no interact key" tip while 3 is held, for a player with no key bound to it. The tip needs a value above 1, no binding, and `interactKeyWarningTutorial` unset, and closing it sets that (`Blizzard_Tutorials/Blizzard_Tutorials_Frame_Tutorials.lua:94-111`). Not seen in game.
- In combat the game refuses an addon's change to two of the held values.
  - `SoftTargetInteract` and `SoftTargetInteractRange` are secure settings. `SoftTargetInteractArc` and `SoftTargetIconGameObject` are not (BlizzardInterfaceResources, `forever`).
  - `C_CVar.SetTempCVar` and `C_CVar.RemoveTempCVar` are both marked `RequiresNonSecureCVar`, as `SetCVar` is, and return nothing (`Blizzard_APIDocumentationGenerated/CVarDocumentation.lua`). `SetCVar` on a secure setting does nothing in combat ([SetCVar](https://warcraft.wiki.gg/wiki/API_C_CVar.SetCVar)).
  - So a change to those two waits for the end of combat (`PLAYER_REGEN_ENABLED`). The other two change at once.
  - A reload in combat cannot let them go, so the kit saves which it held (`heldCVars`, docs/data.md) and settles them after.
  - Not seen in game: a login, a reload or an option changed in combat.
- Blizzard's interact icon on the picked object follows the player's own `SoftTargetIconInteract`; it is left alone.
- Settled from source (client 1.60.1.71346): `SoftTargetNameplateSize` only turns that icon on or off (`iconSize > 0`, `Blizzard_NamePlates/Blizzard_NamePlates.lua:187-211`). The icon is fixed at 24 by 24 (`Blizzard_NamePlates.xml:261-263`), and the plate's size comes from the nameplate size and style settings, not from it (`Blizzard_NamePlates.lua:510-548` and `630-636`). The gamepad interface holds 20 (`Blizzard_Gamepad/Core.lua:33`). What the client's C side does with it is not in the source.
- Which object the Interact Key picks is the game's own.
  - With the gamepad interface on, the game holds `SoftTargetInteractArc 1` (in front) and `SoftTargetInteractRange 20` (`Blizzard_Gamepad/Core.lua`); every Deck log shows arc 1.
  - The game's own help for the arc: "0 = No yaw arc allowance, must be directly in front. 1 = Must be in front yaw arc. 2 = Can be anywhere in targeting area." (BlizzardInterfaceResources, `forever`). No source gives degrees.
  - On keyboard it holds the same arc 1, as it holds the range. Mac, 2026-12-11, arc 0 (the keyboard's own): an ore vein off to the side was not picked until faced.

## Drawing

- An addon cannot attach an effect to a world object or read where its base is on screen.
  - The game gives only the picked object's nameplate, a screen frame it keeps over the object's top.
  - No API gives an object's base: `nameplateOtherAtBase` is a secure setting, and `ClosestGameObjectPosition` is secret.
- So the sparkle is one of Blizzard's effects as it is: the world's own drifting fireflies (`world/critter/fireflies/fireflies01.m2`, file 190731 in the wago.tools file list).
  - It sits in a `ModelScene` parented to the picked object's plate, centered a little under the plate's bottom, so the engine carries its place every frame.
  - Fireflies are small points of light, so they look right at any distance. A larger burst looks too big far away.
  - With the camera turning, fireflies stay on the object. An effect that sits on the object in the world, such as the loot glitter, slides off a frame drawn over the plate.
- Its size cannot follow the distance: the plate stays at full scale and alpha at every distance (measured walking toward and away from a herb, 2026-11-26), and no distance is readable for objects. The camera zoom scales it ("Zoom").
  - Known gap: on a far pick it pops in too large, sized for an object 6 yards ahead.
  - A Scale and Alpha animation group on the sparkle's `ModelScene` leaves it drawn but unseen. Deck, 2026-12-16, build 2c4b3b1: herbs logged as shown, about 400 frames each, and no fireflies on screen.
  - Known gap: walking toward an object, the sparkle seems to shrink, since the object grows on screen and the sparkle keeps its size.
- It is made with no parent and parented after. With the gamepad interface on, Blizzard's `CreateFrame` hook refreshes the navigation of the parent passed and leaves a parentless frame alone (`Blizzard_GamepadSmartNavigation/SmartNavigation.lua:260-264`, `:1799-1803`).
- Other nameplate addons are not supported: the sparkle hangs on the base plate the client places (`C_NamePlate.GetNamePlateForUnit`, `Blizzard_NamePlates.lua:158-175`), and an addon that hides or rescales it, or sets `SoftTargetIconGameObject` to 0, moves or removes the sparkle.
- Settled from source (client 1.60.1.71346): an addon never gets a forbidden plate. `GetNamePlateForUnit`'s `includeForbidden` defaults to false (`Blizzard_APIDocumentationGenerated/NamePlateDocumentation.lua:18`), Blizzard's own driver passes `issecure()` (`Blizzard_NamePlates.lua:113`), and a forbidden plate arrives as `FORBIDDEN_NAME_PLATE_UNIT_ADDED` (`Blizzard_NamePlates.lua:54-56`), which the sparkle does not listen for. Where the client makes an object's plate forbidden is not in the source.
- Settled from source (client 1.60.1.71346): `SetParent` and `SetPoint` are each checked against the frame given (`CheckAllowChangeParent`, `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:653-657`; `CheckAllowInheritForbiddenLayoutAspects`, `SimpleScriptRegionResizingAPIDocumentation.lua:135-139`). So a plate that refuses the parent may refuse the anchor too, and only the parent is guarded. Whether either refusal raises an error is not in the source. `IsProtectedFunction` on both blocks a call on a protected frame, and the sparkle is an addon's plain frame (the game's general rule, not shown in this source).
- It hides whenever a plate is removed, and the pick is read again: plates are pooled (`Blizzard_NamePlates.lua`, `OnNamePlateRemoved`).
- A soft-target change to a creature or to nothing is not read while no sparkle is shown or waiting for its plate. That was 78% of them (Deck, 2026-12-09 to 2026-12-21, 28,489 events).
- The pick is read on the frame after any other soft-target change, a skill change, a shared chest received, or a plate added while a pick of a kind that is on has none yet, once for a burst: the soft-target event fires twice for one change, skills change three times at login, and a share merges in batches. That plate must be the pick's; where the game will not compare it with the pick (`UnitIsUnit` returns nothing or a secret), the pick is read only once the game gives back a plate for it.
- Blizzard's frames are never written to.
- No outline marks the pick. Outline mode covers quest objectives, mouseover and target only (`Blizzard_SettingsDefinitions_Frame/Mainline/InterfaceOverrides.lua:346-357`; the `Camelot` copy this client loads offers no Outline setting). Tested on the Deck, 2026-11-27: every `Outline` value (0 to 3) and engine outline modes 1 and 2 left the pick unchanged.

Cost:

- The effect loads at world entry, behind the loading screen.
- Deck, build a375cf5, 24 session starts: the load took 1.4 to 3.5 ms at world entry, 7.1 ms once. The sparkle's own work was at most 0.4 ms. The addon's CPU peak was at most 4.4 ms, with no frame over 5 ms.
- The log counts the addon's CPU time, not the time the game takes to draw.

- The first read of each cursor picture in a session is slow, and every later read of it is not. `SetUnitCursorTexture` gives the picture that tells a herb from ore.
  - Deck, 2026-12-09 to 2026-12-12: 73 first reads took up to 37.5 ms, three of them over 36 ms and the rest under 7 ms. 730 later reads took at most 0.7 ms.
  - Mac, same days: 27 first reads took up to 3.0 ms, and 168 later reads at most 0.02 ms.
  - A release makes the same read, so it pays the same. The working build's `soft target` line only makes it first.
  - Loading the pictures first does not work (Deck, 2026-12-12). After `SetAtlas` at world entry, with `SetBlockingLoadsRequested(true)` too, `IsObjectLoaded` was false, and after a full game restart the first reads still took 2.0 and 4.6 ms.
  - Blizzard makes the same call for the plate's icon and the gamepad's interact button (`Blizzard_NamePlates/Blizzard_NamePlates.lua:202`, `Blizzard_GamepadActionBars/MainActionBarFrame.lua:360`). Not measured: whether the game would stall there without this addon.
- Turning sparkles or the Interact Key on mid-play sets up to four game settings in one frame: 6.9 and 9.9 ms on the Deck, 2026-12-11 and 12. It happens once for each change.
- Settled from source (client 1.60.1.71346): Blizzard calls `UpdateAddOnMemoryUsage`, the walk the kit makes at logout, and in a working build 10 seconds after login too, an "Expensive call" and runs it at most once each 15 seconds (`Blizzard_AddOnList/AddonList.lua:775-786`). On the Deck it took 37.5 ms (build 35298f1, 2026-12-12), so a beta or release makes it only at logout.

## Sizes

- An object's size is in the game's data, one step removed.
  - Forever's `GameObjectDisplayInfo` (build 1.60.1.71139) gives each display's bounding box (`GeoBox`, yards).
  - The object-to-display step is in the server's object template, which the client lacks; cmangos classic-db (`gameobject_template.displayId`) has it.
- Measured (width x depth, height, yards): Fishing Bobber 0.6 x 0.8, 0.8; Peacebloom 2.4 x 2.3, 3.0; Mageroyal 5.3 x 4.9, 4.5; Copper Vein 3.5 x 4.6, 6.6; Solid Chest 1.3 x 1.7, 1.3.
- The screen size still cannot be known, since the distance cannot; the proportions can.
- An ore vein has its own look: a drop of 30 and 1.25 of the size, set by eye, 2026-12-10.
  - The Deck's camera wanted 22. The Mac's wanted 38. 30 is halfway.
  - The plate floats a fixed height above the object, so its gap on screen changes with the camera's angle. No API reads that angle (`cameraSavedPitch` does not follow the camera). So one drop cannot sit right from every angle.
- The bobber has its own look: a drop of 25, which sets its swarm on the float rather than a float's height above it, and 0.85 of the size, both set by eye ("Camera"). Mac, 2026-12-18: 0.45 read too small, 0.75 a hair small. Its height against Peacebloom's gives about 0.27.
- A shipped object-to-height table would be public data, opt-in only (kit rule 11), and needs its own decision first.

## Camera

The scene's camera sits behind and above the swarm and looks at it, placed as Blizzard's orbit camera is: the position is the target minus the forward vector times the distance, and the orientation is set by yaw, pitch and roll (`Blizzard_SharedXML/Shared/ModelSceneCameras/OrbitCameraMixin.lua`).

| Number | Value | Reason |
|---|---|---|
| Distance times tan(view / 2) | 12 x tan(0.39) = 4.93 | The framing: how large the swarm is in its window, fixed by eye on the Deck. Any distance and view with this product frame the swarm the same |
| View | 0.78 | Set with distance 12 to keep that framing. No measurement stands behind the value itself |
| Pitch | 0.3 | The angle down onto the node. No measurement stands behind it; tune it by eye on the Mac with the mouse wheel |

The drop below the plate (`DROP`), the ore's and the bobber's looks (`LOOKS`), each firefly's size (`PARTICLE_SCALE`), the pace (`BASE_SPEED`) and the swarm numbers (`SWARM_LAYERS`, `SWARM_OFFSET_SECONDS`, `SWARM_SPEED_STEP`) are set by eye too; no measurement stands behind them.

## Zoom

The sparkle grows and shrinks with the camera zoom as an object does. Measured on the Mac, 2026-11-27, keyboard, from screen captures matched by time to the logged zoom (object widths in pixels, in a 0.64 scale crop):

| Object, distance | Zoom 15 | 10 | 5 | 2 or 1 | Fit |
|---|---|---|---|---|---|
| Earthroot (1619), standing close | 40 | 58 | 90 | 147 (zoom 2) | 1 / (zoom + 3) |
| Copper Vein (1731), at the edge of the pick | 59 | 70 | 88 | 112 (zoom 1) | 1 / (zoom + 15) |

- One over the width rises in a straight line with the zoom in both runs. The yards added are the object's distance ahead of the camera's pivot.
- That distance cannot be read, so the sparkle uses 6 yards: its error is the same factor (about 1.7 from zoom 0 to 15) at both ends.
- The size is anchored to scale 2.0 at zoom 5.55: 2.0 x 11.55 / (zoom + 6), held at its zoom-5 size closer in.
- Why 2.0: on the Deck, 2026-12-08, the same fireflies effect placed in the world (Dustwallow Marsh) drew at about 7 to 9 pixels with a soft halo, ours at 1.6 about 5 pixels with none; 2.0 is a quarter larger.
- Why the hold: on the Mac, 2026-12-08 (a screen recording at 60 frames a second, a Khadgar's Whisker about 3 yards ahead), zooming from 5 to 0 grew the herb about 2.7 times and the sparkle 1.8 times, and the fireflies spread and climbed over the herb's top within half a second of the closest zoom.
- Two objects and two characters; a character of another height moves the numbers a little.
- Close in, below zoom 6 or so, the game removes the picked object's plate and adds it again a moment later (Mac, 2026-12-08, Khadgar's Whisker and Goldthorn: plate removed then added within a second, three times). The pick is read again on the next frame, not inside the removal, where the game still gives back the plate being removed.
- The zoom has no event. Each call that starts a zoom is hooked, and the size follows every frame until the camera holds still 0.3 seconds:
  - the mouse wheel calls `CameraZoomIn` and `CameraZoomOut`;
  - a held zoom key calls `MoveViewInStart` or `MoveViewOutStart` on key down, and `CameraZoomIn` or `CameraZoomOut` only on key up (`Blizzard_FrameXML/Bindings_Standard.xml`, `CAMERAZOOMIN` and `CAMERAZOOMOUT`);
  - the gamepad stick calls `CameraZoomIn` and `CameraZoomOut` each frame it is held (`Blizzard_GamepadTargeting/TargetLogic.lua`, `UpdateCameraZoom`). Unverified in game.
  - Settled from source (client 1.60.1.71346): the stick zooms only while the HUD modifier is held (both shoulders, the kit's game notes, "Gamepad buttons and bars"), or toggled on with `GamepadHudModifierUsesToggle`, and the gamepad action bar is shown (`TargetLogic.lua:187-199`; the right stick's axis binding, `:216`). It calls the global functions (`:78-84`), so the hooks see it. `Blizzard_GamepadTargeting` loads for this client's game type (`AllowLoadGameType: camelot`, its TOC), as `Blizzard_Gamepad` does, whose temporary values every Deck log shows. What the right stick does without the modifier is not in the UI source.
- Each sparkle shown starts the same follow, so a zoom still easing when it shows, or when its plate is added again, is followed. Any other zoom change is picked up the next time a sparkle shows.

## Departs from Blizzard

- The sparkle is parented to Blizzard's object nameplate (`C_NamePlate.GetNamePlateForUnit`), against the kit's gamepad lesson that addon code reaching into Blizzard's frames taints their state (kit docs/game.md, "Gamepad").
  - Blizzard's way: its own soft-target icon is a child frame of the plate (`SoftTargetFrame`, `Blizzard_NamePlates/Blizzard_NamePlates.xml`), set by the plate's own secure code (`Blizzard_NamePlates.lua`).
  - Why: the plate is the only screen place the game keeps over an object ("Drawing"); parented, the engine carries the sparkle each frame, and it stays on the object as the camera turns, where an effect placed in the world slides off.
  - Measurement: none yet. The working build's blocked-action log and `sparkle parented` `to_plate=false` are the lines that would show harm.
  - What would let it go: a blocked action or taint traced to the parent in a working log, or an API that places an addon frame over a world object without the plate.
  - Approved 2026-12-09.
- The `ModelScene` and its camera are built in Lua.
  - Blizzard's way: a scene set from a database record (`ModelSceneMixin:SetFromModelSceneID`, `Blizzard_SharedXML/ModelSceneMixin.lua`).
  - Why: the size is matched to the world's own fireflies, which needs the camera and particle scale set in code ("Camera").
  - Measurement: Deck, 2026-12-08, 7 to 9 pixels in the world, ours about 5 at scale 1.6 ("Zoom"); the build was not recorded.
  - Assumption, unchecked: no scene record frames this effect.
  - What would let it go: a scene record that frames this effect at the matched size.
  - Approved 2026-12-09.
- `CameraZoomIn`, `CameraZoomOut`, `MoveViewInStart` and `MoveViewOutStart` are hooked, and the size follows each frame until the camera holds still 0.3 seconds.
  - Blizzard's way: none: the zoom has no event and no UI code reads `GetCameraZoom` (client 1.60.1.71346).
  - Measurement: an object's width changed 3.7 times from zoom 15 to 2 (Mac, 2026-11-27, Earthroot, 40 to 147 pixels; the build was not recorded), and the camera eases to a new zoom over several frames ("Zoom").
  - What would let it go: a zoom event.
  - Approved 2026-12-09.

- On keyboard, the interact range is held at 20, the gamepad interface's value, above the keyboard's 10.
  - Blizzard's way: 10 on keyboard, 20 with the gamepad interface on (`Blizzard_Gamepad/Core.lua`, `SetupCVarsForInputMode`).
  - Why: objects sparkle from as far as on gamepad. The range only picks the target. Deck, 2026-12-11: out of reach, the interact button is greyed and a press does nothing, and the nearest object still takes the pick.
  - The game still ends a herb's pick short of 20. Mac, 2026-12-11, Mageroyal: picked with a plate out to 16.1 yards, none from 17.4 (distance from `UnitPosition`).
  - It goes no higher than the gamepad's 20, and never lowers a player's own higher value.
  - What would let it go: a keyboard case where the farther pick makes the Interact Key act on the wrong object.
  - Approved 2026-12-11 (`cairn:4bpdf`).
- On keyboard, the interact arc is held at 1, the gamepad interface's value, above the keyboard's 0.
  - Blizzard's way: 0 on keyboard, straight ahead only, and 1 with the gamepad interface on (`Blizzard_Gamepad/Core.lua`, `SetupCVarsForInputMode`).
  - Why: Mac, 2026-12-11, arc 0: an ore vein off to the side was not picked, so did not sparkle, until faced.
  - It goes no wider than the gamepad's 1, and never narrows a player's own wider value.
  - What would let it go: a keyboard case where the wider arc makes the Interact Key act on the wrong object.
  - Approved 2026-12-11 (`cairn:4bpdf`).

- With Auto Enable Interact Key checked, it turns the Interact Key on as a temporary value on keyboard.
  - Blizzard's way: the keyboard part is the player's own checkbox, off by default (`Blizzard_SettingsDefinitions_Frame/Controls.lua`). Blizzard's own temporary values set only 0 or 1 (`Blizzard_Gamepad/Core.lua`, `Blizzard_GamepadTargeting/TargetLogic.lua`).
  - Why: Enable Interact Key kept ending up off on the Mac, and nothing sparkles on keyboard with it off. The temporary value is never saved, so it never syncs to another machine.
  - It is off by default, and unchecking Blizzard's box turns it off.
  - What would let it go: Enable Interact Key staying on across machines, or the callback tainting the settings window.
  - Approved 2026-12-11 (`cairn:4bpdf`). Replaces toolkit decision 0072.

## Known limits

- One object at a time, within the game's interact range: the game picks one target.
- Where the game hides unit identity (`UnitGUID` and `PLAYER_SOFT_INTERACT_CHANGED` are marked `SecretWhenUnitIdentityRestricted`, `UnitDocumentation.lua`), a chest does not sparkle. The fishing bobber is also known only by its ID. Whether it is hidden there is not seen.
  - A dungeon is such a place. Deck, instances 48 and 2998, 2026-12-09 and 13: `guid=?:?` on every pick there.
  - A herb or ore needs only its cursor. Deck, instance 2998, 2026-12-13: a herb's `UnableGatherHerbs` cursor and its plate were readable. Its sparkle there is not yet seen ("Open questions").
  - A chest has the plain interact cursor, as a chair or a lever has, and only its ID tells it apart. Its ID is readable once it is opened (`GetLootSourceInfo`), which is too late. One line says so at the first dungeon (docs/voice.md).
  - Known gap: a chest opened there is not learned, since the hidden pick cannot be matched to the loot's source. It matters if a chest found first in a dungeon also stands in the open world.
  - Settled from source (client 1.60.1.71346): that marking makes a value secret for a unit that is not player-controlled or in the group (`Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua:130-132`), and one restriction type is a map that applies addon restrictions (`RestrictedActionsConstantsDocumentation.lua:30`; "such as a dungeon or raid", `SecretPredicatesDocumentation.lua:72`). A readable pick whose plate is forbidden ("Drawing") waits only until the pick changes, read again when its own plate is added, or when any plate is added that cannot be compared with it and the pick now has a plate; no timer runs. The "now has a plate" part rests on an assumption (next).
- Assumption: an unreadable comparison reads the pick again only if `C_NamePlate.GetNamePlateForUnit` already gives back the pick's plate while that plate's own `NAME_PLATE_UNIT_ADDED` runs. Blizzard looks a plate up by its own `nameplateN` token in that event (`Blizzard_NamePlates.lua`); nothing in the source shows the `softinteract` token resolves then. If it does not, such a pick waits until the pick changes ("Open questions").
- Settled from source (client 1.60.1.71346): no UI code turns the Interact Key off while mounted, flying or on a taxi; the game's one change is in a fight (`TargetLogic.lua:99-105`). Whether the client picks objects then is for the game ("Open questions").
- The sparkle sizes to the zoom set (`GetCameraZoom`), not to a camera a wall pulls in: no call gives an addon the game camera's real distance, and the pick's plate keeps one size. Measured on the Deck, 2026-12-09: plate scale 1.152 at every zoom from 0 to 15, a wall pulling the camera in included (`nameplateMinScale` 0.8, `nameplateMaxScale` 1, both distances 10).
- An object anyone can open that also drops a quest item is learned only by a player not on that quest. Its loot looks like a quest object's, so a player on the quest also forgets it, found or shared, until they open it without the quest item.

## Open questions

Each names the working-build line that will answer it (Troubleshooting.lua names the new ones).

| Question | The line that answers it |
|---|---|
| Does a herb or ore sparkle in a dungeon? | `sparkle shown` `kind=` with `id=-`, after a `zone` line with `instance_type` |
| Are raids and battlegrounds as dungeons are: the pick's GUID secret, its plate readable? | `soft target` `guid=` and `plate=` after a `zone` line with `instance_type` |
| Does `SetUnitCursorTexture` give another size than `_64` with Cursor Size changed? | `soft target` `cursor=` |
| Does the sparkle's size follow UI scale, and does the plate's scale differ between the Deck and the Mac? | `soft target` `plate_scale=` at each pick; `screenshot` `plate_scale=` and `sparkle_scale=`; beside the kit's `device` `ui_scale=` |
| Does the game pick objects while mounted, flying or on a taxi, and how often do plates come and go then? | `travel changed`, then `soft target`, `plate added` and `plate removed` and their event counts |
| Are the cursor names the same in another language? | `soft target` `cursor=` on that client |
| Does a refused parent, or the anchor after it, raise an error? | `sparkle parented` `to_plate=false`, and any error line with Sparkles.lua `Show` in its stack |
| What cursor does a locked chest show, and should it count as a chest? | `object looted` `outcome=other_cursor` on a locked chest, beside `soft target` `cursor=` |
| Does the Deck's stick zoom reach the zoom hooks? | `camera zoomed` while the HUD modifier is held |
| While a plate's own `NAME_PLATE_UNIT_ADDED` runs, does the game already give back a plate for the pick? | `plate added` `pick_plate=` on the pick's own plate (`is_soft=true`) |
| Does drawing the sparkle make the game's frames longer? | `sparkle frames` `shown_ms=` against `after_ms=` |
| Does a 1 saved on one machine uncheck Enable Interact Key on another? | `state` `softtargetinteract=` and `synchronizeconfig=` at login on both machines, after a change on one |
| When in a login does that 1 arrive? | `interact settings` `stage=` (`variables_loaded`, `world_entered`, `settled` ten seconds later) and `key=`, on keyboard with Auto Enable Interact Key off |
| Do the game's two other reach settings change what is picked? | `interact settings` `only_in_range=` and `range_is_hard=` |
| Does anything readable in a dungeon tell a chest from a chair or a door? | `soft target` `interactable=`, `highlight=`, `widgets_only=` and `widget_set=`, each on a chest and on a chair |
