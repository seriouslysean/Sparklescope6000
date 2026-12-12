local _, ns = ...
local toolkit = ns.toolkit

-- One sparkle on the object the Interact Key has picked, when its kind is on (docs/design.md).

local PICK = "softinteract"
ns.PICK = PICK
local BOBBER_ID = 35591 -- the Fishing Bobber's game object ID
local HERBALISM_LINE, MINING_LINE = 182, 186 -- SkillLine table IDs
-- Herbs and ore share one checkbox: each shows only with its profession.
local NEEDS = { herbs = HERBALISM_LINE, ore = MINING_LINE }
-- Each kind's cursor in reach and out of reach ("Unable"); other cursors (mail, vendors, quests) are not ours.
local CURSOR_KIND = {
	["Cursor Crosshair_GatherHerbs_64"] = "herbs", ["Cursor Crosshair_UnableGatherHerbs_64"] = "herbs",
	["Cursor Crosshair_Mine_64"] = "ore", ["Cursor Crosshair_UnableMine_64"] = "ore",
	["Cursor Crosshair_Interact_64"] = "interact", ["Cursor Crosshair_UnableInteract_64"] = "interact",
}

-- One picture from each sheet the cursors above are cut from (interface/cursor/crosshair).
local CURSOR_SHEETS = { "Crosshair_GatherHerbs_64", "Crosshair_Mine_64", "Crosshair_interact_64" }

local PLATES = "SoftTargetIconGameObject" -- gives objects a nameplate to draw on
local INTERACT = "SoftTargetInteract"
-- What the keyboard holds while any kind is on. Each is held only above the player's own value.
-- The Interact Key is held only with its option on, and comes first, so the others see it held.
-- The range and arc are the gamepad interface's own (Blizzard_Gamepad/Core.lua, SetupCVarsForInputMode). Out of reach,
-- a pick only greys the interact button, and the nearest object still wins (docs/design.md).
-- The client refuses an addon's change to a secure setting in combat (docs/design.md, "Game settings").
local HOLDS = {
	{ cvar = INTERACT, value = Enum.SoftTargetEnableFlags.Any, name = "interact", option = "holdInteract", secure = true },
	{ cvar = PLATES, value = 1, name = "plates" },
	{ cvar = "SoftTargetInteractRange", value = 20, name = "range", secure = true },
	{ cvar = "SoftTargetInteractArc", value = 1, name = "arc" },
}
local HELD_LOWER = {}
for _, hold in ipairs(HOLDS) do HELD_LOWER[hold.cvar:lower()] = true end

-- The world's own fireflies: small points of light look right at any distance, and the distance cannot be read.
local EFFECT = 190731 -- world/critter/fireflies/fireflies01.m2
local STAND = 0 -- the effect's own animation; Blizzard passes a literal 0 too (Blizzard_SharedXMLGame/StaticModelInfo.lua)
-- Wider than the swarm drifts, so no firefly is cut off at the edge.
local WIDTH, HEIGHT = 200, 200
local DROP = -28 -- the effect's middle below the plate's bottom, toward the object
local LOOK = { drop = DROP, scale = 1 }
-- The bobber's swarm sits a little below its plate, on the float; its drop and 0.45 are set by eye (docs/design.md,
-- "Camera").
-- An ore vein stands taller and wider than a herb under the same plate, so its swarm sits lower and larger, by eye.
local LOOKS = { bobber = { drop = -25, scale = 0.45 }, ore = { drop = -30, scale = 1.25 } }
-- The swarm's size in the window goes as 1 / (distance * tan(fov / 2)) (docs/design.md, "Camera"). This far
-- back draws the swarm tight; the particle scale brings each firefly back to a size that reads.
local CAMERA_PITCH, CAMERA_FOV, CAMERA_DISTANCE = 0.3, 0.78, 12
local PARTICLE_SCALE = 2.67
-- The effect has a fixed number of fireflies, so more come from copies. Each is turned an equal share of a circle
-- about the upright axis through the shared centre, so they surround the object evenly and stay centred on it.
local SWARMS = 3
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

local held = {}
local sparkle, cursorTexture, known, zoomScale, shownPlate, shownLook
-- A pick of a kind that is on, with no plate yet: only then can an added plate be the pick's.
local awaitingPlate = false

-- The value, or false where the client hides it.
local function Read(value)
	return toolkit.Readable(value) and value
end

local function ObjectID(unit)
	local kind, id = toolkit.GUID(UnitGUID(unit))
	return kind == "GameObject" and id or nil
