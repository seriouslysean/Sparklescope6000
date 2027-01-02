# Design

One job: a sparkle on the herb, ore, chest or fishing bobber the Interact Key has picked.

- Three checkboxes: Herbs and Ore, Chests and Containers, Fishing Bobber.
- Herbs show only with Herbalism and ore only with Mining, so one box serves herbalists and miners alike.
- Quest items and corpses keep the game's own sparkle.
- Options save on the account, and Character Specific Settings lets one character keep its own (toolkit decision 0144). What was found and what is said once stay the account's.
- Decisions are in the toolkit's docs/decisions.
- "From source" means read in Blizzard's UI source for client 1.60.1.71346. No file cited here changed through 71619.

## How each kind is recognized

| Kind | Recognized by | Also needs |
|---|---|---|
| Herbs | `GatherHerbs` cursor, or `UnableGatherHerbs` | Herbalism known (skill line 182) |
| Ore | `Mine` cursor, or `UnableMine` | Mining known (skill line 186) |
| Fishing bobber | Game object ID 35591 | |
| Chests | `Interact` cursor, or `UnableInteract`, and an object ID on the shipped list or learned from loot | |

- The game picks one object at a time (`softinteract`, `PLAYER_SOFT_INTERACT_CHANGED`) within its interact range.
- The kind comes from the cursor the game would show. `SetUnitCursorTexture` gets `preferGamepadIcon` false, so it gives the kind's cursor and not the gamepad button (measured in game, 2026-11-25 and 2026-11-26).
- A cursor is matched without its size and case.
  - From source, the crosshair art exists at sizes other than 64 (`crosshair_inspect_32`, `Blizzard_GamepadActionBars/MainActionBarFrame.lua:611`, and `Crosshair_PVP_128`, `Blizzard_Gamepad/UI/Radials/GamepadRadial.lua:728`). Cursor Size offers 32 to 128 (`Blizzard_SettingsDefinitions_Frame/Accessibility.lua:119-133`).
  - The source does not say whether `SetUnitCursorTexture` ever gives a size other than `_64`.
- Nothing matched is translated text, by inference from source. Cursor names are art names set by literal, and none is a global string. The GUID's first field and the CVar names are identifiers, and Blizzard's own code reads GUID fields by position (`Blizzard_PTRFeedback/Blizzard_PTRFeedback_Tooltips.lua:124`). Untested on a client in another language.

### Chests

- A chest shows the same cursor as a chair or a bench, and no signal tells them apart before one is opened.
  - The client has no list of chests. They are server objects, and its `GameObjects` table holds none.
  - Object tooltips return no lines, and no vignette marks one.
  - Tested 2026-11-27 on a chest, a chair, a mailbox and a quest object, all alike: the cursor in both styles and with low-priority objects left out, tooltips (world and link), vignettes, the Opening spell's range, world-loot and loot checks (by GUID too), the active-quest check, interact range, selection type, classification, level, objects coming into range, and the object's model (it does not load by unit, actor or player model).
  - `UnitHasLootInteraction`, which Blizzard's interact button asks of the pick (`Blizzard_GamepadActionBars/MainActionBarFrame.lua:325`), answers no for a closed Solid Chest and for a bench, both in reach (2026-11-25). It answers yes for a corpse.
  - The Deck's log agrees (2026-12-21). `UnitIsInteractable`, `UnitNameplateShowsWidgetsOnly` and `UnitWidgetSet` read alike for every object with a readable ID, and `UnitHasMouseoverHighlight` differs within one object.
