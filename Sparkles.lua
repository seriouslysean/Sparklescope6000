local _, ns = ...
local toolkit, log = ns.toolkit, ns.module.log

-- One sparkle on the object the Interact Key has picked, when its kind is on (docs/design.md).

local PICK = "softinteract"
local HERBALISM_LINE, MINING_LINE = 182, 186 -- SkillLine table IDs
-- Herbs and ore share one checkbox: each shows only with its profession.
local NEEDS = { herbs = HERBALISM_LINE, ore = MINING_LINE }
-- Each kind's cursor in reach and out of reach ("Unable"); other cursors (mail, vendors, quests) are not ours.
-- Keyed without the size: each comes in 32 to 128, by the Cursor Size setting (docs/design.md).
local CURSOR_KIND = {
	["cursor crosshair_gatherherbs"] = "herbs", ["cursor crosshair_unablegatherherbs"] = "herbs",
	["cursor crosshair_mine"] = "ore", ["cursor crosshair_unablemine"] = "ore",
	["cursor crosshair_interact"] = "interact", ["cursor crosshair_unableinteract"] = "interact",
}

local NO_PLATE = "no_plate_yet" -- why a pick that could sparkle waits
local PLATES = "SoftTargetIconGameObject" -- gives objects a nameplate to draw on
local INTERACT = "SoftTargetInteract"
local INTERACT_LOWER = INTERACT:lower()
-- What the keyboard holds while any kind is on, shared with the toolkit's other addons, which can want the same ones.
-- The Interact Key is held only with its option on, and comes first, so the others see it held.
-- The range is the gamepad interface's own (Blizzard_Gamepad/Core.lua, SetupCVarsForInputMode). Out of reach, a pick only
-- greys the interact button, and the nearest object still wins (docs/design.md).
-- The arc is wider than the gamepad's 1, so an object beside the player sparkles too. Another addon that needs a narrow one
-- holds it "at most", which wins.
local HOLDS = {
	{ cvar = INTERACT, value = Enum.SoftTargetEnableFlags.Any, name = "interact", option = "holdInteract" },
	{ cvar = PLATES, value = 1, name = "plates" },
	{ cvar = "SoftTargetInteractRange", value = 20, name = "range" },
	{ cvar = "SoftTargetInteractArc", value = 2, name = "arc" },
}

-- The world's own fireflies: small points of light look right at any distance, and the distance cannot be read.
local EFFECT = 190731 -- world/critter/fireflies/fireflies01.m2
local STAND = 0 -- the effect's own animation; Blizzard passes a literal 0 too (Blizzard_SharedXMLGame/StaticModelInfo.lua)
-- Wider than the swarm drifts, so no firefly is cut off at the edge.
local WIDTH, HEIGHT = 200, 200
local DROP = -28 -- the effect's middle below the plate's bottom, toward the object
local LOOK = { drop = DROP, scale = 1 }
-- The bobber's swarm sits a little below its plate, on the float; its drop and 0.85 are set by eye (docs/design.md,
-- "Camera").
-- An ore vein stands taller and wider than a herb under the same plate, so its swarm sits lower and larger, by eye.
local LOOKS = { bobber = { drop = -25, scale = 0.85 }, ore = { drop = -30, scale = 1.25 } }
-- The swarm's size in the window goes as 1 / (distance * tan(fov / 2)) (docs/design.md, "Camera"). This far
-- back draws the swarm tight; the particle scale brings each firefly back to a size that reads.
local CAMERA_PITCH, CAMERA_FOV, CAMERA_DISTANCE = 0.3, 0.78, 12
local PARTICLE_SCALE = 2.67
-- The effect has a fixed number of fireflies, so more come from copies.
-- A close, a middle and a far swarm, one entry per swarm: each sits that far toward the camera along its line of
-- sight, so all three stay centred on the object, and its fireflies are drawn at that size, so depth reads.
local SWARM_LAYERS = { { depth = 1.5, size = 1.25 }, { depth = 0, size = 1 }, { depth = -1.5, size = 0.75 } }
-- Slower than the effect's own pace reads calmer. Each later swarm starts later and drifts slower still, so the
-- copies never move in step.
local BASE_SPEED = 0.5
local SWARM_OFFSET_SECONDS, SWARM_SPEED_STEP = 1.7, 0.25