end

-- Loading the effect stalls its frame (1.4 to 7.1 ms on the Deck, build a375cf5; docs/design.md, "Cost"): load it
-- at world entry, behind the loading screen.
local function Build()
	if sparkle then return end
	local started = ns.Perf and debugprofilestop()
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
	for swarm = 0, SWARMS - 1 do
		local actor = sparkle:CreateActor()
		actor:SetUseCenterForOrigin(true, true, true)
		local layer = SWARM_LAYERS[swarm + 1]
		actor:SetPosition(-x * layer.depth, -y * layer.depth, -z * layer.depth)
		actor:SetParticleOverrideScale(PARTICLE_SCALE * layer.size)
		actor:SetYaw(swarm * 2 * math.pi / SWARMS)
		actor:SetModelByFileID(EFFECT)
		actor:SetAnimation(STAND, nil, BASE_SPEED * (1 - swarm * SWARM_SPEED_STEP), swarm * SWARM_OFFSET_SECONDS)
	end
	toolkit:Trace(ns.module, "effect set", "id", EFFECT)
	if ns.Perf then ns.Perf("effect load", started) end
	local holder = CreateFrame("Frame")
	cursorTexture = holder:CreateTexture()
	-- The first pick from a sheet not yet loaded stalls its frame, 37.5 ms at most on the Deck (docs/design.md, "Cost").
	-- Without a blocking load the game puts the file off, and the pick still pays for it.
	for _, atlas in ipairs(CURSOR_SHEETS) do
		started = ns.Perf and debugprofilestop()
		local texture = holder:CreateTexture()
		texture:SetBlockingLoadsRequested(true)
		texture:SetAtlas(atlas)
		if ns.Perf then
			toolkit:Trace(ns.module, "cursor sheet", "atlas", atlas, "ms", debugprofilestop() - started, "loaded", (texture:IsObjectLoaded()))
		end
	end
end

local function Cursor(unit)
	Build()
	local started = ns.Perf and debugprofilestop()
	-- The kind's own cursor, not the gamepad button the game would show in its place (preferGamepadIcon).
	local ok, hasCursor = pcall(SetUnitCursorTexture, cursorTexture, unit, nil, true, false)
	if ns.Perf then ns.Perf("cursor read", started) end
	if not (ok and Read(hasCursor)) then return nil end
	return Read(cursorTexture:GetTexture()) or nil
end
-- For the working build's measurements: the same read a release makes.
ns.Cursor = Cursor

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

-- The kind to sparkle, or nil and why.
local function Kind(unit, id)
	if not id then return nil, "not_object" end
	if id == BOBBER_ID then
		if ns.db.bobber == false then return nil, "bobber_off" end
		return "bobber"
	end
	-- The cursor is the costliest read here, so read it only for an object that could sparkle.
	local gathers = ns.db.nodes ~= false and (Knows(HERBALISM_LINE) or Knows(MINING_LINE))
	local chest = ns.db.chests ~= false and ns.KnownChest(id)
	if not gathers and not chest then return nil, "not_wanted" end
	local kind = CURSOR_KIND[Cursor(unit)]
	if gathers and NEEDS[kind] and Knows(NEEDS[kind]) then return kind end
	if chest and kind == "interact" then return "chest" end
	return nil, "other_cursor"
end

-- With the Interact Key's keyboard part off, nothing is picked on keyboard. Blizzard's own test of that part
-- (Blizzard_Tutorials/Blizzard_Tutorials_Frame_Tutorials.lua).
local function InteractOn()
	if toolkit.IsGamepadUI() then return true end
	return (tonumber(GetCVar(INTERACT)) or 0) > Enum.SoftTargetEnableFlags.Gamepad
end

local function AnyKindOn()
	return ns.db.nodes ~= false or ns.db.chests ~= false or ns.db.bobber ~= false
end

-- A change the client would refuse now is made at PLAYER_REGEN_ENABLED.
local function Locked(hold)
	return hold.secure and InCombatLockdown()
end