- A chest that needs lockpicking likely shows another cursor, so it would not sparkle even though it is listed. The client's `LockType` table gives that lock the cursor `PickLock`, as it gives herbs `GatherHerbs` and ore `Mine` (1.60.1.71619). 25 of the 241 have such a lock ("Open questions").
- So a chest is known from the shipped list of 241 (docs/data.md, "Chest list"), or learned the first time one of its kind is opened.
- Food and drink set out on tables never sparkles and is never learned (`SET_OUT`, `Finds.lua`). It opens like a chest, so 15 kinds were on the list. A table of Festive Mugs sparkled one mug after another (Deck, 2026-12-31).
- An object opened with Tinkering is never learned, and one learned before is forgotten when opened again (`TINKERING`, `Sparkles.lua`), so a new kind of table food needs no entry unless the shipped list names it.
  - The cast is kept with the object picked as it began. All 71 objects opened on the Deck from 2026-12-31 to 2027-01-01 were the one picked then. In the whole log the pick had moved by the loot 16 times.
  - The client opens each kind of lock with its own spell. Chests take `Open` (3365, a Battered Chest), and a Festive Mug takes `Open Tinkering` (6477, Deck, 2026-12-31). Nothing tells the two apart before the first one is opened.
  - In a public Classic database 84 placed containers open this way, and 25 are on the shipped list, which still sparkle unless they are `SET_OUT`. Nearly all of the other 59 hold quest items, which are never learned anyway. The cost is the few that are real finds, such as the Giant Softshell Clam.
