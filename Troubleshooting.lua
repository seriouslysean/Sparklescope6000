-- GPL-3.0 with additional terms under section 7: README.md, "License".

-- The log (docs/dev.md): what the client does around the Interact Key's target, in a working build. A
-- tester build, which every beta and release is, keeps only the toolkit's lines and what testerKeep lists.
local _, ns = ...

--@debug@
local WATCHED = {
	"SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetInteractArc", "SoftTargetInteractOnlyInRange",
	"SoftTargetIconGameObject", "SoftTargetIconInteract", "SoftTargetLowPriorityIcons",
	"SoftTargetNameplateInteract", "SoftTargetNameplateSize", "SoftTargetWorldtextSize",
	"SoftTargetFriend", "SoftTargetEnemy", "SoftTargetForce", "autoSelfCast", "autoInteract",
	"Outline", "outlineModeShowLootEffectWhenDisabled", "graphicsOutlineMode", "OutlineEngineMode", "nameplateGameObjectMaxDistance",
}
local watched = {}
for _, name in ipairs(WATCHED) do watched[name:lower()] = true end

local toolkit = ns.toolkit
local Text = toolkit.Describe

-- A value the client hides cannot be tested, so it counts as false.
local function Is(value)
	return toolkit.Readable(value) and value and true or false
end

-- What a report of a missing or wrong sparkle needs, in the kit's one state line; toolkit docs/rules.md, "Tester build".
ns.module.stateCVars = { "SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetInteractArc",
	"SoftTargetIconGameObject", "SoftTargetIconInteract" }
function ns.module.state()
	local db = ns.db
	return "gamepad_ui", toolkit.IsGamepadUI(), "nodes", db.nodes ~= false, "chests", db.chests ~= false,
		"bobber", db.bobber ~= false, "share", toolkit:SharesFinds(ns.module)
end
-- Each object looted says where it was, to the spot, for the chest list; no watch handler runs, since what is
-- kept is traced by shipped code.
ns.module.testerFacts = { place = true, position = true }
-- A setting changed answers "why did sparkles stop?" between two state lines.
ns.module.testerKeep = { ["object looted"] = true, ["setting changed"] = true }

local function GUIDFields(guid)
	local kind, id = toolkit.GUID(guid)
	return kind or "?", id and tostring(id) or "?"
end

local cursorTexture
local function Cursor(unit)
	cursorTexture = cursorTexture or CreateFrame("Frame"):CreateTexture()
	-- The type cursor, not the gamepad button the game would show in its place (preferGamepadIcon).
	local ok, hasCursor = pcall(SetUnitCursorTexture, cursorTexture, unit, nil, true, false)
	return ok and Is(hasCursor) and Text(cursorTexture:GetTexture()) or "-"
end

local function Plate(unit)
	local plate = C_NamePlate.GetNamePlateForUnit(unit)
	local icon = plate and plate.UnitFrame and plate.UnitFrame.SoftTargetFrame and plate.UnitFrame.SoftTargetFrame.Icon
	return plate ~= nil, icon and icon:IsShown()
end