-- Hold only on keyboard: with the gamepad interface on, the game holds the same values itself
-- (Blizzard_Gamepad/Core.lua, SetupCVarsForInputMode). Never force them lower (kit docs/rules.md, "Game settings").
local function UpdateHolds()
	local started = ns.Perf and debugprofilestop()
	local gamepad = toolkit.IsGamepadUI()
	local keyboard = AnyKindOn() and not gamepad
	for _, hold in ipairs(HOLDS) do
		local want = keyboard and (hold.option and ns.db[hold.option] == true or not hold.option and InteractOn())
		if want then
			local own = tonumber(GetCVar(hold.cvar)) or 0
			if own < hold.value and not Locked(hold) then
				C_CVar.SetTempCVar(hold.cvar, tostring(hold.value))
				held[hold] = true
				toolkit:Trace(ns.module, "setting held", "setting", hold.name, "own", own)
				if hold.cvar == PLATES and own == 0 then
					toolkit:SayOnce(ns.module, ns.account, "platesTold", ns.voice.platesOn)
				end
			end
		elseif held[hold] and (gamepad or not Locked(hold)) then
			held[hold] = nil
			if not gamepad then C_CVar.RemoveTempCVar(hold.cvar) end
			toolkit:Trace(ns.module, "setting released", "setting", hold.name, "reason", gamepad and "gamepad_ui" or "nothing_wanted")
		end
	end
	if ns.Perf then ns.Perf("holds", started) end
end

local function ZoomScale()
	local zoom = Read(GetCameraZoom())
	if type(zoom) ~= "number" then return REFERENCE_SCALE end
	return REFERENCE_SCALE * (REFERENCE_ZOOM + OBJECT_AHEAD) / (math.max(CLOSEST_ZOOM, zoom) + OBJECT_AHEAD)
end

-- Returns whether the size changed.
local function FollowZoom()
	local scale = ZoomScale() * shownLook.scale
	if scale == zoomScale then return false end
	zoomScale = scale
	sparkle:SetScale(scale)
	return true
end

