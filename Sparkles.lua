local _, ns = ...

-- One sparkle on the object the Interact Key has picked, when its kind is switched on (docs/design.md).
-- The game picks one object at a time and names its kind by the cursor it would show; herbs and ore by
-- that cursor, the bobber by its object ID, chests by the IDs of chests opened before.

local BOBBER_ID = 35591 -- the fishing bobber's game object ID, the same for every cast
local HERBALISM, MINING = 182, 186 -- skill line IDs (SkillLine table)
local GUID_ID = 6 -- the object ID's field in a GameObject GUID
local KBM = 2 -- Enum.SoftTargetEnableFlags.Kbm
local PLATES = "SoftTargetIconGameObject" -- gives objects a nameplate to draw on
-- The cursors the game shows for each kind, near enough to use and too far ("Unable"); other cursors
-- (mail, vendors, quests) are not ours.
local CURSOR_KIND = {
	["Cursor Crosshair_GatherHerbs_64"] = "herbs", ["Cursor Crosshair_UnableGatherHerbs_64"] = "herbs",
	["Cursor Crosshair_Mine_64"] = "ore", ["Cursor Crosshair_UnableMine_64"] = "ore",
	["Cursor Crosshair_Interact_64"] = "interact", ["Cursor Crosshair_UnableInteract_64"] = "interact",
}
-- One of Blizzard's effects, used as it is: the game's loot effect, upside down so it falls onto the
-- object. It is parented to the picked object's plate, so the engine carries its place and its size with
-- distance every frame; the camera's zoom, which the plate does not follow, scales it on top.
local EFFECT = 165434 -- particles/lootfx.m2 (wago.tools file list)
local WIDTH, HEIGHT = 112, 224
local DROP = -12 -- the effect's middle below the plate's bottom, toward the object
-- A camera looking at the effect from a little above, far enough back to frame its particles.
local CAMERA_PITCH, CAMERA_FOV, CAMERA_DISTANCE = 0.35, 0.6, 6.5
-- The zoom has no event, so it is read while a sparkle shows, a few times a second, and the size changes
-- only when the zoom does. Sizes are for the camera ZOOM_AT yards back from an object NODE_AWAY yards
-- ahead (the game gives no distance to the object), within ZOOM_MIN to ZOOM_MAX.
local ZOOM_SECONDS = 0.2
local ZOOM_AT, NODE_AWAY, ZOOM_MIN, ZOOM_MAX = 15, 10, 0.4, 2.5

local sparkle, cursorTexture, plateHeld, zoomTicker, zoomScale

local function ObjectID(unit)
	local guid = UnitGUID(unit)
	if issecretvalue(guid) or type(guid) ~= "string" then return nil end
	local fields = { strsplit("-", guid) }
	return fields[1] == "GameObject" and tonumber(fields[GUID_ID]) or nil
end

local function Cursor(unit)
	cursorTexture = cursorTexture or CreateFrame("Frame"):CreateTexture()
	-- The kind's own cursor, not the gamepad button the game would show in its place (preferGamepadIcon).
	local ok, hasCursor = pcall(SetUnitCursorTexture, cursorTexture, unit, nil, true, false)
	if not ok or issecretvalue(hasCursor) or not hasCursor then return nil end
	local texture = cursorTexture:GetTexture()
	return not issecretvalue(texture) and texture or nil
end

-- GetProfessions leaves an empty slot nil, so every slot is read, not only up to the first gap.
local PROFESSION_SLOTS = 5
local function Knows(skillLine)
	local slots = { GetProfessions() }
	for slot = 1, PROFESSION_SLOTS do
		if slots[slot] and select(7, GetProfessionInfo(slots[slot])) == skillLine then return true end
	end
	return false
end

-- The kind to sparkle for the picked object, with the reason, or nil. With anyKind, the kind whether or
-- not its checkbox is on.
local function Kind(unit, anyKind)
	local id = ObjectID(unit)
	if not id then return nil, "not an object" end
	if id == BOBBER_ID then return (anyKind or ns.db.bobber ~= false) and "bobber" or nil, "bobber" end
	local kind = CURSOR_KIND[Cursor(unit) or ""]
	if kind == "herbs" then
		if ns.db.herbs == false and not anyKind then return nil, "herbs off" end
		return Knows(HERBALISM) and "herbs" or nil, "herbs need Herbalism"
	elseif kind == "ore" then
		if ns.db.ore == false and not anyKind then return nil, "ore off" end
		return Knows(MINING) and "ore" or nil, "ore needs Mining"
	elseif kind == "interact" and ns.KnownChest(id) then
		return (anyKind or ns.db.chests ~= false) and "chest" or nil, "chest " .. id
	end
	return nil, "not a kind of ours"
end

local function Wanted()
	return ns.db.herbs ~= false or ns.db.ore ~= false or ns.db.chests ~= false or ns.db.bobber ~= false
end

-- Object plates as a temporary value, asked for only on keyboard, since the game holds it itself with
-- the gamepad interface on (Blizzard_Gamepad_Core.lua, SetupCVarsForInputMode). Set again if another
-- addon clears it while still wanted; never forced off (docs/standards.md, "Game settings").
local function UpdatePlates()
	local want = Wanted() and not InputUtil.IsGamepadUIEnabled()
	if want and GetCVar(PLATES) ~= "1" then
		local own = GetCVar(PLATES)
		C_CVar.SetTempCVar(PLATES, "1")
		plateHeld = true
		ns.Trace(("plates on: own value %s"):format(tostring(own)))
		if not ns.db.platesTold and own == "0" then
			ns.db.platesTold = true
			ns.Say(ns.voice.platesOn)
		end
	elseif not want and plateHeld then
		plateHeld = false
		if not InputUtil.IsGamepadUIEnabled() then C_CVar.RemoveTempCVar(PLATES) end
		ns.Trace("plates released: nothing wanted")
	end