- The list is on for everyone, an exception to kit rule 13 (public data is opt-in). It lists fixed world objects, not what other players found, so there is nothing to opt into.
- Learned chests cover what Forever added. They stay on the account that found them and are never sent, for the least friction (toolkit decision 0140).
- The looted object is the loot's own source (`GetLootSourceInfo`), since the pick can move on before the loot arrives. Deck, 2026-12-19: a library book's loot came with another object picked.
- Learning still needs the pick on the looted object, for its cursor.
- Each loot window counts once. Auto loot can raise `LOOT_READY` alone (kit docs/game.md, "Names, loot and places").
- Loot that holds a quest item is a quest object's, and loot of only Reagent class items is a book's. Neither teaches anything, and one learned before is forgotten when opened, whatever is picked by then.
  - 40 of the 46 Reagent class items are the library's books, each found once (Forever ItemSparse, 1.60.1.71542). Mac, 2026-12-18: a Book (463214) and a Manual (423896) had been learned.
  - A quest crate drops only quest items (Flintfire's Shipment). Some quest objects drop ordinary loot beside the quest item (Mathystra Relic). Either opens only for a player on its quest, and the game sparkles it for that player.

Each object looted leaves one `object looted` line in the log, in a beta too, so the chest list can grow from players' logs.

- It holds `id`, `object_name` (`?` when the object is no longer the pick, or the client hides the pick's ID, as in a dungeon), the map and the spot where the player stood.
- `loot` gives each item's ID, `q` after a quest item, `x` and the count past one, and `coin` for money.
- `outcome` is `learned`, `known`, `quest_object`, `book`, `forgotten`, `other_cursor`, `set_out`, `tinkering` or `source_mismatch`.
  - `other_cursor` is an object with neither a herb's, an ore's nor the plain interact cursor.
  - `source_mismatch` is ordinary loot from an object that is no longer the pick, which can be a herb or ore. In a dungeon it is also a chest that is still the pick, since the client hides the pick's ID ("Known limits").
- Loot from a bag item, a creature or the bobber, and a picked herb's or ore's own loot, leave no line.

## Game settings

On keyboard, it holds temporary values while any kind is on, each only when the player's own value is lower. The first three are held only while the Interact Key is on, by the player's own value or by the last one, which is set first.

| Setting | Held at | Why |
|---|---|---|
| `SoftTargetIconGameObject` | 1 | The picked object gets a plate to draw on |
| `SoftTargetInteractRange` | 20, the gamepad's | Objects sparkle from as far as on gamepad |
| `SoftTargetInteractArc` | 2, wider than the gamepad's 1 | Objects beside the player sparkle without facing them |
| `SoftTargetInteract` | 3 (Any) | Only with Auto Enable Interact Key checked, which is off by default |

- With the gamepad interface on, it holds nothing. The game holds the plates, range and arc itself (`Blizzard_Gamepad/Core.lua`, `SetupCVarsForInputMode`), and every Deck log shows arc 1.
- It holds them through the kit (`HoldCVar`, toolkit decision 0127), as another of the toolkit's addons can want the same value. A value goes when nobody wants it, and is set again if another addon lowers it.
- Each is held "at least". Another of the toolkit's addons can hold one "at most", which wins and can lower the player's own value until it is let go. Tackletron needs that for the arc, since a wide one picks a person beside the player in place of the bobber.
- A removal raises no event (kit docs/game.md, "Temporary CVars"), so it is noticed when a kind that is on is picked and has no plate.
- A reload keeps a temporary value, so the kit lets go at `PLAYER_LOGOUT`, which a reload fires too, and holds it again at world entry. Untested in game: whether a removal inside `PLAYER_LOGOUT` takes effect.
- The first time it turns plates on for a player whose own value is off, one line says so.
- The game's own help for the arc: "0 = No yaw arc allowance, must be directly in front. 1 = Must be in front yaw arc. 2 = Can be anywhere in targeting area." ([BlizzardInterfaceResources, `forever`](https://github.com/Ketho/BlizzardInterfaceResources/blob/forever/Resources/CVars.lua)). No source gives degrees.
- Blizzard's interact icon follows the player's own `SoftTargetIconInteract` and is left alone.
- From source, `SoftTargetNameplateSize` only turns that icon on or off (`Blizzard_NamePlates/Blizzard_NamePlates.lua:187-211`).
  - The icon is fixed at 24 by 24 (`Blizzard_NamePlates.xml:261-263`), and the plate's size comes from the nameplate size and style settings (`Blizzard_NamePlates.lua:510-548` and `630-636`).
  - The gamepad interface holds 20 (`Blizzard_Gamepad/Core.lua:33`). What the client's C side does with it is not in the source.

### The Interact Key

- With its keyboard part off, nothing sparkles on keyboard. The options page says so, and a voiced line that ends with the reason says so at each login with any kind on.
- The value is read at world entry or later, since at addon load it is not the player's own yet (Deck, build a375cf5: off at load, 3 one second later).
- Blizzard's checkbox is checked only at 3, and unchecking it writes 1 (from source, `Blizzard_SettingsDefinitions_Frame/Controls.lua:73-80`).
- That checkbox writes only the saved value under a temporary one. Mac, 2026-12-11: with 3 held, unchecking Enable Interact Key left `GetCVar` at 3, the box reopened checked, and removing the hold gave 1.
- So it listens to the checkbox (`Settings.SetOnValueChangedCallback("PROXY_ENABLE_INTERACT")`). Unchecking it turns Auto Enable Interact Key off, held or not. That leaves the player's own value, unless another of the toolkit's addons still holds the key.
  - Seen on the Mac, 2026-12-23: unchecking it turned the option off. Not checked: whether that callback taints the settings window.
- Known gap: the kit's letting go raises no event. When the last addon holding the key lets go and this addon's own option is off, the plates, range and arc stay held until a login, reload, the end of combat or an option change. Nothing is picked with the key off, so nothing shows. It matters if a held value is ever seen to do something then.
- The saved value is account-wide (BlizzardInterfaceResources, `forever`), and account settings sync through the server while `synchronizeConfig` is on, its default ([Console variables](https://warcraft.wiki.gg/wiki/Console_variables)). Not confirmed: that a 1 written on one machine is what unchecks the box on another.
- The game can show its "no interact key" tip while 3 is held, for a player with no key bound to it. The tip needs a value above 1, no binding, and `interactKeyWarningTutorial` unset, and closing it sets that (`Blizzard_Tutorials/Blizzard_Tutorials_Frame_Tutorials.lua:94-111`). Not seen in game.

### Combat

- `SoftTargetInteract` and `SoftTargetInteractRange` are secure settings, so the game refuses an addon's change to them in combat. `SoftTargetInteractArc` and `SoftTargetIconGameObject` are not (BlizzardInterfaceResources, `forever`).
  - `C_CVar.SetTempCVar` and `C_CVar.RemoveTempCVar` are both marked `RequiresNonSecureCVar`, as `SetCVar` is, and return nothing (`Blizzard_APIDocumentationGenerated/CVarDocumentation.lua`). `SetCVar` on a secure setting does nothing in combat ([SetCVar](https://warcraft.wiki.gg/wiki/API_C_CVar.SetCVar)).
- A change to those two waits for the end of combat (`PLAYER_REGEN_ENABLED`). The other two change at once.
- A reload in combat cannot let them go, so the kit saves which it held (`heldCVars`, docs/data.md) and settles them after.
- Not seen in game: a login, a reload or an option changed in combat.

## Drawing

- An addon cannot attach an effect to a world object or read where its base is on screen.
  - The game gives only the picked object's nameplate, a screen frame it keeps over the object's top.
  - `nameplateOtherAtBase` is a secure setting, and `ClosestGameObjectPosition` is secret.
- So the sparkle is the world's own drifting fireflies (`world/critter/fireflies/fireflies01.m2`, file 190731 in the wago.tools file list), in a `ModelScene` parented to the plate. The engine carries its place every frame.
  - Small points of light look right at any distance. A larger burst looks too big far away.
  - Fireflies stay on the object as the camera turns. An effect that sits on the object in the world, such as the loot glitter, slides off a frame drawn over the plate.
- Its size cannot follow the distance. The plate stays at full scale and alpha at every distance (measured walking toward and away from a herb, 2026-11-26), and no distance is readable for objects.
  - Known gap: on a far pick it pops in too large, sized for an object 6 yards ahead.
  - Known gap: walking toward an object, the sparkle seems to shrink, since the object grows on screen and the sparkle keeps its size.
  - A Scale and Alpha animation group on the `ModelScene` leaves it drawn but unseen. Deck, 2026-12-16, build 2c4b3b1: herbs logged as shown, about 400 frames each, and no fireflies on screen.
- It is made with no parent and parented after. With the gamepad interface on, Blizzard's `CreateFrame` hook refreshes the navigation of the parent passed and leaves a parentless frame alone (`Blizzard_GamepadSmartNavigation/SmartNavigation.lua:260-264`, `:1799-1803`).
- Blizzard's frames are never written to.
- Other nameplate addons are not supported. The sparkle hangs on the base plate the client places (`C_NamePlate.GetNamePlateForUnit`, `Blizzard_NamePlates.lua:105-119`). An addon that hides or rescales it, or sets `SoftTargetIconGameObject` to 0, moves or removes the sparkle.
- From source, an addon never gets a forbidden plate.
  - `GetNamePlateForUnit`'s `includeForbidden` defaults to false (`Blizzard_APIDocumentationGenerated/NamePlateDocumentation.lua:18`), and Blizzard's own driver passes `issecure()` (`Blizzard_NamePlates.lua:113`).
  - A forbidden plate arrives as `FORBIDDEN_NAME_PLATE_UNIT_ADDED` (`Blizzard_NamePlates.lua:54-56`), which the sparkle does not listen for. Where the client makes an object's plate forbidden is not in the source.
- From source, `SetParent` and `SetPoint` are each checked against the frame given (`CheckAllowChangeParent`, `Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:653-657`, and `CheckAllowInheritForbiddenLayoutAspects`, `SimpleScriptRegionResizingAPIDocumentation.lua:135-139`).
  - A plate that refuses the parent may refuse the anchor too, and only the parent is guarded. Whether either refusal raises an error is not in the source.
  - `IsProtectedFunction` on both blocks a call on a protected frame, and the sparkle is an addon's plain frame (the game's general rule, not shown in this source).
- No outline marks the pick. Outline mode covers quest objectives, mouseover and target only (`Blizzard_SettingsDefinitions_Frame/Mainline/InterfaceOverrides.lua:346-357`), and the `Camelot` copy this client loads offers no Outline setting. Deck, 2026-11-27: every `Outline` value (0 to 3) and engine outline modes 1 and 2 left the pick unchanged.

### When the pick is read

- After a soft-target change, a skill change or an added plate, it is read on the next frame, once for a burst. The soft-target event fires twice for one change, and skills change three times at login.
- A soft-target change to a creature or to nothing is not read while no sparkle is shown or waiting for its plate. That was 78% of them (Deck, 2026-12-09 to 2026-12-21, 28,489 events).
- A sparkle hides whenever its plate is removed, and the pick is read again, since plates are pooled (`Blizzard_NamePlates.lua`, `OnNamePlateRemoved`).
- A pick that could sparkle waits for its plate before its cursor is read, since nothing can be drawn without one ("Cost").
- An added plate counts only while a pick waits for one, and only when it is the pick's.
- Where the game will not compare the two (`UnitIsUnit` returns nothing or a secret), every added plate has the waiting pick read again. While it has no plate, that reads no cursor.

## Cost

- The effect loads at world entry, behind the loading screen.
- Deck, build a375cf5, 24 session starts: the load took 1.4 to 3.5 ms, 7.1 ms once. The sparkle's own work was at most 0.4 ms. The addon's CPU peak was at most 4.4 ms, with no frame over 5 ms.
- The log counts the addon's CPU time, not the time the game takes to draw.
- The first read of each cursor picture in a session is slow, in a release too.
  - Deck, 2026-12-09 to 2026-12-12: 73 first reads took up to 37.5 ms, three of them over 36 ms and the rest under 7 ms. 730 later reads took at most 0.7 ms.
  - Mac, same days: 27 first reads took up to 3.0 ms, and 168 later reads at most 0.02 ms.
  - Loading the pictures first does not work (Deck, 2026-12-12). After `SetAtlas` at world entry, with `SetBlockingLoadsRequested(true)` too, `IsObjectLoaded` was false, and after a full game restart the first reads still took 2.0 and 4.6 ms.
  - Blizzard makes the same call for the plate's icon and the gamepad's interact button (`Blizzard_NamePlates.lua:202`, `MainActionBarFrame.lua:360`), so on an object with a plate the picture is mostly loaded already.
  - The Deck's log agrees (2026-12-09 to 2026-12-20). With no plate yet, 158 of 431 first reads took 1 ms or more, 21 of them 35.7 to 38.7 ms. With the plate there, 11 of 180 did, 8.1 ms at most. Another took 40.4 ms on 2026-12-26.
  - So the cursor is read only once the plate is there. A herb, ore or chest picked before its plate is then read once, not twice.
  - Not measured: whether the game's own first load stalls the frame as long. If it does, the stall stays and is no longer this addon's.
- Turning sparkles or the Interact Key on mid-play sets up to four game settings in one frame, once for each change. It took 6.9 and 9.9 ms (Deck, 2026-12-11 and 12).
- The kit calls `UpdateAddOnMemoryUsage` at logout in a working build only. It took 37.5 ms (Deck, build 35298f1, 2026-12-12), so a player's build never calls it. Blizzard calls it an "Expensive call" and runs it at most once each 15 seconds (from source, `Blizzard_AddOnList/AddonList.lua:775-786`).

## Sizes

- An object's size is in the game's data, one step removed.
  - Forever's `GameObjectDisplayInfo` (build 1.60.1.71139) gives each display's bounding box (`GeoBox`, yards).
  - The object-to-display step is in the server's object template, which the client lacks. cmangos classic-db (`gameobject_template.displayId`) has it.
- Measured (width x depth, height, yards): Fishing Bobber 0.6 x 0.8, 0.8; Peacebloom 2.4 x 2.3, 3.0; Mageroyal 5.3 x 4.9, 4.5; Copper Vein 3.5 x 4.6, 6.6; Solid Chest 1.3 x 1.7, 1.3.
- The screen size cannot be known, since the distance cannot. The proportions can.
- An ore vein has a drop of 30 and 1.25 of the size, set by eye, 2026-12-10. The Deck's camera wanted a drop of 22 and the Mac's 38, and 30 is halfway.
- One drop cannot sit right from every angle. The plate floats a fixed height above the object, so its gap on screen changes with the camera's angle, and no API reads that angle (`cameraSavedPitch` does not follow the camera).
- The bobber has a drop of 25, which sets its swarm on the float, and 0.85 of the size, both set by eye. Mac, 2026-12-18: 0.45 read too small, 0.75 a hair small. Its height against Peacebloom's gives about 0.27.
- A shipped object-to-height table would be public data, opt-in only (kit rule 13), and needs its own decision first.

## Camera

The scene's camera sits behind and above the swarm and looks at it, placed as Blizzard's orbit camera is (`Blizzard_SharedXML/Shared/ModelSceneCameras/OrbitCameraMixin.lua`).

| Number | Value | Reason |
|---|---|---|
| Distance times tan(view / 2) | 12 x tan(0.39) = 4.93 | How large the swarm is in its window, fixed by eye on the Deck. Any distance and view with this product frame it the same |
| View | 0.78 | Keeps that framing at distance 12. No measurement stands behind the value itself |
| Pitch | 0.3 | The angle down onto the node. No measurement stands behind it |

The drop (`DROP`), the looks (`LOOKS`), each firefly's size (`PARTICLE_SCALE`), the pace (`BASE_SPEED`) and the swarm numbers (`SWARM_LAYERS`, `SWARM_OFFSET_SECONDS`, `SWARM_SPEED_STEP`) are set by eye too, with no measurement behind them.

## Zoom

The sparkle grows and shrinks with the camera zoom as an object does. Measured on the Mac, 2026-11-27, keyboard, from screen captures matched by time to the logged zoom (object widths in pixels, in a 0.64 scale crop):

| Object, distance | Zoom 15 | 10 | 5 | 2 or 1 | Fit |
|---|---|---|---|---|---|
| Earthroot (1619), standing close | 40 | 58 | 90 | 147 (zoom 2) | 1 / (zoom + 3) |
| Copper Vein (1731), at the edge of the pick | 59 | 70 | 88 | 112 (zoom 1) | 1 / (zoom + 15) |

- One over the width rises in a straight line with the zoom in both runs. The yards added in the fit are the object's distance ahead of the camera's pivot. That distance cannot be read, so the sparkle uses 6 yards, whose error is the same factor (about 1.7 from zoom 0 to 15) at both ends.
- These are two objects and two characters. A character of another height moves the numbers a little.
- The size is 2.0 x 11.55 / (zoom + 6), which is 2.0 at zoom 5.55, and holds at its zoom-5 size closer in.
  - Why 2.0: on the Deck, 2026-12-08, the same effect placed in the world (Dustwallow Marsh) drew at about 7 to 9 pixels with a soft halo, and ours at 1.6 about 5 pixels with none. 2.0 is a quarter larger.
  - Why the hold: on the Mac, 2026-12-08 (a screen recording at 60 frames a second, a Khadgar's Whisker about 3 yards ahead), zooming from 5 to 0 grew the herb about 2.7 times and the sparkle 1.8 times. The fireflies spread and climbed over the herb's top within half a second of the closest zoom.
- Below zoom 6 or so, the game removes the picked object's plate and adds it again (Mac, 2026-12-08, Khadgar's Whisker and Goldthorn, within a second, three times). The pick is read on the next frame, since inside the removal the game still gives back the plate being removed.
- The zoom has no event, so each call that starts a zoom is hooked, and the size follows every frame until the camera holds still 0.3 seconds. Each sparkle shown starts the same follow, so a zoom still easing when it shows, or when its plate is added again, is followed. Any other zoom change is picked up the next time a sparkle shows.
  - The mouse wheel calls `CameraZoomIn` and `CameraZoomOut`.
  - A held zoom key calls `MoveViewInStart` or `MoveViewOutStart` on key down, and the first two only on key up (`Blizzard_FrameXML/Bindings_Standard.xml`, `CAMERAZOOMIN` and `CAMERAZOOMOUT`).
  - From source, the gamepad stick calls the first two each frame it is held. They are the global functions, so the hooks see it (`Blizzard_GamepadTargeting/TargetLogic.lua:78-84`). Deck, 2026-12-09, controller in hand: 18 zooms logged from hooks on those two functions, from 0 to 15, and the sparkle's size changed with them.
  - The stick zooms only with the gamepad action bar shown and the HUD modifier held (both shoulders), or toggled on with `GamepadHudModifierUsesToggle` (`:187-199`, `:216`, and `Blizzard_Gamepad/Utility/Bindings/HoldBindings.lua:87-92`). What the right stick does without the modifier is not in the UI source.
- It sizes to the zoom set (`GetCameraZoom`), not to a camera a wall pulls in, since no call gives the camera's real distance. Deck, 2026-12-09: plate scale 1.152 at every zoom from 0 to 15, a wall pulling the camera in included (`nameplateMinScale` 0.8, `nameplateMaxScale` 1, both distances 10).

## Departs from Blizzard

- The sparkle is parented to Blizzard's object nameplate (`C_NamePlate.GetNamePlateForUnit`), against the kit's gamepad lesson that addon code reaching into Blizzard's frames taints their state (kit docs/game.md, "Gamepad").
  - Blizzard's way: its own soft-target icon is a child frame of the plate (`SoftTargetFrame`, `Blizzard_NamePlates/Blizzard_NamePlates.xml`), set by the plate's own secure code (`Blizzard_NamePlates.lua`).
  - Why: the plate is the only screen place the game keeps over an object ("Drawing").
  - Measurement: the game refused none of 691 on the Deck, 20 of them in a fight and none in a dungeon (2026-12-09 to 2026-12-21). The log's blocked actions and `parent refused` are the lines that would show harm.
  - What would let it go: a blocked action or taint traced to the parent in a working log, or an API that places an addon frame over a world object without the plate.
  - Approved 2026-12-09.
- The `ModelScene` and its camera are built in Lua.
  - Blizzard's way: a scene set from a database record (`ModelSceneMixin:SetFromModelSceneID`, `Blizzard_SharedXML/ModelSceneMixin.lua`).
  - Why: the size is matched to the world's own fireflies, which needs the camera and particle scale set in code ("Camera").
  - Measurement: Deck, 2026-12-08, 7 to 9 pixels in the world, ours about 5 at scale 1.6 ("Zoom"). The build was not recorded.
  - Assumption, unchecked: no scene record frames this effect.
  - What would let it go: a scene record that frames this effect at the matched size.
  - Approved 2026-12-09.
- `CameraZoomIn`, `CameraZoomOut`, `MoveViewInStart` and `MoveViewOutStart` are hooked, and the size follows each frame until the camera holds still 0.3 seconds.
  - Blizzard's way: none. The zoom has no event and no UI code reads `GetCameraZoom` (from source).
  - Measurement: an object's width changed 3.7 times from zoom 15 to 2 (Mac, 2026-11-27, Earthroot, 40 to 147 pixels, build not recorded), and the camera eases to a new zoom over several frames ("Zoom").
  - What would let it go: a zoom event.
  - Approved 2026-12-09.
- On keyboard, the interact range is held at 20, the gamepad interface's value, above the keyboard's 10.
  - Blizzard's way: 10 on keyboard, 20 with the gamepad interface on (`Blizzard_Gamepad/Core.lua`, `SetupCVarsForInputMode`).
  - Why: objects sparkle from as far as on gamepad. The range only picks the target. Deck, 2026-12-11: out of reach, the interact button is greyed and a press does nothing, and the nearest object still takes the pick.
  - The game still ends a herb's pick short of 20. Mac, 2026-12-11, Mageroyal: picked with a plate out to 16.1 yards, none from 17.4 (distance from `UnitPosition`).
  - It goes no higher than the gamepad's 20, and never lowers a player's own higher value.
  - What would let it go: a keyboard case where the farther pick makes the Interact Key act on the wrong object.
  - Approved 2026-12-11.
- On keyboard, the interact arc is held at 2, above the keyboard's 0 and the gamepad interface's 1.
  - Blizzard's way: 0 on keyboard, straight ahead only, and 1 with the gamepad interface on (`Blizzard_Gamepad/Core.lua`, `SetupCVarsForInputMode`).
  - Why: Mac, 2026-12-11, arc 0: an ore vein off to the side was not picked, so did not sparkle, until faced. Mac, 2026-12-18: 2 was judged by eye way better than 1.
  - It is the widest value the game's help lists. It gives way to another toolkit addon's "at most" (toolkit decision 0127).
  - Not seen in game: the arc going to 1 for Tackletron's line and back to 2.
  - What would let it go: a keyboard case where the wider arc makes the Interact Key act on the wrong object.
  - Approved at 1 on 2026-12-11, and at 2 on 2026-12-23.
- With Auto Enable Interact Key checked, it turns the Interact Key on as a temporary value on keyboard (toolkit decision 0114).
  - Blizzard's way: the keyboard part is the player's own checkbox, off by default (`Blizzard_SettingsDefinitions_Frame/Controls.lua`). Blizzard's own temporary values set only 0 or 1 (`Blizzard_Gamepad/Core.lua`, `Blizzard_GamepadTargeting/TargetLogic.lua`).
  - Why: Enable Interact Key kept ending up off on the Mac, and nothing sparkles on keyboard with it off. The temporary value is never saved, so it never syncs to another machine.
  - It is off by default, and unchecking Blizzard's box turns it off.
  - What would let it go: Enable Interact Key staying on across machines, or the callback tainting the settings window.
  - Approved 2026-12-11.

## Known limits

- One object at a time, within the game's interact range.
- A chest does not sparkle where the game hides unit identity (`UnitGUID` and `PLAYER_SOFT_INTERACT_CHANGED` are marked `SecretWhenUnitIdentityRestricted`, `UnitDocumentation.lua`). A chest is told from a chair only by its ID, which is readable once it is opened, too late. One line says so at the first dungeon (docs/voice.md).
  - A dungeon is such a place. Deck, instances 48 and 2998, 2026-12-09 and 13: `guid=?:?` on every pick there.
  - From source, that marking makes a value secret for a unit that is not player-controlled or in the group (`Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua:130-132`), and one restriction type is a map that applies addon restrictions (`RestrictedActionsConstantsDocumentation.lua:30`), "such as a dungeon or raid" (`SecretPredicatesDocumentation.lua:72`).
  - The fishing bobber is also known only by its ID. Whether it is hidden there is not seen.
  - A herb or ore needs only its cursor, so it can sparkle there. Deck, instance 48, 2026-12-28: herbs sparkled four times (`sparkle shown` `kind=herbs` `id=-`). Ore there is not yet seen ("Open questions").
  - Known gap: a chest opened there is not learned, since the hidden pick cannot be matched to the loot's source. It matters if a chest found first in a dungeon also stands in the open world.
- A readable pick whose plate is forbidden ("Drawing") gets no sparkle, and waits for a plate until the pick changes. No timer runs.
- On a taxi the game picked nothing in 28 rides (Deck, 2026-12-09 to 2026-12-21). From source, no UI code turns the Interact Key off while mounted, flying or on a taxi, and the game's one change is in a fight (`TargetLogic.lua:99-105`).
- An object anyone can open that also drops a quest item is learned only by a player not on that quest. Its loot looks like a quest object's, so a player on the quest also forgets it until they open it without the quest item.

## Open questions

| Question | What is known | What answers it |
|---|---|---|
| Does ore sparkle in a dungeon? | Herbs do, by the same cursor check ("Known limits") | `sparkle shown` `kind=ore` `id=-`, after a `zone` line with `instance_type` |
| Are raids and battlegrounds as dungeons are: the pick's GUID secret, its plate readable? | From source, a raid's map is restricted as a dungeon's is. A battleground is not settled there. Neither is in a log | The same line, or `sparkle withheld` `id=hidden`, after a `zone` line with `instance_type` |
| Does a refused parent, or the anchor after it, raise an error? | Never refused, fights included ("Departs from Blizzard") | `parent refused`, and any error line with Sparkles.lua `Show` in its stack |
| Does a chest that needs lockpicking show the lock's cursor, and should it sparkle for someone who cannot open it? | "Chests" | Beside a closed Buccaneer's Strongbox (123330), on the shore south of Ratchet: `sparkle withheld` `id=123330` `reason=other_cursor`, or `sparkle shown` `kind=chest` |
