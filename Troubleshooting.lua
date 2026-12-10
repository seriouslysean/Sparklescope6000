-- GPL-3.0 with additional terms under section 7: README.md, "License".

-- The log (docs/dev.md). A tester build, which every beta and release is, keeps only the toolkit's lines
-- and what testerKeep lists.
local _, ns = ...

--@debug@
local toolkit = ns.toolkit

local PICK = "softinteract"
local WATCHED = {
	"SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetInteractArc", "SoftTargetInteractOnlyInRange",
	"SoftTargetIconGameObject", "SoftTargetIconInteract", "SoftTargetLowPriorityIcons",
	"SoftTargetNameplateInteract", "SoftTargetNameplateSize", "SoftTargetWorldtextSize",
	"SoftTargetFriend", "SoftTargetEnemy", "SoftTargetForce", "autoSelfCast", "autoInteract",
	"nameplateGameObjectMaxDistance",
}
local watched = {}
for _, name in ipairs(WATCHED) do watched[name:lower()] = true end

-- What a report of a missing or wrong sparkle needs (toolkit docs/rules.md, "Tester build").
ns.module.stateCVars = { "SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetInteractArc",
	"SoftTargetIconGameObject", "SoftTargetIconInteract" }
function ns.module.state()
	local db = ns.db
	return "gamepad_ui", toolkit.IsGamepadUI(), "nodes", db.nodes ~= false, "chests", db.chests ~= false,
		"bobber", db.bobber ~= false, "share", toolkit:SharesFinds(ns.module)
end
-- The chest list needs each looted object's spot. No watch handler runs: shipped code traces what is kept.
ns.module.testerFacts = { place = true, position = true }
-- A setting changed answers "why did sparkles stop?" between two state lines.
ns.module.testerKeep = { ["object looted"] = true, ["setting changed"] = true }

-- Timing for the module's per-event work, in working and tester builds.
function ns.Perf(name, started)
	toolkit:Time(ns.module, name, started)
end

-- A value the client hides cannot be tested, so it counts as false.
local function Is(value)
	return toolkit.Readable(value) and value and true or false
end

local function GUIDFields(guid)
	local kind, id = toolkit.GUID(guid)
	return kind or "?", id and tostring(id) or "?"
end

local function SparkleScale()
	local sparkle = ns.SparkleFrame()
	return toolkit.Describe(sparkle and sparkle:GetScale())
end

-- question cursor timed: how long does the first cursor read of a session for an object take?
local cursorTexture
local function Cursor(unit)
	cursorTexture = cursorTexture or CreateFrame("Frame"):CreateTexture()
	local started = debugprofilestop()
	-- The kind's own cursor, not the gamepad button the game would show in its place (preferGamepadIcon).
	local ok, hasCursor = pcall(SetUnitCursorTexture, cursorTexture, unit, nil, true, false)
	toolkit:Trace(ns.module, "cursor timed", "unit", unit, "ms", debugprofilestop() - started)
	return ok and Is(hasCursor) and toolkit.Describe(cursorTexture:GetTexture()) or "-"
end

local function Plate(unit)
	local plate = C_NamePlate.GetNamePlateForUnit(unit)
	local icon = plate and plate.UnitFrame and plate.UnitFrame.SoftTargetFrame and plate.UnitFrame.SoftTargetFrame.Icon
	return plate ~= nil, icon and icon:IsShown(), plate and plate:GetEffectiveScale()
end

-- The unit's facts as key, value pairs, last in a Trace call.
local function UnitFacts(unit)
	if not Is(UnitExists(unit)) and not Is(UnitIsGameObject(unit)) then return "unit", "none" end
	local kind, id = GUIDFields(UnitGUID(unit))
	local plate, icon, plateScale = Plate(unit)
	return "guid", kind .. ":" .. toolkit.Describe(id), "name", toolkit.Describe(UnitName(unit)),
		"object", toolkit.Describe(UnitIsGameObject(unit)), "dead", toolkit.Describe(UnitIsDead(unit)),
		"player", toolkit.Describe(UnitIsPlayer(unit)), "attackable", toolkit.Describe(UnitCanAttack("player", unit)),
		-- Objects only: a creature's first cursor read can take 36.1 ms (Deck, 2026-12-07, a flight master),
		-- and a creature never sparkles.
		"cursor", Is(UnitIsGameObject(unit)) and Cursor(unit) or "-", "plate", toolkit.Describe(plate), "plate_icon", toolkit.Describe(icon),
		"plate_scale", toolkit.Describe(plateScale)
end

-- To compare with the skill a node's tooltip asks for, at each change too: the kit's character line is
-- written at world entry only. GetProfessions leaves an empty slot nil, which ipairs stops at.
local function Skills()
	for _, index in pairs({ GetProfessions() }) do
		local name, _, rank, maxRank, _, _, skillLine = GetProfessionInfo(index)
		toolkit:Trace(ns.module, "skill", "id", toolkit.Describe(skillLine), "name", toolkit.Describe(name), "rank", toolkit.Describe(rank), "max", (toolkit.Describe(maxRank)))
	end
end

local handlers = {}

function handlers.PLAYER_ENTERING_WORLD(isLogin, isReload)
	toolkit:Trace(ns.module, "world entered", "login", toolkit.Describe(isLogin), "reload", (toolkit.Describe(isReload)))
	-- question plate scale: does the game resize plates by distance? Blizzard's spectator mode sets min and max equal
	-- to stop it (Blizzard_Commentator.lua); the distances may not exist on this client.
	toolkit:Trace(ns.module, "plate scale", "min", toolkit.Describe(GetCVar("nameplateMinScale")),
		"max", toolkit.Describe(GetCVar("nameplateMaxScale")),
		"min_distance", toolkit.Describe(GetCVar("nameplateMinScaleDistance")),
		"max_distance", (toolkit.Describe(GetCVar("nameplateMaxScaleDistance"))))
	Skills()