-- An object's on-screen size goes as 1 / (zoom + its distance ahead), fitted on two objects whose distances came
-- out at 3 and 15 yards (docs/design.md, "Zoom"). The distance cannot be read, so OBJECT_AHEAD is off by the
-- same factor at both ends.
local OBJECT_AHEAD = 6
local REFERENCE_ZOOM, REFERENCE_SCALE = 5.55, 2.0
-- Closer in, a near object outgrows the 6-yard guess and the sparkle climbs over it.
local CLOSEST_ZOOM = 5
-- The zoom has no event, and the camera eases to a new zoom over several frames: follow it every frame
-- until it holds still this long.
local SETTLE_SECONDS = 0.3

local sparkle, cursorTexture, known, zoomScale, shownPlate, shownLook
-- A pick of a kind that is on, with no plate yet: only then can an added plate be the pick's.
local awaitingPlate = false

-- The value, or false where the client hides it.
local function Read(value)
	return toolkit.Readable(value) and value
end

-- Loading the effect stalls its frame (1.4 to 7.1 ms on the Deck, build a375cf5; docs/design.md, "Cost"): load it
-- at world entry, behind the loading screen.
local function Build()
	if sparkle then return end
	local started = debugprofilestop()
	-- No parent: with the gamepad interface on, Blizzard's CreateFrame hook refreshes the navigation of the
	-- parent passed and leaves a parentless frame alone (Blizzard_GamepadSmartNavigation/SmartNavigation.lua).
	sparkle = CreateFrame("ModelScene")
	-- A frame is made shown, and nothing hides it until a sparkle is shown and hidden.
	sparkle:Hide()
	sparkle:SetSize(WIDTH, HEIGHT)
	sparkle:SetCameraFieldOfView(CAMERA_FOV)
	sparkle:SetCameraOrientationByYawPitchRoll(math.pi, CAMERA_PITCH, 0)
	local x, y, z = sparkle:GetCameraForward()
	sparkle:SetCameraPosition(-x * CAMERA_DISTANCE, -y * CAMERA_DISTANCE, -z * CAMERA_DISTANCE)
	for index, layer in ipairs(SWARM_LAYERS) do
		local swarm = index - 1
		local actor = sparkle:CreateActor()
		actor:SetUseCenterForOrigin(true, true, true)
		actor:SetPosition(-x * layer.depth, -y * layer.depth, -z * layer.depth)
		actor:SetParticleOverrideScale(PARTICLE_SCALE * layer.size)
		-- An equal share of a circle each, so the swarms surround the object evenly.
		actor:SetYaw(swarm * 2 * math.pi / #SWARM_LAYERS)
		actor:SetModelByFileID(EFFECT)
		actor:SetAnimation(STAND, nil, BASE_SPEED * (1 - swarm * SWARM_SPEED_STEP), swarm * SWARM_OFFSET_SECONDS)
	end
	toolkit:Time(ns.module, "effect load", started)
	cursorTexture = CreateFrame("Frame"):CreateTexture()
end

local function Cursor(unit)
	Build()
	-- The kind's own cursor, not the gamepad button the game would show in its place (preferGamepadIcon).
	local ok, hasCursor = pcall(SetUnitCursorTexture, cursorTexture, unit, nil, true, false)
	if not (ok and Read(hasCursor)) then return nil end
	return Read(cursorTexture:GetTexture()) or nil
end
Cursor = toolkit:Timed(ns.module, "cursor read", Cursor)

-- The picked object's cursor kind, or nil. The art's case differs from sheet to sheet.
local function CursorKind(unit)
	local cursor = Cursor(unit)
	return type(cursor) == "string" and CURSOR_KIND[(cursor:lower():gsub("_%d+$", ""))] or nil
end

-- GetProfessions leaves an empty slot nil, so pairs, not ipairs, which stops at the first gap. Every update
-- asks, so keep the answers until SKILL_LINES_CHANGED.
local function Knows(skillLine)
	if not known then
		known = {}
		for _, index in pairs({ GetProfessions() }) do
			local line = select(7, GetProfessionInfo(index))
			if line then known[line] = true end
		end
	end
	return known[skillLine] or false
end

-- The kind to sparkle and its plate, or nil and why.
local function Kind(unit, id)
	-- In a dungeon the game hides the object's ID (docs/design.md, "Known limits"). A herb or ore needs only its cursor.
	if not id and not Read(UnitIsGameObject(unit)) then return nil, "not_object" end
	local bobber = id == toolkit.BOBBER_ID
	if bobber and ns.options.bobber == false then return nil, "bobber_off" end
	-- The cursor is the costliest read here, so read it only for an object that could sparkle.
	local gathers = ns.options.nodes ~= false and (Knows(HERBALISM_LINE) or Knows(MINING_LINE))
	local chest = id and ns.options.chests ~= false and ns.KnownChest(id)
	if not bobber and not gathers and not chest then return nil, "not_wanted" end
	-- Nothing can be drawn without the plate, and by then the game has mostly loaded the cursor's picture for its own icon.
	-- Read before it, a picture's first load took up to 40 ms here (docs/design.md, "Cost").
	local plate = C_NamePlate.GetNamePlateForUnit(unit)
	if not plate then return nil, NO_PLATE end
	if bobber then return "bobber", plate end
	local kind = CursorKind(unit)
	if gathers and NEEDS[kind] and Knows(NEEDS[kind]) then return kind, plate end
	if chest and kind == "interact" then return "chest", plate end
	return nil, "other_cursor"
end

-- With the Interact Key's keyboard part off, nothing is picked on keyboard. Blizzard's own test of that part
-- (Blizzard_Tutorials/Blizzard_Tutorials_Frame_Tutorials.lua).
local function InteractOn()
	if toolkit.IsGamepadUI() then return true end
	return (tonumber(GetCVar(INTERACT)) or 0) > Enum.SoftTargetEnableFlags.Gamepad
end

local function AnyKindOn()
	return ns.options.nodes ~= false or ns.options.chests ~= false or ns.options.bobber ~= false
end

-- Hold only on keyboard: with the gamepad interface on, the game holds its own values
-- (Blizzard_Gamepad/Core.lua, SetupCVarsForInputMode). These holds never lower the player's own value, and the kit leaves a
-- change the client refuses in combat for its end (docs/design.md, "Game settings").
local function UpdateHolds()
	local keyboard = AnyKindOn() and not toolkit.IsGamepadUI()
	for _, hold in ipairs(HOLDS) do
		local want = keyboard and (hold.option and ns.options[hold.option] == true or not hold.option and InteractOn())
		if want then
			local own = toolkit:HoldCVar(ns.module, hold.cvar, hold.value)
			if own then
				log.working("setting held", "setting", hold.name, "own", own)
				if hold.cvar == PLATES and own == 0 then
					toolkit:SayOnce(ns.module, ns.db, "platesTold", ns.voice.platesOn)
				end
			end
		else
			toolkit:ReleaseCVar(ns.module, hold.cvar)
		end
	end
end

local function ZoomScale(zoom)
	if type(zoom) ~= "number" then return REFERENCE_SCALE end
	return REFERENCE_SCALE * (REFERENCE_ZOOM + OBJECT_AHEAD) / (math.max(CLOSEST_ZOOM, zoom) + OBJECT_AHEAD)
end

-- Returns whether the camera moved. The size holds still close in, so it cannot tell.
local lastZoom
local function FollowZoom()
	local zoom = Read(GetCameraZoom())
	local moved = zoom ~= lastZoom
	lastZoom = zoom
	local scale = ZoomScale(zoom) * shownLook.scale
	if scale ~= zoomScale then
		zoomScale = scale
		sparkle:SetScale(scale)
	end
	return moved
end

local follower = CreateFrame("Frame")
follower:Hide()
local stillFor = 0
follower:SetScript("OnUpdate", function(self, elapsed)
	stillFor = FollowZoom() and 0 or stillFor + elapsed
	if stillFor >= SETTLE_SECONDS then self:Hide() end
end)

local function ZoomStepped()
	if not shownPlate then return end
	stillFor = 0
	follower:Show()
end
hooksecurefunc("CameraZoomIn", ZoomStepped)
hooksecurefunc("CameraZoomOut", ZoomStepped)
-- A held zoom key starts the move on key down and steps the zoom only on key up
-- (Blizzard_FrameXML/Bindings_Standard.xml, CAMERAZOOMIN and CAMERAZOOMOUT).
hooksecurefunc("MoveViewInStart", ZoomStepped)
hooksecurefunc("MoveViewOutStart", ZoomStepped)

local refused = false -- logged once a session

local function Show(plate, kind)
	Build()
	-- A plate can be reused for another kind.
	local look = LOOKS[kind] or LOOK
	if plate == shownPlate and look == shownLook then return end
	shownPlate, shownLook = plate, look
	-- The game may refuse the parent (CheckAllowChangeParent; docs/design.md, "Drawing"): draw from UIParent then.
	local parented = pcall(sparkle.SetParent, sparkle, plate)
	if not parented then
		sparkle:SetParent(UIParent)
		if not refused then log.beta("parent refused", "combat", (InCombatLockdown())) end
		refused = true
	end
	sparkle:ClearAllPoints()
	sparkle:SetPoint("CENTER", plate, "BOTTOM", 0, look.drop)
	zoomScale = nil
	FollowZoom()
	sparkle:Show()
	-- The camera may still be easing from a zoom that began with no sparkle shown.
	stillFor = 0
	follower:Show()
end

local function Hide()
	if not shownPlate then return end
	shownPlate = nil
	sparkle:Hide()
	sparkle:ClearAllPoints()
	if not pcall(sparkle.SetParent, sparkle, nil) then sparkle:SetParent(UIParent) end
	follower:Hide()
end

-- Why an object does not sparkle, once a session for each object and reason: the same mailbox or chair is picked again and
-- again.
local withheld = {}
local function LogWithheld(id, why)
	-- No pick, or a creature, never sparkles.
	if why == "not_object" then return end
	local key = (id or "hidden") .. why
	if withheld[key] then return end
	withheld[key] = true
	log.beta("sparkle withheld", "id", id or "hidden", "reason", why)
end

local function Update()
	local id = toolkit.ObjectID(UnitGUID(PICK))
	local kind, found = Kind(PICK, id) -- the plate, or why not
	awaitingPlate = found == NO_PLATE
	if kind then
		local new = found ~= shownPlate
		if new then log.working("sparkle shown", "kind", kind, "id", id) end
		Show(found, kind)
		if new then toolkit:SayOnce(ns.module, ns.db, "firstSparkleTold", ns.voice.firstSparkle) end
		return
	end
	if shownPlate then log.working("sparkle hidden", "reason", found) end
	Hide()
	-- Another addon's RemoveTempCVar raises no CVAR_UPDATE, so a pick with no plate checks the values.
	if awaitingPlate then
		UpdateHolds()
	elseif log.BETA then
		LogWithheld(id, found)
	end
end

local updateLater = toolkit:Coalesce(ns.module, Update, nil, "pick read")

-- Loot that holds a quest item is treated as a quest object's (isQuestItem, Blizzard_UIPanels_Game/Mainline/LootFrame.lua).
-- Loot of only Reagent class items is a book's: 40 of the 46 such items are the library's books (Forever
-- ItemSparse, 1.60.1.71542), each a one-time find. Word form: docs/design.md, "How each kind is recognized".
-- Returns whether it holds a quest item, and whether it is a book's. words, or nil: a table that takes each slot's
-- word for the log.
local function Loot(words)
	local slots = GetNumLootItems()
	if not toolkit.Readable(slots) then return false, false end
	local questItem, book = false, slots > 0
	for slot = 1, slots do
		local _, _, quantity, _, _, _, isQuestItem, _, _, isCoin = GetLootSlotInfo(slot)
		local quest, coin = Read(isQuestItem), Read(isCoin)
		questItem = questItem or quest
		if questItem and not words then return true, false end
		local itemID, class
		if not coin and (book or words) then
			local link = Read(GetLootSlotLink(slot))
			if link then itemID, _, _, _, _, class = C_Item.GetItemInfoInstant(link) end
		end
		book = book and Read(class) == Enum.ItemClass.Reagent
		if coin and words then
			words[slot] = "coin"
		elseif words then
			local count = Read(quantity)
			words[slot] = (Read(itemID) or "?") .. (quest and "q" or "") .. (count and count > 1 and "x" .. count or "")
		end
	end
	return questItem, book
end

-- The spells that open a lock of the client's "Open Tinkering" kind (LockType and SpellEffect, 1.60.1.71619). Food and drink
-- set out on tables open with one, as do many quest objects. A chest opens with "Open" (docs/design.md, "Chests").
local TINKERING = {
	[6477] = true, [1236393] = true, [1308379] = true, [1309310] = true, [1309978] = true, [1310156] = true,
	[1310491] = true, [1313969] = true,
}
-- The object the player last began to open with one, by its GUID, so neither another cast nor another object's loot is judged by it.
local tinkered

-- A quest object opens only on its quest, and the game sparkles it then: never learn one. A book is found once.
-- The loot's source says what the object is, so the first three hold after the pick has moved on.
local function Settle(id, picked, kind, questItem, book, tinkering)
	if questItem then return ns.ForgetChest(id) and "forgotten" or "quest_object" end
	if book then return ns.ForgetChest(id) and "forgotten" or "book" end
	if tinkering then return ns.ForgetChest(id) and "forgotten" or "tinkering" end
	if not picked then return "source_mismatch" end
	if kind ~= "interact" then return "other_cursor" end
	if ns.IsSetOut(id) then return "set_out" end
	if ns.KnownChest(id) then return "known" end
	ns.FoundChest(id)
	return "learned"
end

-- Auto loot can raise LOOT_READY and no LOOT_OPENED, and a window that raises both is one loot
-- (kit docs/game.md, "Names, loot and places"), so settle each source once until the window closes.
local settledSource

-- Settle an object's loot: learn or forget a chest, and log the outcome.
local function Learn(_, isFromItem)
	if isFromItem then return end
	local source = Read(GetLootSourceInfo(1))
	if not source or source == settledSource then return end
	settledSource = source
	-- A creature's or a bag item's loot is never a chest's, and LOOT_READY does not say it came from an item.
	local id = toolkit.ObjectID(source)
	if not id or id == toolkit.BOBBER_ID then return end
	local pick = UnitGUID(PICK)
	local picked = source == Read(pick)
	-- A dungeon hides the pick's GUID, so its cursor stands for the looted object's there.
	local kind = (picked or not toolkit.Readable(pick)) and CursorKind(PICK) or nil
	-- A herb or ore can drop a quest item too, and cannot grow the chest list.
	if NEEDS[kind] then return end
	local words = log.BETA and {} or nil
	local questItem, book = Loot(words)
	local outcome = Settle(id, picked, kind, questItem, book, source == tinkered)
	if words then
		log.beta("object looted", "id", id, "object_name", picked and toolkit.Describe(UnitName(PICK)) or "?",
			"outcome", outcome, "loot", #words > 0 and table.concat(words, ",") or "-", toolkit:Place(ns.module))
	end
	-- The line promises a sparkle, so it waits for Chests; learning does not.
	if outcome == "learned" and ns.options.chests ~= false and ns.options.announceChests ~= false then
		toolkit:Say(ns.module, ns.voice.chestLearned)
	end
	if outcome == "learned" or outcome == "forgotten" then Update() end
end

function ns.Refresh()
	UpdateHolds()
	Update()
end

-- The other values are held only while the Interact Key is on. On the gamepad interface nothing is held, and the game sets
-- that key again at every target change (Blizzard_GamepadTargeting/TargetLogic.lua, UpdateSoftTargetInteract), so only
-- the keyboard checks. A switch between the two has its own event.
-- The pick is not read here: one that changes or goes away with a setting raises its own event.
local updateHoldsLater = toolkit:Coalesce(ns.module, UpdateHolds, nil, "holds check")
local function UpdateHoldsOnKeyboard()
	if not toolkit.IsGamepadUI() then updateHoldsLater() end
end

local function SayInteractOff()
	-- With the option on, the key is only waiting for combat to end.
	if AnyKindOn() and ns.options.holdInteract ~= true and not InteractOn() then
		toolkit:Say(ns.module, ns.voice.interactOff)
	end
end

local events = {
	-- Fires twice for one change: read the pick once, on the next frame.
	-- Most picks are creatures or nothing, which matter only to a sparkle shown or waiting.
	PLAYER_SOFT_INTERACT_CHANGED = function()
		if shownPlate or awaitingPlate or Read(UnitIsGameObject(PICK)) then updateLater() end
	end,
	-- A plate is added for every unit that comes into view; only the plate of a pick still waiting for one is read
	-- again. Blizzard tells the pick's plate the same way (Blizzard_NamePlates/Blizzard_NamePlates.lua).
	-- The comparison can be secret or return nothing (Blizzard_APIDocumentationGenerated/UnitDocumentation.lua,
	-- UnitIsUnit): then the pick is read again, which costs no cursor read while it still has no plate.
	NAME_PLATE_UNIT_ADDED = function(unit)
		if not awaitingPlate then return end
		local same = UnitIsUnit(unit, PICK)
		if not toolkit.Readable(same) or same then updateLater() end
	end,
	-- While this runs, the game still gives back the removed plate, for the pick too
	-- (Blizzard_NamePlates.lua, OnNamePlateRemoved), so read the pick on the next frame. Zooming close
	-- removes and re-adds the pick's plate (docs/design.md, "Zoom").
	NAME_PLATE_UNIT_REMOVED = function(unit)
		if shownPlate and C_NamePlate.GetNamePlateForUnit(unit) == shownPlate then
			Hide()
			updateLater()
		end
	end,
	UNIT_SPELLCAST_SENT = function(_, _, _, spellID)
		if TINKERING[Read(spellID)] then tinkered = Read(UnitGUID(PICK)) end
	end,
	LOOT_READY = Learn,
	LOOT_OPENED = Learn,
	LOOT_CLOSED = function()
		settledSource = nil
	end,
	-- Fires three times at each login (kit docs/game.md, "Professions and trainers").
	SKILL_LINES_CHANGED = function()
		known = nil
		updateLater()
	end,
	-- The name arrives as its caller spelled it (Blizzard writes "softTargetInteract"), so ignore case.
	CVAR_UPDATE = function(name)
		if type(name) == "string" and name:lower() == INTERACT_LOWER then UpdateHoldsOnKeyboard() end
	end,
	-- Next frame, after the kit lets go of what combat kept: the other values follow the Interact Key.
	PLAYER_REGEN_ENABLED = UpdateHoldsOnKeyboard,
	-- Say the Interact Key line at each login: a once-only line is missed.
	-- The game can load its settings after world entry (kit docs/game.md, "Temporary CVars"), so the key is read then.
	PLAYER_ENTERING_WORLD = function(isLogin)
		Build()
		ns.Refresh()
		if isLogin then EventUtil.ContinueOnVariablesLoaded(SayInteractOff) end
		-- A dungeon hides the ID a chest is known by (docs/design.md, "Known limits").
		local _, instanceType = IsInInstance()
		if instanceType == "party" and ns.options.chests ~= false then
			toolkit:SayOnce(ns.module, ns.db, "chestsHiddenTold", ns.voice.chestsHidden)
		end
	end,
	-- Next frame, after the game's own handler sets or removes its gamepad temporaries.
	INPUT_DEVICE_INTERFACE_TRANSITION = updateHoldsLater,
}

-- Blizzard's checkbox writes only the saved value under a held one, so its untick would not show (docs/design.md).
-- Take an untick as the player's: the option goes off, which lets go and leaves their own value. Nothing is held
-- when the player's own key is on, so ask the option: left on, it would turn the key straight back on.
local function InteractBoxChanged(_, _, value)
	if value or ns.options.holdInteract ~= true then return end
	log.working("interact unticked")
	ns.settings.holdInteract:SetValue(false)
end

function ns.StartSparkles()
	toolkit:EventFrame(ns.module, events, { unit = { UNIT_SPELLCAST_SENT = "player" } })
	Settings.SetOnValueChangedCallback("PROXY_ENABLE_INTERACT", InteractBoxChanged)
end
