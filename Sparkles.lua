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
-- A fixed field of view draws everything in proportion to the window: the camera far back draws the swarm
-- tight, and the particle scale brings each firefly back to a size that reads.
local CAMERA_PITCH, CAMERA_FOV, CAMERA_DISTANCE = 0.35, 0.6, 12
local PARTICLE_SCALE = 1.6
-- The effect has a fixed number of fireflies, so more come from more copies, each turned so the swarms
-- drift apart rather than overlap.
local SWARMS = 2
-- Both drift slower than the effect's own pace, which reads calmer; each swarm after the first starts later
-- and drifts slower again, relative to the first, so the copies never move in step.
local BASE_SPEED = 0.67
local SWARM_OFFSET_SECONDS, SWARM_SPEED_STEP = 1.7, 0.4
local STAND = 0 -- the effect's own animation (AnimationDataEnum)
-- The zoom has no event, so it is read while a sparkle shows, a few times a second, and the size changes
-- only when the zoom does. Sizes are for the camera ZOOM_AT yards back from an object NODE_AWAY yards
-- ahead (the game gives no distance to the object), within ZOOM_MIN to ZOOM_MAX.
local ZOOM_SECONDS = 0.2
local ZOOM_AT, NODE_AWAY, ZOOM_MIN, ZOOM_MAX = 15, 10, 0.4, 2.5

local sparkle, cursorTexture, plateHeld, zoomTicker, zoomScale, shownEffect, shownPlate, shownLook
local actors = {}

local function ObjectID(unit)
	local kind, id = ns.toolkit.GUID(UnitGUID(unit))
	return kind == "GameObject" and id or nil
end

local function Cursor(unit)
	cursorTexture = cursorTexture or CreateFrame("Frame"):CreateTexture()
	-- The kind's own cursor, not the gamepad button the game would show in its place (preferGamepadIcon).
	local ok, hasCursor = pcall(SetUnitCursorTexture, cursorTexture, unit, nil, true, false)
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
	if not id then return nil, "not an object" end
	if id == BOBBER_ID then
		if ns.db.bobber == false and not anyKind then return nil, "bobber off" end
		return "bobber", "bobber"
	end
	local kind = CURSOR_KIND[Cursor(unit) or ""]
	if NEEDS[kind] then
		if ns.db.nodes == false and not anyKind then return nil, "herbs and ore off" end
		if not Knows(NEEDS[kind]) then return nil, kind .. " without its profession" end
		return kind, kind
	elseif kind == "interact" and ns.KnownChest(id) then
		if ns.db.chests == false and not anyKind then return nil, "chests off" end
		return "chest", "chest " .. id
	end
	return nil, "not a kind of ours"
end

-- The Interact Key must reach objects at all; with its keyboard part off there is nothing to read.
local function InteractOn()
	if ns.toolkit.IsGamepadUI() then return true end
	return bit.band(tonumber(GetCVar("SoftTargetInteract")) or 0, KBM) ~= 0
end

local function Wanted()
	return InteractOn() and (ns.db.nodes ~= false or ns.db.chests ~= false or ns.db.bobber ~= false)
end

-- Object plates as a temporary value, asked for only on keyboard, since the game holds it itself with
-- the gamepad interface on (Blizzard_Gamepad/Core.lua, SetupCVarsForInputMode). Set again if another
-- addon clears it while still wanted; never forced off (docs/standards.md, "Game settings").
local function UpdatePlates()
	local want = Wanted() and not ns.toolkit.IsGamepadUI()
	if want and GetCVar(PLATES) ~= "1" then
		local own = GetCVar(PLATES)
		C_CVar.SetTempCVar(PLATES, "1")
		plateHeld = true
		ns.toolkit:Trace(ns.module, "plates on: own value %s", tostring(own))
		if own == "0" then ns.toolkit:SayOnce(ns.module, ns.db, "platesTold", ns.voice.platesOn) end
	elseif not want and plateHeld then
		plateHeld = false
		if not ns.toolkit.IsGamepadUI() then C_CVar.RemoveTempCVar(PLATES) end
		ns.toolkit:Trace(ns.module, "plates released: nothing wanted")
	end
end

local function ZoomScale()
	local zoom = GetCameraZoom()
	if not ns.toolkit.Readable(zoom) or type(zoom) ~= "number" then return 1 end
	return math.min(ZOOM_MAX, math.max(ZOOM_MIN, (ZOOM_AT + NODE_AWAY) / (math.max(0, zoom) + NODE_AWAY)))
end

local function FollowZoom()
	local scale = ZoomScale() * (shownLook and shownLook.scale or 1)
	if scale ~= zoomScale then
		zoomScale = scale
		sparkle:SetScale(scale)
	end
end

local function Hide()
	if not shownPlate then return end
	shownPlate = nil
	sparkle:Hide()
	sparkle:ClearAllPoints()
	if not pcall(sparkle.SetParent, sparkle, nil) then sparkle:SetParent(UIParent) end
	ns.toolkit:Trace(ns.module, "unparented, combat %s", tostring(InCombatLockdown()))
	if zoomTicker then
		zoomTicker:Cancel()
		zoomTicker = nil
	end
end

