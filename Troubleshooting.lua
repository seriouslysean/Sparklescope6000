-- The log (docs/dev.md). A tester build, which every beta and release is, keeps only the toolkit's lines
-- and what testerKeep lists.
local _, ns = ...

--@debug@
local toolkit = ns.toolkit

local PICK = ns.PICK
local WATCHED = {
	"SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetInteractArc", "SoftTargetInteractOnlyInRange",
	"SoftTargetInteractRangeIsHard",
	"SoftTargetIconGameObject", "SoftTargetIconInteract", "SoftTargetLowPriorityIcons",
	"SoftTargetNameplateInteract", "SoftTargetNameplateSize", "SoftTargetWorldtextSize",
	"SoftTargetFriend", "SoftTargetEnemy", "SoftTargetForce", "autoSelfCast", "autoInteract",
	"nameplateGameObjectMaxDistance",
}
local watched = {}
for _, name in ipairs(WATCHED) do watched[name:lower()] = true end

-- What a report of a missing or wrong sparkle needs (toolkit docs/rules.md, "Tester build").
ns.module.stateCVars = { "SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetInteractArc",
	"SoftTargetIconGameObject", "SoftTargetIconInteract", "synchronizeConfig" }
function ns.module.state()
	local db = ns.db
	return "gamepad_ui", toolkit.IsGamepadUI(), "nodes", db.nodes ~= false, "chests", db.chests ~= false,
		"bobber", db.bobber ~= false, "hold_interact", db.holdInteract == true,
		"announce", db.announceChests ~= false
end
-- The chest list needs each looted object's spot. No watch handler runs: shipped code traces what is kept.
ns.module.testerFacts = { place = true, position = true }
-- A setting changed answers "why did sparkles stop?" between two state lines, and a sparkle withheld answers
-- "why does this object not sparkle?".
ns.module.testerKeep = { ["object looted"] = true, ["setting changed"] = true, ["sparkle withheld"] = true }

-- Once a session for each object and reason: the same mailbox or chair is picked again and again.
local withheld = {}
function ns.Withheld(id, why)
	-- No pick, or a creature, never sparkles.
	if why == "not_object" then return end
	local key = (id or "hidden") .. why
	if withheld[key] then return end
	withheld[key] = true
	toolkit:Trace(ns.module, "sparkle withheld", "id", id or "hidden", "reason", why)
end

-- Timing for the module's per-event work, in a working build and a beta.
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
local function Cursor(unit)
	local started = debugprofilestop()
	local cursor = ns.Cursor(unit)
	toolkit:Trace(ns.module, "cursor timed", "unit", unit, "ms", debugprofilestop() - started)
	return cursor or "-"
end

local function Plate(unit)
	local plate = C_NamePlate.GetNamePlateForUnit(unit)
	local icon = plate and plate.UnitFrame and plate.UnitFrame.SoftTargetFrame and plate.UnitFrame.SoftTargetFrame.Icon
	return plate ~= nil, icon and icon:IsShown(), plate and plate:GetEffectiveScale()
end

-- question soft target: does any of these tell a chest from a chair or a door? In a dungeon the ID and name are hidden,
-- and these are not. Objects only.
local function ObjectFacts(unit)
	if not Is(UnitIsGameObject(unit)) then return "-", "-", "-", "-" end
	local widgetSet = UnitWidgetSet(unit)
	return toolkit.Describe(UnitIsInteractable(unit)), toolkit.Describe(UnitHasMouseoverHighlight(unit)),
		toolkit.Describe(UnitNameplateShowsWidgetsOnly(unit)), (toolkit.Describe(widgetSet))
end

-- The unit's facts as key, value pairs, last in a Trace call.
local function UnitFacts(unit)
	if not Is(UnitExists(unit)) and not Is(UnitIsGameObject(unit)) then return "unit", "none" end
	local kind, id = GUIDFields(UnitGUID(unit))
	local plate, icon, plateScale = Plate(unit)
	local interactable, highlight, widgetsOnly, widgetSet = ObjectFacts(unit)
	return "guid", kind .. ":" .. toolkit.Describe(id), "name", toolkit.Describe(UnitName(unit)),
		"object", toolkit.Describe(UnitIsGameObject(unit)), "dead", toolkit.Describe(UnitIsDead(unit)),
		"player", toolkit.Describe(UnitIsPlayer(unit)), "attackable", toolkit.Describe(UnitCanAttack("player", unit)),
		-- Objects only: a creature's first cursor read can take 36.1 ms (Deck, 2026-12-07, a flight master),
		-- and a creature never sparkles.
		"cursor", Is(UnitIsGameObject(unit)) and Cursor(unit) or "-", "plate", toolkit.Describe(plate), "plate_icon", toolkit.Describe(icon),
		"interactable", interactable, "highlight", highlight, "widgets_only", widgetsOnly, "widget_set", widgetSet,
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

-- question interact settings: when in a login does a saved 1 arrive and turn Enable Interact Key off? With the gamepad
-- interface on, or a value held, this is the temporary value.
local SETTLED_SECONDS = 10
local function InteractSettings(stage)
	toolkit:Trace(ns.module, "interact settings", "stage", stage, "key", toolkit.Describe(GetCVar("SoftTargetInteract")),
		"only_in_range", toolkit.Describe(GetCVar("SoftTargetInteractOnlyInRange")),
		"range_is_hard", (toolkit.Describe(GetCVar("SoftTargetInteractRangeIsHard"))))
end

local handlers = {}

function handlers.VARIABLES_LOADED()
	InteractSettings("variables_loaded")