local follower = CreateFrame("Frame")
follower:Hide()
local stillFor = 0
follower:SetScript("OnUpdate", function(self, elapsed)
	local started = ns.Perf and debugprofilestop()
	stillFor = FollowZoom() and 0 or stillFor + elapsed
	if ns.Perf then ns.Perf("zoom follow", started) end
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

local function Show(plate, kind)
	Build()
	-- A plate can be reused for another kind.
	local look = LOOKS[kind] or LOOK
	if plate == shownPlate and look == shownLook then return end
	shownPlate, shownLook = plate, look
	-- The game may refuse the parent (CheckAllowChangeParent; docs/design.md, "Drawing"): draw from UIParent then.
	local parented = pcall(sparkle.SetParent, sparkle, plate)
	if not parented then sparkle:SetParent(UIParent) end
	toolkit:Trace(ns.module, "sparkle parented", "to_plate", parented, "combat", (InCombatLockdown()))
	sparkle:ClearAllPoints()
	sparkle:SetPoint("CENTER", plate, "BOTTOM", 0, look.drop)
	if ns.MarkDrop then ns.MarkDrop(look.drop) end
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
	toolkit:Trace(ns.module, "sparkle unparented", "combat", (InCombatLockdown()))
	follower:Hide()
end

--@debug@
-- Set the shown look's drop live, to find the right one by eye at each camera angle (docs/dev.md, "Positioning").
-- A cross at the swarm's centre, and a dot at the plate's bottom it hangs from, to line the swarm up on the object.
local function Mark(parent, r, g, b, size, thickness)
	for _, wide in ipairs({ true, false }) do
		local line = parent:CreateTexture(nil, "OVERLAY")
		line:SetColorTexture(r, g, b)
		line:SetSize(wide and size or thickness, wide and thickness or size)
		line:SetPoint("CENTER")
	end
end

local marks
-- The marks start with the first drop command, then follow every shown sparkle until /reload.
function ns.MarkDrop(drop, start)
	if not marks and not start then return end
	if not marks then
		marks = CreateFrame("Frame", nil, sparkle)
		marks:SetAllPoints()
		Mark(marks, 1, 0.2, 0.2, 24, 2)
		local hook = CreateFrame("Frame", nil, marks)
		hook:SetSize(1, 1)
		hook:SetPoint("CENTER", marks, "CENTER")
		marks.hook = hook
		Mark(hook, 0.2, 0.6, 1, 6, 6)
	end
	-- The sparkle's offset is in its own scale, as the marks are, so the plate's bottom sits the drop above.
	marks.hook:SetPoint("CENTER", marks, "CENTER", 0, -drop)
end

function ns.SetDrop(drop)
	if not shownPlate then return end
	ns.MarkDrop(drop, true)
	shownLook.drop = drop
	sparkle:ClearAllPoints()
	sparkle:SetPoint("CENTER", shownPlate, "BOTTOM", 0, drop)
end

function ns.ShownDrop()
	return shownPlate and shownLook.drop
end
--@end-debug@

local function Update()
	local started = ns.Perf and debugprofilestop()
	local id = ObjectID(PICK)
	local kind, why = Kind(PICK, id)
	local plate = kind and C_NamePlate.GetNamePlateForUnit(PICK)
	awaitingPlate = kind ~= nil and not plate
	if kind and plate then
		local new = plate ~= shownPlate
		if new then toolkit:Trace(ns.module, "sparkle shown", "kind", kind, "id", id) end
		Show(plate, kind)
		if new then toolkit:SayOnce(ns.module, ns.account, "firstSparkleTold", ns.voice.firstSparkle) end
	else
		if shownPlate then toolkit:Trace(ns.module, "sparkle hidden", "reason", kind and "no_plate_yet" or why) end
		Hide()
		-- Another addon's RemoveTempCVar raises no CVAR_UPDATE, so a pick with no plate checks the values.
		if kind then UpdateHolds() end
	end
	if ns.Perf then ns.Perf("sparkle update", started) end
end

local updateLater = toolkit:Coalesce(ns.module, Update, nil, "pick read")
-- A share's merge calls back once per batch received (Finds.lua).
ns.UpdateLater = updateLater

-- Loot that holds a quest item is treated as a quest object's (isQuestItem, Blizzard_UIPanels_Game/Mainline/LootFrame.lua).
-- Word form: docs/design.md, "How each kind is recognized".
local function Loot()
	local slots = GetNumLootItems()
	if not toolkit.Readable(slots) then return "?", false end
	local words, questItem = {}, false
	for slot = 1, slots do
		local _, _, quantity, _, _, _, isQuestItem, _, _, isCoin = GetLootSlotInfo(slot)
		local word = "coin"
		if not Read(isCoin) then
			local link = Read(GetLootSlotLink(slot))
			local itemID = Read(link and C_Item.GetItemInfoInstant(link))
			word = itemID and tostring(itemID) or "?"
			if Read(isQuestItem) then word, questItem = word .. "q", true end
			if Read(quantity) and quantity > 1 then word = word .. "x" .. quantity end
		end
		words[#words + 1] = word
	end
	return #words > 0 and table.concat(words, ",") or "-", questItem
end

-- A quest object opens only on its quest, and the game sparkles it then: never learn one.
local function Settle(id, questItem)
	local source = Read(GetLootSourceInfo(1))
	if not source or source ~= UnitGUID(PICK) then return "source_mismatch" end
	-- A herb or ore node can drop a quest item too, so check the cursor first.
	local kind = CURSOR_KIND[Cursor(PICK)]
	if NEEDS[kind] then return kind end
	local found = ns.account.found.chests[id] ~= nil
	if questItem then
		if not found then return "quest_object" end
		ns.ForgetChest(id)
		return "forgotten"
	end
	if kind ~= "interact" then return "other_cursor" end
	-- Every peer ships the list, so a listed chest is neither saved nor sent.
	if found or ns.chestList[id] then return "known" end
	local new = not ns.KnownChest(id)
	ns.FoundChest(id)
	return new and "learned" or "known"
end

-- Auto loot can raise LOOT_READY and no LOOT_OPENED, and a window that raises both is one loot
-- (kit docs/game.md, "Names, loot and places"), so settle each source once until the window closes.
local settledSource

-- Settle loot opened while an object is picked: learn or forget a chest, and log the outcome.
local function Learn(_, isFromItem)
	if isFromItem then return end
	local source = Read(GetLootSourceInfo(1))
	-- A bag item's loot is never the pick's; LOOT_READY does not say it came from an item.
	if not source or source == settledSource or source:find("^Item%-") then return end
	settledSource = source
	local id = ObjectID(PICK)
	if not id or id == BOBBER_ID then return end
	local loot, questItem = Loot()
	local outcome = Settle(id, questItem)
	if NEEDS[outcome] then
		-- Herbs and ore cannot grow the chest list, so a tester build keeps neither the line nor the spot.
		toolkit:Trace(ns.module, "node looted", "id", id, "outcome", outcome, "loot", loot)
	else
		toolkit:Trace(ns.module, "object looted", "id", id, "object_name", toolkit.Describe(UnitName(PICK)),
			"outcome", outcome, "loot", loot, toolkit:Place(ns.module))
	end
	-- The line promises a sparkle, so it waits for Chests; learning and sharing do not.
	if outcome == "learned" and ns.db.chests ~= false and ns.db.announceChests ~= false then
		toolkit:Say(ns.module, ns.voice.chestLearned)
	end
	if outcome == "learned" or outcome == "forgotten" then Update() end
end

-- For the working build's measurements.
function ns.SparkleFrame()
	return sparkle
end

function ns.Refresh()
	UpdateHolds()
	Update()
end

-- Every hold raises its own CVAR_UPDATE, and on the gamepad interface the game sets the Interact Key again at every
-- target change (Blizzard_GamepadTargeting/TargetLogic.lua, UpdateSoftTargetInteract): check once, on the next frame.
-- The pick is not read here: one that changes or goes away with a setting raises its own event.
local updateHoldsLater = toolkit:Coalesce(ns.module, UpdateHolds, nil, "holds check")

local events = {
	-- Fires twice for one change: read the pick once, on the next frame.
	PLAYER_SOFT_INTERACT_CHANGED = updateLater,
	-- A plate is added for every unit that comes into view; only the plate of a pick still waiting for one is read
	-- again. Blizzard tells the pick's plate the same way (Blizzard_NamePlates/Blizzard_NamePlates.lua).
	-- The comparison can be secret or return nothing (Blizzard_APIDocumentationGenerated/UnitDocumentation.lua,
	-- UnitIsUnit): then the pick is read again only once the game gives back a plate for it.
	NAME_PLATE_UNIT_ADDED = function(unit)
		if not awaitingPlate then return end
		local same = UnitIsUnit(unit, PICK)
		if toolkit.Readable(same) then
			if same then updateLater() end
		elseif C_NamePlate.GetNamePlateForUnit(PICK) then
			updateLater()
		end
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
	LOOT_READY = Learn,
	LOOT_OPENED = Learn,
	LOOT_CLOSED = function()
		settledSource = nil
	end,
	-- Fires three times at each login (kit docs/game.md, "Professions and trainers").
	SKILL_LINES_CHANGED = function()
		known = nil
		toolkit:Trace(ns.module, "skills read")
		updateLater()
	end,
	-- The name arrives as its caller spelled it (Blizzard writes "softTargetInteract"), so ignore case.
	CVAR_UPDATE = function(name)
		if type(name) == "string" and HELD_LOWER[name:lower()] then updateHoldsLater() end
	end,
	PLAYER_REGEN_ENABLED = UpdateHolds,
	-- Say the Interact Key line at each login: a once-only line is missed.
	PLAYER_ENTERING_WORLD = function(isLogin, isReload)
		Build()
		-- A reload in combat could not let go of the secure values. Take them as held, so they are let go when
		-- nothing wants them. Removing a temporary value that is not there leaves the player's own.
		if isReload and not toolkit.IsGamepadUI() then
			for _, hold in ipairs(HOLDS) do
				if hold.secure and tonumber(GetCVar(hold.cvar)) == hold.value then held[hold] = true end
			end
		end
		ns.Refresh()
		if not InteractOn() then
			toolkit:Trace(ns.module, "interact key off", "device", "keyboard")
			-- With the option on, the key is only waiting for combat to end.
			if isLogin and AnyKindOn() and ns.db.holdInteract ~= true then toolkit:Say(ns.module, ns.voice.interactOff) end
		end
	end,
	-- A reload keeps a temporary value but not what is held, so let go first; world entry holds it again.
	PLAYER_LOGOUT = function()
		if toolkit.IsGamepadUI() then return end
		for hold in pairs(held) do
			if not Locked(hold) then
				C_CVar.RemoveTempCVar(hold.cvar)
				toolkit:Trace(ns.module, "setting released", "setting", hold.name, "reason", "logout")
			end
		end
		held = {}
	end,
	-- Next frame, after the game's own handler sets or removes its gamepad temporaries.
	INPUT_DEVICE_INTERFACE_TRANSITION = updateHoldsLater,
}

-- Blizzard's checkbox writes only the saved value under a held one, so its untick would not show (docs/design.md).
-- Take an untick as the player's: the option goes off, which lets go and leaves their own value. Nothing is held
-- when the player's own key is on, so ask the option: left on, it would turn the key straight back on.
local function InteractBoxChanged(_, _, value)
	if value or ns.db.holdInteract ~= true then return end
	toolkit:Trace(ns.module, "interact unticked")
	ns.settings.holdInteract:SetValue(false)
end

function ns.StartSparkles()
	toolkit:EventFrame(ns.module, events)
	Settings.SetOnValueChangedCallback("PROXY_ENABLE_INTERACT", InteractBoxChanged)
end