-- The unit's facts as key, value pairs, last in a Trace call.
local function Describe(unit)
	if not Is(UnitExists(unit)) and not Is(UnitIsGameObject(unit)) then return "unit", "none" end
	local kind, id = GUIDFields(UnitGUID(unit))
	local plate, icon = Plate(unit)
	return "guid", kind .. ":" .. Text(id), "name", Text(UnitName(unit)),
		"object", Text(UnitIsGameObject(unit)), "dead", Text(UnitIsDead(unit)),
		"player", Text(UnitIsPlayer(unit)), "attackable", Text(UnitCanAttack("player", unit)),
		-- An object's only: a creature's cursor is not what sparkles, and its first read can take 37 ms
		-- (Deck, 2026-12-07: a flight master's, 36.1 ms), a spike the release build never pays.
		"cursor", Is(UnitIsGameObject(unit)) and Cursor(unit) or "-", "plate", Text(plate), "plate_icon", Text(icon)
end

local handlers = {}

function handlers.PLAYER_SOFT_INTERACT_CHANGED()
	local started = debugprofilestop()
	toolkit:Trace(ns.module, "soft target", Describe("softinteract"))
	toolkit:Time(ns.module, "soft target read", started)
end

function handlers.NAME_PLATE_UNIT_ADDED(unit)
	toolkit:Trace(ns.module, "plate added", "unit", unit, "is_soft", Text(UnitIsUnit(unit, "softinteract")), Describe(unit))
end

function handlers.NAME_PLATE_UNIT_REMOVED(unit)
	toolkit:Trace(ns.module, "plate removed", "unit", unit)
end

-- Forever names carry a surname that the spell target includes, so the target is matched on its first word.
function handlers.UNIT_SPELLCAST_SENT(unit, target, _, spellID)
	if unit ~= "player" then return end
	local toSelf = "?"
	if toolkit.Readable(target) and type(target) == "string" then
		local me = UnitName("player")
		toSelf = tostring(target == me or target:sub(1, #me + 1) == me .. " ")
	end
	toolkit:Trace(ns.module, "cast sent", "spell", Text(spellID), "name", Text(C_Spell.GetSpellName(spellID)),
		"target", Text(target), "to_self", toSelf, "hard_target", Text(UnitExists("target")), Describe("softinteract"))
end

function handlers.CVAR_UPDATE(name, value)
	if type(name) == "string" and watched[name:lower()] then toolkit:Trace(ns.module, "cvar changed", "name", name, "value", (Text(value))) end
end

function handlers.PLAYER_REGEN_DISABLED()
	toolkit:Trace(ns.module, "combat started", Describe("softinteract"))
end

function handlers.PLAYER_REGEN_ENABLED()
	toolkit:Trace(ns.module, "combat ended")
end

function handlers.PLAYER_UPDATE_RESTING()
	toolkit:Trace(ns.module, "resting", "now", (IsResting()))
end

-- What would be learned: the object that was the Interact Key's target when loot opened.
function handlers.LOOT_OPENED(autoLoot, isFromItem)
	toolkit:Trace(ns.module, "loot opened", "from_item", Text(isFromItem), "source", Text(GetLootSourceInfo(1)), Describe("softinteract"))
end

-- Gathering skill, to compare with what a node's tooltip asks for.
local function Skills()
	for _, index in ipairs({ GetProfessions() }) do
		local name, _, rank, maxRank, _, _, skillLine = GetProfessionInfo(index)
		toolkit:Trace(ns.module, "skill", "id", Text(skillLine), "name", Text(name), "rank", Text(rank), "max", (Text(maxRank)))
	end
end
handlers.SKILL_LINES_CHANGED = Skills

function handlers.PLAYER_ENTERING_WORLD(isLogin, isReload)
	toolkit:Trace(ns.module, "world entered", "login", Text(isLogin), "reload", (Text(isReload)))
	Skills()
end

-- Timing for the module's per-event work, in working and tester builds.
function ns.Perf(name, started)
	toolkit:Time(ns.module, name, started)
end

-- At each screenshot, what sizes the sparkle: the plate's scale (the game shrinks plates with distance)
-- and the camera zoom. Nameplates are restricted, so their screen position cannot be read; the plate's
-- and the object's places are read off the screenshot (docs/dev.md, "Positioning").
function handlers.SCREENSHOT_SUCCEEDED()
	local plate = C_NamePlate.GetNamePlateForUnit("softinteract")
	local _, id = GUIDFields(UnitGUID("softinteract"))
	local sparkleFrame = ns.SparkleFrame()
	toolkit:Trace(ns.module, "screenshot", "id", Text(id), "plate_scale", Text(plate and plate:GetEffectiveScale()),
		"sparkle_scale", Text(sparkleFrame and sparkleFrame:GetScale()), "zoom", Text(GetCameraZoom()),
		"screen", (table.concat({ GetPhysicalScreenSize() }, "x")))
end

-- The zoom after each mouse-wheel step, once the camera settles, so screen captures can be matched to it by
-- their time: the zoom has no event, and the wheel calls these globals.
local zoomPending
local function LogZoom()
	zoomPending = nil
	toolkit:Trace(ns.module, "camera zoomed", "zoom", Text(GetCameraZoom()), "sparkle_scale",
		(Text(ns.SparkleFrame() and ns.SparkleFrame():GetScale())))
end
local function ZoomStep()
	if zoomPending then return end
	zoomPending = true
	C_Timer.After(0.5, LogZoom)
end

-- Started by Core once the saved data and the options are ready.
function ns.StartWorkingLog()
	ns.account.devObjects, ns.account.devObjectCount = nil, nil
	toolkit:StartLog(ns.module, ns.account, handlers)
	-- A tester build keeps no zoom line, so it has no camera hooks.
	if toolkit.IsTester(ns.module) then return end
	hooksecurefunc("CameraZoomIn", ZoomStep)
	hooksecurefunc("CameraZoomOut", ZoomStep)
end
--@end-debug@