-- A ticker error ends the ticker rather than repeating every tick.
local function ZoomTick()
	if not pcall(FollowZoom) and zoomTicker then
		zoomTicker:Cancel()
		zoomTicker = nil
	end
end

local function Show(plate, kind)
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
	-- A working build can try another effect as the game draws it: one copy, its own speed and particle
	-- size, the camera at a given distance. A release always shows the fireflies.
	local test = ns.LookTest and ns.LookTest()
	local look = test and test.looks[kind] or LOOKS[kind]
	local effect = test and test.effect or EFFECT
	local key = test and test.key or effect
	if key ~= shownEffect then
		shownEffect = key
		local distance = test and test.distance or CAMERA_DISTANCE
		local x, y, z = sparkle:GetCameraForward()
		sparkle:SetCameraPosition(-x * distance, -y * distance, -z * distance)
		for swarm, actor in ipairs(actors) do
			if test and swarm > 1 then
				actor:ClearModel()
			else
				actor:SetParticleOverrideScale(test and 1 or PARTICLE_SCALE)
				actor:SetModelByFileID(effect)
				actor:SetAnimation(STAND, nil, test and 1 or actor.speed, test and 0 or actor.offset)
			end
		end
		ns.toolkit:Trace(ns.module, "effect %s set", tostring(key))
	end
	-- The soft target event fires twice for one change, and other plates come and go: same plate and look,
	-- no work. The pick's plate can be reused for another kind, so the look is compared too.
	sparkle:SetAlpha(test and test.alpha or 1)
	if plate == shownPlate and look == shownLook then return end
	shownPlate, shownLook = plate, look
	-- If the game ever refuses the parent (a plate protected in a fight), the sparkle still follows the
	-- plate by its anchor alone, without the plate's scale.
	local parented = pcall(sparkle.SetParent, sparkle, plate)
	if not parented then sparkle:SetParent(UIParent) end
	ns.toolkit:Trace(ns.module, "parented to plate %s, combat %s", tostring(parented), tostring(InCombatLockdown()))
	sparkle:ClearAllPoints()
	sparkle:SetPoint("CENTER", plate, "BOTTOM", 0, shownLook and shownLook.drop or DROP)
	zoomScale = nil
	FollowZoom()
	sparkle:Show()
	zoomTicker = zoomTicker or C_Timer.NewTicker(ZOOM_SECONDS, ZoomTick)
end

local function Update()
	local started = ns.Perf and debugprofilestop()
	local unit = "softinteract"
	local kind, why = Kind(unit)
	local plate = kind and C_NamePlate.GetNamePlateForUnit(unit)
	if kind and plate then
		if plate ~= shownPlate then ns.toolkit:Trace(ns.module, "sparkle %s", why) end
		Show(plate, kind)
	else
		if shownPlate then ns.toolkit:Trace(ns.module, "no sparkle: %s", kind and "no plate yet" or tostring(why)) end
		Hide()
	end
	if ns.OutlineTest then ns.OutlineTest(Kind(unit, true) ~= nil) end -- working build only
	if ns.Perf then ns.Perf("sparkle update", started) end
end

-- Chests are learned by opening one: the object the loot came from, when it is the Interact Key's pick
-- with the plain interact cursor (not a herb, ore or quest object). Loot from a bag item never counts.
local function Learn(_, isFromItem)
	if isFromItem then return end
	local id = ObjectID("softinteract")
	if not id or id == BOBBER_ID or ns.db.found.chests[id] then return end
	local source = GetLootSourceInfo(1)
	if not ns.toolkit.Readable(source) or source ~= UnitGUID("softinteract") then
		return ns.toolkit:Trace(ns.module, "chest not learned: %d, loot source %s", id, ns.toolkit.Describe(source))
	end
	if CURSOR_KIND[Cursor("softinteract") or ""] ~= "interact" then return end
	ns.FoundChest(id)
	ns.toolkit:Trace(ns.module, "chest learned: %d", id)
	Update()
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
	-- removed unit had while this runs (Blizzard_NamePlates.lua, OnNamePlateRemoved).
	NAME_PLATE_UNIT_REMOVED = function(unit)
		if shownPlate and C_NamePlate.GetNamePlateForUnit(unit) == shownPlate then
			Hide()
			Update()
		end
	end,
	LOOT_OPENED = Learn,
	SKILL_LINES_CHANGED = function()
		known = nil
		ns.toolkit:Trace(ns.module, "skills changed: professions read again")
		Update()
	end,
	-- The name arrives as its caller spelled it (Blizzard writes "softTargetInteract"), so case is ignored.
	CVAR_UPDATE = function(name)
		name = type(name) == "string" and name:lower()
		if name == PLATES_LOWER then UpdatePlates() elseif name == INTERACT_LOWER then ns.Refresh() end
	end,
	PLAYER_ENTERING_WORLD = ns.Refresh,
	-- After the game's own handler, which sets or removes its gamepad temporaries first.
	INPUT_DEVICE_INTERFACE_TRANSITION = function() RunNextFrame(ns.Refresh) end,
}

function ns.StartSparkles()
	ns.toolkit:EventFrame(ns.module, events)
	if not InteractOn() then ns.toolkit:Trace(ns.module, "Interact Key keyboard part is off: nothing to sparkle on keyboard") end
end