end

function handlers.PLAYER_ENTERING_WORLD(isLogin, isReload)
	toolkit:Trace(ns.module, "world entered", "login", toolkit.Describe(isLogin), "reload", (toolkit.Describe(isReload)))
	InteractSettings("world_entered")
	C_Timer.After(SETTLED_SECONDS, function() InteractSettings("settled") end)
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

-- Nameplates are restricted, so read the plate's and the object's places off the screenshot
-- (docs/dev.md, "Positioning").
-- Settings that might follow the camera's angle. None is known to; each screenshot shows whether one moves.
local CAMERA_CVARS = { "cameraSavedPitch", "cameraSavedDistance", "cameraSavedVehicleDistance", "cameraView",
	"cameraPitchMoveSpeed", "cameraYawMoveSpeed", "cameraSmoothStyle", "cameraTerrainTilt", "cameraWaterCollision",
	"cameraDistanceMaxZoomFactor", "cameraFov", "test_cameraDynamicPitch", "CameraKeepCharacterCentered",
	"CameraFollowPitchStrength", "nameplateOtherAtBase", "nameplateMaxScale", "nameplateMinScale",
	"nameplateLargerScale", "nameplateGlobalScale" }

local function CameraFacts()
	local facts = {}
	for _, name in ipairs(CAMERA_CVARS) do
		local ok, value = pcall(GetCVar, name)
		table.insert(facts, name:lower())
		table.insert(facts, ok and toolkit.Describe(value or "unset") or "error")
	end
	return unpack(facts)
end

-- Whether a frame anchored to the plate can be measured, where the plate itself cannot.
local function SparkleCenter()
	local sparkle = ns.SparkleFrame()
	if not (sparkle and sparkle:IsShown()) then return "none" end
	local ok, x, y = pcall(sparkle.GetCenter, sparkle)
	if not ok then return "restricted" end
	return x and ("%.1f,%.1f"):format(x, y) or "unset"
end

function handlers.SCREENSHOT_SUCCEEDED()
	local plate = C_NamePlate.GetNamePlateForUnit(PICK)
	local _, id = GUIDFields(UnitGUID(PICK))
	toolkit:Trace(ns.module, "screenshot", "id", toolkit.Describe(id), "plate_scale", toolkit.Describe(plate and plate:GetEffectiveScale()),
		"sparkle_scale", SparkleScale(), "zoom", toolkit.Describe(GetCameraZoom()),
		"screen", (table.concat({ GetPhysicalScreenSize() }, "x")))
	toolkit:Trace(ns.module, "camera facts", "drop", toolkit.Describe(ns.ShownDrop()), "sparkle_center", SparkleCenter(),
		"ui_scale", toolkit.Describe(UIParent:GetEffectiveScale()), "facing", toolkit.Describe(GetPlayerFacing()),
		CameraFacts())
end

-- Set the drop by eye at each camera angle, then take a screenshot (docs/dev.md, "Positioning").
ns.commands = ns.commands or {}
table.insert(ns.commands, { action = "drop", usage = "<number>", troubleshooting = true,
	description = "Move the shown sparkle to this drop below its plate",
	run = function(arguments)
		local drop = tonumber(arguments)
		if not drop then return toolkit:Trace(ns.module, "drop rejected", "given", arguments) end
		ns.SetDrop(drop)
		toolkit:Trace(ns.module, "drop set", "drop", drop)
	end })

-- The zoom has no event: log it once the camera settles after a wheel step, so screen captures match it by time.
local ZoomStep = toolkit:Coalesce(ns.module, function()
	toolkit:Trace(ns.module, "camera zoomed", "zoom", toolkit.Describe(GetCameraZoom()), "sparkle_scale", (SparkleScale()))
end, 0.5, "zoom log")

-- question sparkle frames: does drawing the sparkle make the game's frames longer? The frames just after it hides
-- show the same scene without it.
local AFTER_SECONDS = 2
local shown, after = { count = 0, seconds = 0 }, { count = 0, seconds = 0 }
local function CountFrame(_, elapsed)
	local sparkle = ns.SparkleFrame()
	local visible = sparkle and sparkle:IsVisible()
	if not visible and shown.count == 0 then return end
	if (visible and after.count > 0) or after.seconds >= AFTER_SECONDS then
		if after.count > 0 then
			toolkit:Trace(ns.module, "sparkle frames", "shown", shown.count, "shown_ms", shown.seconds / shown.count * 1000,
				"after", after.count, "after_ms", after.seconds / after.count * 1000)
		end
		shown.count, shown.seconds, after.count, after.seconds = 0, 0, 0, 0
		if not visible then return end
	end
	local frames = visible and shown or after
	frames.count, frames.seconds = frames.count + 1, frames.seconds + elapsed
end

-- Core calls this once the saved data and the options are ready.
function ns.StartWorkingLog()
	toolkit:StartLog(ns.module, ns.account, handlers)
	-- The kit keeps no timings in a release (Work.lua, TimeMs), so take none.
	if ns.module.release then ns.Perf = nil end
	if not toolkit:Keeps(ns.module, "sparkle withheld") then ns.Withheld = nil end
	-- A tester build keeps no zoom line, so it has no camera hooks.
	if toolkit.IsTester(ns.module) then return end
	CreateFrame("Frame"):SetScript("OnUpdate", CountFrame)
	hooksecurefunc("CameraZoomIn", ZoomStep)
	hooksecurefunc("CameraZoomOut", ZoomStep)
end
--@end-debug@
