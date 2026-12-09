-- GPL-3.0 with additional terms under section 7: README.md, "License".

local _, ns = ...

-- One sparkle on the object the Interact Key has picked, when its kind is switched on (docs/design.md).
-- The game picks one object at a time and names its kind by the cursor it would show; herbs and ore by
-- that cursor, the bobber by its object ID, chests by the IDs of chests opened before.

local BOBBER_ID = 35591 -- the fishing bobber's game object ID, the same for every cast
local HERBALISM, MINING = 182, 186 -- skill line IDs (SkillLine table)
local PLATES = "SoftTargetIconGameObject" -- gives objects a nameplate to draw on
local KBM = 2 -- Enum.SoftTargetEnableFlags.Kbm; the kit's stand-in client has no Enum table yet
local PLATES_LOWER, INTERACT_LOWER = PLATES:lower(), ("SoftTargetInteract"):lower()
-- The cursors the game shows for each kind, near enough to use and too far ("Unable"); other cursors
-- (mail, vendors, quests) are not ours.
local CURSOR_KIND = {
	["Cursor Crosshair_GatherHerbs_64"] = "herbs", ["Cursor Crosshair_UnableGatherHerbs_64"] = "herbs",
	["Cursor Crosshair_Mine_64"] = "ore", ["Cursor Crosshair_UnableMine_64"] = "ore",
	["Cursor Crosshair_Interact_64"] = "interact", ["Cursor Crosshair_UnableInteract_64"] = "interact",
}
-- One of Blizzard's effects, used as it is: the world's own drifting fireflies, small points of light that
-- look right at any distance, which matters because nothing readable tells the distance to the object. It
-- is parented to the picked object's plate, so the engine carries its place every frame.
local EFFECT = 190731 -- world/critter/fireflies/fireflies01.m2 (wago.tools file list)
-- The window is wider than the swarm drifts, so no firefly is cut off at its edge.
local WIDTH, HEIGHT = 200, 200
local DROP = -28 -- the effect's middle below the plate's bottom, toward the object
-- Kinds whose object differs from a herb: the bobber floats right under its plate and stands about a
-- quarter of a herb's height (GameObjectDisplayInfo boxes, docs/design.md, "Sizes"), so its swarm sits at
-- the plate and is smaller.
local LOOKS = { bobber = { drop = 0, scale = 0.45 } }
-- The swarm's size in the window goes as 1 / (distance * tan(field of view / 2)), the same for any pair with
-- that product; the camera this far back draws the swarm tight, and the particle scale brings each firefly
-- back to a size that reads.
local CAMERA_PITCH, CAMERA_FOV, CAMERA_DISTANCE = 0.3, 0.78, 9
local PARTICLE_SCALE = 1.85
-- The effect has a fixed number of fireflies, so more come from more copies, each turned so the swarms
-- drift apart rather than overlap.
local SWARMS = 2
-- Both drift slower than the effect's own pace, which reads calmer; each swarm after the first starts later
-- and drifts slower again, relative to the first, so the copies never move in step.
local BASE_SPEED = 0.67
local SWARM_OFFSET_SECONDS, SWARM_SPEED_STEP = 1.7, 0.4
local STAND = 0 -- the effect's own animation (AnimationDataEnum)
-- An object's on-screen size goes as 1 / (zoom + its distance ahead), measured at 3 yards (close) and 15
-- (the pick's far edge); the distance cannot be read, so OBJECT_AHEAD is the value that is off by the same
-- factor at both ends (docs/design.md, "Zoom"). The size at REFERENCE_ZOOM is the look approved on the Deck.
local OBJECT_AHEAD = 6
local REFERENCE_ZOOM, REFERENCE_SCALE = 5.55, 1.6
-- Closer in, an object near the player outgrows the 6-yard guess and the sparkle spreads and climbs over it, so the size
-- holds at this zoom's (docs/design.md, "Zoom").
local CLOSEST_ZOOM = 5
-- The zoom has no event; the mouse wheel calls CameraZoomIn and CameraZoomOut, and the camera eases to
-- the new zoom over several frames, so the size is followed every frame until it holds still this long.
local SETTLE_SECONDS = 0.3

local sparkle, cursorTexture, plateHeld, zoomScale, shownEffect, shownPlate, shownLook
local actors = {}

local function ObjectID(unit)
	local kind, id = ns.toolkit.GUID(UnitGUID(unit))
	return kind == "GameObject" and id or nil
end

local function Cursor(unit)
	cursorTexture = cursorTexture or CreateFrame("Frame"):CreateTexture()
	local started = ns.Perf and debugprofilestop()
	-- The kind's own cursor, not the gamepad button the game would show in its place (preferGamepadIcon).
	local ok, hasCursor = pcall(SetUnitCursorTexture, cursorTexture, unit, nil, true, false)
	if ns.Perf then ns.Perf("cursor read", started) end
	if not ok or not ns.toolkit.Readable(hasCursor) or not hasCursor then return nil end
	local texture = cursorTexture:GetTexture()
	return ns.toolkit.Readable(texture) and texture or nil
end

-- GetProfessions leaves an empty slot nil, so every slot is read, not only up to the first gap. The
-- answers are kept until the skills change (SKILL_LINES_CHANGED), since every update asks.
local PROFESSION_SLOTS = 5
local known
local function Knows(skillLine)
	if not known then
		known = {}
		local slots = { GetProfessions() }
		for slot = 1, PROFESSION_SLOTS do
			if slots[slot] then known[select(7, GetProfessionInfo(slots[slot]))] = true end
		end
	end
	return known[skillLine] or false
end

-- The profession each gathering kind needs; herbs and ore share one checkbox, since each shows only to
-- a character with its profession.
local NEEDS = { herbs = HERBALISM, ore = MINING }

-- The kind to sparkle for the picked object and why, or nil and why. With anyKind, the kind whether or
-- not its checkbox is on.
local function Kind(unit, anyKind)
	local id = ObjectID(unit)
	if not id then return nil, "not_object" end
	if id == BOBBER_ID then
		if ns.db.bobber == false and not anyKind then return nil, "bobber_off" end
		return "bobber"
	end
	local kind = CURSOR_KIND[Cursor(unit) or ""]
	if NEEDS[kind] then
		if ns.db.nodes == false and not anyKind then return nil, "nodes_off" end
		if not Knows(NEEDS[kind]) then return nil, "no_profession" end
		return kind
	elseif kind == "interact" and ns.KnownChest(id) then
		if ns.db.chests == false and not anyKind then return nil, "chests_off" end
		return "chest"
	end
	return nil, "other"
end

-- The Interact Key must reach objects at all; with its keyboard part off there is nothing to read.
local function InteractOn()
	if ns.toolkit.IsGamepadUI() then return true end
	return bit.band(tonumber(GetCVar("SoftTargetInteract")) or 0, KBM) ~= 0
end

local function AnyKindOn()
	return ns.db.nodes ~= false or ns.db.chests ~= false or ns.db.bobber ~= false
end

local function Wanted()
	return InteractOn() and AnyKindOn()
end

-- Object plates as a temporary value, asked for only on keyboard, since the game holds it itself with
-- the gamepad interface on (Blizzard_Gamepad/Core.lua, SetupCVarsForInputMode). Set again if another
-- addon clears it while still wanted; never forced off (kit docs/rules.md, "Game settings").
local function UpdatePlates()
	local want = Wanted() and not ns.toolkit.IsGamepadUI()
	if want and GetCVar(PLATES) ~= "1" then
		local own = GetCVar(PLATES)
		C_CVar.SetTempCVar(PLATES, "1")
		plateHeld = true
		ns.toolkit:Trace(ns.module, "plates on", "own", own)
		if own == "0" then ns.toolkit:SayOnce(ns.module, ns.account, "platesTold", ns.voice.platesOn) end
	elseif not want and plateHeld then
		plateHeld = false
		if not ns.toolkit.IsGamepadUI() then C_CVar.RemoveTempCVar(PLATES) end
		ns.toolkit:Trace(ns.module, "plates released", "reason", "nothing_wanted")
	end
end

local function ZoomScale()
	local zoom = GetCameraZoom()
	if not ns.toolkit.Readable(zoom) or type(zoom) ~= "number" then return 1 end
	return REFERENCE_SCALE * (REFERENCE_ZOOM + OBJECT_AHEAD) / (math.max(CLOSEST_ZOOM, zoom) + OBJECT_AHEAD)
end

-- Whether the size changed.
local function FollowZoom()
	local scale = ZoomScale() * (shownLook and shownLook.scale or 1)
	if scale == zoomScale then return false end
	zoomScale = scale
	sparkle:SetScale(scale)
	return true
end

local follower = CreateFrame("Frame")
follower:Hide()
local stillFor = 0
follower:SetScript("OnUpdate", function(self, elapsed)
	if not shownPlate then return self:Hide() end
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

local function Hide()
	if not shownPlate then return end
	shownPlate = nil
	sparkle:Hide()
	sparkle:ClearAllPoints()
	if not pcall(sparkle.SetParent, sparkle, nil) then sparkle:SetParent(UIParent) end
	ns.toolkit:Trace(ns.module, "sparkle unparented", "combat", (InCombatLockdown()))
	follower:Hide()
end

-- Loading the effect stalls the frame it runs in (5.9 ms on the Deck, more from a cold disk), so it runs at
-- world entry, behind the loading screen, not at the first sparkle.
local function Build()
	if not sparkle then
		-- Made with no parent: with the gamepad interface on, the game hooks CreateFrame, and a frame made
		-- inside an open window would taint it; SetParent is not hooked.
		sparkle = CreateFrame("ModelScene")
		sparkle:SetSize(WIDTH, HEIGHT)
		sparkle:SetCameraFieldOfView(CAMERA_FOV)
		sparkle:SetCameraOrientationByYawPitchRoll(math.pi, CAMERA_PITCH, 0)
		local x, y, z = sparkle:GetCameraForward()
		sparkle:SetCameraPosition(-x * CAMERA_DISTANCE, -y * CAMERA_DISTANCE, -z * CAMERA_DISTANCE)
		for swarm = 1, SWARMS do
			local actor = sparkle:CreateActor()
			actor:SetUseCenterForOrigin(true, true, true)
			actor:SetParticleOverrideScale(PARTICLE_SCALE)
			actor:SetYaw((swarm - 1) * 2 * math.pi / SWARMS)
			actor.offset = (swarm - 1) * SWARM_OFFSET_SECONDS
			actor.speed = BASE_SPEED * (1 - (swarm - 1) * SWARM_SPEED_STEP)
			actors[swarm] = actor
		end
	end
	local effect = EFFECT
	if effect ~= shownEffect then
		local started = ns.Perf and debugprofilestop()
		shownEffect = effect
		for _, actor in ipairs(actors) do
			actor:SetModelByFileID(effect)
			actor:SetAnimation(STAND, nil, actor.speed, actor.offset)
		end
		ns.toolkit:Trace(ns.module, "effect set", "id", effect)
		if ns.Perf then ns.Perf("effect load", started) end
	end
end

local function Show(plate, kind)
	Build()
	-- The soft target event fires twice for one change, and other plates come and go: same plate and look,
	-- no work. The pick's plate can be reused for another kind, so the look is compared too.
	if plate == shownPlate and LOOKS[kind] == shownLook then return end
	shownPlate, shownLook = plate, LOOKS[kind]
	-- If the game ever refuses the parent (a plate protected in a fight), the sparkle still follows the
	-- plate by its anchor alone, without the plate's scale.
	local parented = pcall(sparkle.SetParent, sparkle, plate)
	if not parented then sparkle:SetParent(UIParent) end
	ns.toolkit:Trace(ns.module, "sparkle parented", "to_plate", parented, "combat", (InCombatLockdown()))
	sparkle:ClearAllPoints()
	sparkle:SetPoint("CENTER", plate, "BOTTOM", 0, shownLook and shownLook.drop or DROP)
	zoomScale = nil
	FollowZoom()
	sparkle:Show()
end

local function Update()
	local started = ns.Perf and debugprofilestop()
	local unit = "softinteract"
	local kind, why = Kind(unit)
	local plate = kind and C_NamePlate.GetNamePlateForUnit(unit)
	if kind and plate then
		local new = plate ~= shownPlate
		if new then ns.toolkit:Trace(ns.module, "sparkle shown", "kind", kind, "id", (ObjectID(unit))) end
		Show(plate, kind)
		if new then ns.toolkit:SayOnce(ns.module, ns.account, "firstSparkleTold", ns.voice.firstSparkle) end
	else
		if shownPlate then ns.toolkit:Trace(ns.module, "sparkle hidden", "reason", kind and "no_plate_yet" or why) end
		Hide()
	end
	if ns.Perf then ns.Perf("sparkle update", started) end
end

local updateLater = ns.toolkit:Coalesce(ns.module, Update, nil, "plate removed")

-- Only a quest object drops a quest item (isQuestItem, Blizzard_UIPanels_Game/Mainline/LootFrame.lua). The words'
-- form is in docs/design.md, "How each kind is recognized".
local function Loot()
	local slots = GetNumLootItems()
	if not ns.toolkit.Readable(slots) then return "?", false end
	local words, questItem = {}, false
	for slot = 1, slots do
		local _, _, quantity, _, _, _, isQuestItem, _, _, isCoin = GetLootSlotInfo(slot)
		local word = "coin"
		if not (ns.toolkit.Readable(isCoin) and isCoin) then
			local link = GetLootSlotLink(slot)
			local itemID = ns.toolkit.Readable(link) and link and C_Item.GetItemInfoInstant(link)
			word = ns.toolkit.Readable(itemID) and itemID and tostring(itemID) or "?"
			if ns.toolkit.Readable(isQuestItem) and isQuestItem then word, questItem = word .. "q", true end
			if ns.toolkit.Readable(quantity) and quantity and quantity > 1 then word = word .. "x" .. quantity end
		end
		words[#words + 1] = word
	end
	return #words > 0 and table.concat(words, ",") or "-", questItem
end

-- A quest object opens only on its quest, and the game sparkles it then, so it is never learned.
local function Outcome(id, questItem)
	local source = GetLootSourceInfo(1)
	if not ns.toolkit.Readable(source) or source ~= UnitGUID("softinteract") then return "source_mismatch" end
	-- A herb or ore node can drop a quest item too, so the cursor settles those first.
	local kind = CURSOR_KIND[Cursor("softinteract") or ""]
	if NEEDS[kind] then return kind end
	local found = ns.account.found.chests[id] ~= nil
	if questItem then
		if not found then return "quest_object" end
		ns.ForgetChest(id)
		return "forgotten"
	end
	if kind ~= "interact" then return "other_cursor" end
	if found then return "known" end
	local new = not ns.KnownChest(id)
	ns.FoundChest(id)
	return new and "learned" or "known"
end

-- Loot from a bag item never counts. Every object's loot is logged, so the chest list can grow from players' logs.
local function Learn(_, isFromItem)
	if isFromItem then return end
	local id = ObjectID("softinteract")
	if not id or id == BOBBER_ID then return end
	local loot, questItem = Loot()
	local outcome = Outcome(id, questItem)
	ns.toolkit:Trace(ns.module, "object looted", "id", id, "object_name", ns.toolkit.Describe(UnitName("softinteract")),
		"outcome", outcome, "loot", loot, ns.toolkit:Place(ns.module))
	if outcome == "learned" and ns.db.announceChests ~= false then ns.toolkit:Say(ns.module, ns.voice.chestLearned) end
	if outcome == "learned" or outcome == "forgotten" then Update() end
end

-- The sparkle frame, for the working build's measurements.
function ns.SparkleFrame()
	return sparkle
end

function ns.Refresh()
	UpdatePlates()
	Update()
end

local events = {
	PLAYER_SOFT_INTERACT_CHANGED = Update,
	-- A new plate matters only while the pick has none yet; with a sparkle shown, the pick has not changed.
	NAME_PLATE_UNIT_ADDED = function()
		if not shownPlate then Update() end
	end,
	-- Only the removal of the plate the sparkle sits on matters; the game still answers which plate a
	-- removed unit had while this runs (Blizzard_NamePlates.lua, OnNamePlateRemoved), for the pick too, so the
	-- pick is read again on the next frame: read now, it gives back the plate being removed. The game removes
	-- and adds the pick's plate again as the camera zooms close (docs/design.md, "Zoom").
	NAME_PLATE_UNIT_REMOVED = function(unit)
		if shownPlate and C_NamePlate.GetNamePlateForUnit(unit) == shownPlate then
			Hide()
			updateLater()
		end
	end,
	LOOT_OPENED = Learn,
	SKILL_LINES_CHANGED = function()
		known = nil
		ns.toolkit:Trace(ns.module, "skills read")
		Update()
	end,
	-- The name arrives as its caller spelled it (Blizzard writes "softTargetInteract"), so case is ignored.
	CVAR_UPDATE = function(name)
		name = type(name) == "string" and name:lower()
		if name == PLATES_LOWER then UpdatePlates() elseif name == INTERACT_LOWER then ns.Refresh() end
	end,
	-- The Interact Key line is said at each login: the setting stays the player's own (toolkit decision 0072), and a
	-- line said once ever goes unseen by the next session that needs it.
	PLAYER_ENTERING_WORLD = function(isLogin)
		Build()
		ns.Refresh()
		if not InteractOn() then
			ns.toolkit:Trace(ns.module, "interact key off", "device", "keyboard")
			if isLogin and AnyKindOn() then ns.toolkit:Say(ns.module, ns.voice.interactOff) end
		end
	end,
	-- On the next frame, after the game's own handler sets or removes its gamepad temporaries.
	INPUT_DEVICE_INTERFACE_TRANSITION = ns.toolkit:Coalesce(ns.module, ns.Refresh, nil, "input refresh"),
}

function ns.StartSparkles()
	ns.toolkit:EventFrame(ns.module, events)
end