end

local function ZoomScale()
	local zoom = GetCameraZoom()
	if issecretvalue(zoom) or type(zoom) ~= "number" then return 1 end
	return math.min(ZOOM_MAX, math.max(ZOOM_MIN, (ZOOM_AT + NODE_AWAY) / (math.max(0, zoom) + NODE_AWAY)))
end

local function FollowZoom()
	local scale = ZoomScale()
	if scale ~= zoomScale then
		zoomScale = scale
		sparkle:SetScale(scale)
	end
end

local function Hide()
	if not sparkle then return end
	sparkle:Hide()
	sparkle:ClearAllPoints()
	sparkle:SetParent(nil)
	ns.Trace(("unparented, combat %s"):format(tostring(InCombatLockdown())))
	if zoomTicker then
		zoomTicker:Cancel()
		zoomTicker = nil
	end
end

local function Show(plate)
	if not sparkle then
		-- Made with no parent: with the gamepad interface on, the game hooks CreateFrame, and a frame made
		-- inside an open window would taint it; SetParent is not hooked.
		sparkle = CreateFrame("ModelScene")
		sparkle:SetSize(WIDTH, HEIGHT)
		sparkle:SetCameraFieldOfView(CAMERA_FOV)
		sparkle:SetCameraOrientationByYawPitchRoll(math.pi, CAMERA_PITCH, 0)
		local x, y, z = sparkle:GetCameraForward()
		sparkle:SetCameraPosition(-x * CAMERA_DISTANCE, -y * CAMERA_DISTANCE, -z * CAMERA_DISTANCE)
		local actor = sparkle:CreateActor()
		actor:SetUseCenterForOrigin(true, true, true)
		actor:SetModelByFileID(EFFECT)
		-- Flipped top to bottom, so its rising particles flow from the plate down onto the object below it;
		-- a pitch flip keeps left and right where they were, where a roll would mirror them.
		actor:SetPitch(math.pi)
	end
	sparkle:SetParent(plate)
	ns.Trace(("parented to plate, combat %s"):format(tostring(InCombatLockdown())))
	sparkle:ClearAllPoints()
	sparkle:SetPoint("CENTER", plate, "BOTTOM", 0, DROP)
	zoomScale = nil
	FollowZoom()
	sparkle:Show()
	zoomTicker = zoomTicker or C_Timer.NewTicker(ZOOM_SECONDS, FollowZoom)
end

-- The Interact Key must reach objects at all; with its keyboard part off there is nothing to read.
local function InteractOn()
	if InputUtil.IsGamepadUIEnabled() then return true end
	return bit.band(tonumber(GetCVar("SoftTargetInteract")) or 0, KBM) ~= 0
end

local function Update()
	local started = debugprofilestop()
	local unit = "softinteract"
	local kind, why = Kind(unit)
	local plate = kind and C_NamePlate.GetNamePlateForUnit(unit)
	-- A forbidden plate (enemies in instances) errors when touched.
	if plate and plate:IsForbidden() then plate = nil end
	if kind and plate then
		Show(plate)
		ns.Trace(("sparkle %s (%s)"):format(kind, why))
	else
		Hide()
		ns.Trace(("no sparkle: %s"):format(kind and "no plate yet" or tostring(why)))
	end
	if ns.OutlineTest then ns.OutlineTest(Kind(unit, true) ~= nil) end -- working build only
	if ns.Perf then ns.Perf("sparkle update", started) end
end

-- Chests are learned by opening one: the object the loot came from, when it is the Interact Key's pick
-- with the plain interact cursor (not a herb, ore or quest object). Loot from a bag item never counts.
local function Learn(_, isFromItem)
	if isFromItem then return end
	local source = GetLootSourceInfo(1)
	if issecretvalue(source) or source ~= UnitGUID("softinteract") then return end
	local id = ObjectID("softinteract")
	if not id or id == BOBBER_ID or ns.db.found.chests[id] then return end
	if CURSOR_KIND[Cursor("softinteract") or ""] ~= "interact" then return end
	ns.FoundChest(id)
	ns.Trace(("chest learned: %d"):format(id))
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
	-- Plates are pooled and cleared by the game before this runs, so a removal hides the sparkle and
	-- the picked object is read again rather than compared with the plate that went away.
	NAME_PLATE_UNIT_ADDED = Update,
	NAME_PLATE_UNIT_REMOVED = function()
		Hide()
		Update()
	end,
	LOOT_OPENED = Learn,
	SKILL_LINES_CHANGED = Update,
	CVAR_UPDATE = function(name)
		if name == PLATES then UpdatePlates() end
	end,
	PLAYER_ENTERING_WORLD = ns.Refresh,
	-- After the game's own handler, which sets or removes its gamepad temporaries first.
	INPUT_DEVICE_INTERFACE_TRANSITION = function() RunNextFrame(ns.Refresh) end,
}

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...) events[event](...) end)

function ns.StartSparkles()
	for event in pairs(events) do frame:RegisterEvent(event) end
	--@debug@
	ns.toolkit:WatchEvents(ns.module, frame)
	--@end-debug@
	if not InteractOn() then ns.Trace("Interact Key keyboard part is off: nothing to sparkle on keyboard") end
end