end

handlers.SKILL_LINES_CHANGED = Skills

function handlers.PLAYER_SOFT_INTERACT_CHANGED()
	local started = debugprofilestop()
	toolkit:Trace(ns.module, "soft target", UnitFacts(PICK))
	toolkit:Time(ns.module, "soft target read", started)
end

-- Only an object's or the pick's plate can carry a sparkle; every other unit's was 94% of these lines
-- (3,428 of 3,655 in a 19,201-line Deck log).
local function Ours(unit)
	return Is(UnitIsGameObject(unit)) or Is(UnitIsUnit(unit, PICK))
end

-- question plate added: while a plate's own event runs, does the game already give back a plate for the pick?
function handlers.NAME_PLATE_UNIT_ADDED(unit)
	if not Ours(unit) then return end
	toolkit:Trace(ns.module, "plate added", "unit", unit, "is_soft", toolkit.Describe(UnitIsUnit(unit, PICK)),
		"pick_plate", toolkit.Describe(C_NamePlate.GetNamePlateForUnit(PICK) ~= nil), UnitFacts(unit))
end

-- The unit still reads while its plate is removed (Blizzard_NamePlates.lua, OnNamePlateRemoved).
function handlers.NAME_PLATE_UNIT_REMOVED(unit)
	if not Ours(unit) then return end
	toolkit:Trace(ns.module, "plate removed", "unit", unit)
end

-- question forbidden plate added: are object plates forbidden to addons in dungeons, raids and battlegrounds?
function handlers.FORBIDDEN_NAME_PLATE_UNIT_ADDED(unit)
	toolkit:Trace(ns.module, "forbidden plate added", "unit", unit)
end

-- question travel changed: does the game pick objects while mounted, flying or on a taxi?
local function Travel()
	toolkit:Trace(ns.module, "travel changed", "mounted", toolkit.Describe(IsMounted()), "flying", toolkit.Describe(IsFlying()),
		"taxi", (toolkit.Describe(UnitOnTaxi("player"))))
end
handlers.PLAYER_MOUNT_DISPLAY_CHANGED = Travel
handlers.UPDATE_SHAPESHIFT_FORM = Travel
-- A taxi takes control away on boarding and gives it back on landing.
handlers.PLAYER_CONTROL_LOST = Travel
handlers.PLAYER_CONTROL_GAINED = Travel

function handlers.CVAR_UPDATE(name, value)
	if type(name) ~= "string" or not watched[name:lower()] then return end
	toolkit:Trace(ns.module, "cvar changed", "name", name, "value", (toolkit.Describe(value)))
end

function handlers.PLAYER_REGEN_DISABLED()
	toolkit:Trace(ns.module, "combat started", UnitFacts(PICK))
end

function handlers.PLAYER_REGEN_ENABLED()
	toolkit:Trace(ns.module, "combat ended")
end

-- The object that would be learned: the Interact Key's target when loot opened.
function handlers.LOOT_OPENED(autoLoot, isFromItem)
	toolkit:Trace(ns.module, "loot opened", "auto", toolkit.Describe(autoLoot), "from_item", toolkit.Describe(isFromItem),
		"source", toolkit.Describe(GetLootSourceInfo(1)), UnitFacts(PICK))
end

-- question loot ready: with Auto Loot, does a chest's loot come with no LOOT_OPENED, so it is never learned?
function handlers.LOOT_READY(autoLoot)
	local kind, id = GUIDFields(UnitGUID(PICK))
	-- No cursor here: LOOT_OPENED's line reads it when it follows, so one read per loot is enough.
	toolkit:Trace(ns.module, "loot ready", "auto", toolkit.Describe(autoLoot), "source", toolkit.Describe(GetLootSourceInfo(1)),
		"guid", kind .. ":" .. id)
end

-- Nameplates are restricted, so read the plate's and the object's places off the screenshot
-- (docs/dev.md, "Positioning").
function handlers.SCREENSHOT_SUCCEEDED()
	local plate = C_NamePlate.GetNamePlateForUnit(PICK)
	local _, id = GUIDFields(UnitGUID(PICK))
	toolkit:Trace(ns.module, "screenshot", "id", toolkit.Describe(id), "plate_scale", toolkit.Describe(plate and plate:GetEffectiveScale()),
		"sparkle_scale", SparkleScale(), "zoom", toolkit.Describe(GetCameraZoom()),
		"screen", (table.concat({ GetPhysicalScreenSize() }, "x")))
end

-- The zoom has no event: log it once the camera settles after a wheel step, so screen captures match it by time.
local ZoomStep = toolkit:Coalesce(ns.module, function()
	-- question plate scale: does the pick's plate follow the camera when a wall pulls it in?
	toolkit:Trace(ns.module, "camera zoomed", "zoom", toolkit.Describe(GetCameraZoom()), "sparkle_scale", SparkleScale(),
		"plate_scale", (toolkit.Describe(select(3, Plate(PICK)))))
end, 0.5, "zoom log")

-- Core calls this once the saved data and the options are ready.
function ns.StartWorkingLog()
	toolkit:StartLog(ns.module, ns.account, handlers)
	-- A tester build keeps no zoom line, so it has no camera hooks.
	if toolkit.IsTester(ns.module) then return end
	hooksecurefunc("CameraZoomIn", ZoomStep)
	hooksecurefunc("CameraZoomOut", ZoomStep)
end
--@end-debug@
