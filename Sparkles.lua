-- GPL-3.0 with additional terms under section 7: README.md, "License".

local _, ns = ...

-- One sparkle on the object the Interact Key has picked, when its kind is on (docs/design.md).

local BOBBER_ID = 35591 -- the same for every cast
local HERBALISM_LINE, MINING_LINE = 182, 186 -- SkillLine table IDs
local PLATES = "SoftTargetIconGameObject" -- gives objects a nameplate to draw on
local INTERACT = "SoftTargetInteract"
local PLATES_LOWER, INTERACT_LOWER = PLATES:lower(), INTERACT:lower()
-- Each kind's cursor in reach and out of reach ("Unable"); other cursors (mail, vendors, quests) are not ours.
local CURSOR_KIND = {
	["Cursor Crosshair_GatherHerbs_64"] = "herbs", ["Cursor Crosshair_UnableGatherHerbs_64"] = "herbs",
	["Cursor Crosshair_Mine_64"] = "ore", ["Cursor Crosshair_UnableMine_64"] = "ore",
	["Cursor Crosshair_Interact_64"] = "interact", ["Cursor Crosshair_UnableInteract_64"] = "interact",
}
-- The world's own fireflies: small points of light look right at any distance, and the distance cannot be read.
local EFFECT = 190731 -- world/critter/fireflies/fireflies01.m2
-- Wider than the swarm drifts, so no firefly is cut off at the edge.
local WIDTH, HEIGHT = 200, 200
local DROP = -28 -- the effect's middle below the plate's bottom, toward the object
-- The bobber floats right under its plate and stands about a quarter of a herb's height (docs/design.md, "Sizes").
local LOOKS = { bobber = { drop = 0, scale = 0.45 } }
-- The swarm's size in the window goes as 1 / (distance * tan(fov / 2)) (docs/design.md, "Camera"). This far
-- back draws the swarm tight; the particle scale brings each firefly back to a size that reads.
local CAMERA_PITCH, CAMERA_FOV, CAMERA_DISTANCE = 0.3, 0.78, 9
local PARTICLE_SCALE = 1.85
-- The effect has a fixed number of fireflies, so more come from copies, each turned so they do not overlap.
local SWARMS = 2
-- Slower than the effect's own pace reads calmer. Each later swarm starts later and drifts slower still, so the
-- copies never move in step.
local BASE_SPEED = 0.67
local SWARM_OFFSET_SECONDS, SWARM_SPEED_STEP = 1.7, 0.4
local STAND = 0 -- the effect's own animation (AnimationDataEnum)
-- An object's on-screen size goes as 1 / (zoom + its distance ahead), measured at 3 and 15 yards (docs/design.md,
-- "Zoom"). The distance cannot be read, so OBJECT_AHEAD is off by the same factor at both ends.
local OBJECT_AHEAD = 6
local REFERENCE_ZOOM, REFERENCE_SCALE = 5.55, 2.0
-- Closer in, a near object outgrows the 6-yard guess and the sparkle climbs over it.
local CLOSEST_ZOOM = 5
-- The zoom has no event, and the camera eases to a new zoom over several frames: follow it every frame
-- until it holds still this long.
local SETTLE_SECONDS = 0.3

local sparkle, cursorTexture, plateHeld, zoomScale, shownPlate, shownLook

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

-- GetProfessions leaves an empty slot nil, so pairs, not ipairs, which stops at the first gap. Every update
-- asks, so keep the answers until SKILL_LINES_CHANGED.
local known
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

-- Herbs and ore share one checkbox: each shows only with its profession.
local NEEDS = { herbs = HERBALISM_LINE, ore = MINING_LINE }

-- The kind to sparkle, or nil and why.
local function Kind(unit)
	local id = ObjectID(unit)
	if not id then return nil, "not_object" end
	if id == BOBBER_ID then
		if ns.db.bobber == false then return nil, "bobber_off" end
		return "bobber"
	end
	local kind = CURSOR_KIND[Cursor(unit) or ""]
	if NEEDS[kind] then
		if ns.db.nodes == false then return nil, "nodes_off" end
		if not Knows(NEEDS[kind]) then return nil, "no_profession" end
		return kind
	elseif kind == "interact" and ns.KnownChest(id) then
		if ns.db.chests == false then return nil, "chests_off" end
		return "chest"
	end
	return nil, "other"
end

-- With the Interact Key's keyboard part off, nothing is picked on keyboard.
local function InteractOn()
	if ns.toolkit.IsGamepadUI() then return true end
	return bit.band(tonumber(GetCVar(INTERACT)) or 0, Enum.SoftTargetEnableFlags.Kbm) ~= 0
end

local function AnyKindOn()
	return ns.db.nodes ~= false or ns.db.chests ~= false or ns.db.bobber ~= false
end

local function Wanted()
	return InteractOn() and AnyKindOn()
end

-- Hold object plates only on keyboard: with the gamepad interface on, the game holds them itself
-- (Blizzard_Gamepad/Core.lua, SetupCVarsForInputMode). Never force them off (kit docs/rules.md, "Game settings").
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
		ns.toolkit:Trace(ns.module, "plates released", "reason", ns.toolkit.IsGamepadUI() and "gamepad_ui" or "nothing_wanted")
	end
end

local function ZoomScale()
	local zoom = GetCameraZoom()
	if not ns.toolkit.Readable(zoom) or type(zoom) ~= "number" then return REFERENCE_SCALE end
	return REFERENCE_SCALE * (REFERENCE_ZOOM + OBJECT_AHEAD) / (math.max(CLOSEST_ZOOM, zoom) + OBJECT_AHEAD)
end

-- Returns whether the size changed.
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

-- Loading the effect stalls its frame (5.9 ms on the Deck, more from a cold disk): load it at world entry,
-- behind the loading screen.
local function Build()
	if sparkle then return end
	local started = ns.Perf and debugprofilestop()
	-- No parent: with the gamepad interface on, the game hooks CreateFrame, and a frame made inside an
	-- open window taints it. SetParent is not hooked.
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
		actor:SetModelByFileID(EFFECT)
		actor:SetAnimation(STAND, nil, BASE_SPEED * (1 - (swarm - 1) * SWARM_SPEED_STEP), (swarm - 1) * SWARM_OFFSET_SECONDS)
	end
	ns.toolkit:Trace(ns.module, "effect set", "id", EFFECT)
	if ns.Perf then ns.Perf("effect load", started) end
end

local function Show(plate, kind)
	Build()
	-- A plate can be reused for another kind.
	if plate == shownPlate and LOOKS[kind] == shownLook then return end
	shownPlate, shownLook = plate, LOOKS[kind]
	-- If the game refuses the parent (a plate protected in a fight), the anchor alone still follows the
	-- plate, without its scale.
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
		-- Another addon's RemoveTempCVar raises no CVAR_UPDATE, so a pick with no plate checks the value.
		if kind then UpdatePlates() end
	end
	if ns.Perf then ns.Perf("sparkle update", started) end
end

local updateLater = ns.toolkit:Coalesce(ns.module, Update, nil, "sparkle update")

-- Only a quest object drops a quest item (isQuestItem, Blizzard_UIPanels_Game/Mainline/LootFrame.lua). Word
-- form: docs/design.md, "How each kind is recognized".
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

-- A quest object opens only on its quest, and the game sparkles it then: never learn one.
local function Outcome(id, questItem)
	local source = GetLootSourceInfo(1)
	if not ns.toolkit.Readable(source) or source ~= UnitGUID("softinteract") then return "source_mismatch" end
	-- A herb or ore node can drop a quest item too, so check the cursor first.
	local kind = CURSOR_KIND[Cursor("softinteract") or ""]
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

-- Log every object's loot, so the chest list can grow from players' logs.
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

-- For the working build's measurements.
function ns.SparkleFrame()
	return sparkle
end

function ns.Refresh()
	UpdatePlates()
	Update()
end

local events = {
	-- Fires twice for one change, and a plate is added for each player that streams in: read the pick once,
	-- on the next frame.
	PLAYER_SOFT_INTERACT_CHANGED = updateLater,
	-- With a sparkle shown, a new plate is not the pick's.
	NAME_PLATE_UNIT_ADDED = function()
		if not shownPlate then updateLater() end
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
	LOOT_OPENED = Learn,
	SKILL_LINES_CHANGED = function()
		known = nil
		ns.toolkit:Trace(ns.module, "skills read")
		Update()
	end,
	-- The name arrives as its caller spelled it (Blizzard writes "softTargetInteract"), so ignore case.
	CVAR_UPDATE = function(name)
		name = type(name) == "string" and name:lower()
		if name == PLATES_LOWER then UpdatePlates() elseif name == INTERACT_LOWER then ns.Refresh() end
	end,
	-- Say the Interact Key line at each login: the setting stays the player's own (toolkit decision 0072),
	-- and a once-only line is missed.
	PLAYER_ENTERING_WORLD = function(isLogin)
		Build()
		ns.Refresh()
		if not InteractOn() then
			ns.toolkit:Trace(ns.module, "interact key off", "device", "keyboard")
			if isLogin and AnyKindOn() then ns.toolkit:Say(ns.module, ns.voice.interactOff) end
		end
	end,
	-- A reload keeps a temporary value but not plateHeld, so let go first; world entry holds it again.
	PLAYER_LOGOUT = function()
		if not plateHeld or ns.toolkit.IsGamepadUI() then return end
		plateHeld = false
		C_CVar.RemoveTempCVar(PLATES)
		ns.toolkit:Trace(ns.module, "plates released", "reason", "logout")
	end,
	-- Next frame, after the game's own handler sets or removes its gamepad temporaries.

	INPUT_DEVICE_INTERFACE_TRANSITION = ns.toolkit:Coalesce(ns.module, ns.Refresh, nil, "input refresh"),
}

function ns.StartSparkles()
	ns.toolkit:EventFrame(ns.module, events)
end
