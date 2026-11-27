-- Development captures (docs/development.md): what the client does around the Interact Key's target, in
-- the toolkit's working-build log and a capture of every object met. Stripped from releases.
local _, ns = ...

--@debug@
local OBJECT_LIMIT = 3000 -- objects kept in the capture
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

local function Log(...)
	local parts = {}
	for index = 1, select("#", ...) do parts[index] = Text((select(index, ...))) end
	toolkit:Log(ns.module, table.concat(parts, " "))
end

local function CVar(name)
	local ok, value = pcall(C_CVar.GetCVar, name)
	return ok and value or "<error>"
end

local function Snapshot(label)
	local parts = {}
	for _, name in ipairs(WATCHED) do parts[#parts + 1] = name .. "=" .. Text(CVar(name)) end
	Log("CVARS", label, table.concat(parts, " "))
end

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

local function Describe(unit)
	if not Is(UnitExists(unit)) and not Is(UnitIsGameObject(unit)) then return "none" end
	local kind, id = GUIDFields(UnitGUID(unit))
	local plate, icon = Plate(unit)
	return table.concat({
		"guid=" .. kind .. ":" .. Text(id), "name=" .. Text(UnitName(unit)),
		"object=" .. Text(UnitIsGameObject(unit)), "dead=" .. Text(UnitIsDead(unit)),
		"player=" .. Text(UnitIsPlayer(unit)), "attackable=" .. Text(UnitCanAttack("player", unit)),
		"cursor=" .. Cursor(unit), "plate=" .. Text(plate), "plateIcon=" .. Text(icon),
	}, " ")
end

-- Whether the tooltip marks a chest by line type, and a node's skill by its color, in any language.
local function TooltipLines(unit)
	local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
	if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return {} end
	local lines = {}
	for index, line in ipairs(data.lines) do
		local color = line.leftColor
		lines[index] = { type = line.type, text = line.leftText, color = color and color.GenerateHexColor and color:GenerateHexColor() }
	end
	return lines
end

-- One entry per object ID, so a chest seen, looted or marked by the game reads back in one place.
local function ObjectEntry(id)
	local objects = ns.db.devObjects
	local entry = objects[id]
	if not entry then
		ns.db.devObjectCount = (ns.db.devObjectCount or 0) + 1
		if ns.db.devObjectCount > OBJECT_LIMIT then return nil end
		entry = { cursors = {}, tipTypes = {}, seen = 0, looted = 0 }
		objects[id] = entry
	end
	return entry
end

-- Checks that might tell an openable object from a decorative one, all language-free (docs/design.md).
local OPENING_SPELL = 22810 -- "Opening - No Text", cast on a Food Crate as it opened
local function Openable(unit)
	local guid = UnitGUID(unit)
	local function Try(fn, ...)
		local ok, a, b = pcall(fn, ...)
		return ok and (Text(a) .. (b ~= nil and "/" .. Text(b) or "")) or "error"
	end
	local tip = "none"
	local ok, data = pcall(C_TooltipInfo.GetWorldCursor)
	if ok and type(data) == "table" and type(data.lines) == "table" then
		local parts = {}
		for index, line in ipairs(data.lines) do parts[index] = Text(line.type) .. ":" .. Text(line.leftText) end
		tip = table.concat(parts, " | ")
	end
	return table.concat({ "inRange22810=" .. Try(C_Spell.IsSpellInRange, OPENING_SPELL, unit),
		"worldLoot=" .. Try(C_WorldLootObject.IsWorldLootObject, unit), "canLoot=" .. Try(CanLootUnit, guid),
		"cursorTip=" .. tip }, " ")
end

local function NoteObject(unit)
	local kind, id = GUIDFields(UnitGUID(unit))
	if kind ~= "GameObject" then return end
	local entry = ObjectEntry(id)
	if not entry then return end
	entry.name = Text(UnitName(unit))
	entry.seen = entry.seen + 1
	local cursor = Cursor(unit)
	entry.cursors[cursor] = (entry.cursors[cursor] or 0) + 1
	entry.plate = entry.plate or (Plate(unit))
	entry.map = C_Map.GetBestMapForUnit("player")
	local lines = TooltipLines(unit)
	for _, line in ipairs(lines) do entry.tipTypes[Text(line.type)] = true end
	if entry.seen == 1 then
		Log("OPENABLE", "id=" .. id, Openable(unit))
		local parts = {}
		for index, line in ipairs(lines) do parts[index] = Text(line.type) .. ":" .. Text(line.color) .. ":" .. Text(line.text) end
		Log("TIP", "id=" .. id, table.concat(parts, " | "))
	end
end

local handlers = {}

-- What could size a sparkle reaching from the plate down to the object: distance, zoom, plate scale.
local function Reach(unit)
	local function Try(fn, ...)
		local ok, a, b, c = pcall(fn, ...)
		if not ok then return "error" end
		return table.concat({ Text(a), Text(b), Text(c) }, "/")
	end
	local plate = C_NamePlate.GetNamePlateForUnit(unit)
	return table.concat({ "position=" .. Try(UnitPosition, unit), "distanceSq=" .. Try(UnitDistanceSquared, unit),
		"zoom=" .. Try(GetCameraZoom), "plateScale=" .. (plate and Try(plate.GetEffectiveScale, plate) or "-"),
		"plateAlpha=" .. (plate and Try(plate.GetAlpha, plate) or "-"), "atBase=" .. Text(CVar("nameplateOtherAtBase")) }, " ")
end

function handlers.PLAYER_SOFT_INTERACT_CHANGED()
	local started = debugprofilestop()
	Log("SOFT", Describe("softinteract"))
	if Is(UnitIsGameObject("softinteract")) then Log("REACH", Reach("softinteract")) end
	NoteObject("softinteract")
	toolkit:Time(ns.module, "soft target read", started)
end

-- The game's own treasure markers, if Forever has any.
local function Vignettes()
	local ok, guids = pcall(C_VignetteInfo.GetVignettes)
	if not ok or type(guids) ~= "table" then return end
	for _, guid in ipairs(guids) do
		local info = C_VignetteInfo.GetVignetteInfo(guid)
		if info then
			local kind, id = GUIDFields(info.objectGUID)
			Log("VIGNETTE", "name=" .. Text(info.name), "atlas=" .. Text(info.atlasName), "object=" .. kind .. ":" .. id,
				"type=" .. Text(info.type), "id=" .. Text(info.vignetteID))
			if kind == "GameObject" then
				local entry = ObjectEntry(id)
				if entry then entry.vignette = Text(info.atlasName) end
			end
		end
	end
end
-- Whether objects announce themselves as they come into range, and with what.
function handlers.OBJECT_ENTERED_AOI(guid)
	local kind, id = GUIDFields(guid)
	if kind == "GameObject" then Log("AOI+", "id=" .. id) end
end

handlers.VIGNETTES_UPDATED = Vignettes
handlers.VIGNETTE_MINIMAP_UPDATED = Vignettes

function handlers.NAME_PLATE_UNIT_ADDED(unit)
	Log("PLATE+", unit, "isSoft=" .. Text(UnitIsUnit(unit, "softinteract")), Describe(unit))
end

function handlers.NAME_PLATE_UNIT_REMOVED(unit)
	Log("PLATE-", unit)
end

-- Forever names carry a surname that the spell target includes, so the target is matched on its first word.
function handlers.UNIT_SPELLCAST_SENT(unit, target, _, spellID)
	if unit ~= "player" then return end
	local toSelf = "?"
	if toolkit.Readable(target) and type(target) == "string" then
		local me = UnitName("player")
		toSelf = tostring(target == me or target:sub(1, #me + 1) == me .. " ")
	end
	Log("CAST", "spell=" .. Text(spellID), "name=" .. Text(C_Spell.GetSpellName(spellID)), "target=" .. Text(target),
		"toSelf=" .. toSelf, "hardTarget=" .. Text(UnitExists("target")),
		"soft:", Describe("softinteract"))
end

function handlers.CVAR_UPDATE(name, value)
	if type(name) == "string" and watched[name:lower()] then Log("CVAR_UPDATE", name, value) end
end

function handlers.PLAYER_REGEN_DISABLED()
	Log("COMBAT+", "soft:", Describe("softinteract"))
end

function handlers.PLAYER_REGEN_ENABLED()
	Log("COMBAT-")
end

function handlers.PLAYER_UPDATE_RESTING()
	Log("RESTING", IsResting())
end

-- What Self Found would learn: the object that was the Interact Key's target when loot opened.
function handlers.LOOT_OPENED(autoLoot, isFromItem)
	Log("LOOT", "fromItem=" .. Text(isFromItem), "source=" .. Text(GetLootSourceInfo(1)), "soft:", Describe("softinteract"))
	local kind, id = GUIDFields(UnitGUID("softinteract"))
	if kind == "GameObject" then
		local entry = ObjectEntry(id)
		if entry then entry.looted = entry.looted + 1 end
	end
end

-- Which tracking is on, by spell ID, for sparkles that follow the minimap's tracking.
local function Tracking()
	local active = {}
	for index = 1, C_Minimap.GetNumTrackingTypes() do
		local info = C_Minimap.GetTrackingInfo(index)
		if info and info.active then active[#active + 1] = Text(info.spellID) .. " " .. Text(info.name) end
	end
	Log("TRACKING", table.concat(active, ", "))
end
handlers.MINIMAP_UPDATE_TRACKING = Tracking

-- Gathering skill, to compare with what a node's tooltip asks for.
local function Skills()
	local parts = {}
	for _, index in ipairs({ GetProfessions() }) do
		local name, _, rank, maxRank, _, _, skillLine = GetProfessionInfo(index)
		parts[#parts + 1] = ("%s %s %s/%s"):format(Text(skillLine), Text(name), Text(rank), Text(maxRank))
	end
	Log("SKILLS", table.concat(parts, ", "))
end
handlers.SKILL_LINES_CHANGED = Skills

function handlers.PLAYER_ENTERING_WORLD(isLogin, isReload)
	Log("WORLD", "login=" .. Text(isLogin), "reload=" .. Text(isReload))
	Snapshot("world")
	Tracking()
	Skills()
end

-- Timing for the module's per-event work; nil in a release.
function ns.Perf(name, started)
	toolkit:Time(ns.module, name, started)
end

-- Test: which Outline value, if any, outlines the Interact Key's pick in the world. It is held only while
-- a kind of ours is picked, as a temporary value, so Off (or a restart) brings back the player's own.
local OUTLINE, ENGINE = "Outline", "OutlineEngineMode"
-- Outline 3 is "Quest Objectives, Mouseover, and Target" (InterfaceOverrides.lua); the engine's outline
-- buffer is a separate value, off (0) on the Deck, and may be what draws the Interact Key's pick at all.
local OUTLINE_VALUES = { { value = 0, label = "Off" }, { value = 1, label = "1" }, { value = 2, label = "2" },
	{ value = 3, label = "3" }, { value = 4, label = "3 + Engine 1" }, { value = 5, label = "3 + Engine 2" } }
-- Starts at none held, so the first update does not remove a value another addon holds.
local outlined = 0
function ns.OutlineTest(picked)
	local value = picked and (ns.db.devOutlineMode or 0) or 0
	if value == outlined then return end
	outlined = value
	if value > 0 then C_CVar.SetTempCVar(OUTLINE, tostring(math.min(value, 3))) else C_CVar.RemoveTempCVar(OUTLINE) end
	if value > 3 then C_CVar.SetTempCVar(ENGINE, tostring(value - 3)) else C_CVar.RemoveTempCVar(ENGINE) end
	Log("OUTLINETEST", "want=" .. value, "Outline=" .. Text(CVar(OUTLINE)), "graphics=" .. Text(CVar("graphicsOutlineMode")),
		"engine=" .. Text(CVar("OutlineEngineMode")))
end

-- Test: other small, colored 3D effects like the fireflies, from Blizzard's file list (community listfile);
-- one the Forever client lacks draws nothing.
local EFFECTS = {
	{ value = 190731, label = "Fireflies" }, -- world/critter/fireflies/fireflies01.m2
	{ value = 532916, label = "Four Winds fireflies" }, -- expansion04 valleyoffourwinds vfw_fireflys_01
	{ value = 896669, label = "Shadowmoon fireflies" }, -- expansion05 shadowmoon 6sm_fireflys_01
	{ value = 1019313, label = "Shadowmoon fireflies 2" }, -- 6sm_fireflies01
	{ value = 1019314, label = "Shadowmoon fireflies 3" }, -- 6sm_fireflies02
	{ value = 190963, label = "Hive fireflies" }, -- anquiraj hive_fireflies_01
	{ value = 190964, label = "Hive fireflies large" }, -- anquiraj hive_fireflies_large
	{ value = 123939, label = "Green firefly" }, -- creature/firefly/fireflygreen
	{ value = 194001, label = "Blue pollen" }, -- zangar zm_bluepollen
	{ value = 194002, label = "Orange pollen" }, -- zangar zm_orangepollen
	{ value = 192746, label = "Ghostlands pollen" }, -- ghostlands gl_bluepollen
	{ value = 202225, label = "Spore lights" }, -- maraudon sporelight01
	{ value = 202229, label = "Yellow spore lights" }, -- maraudon sporelightyellow01
	{ value = 195951, label = "Ember fireflies" }, -- howlingfjord burntstonetreefireflies_vfx
}
function ns.EffectTest()
	return ns.db.devEffect
end

function ns.DebugSection()
	return { heading = "Test Settings", place = "features", rows = {
		{ kind = "choice", key = "devEffect", label = "Effect Test", default = 190731, values = EFFECTS,
			onChange = function() ns.Refresh() end,
			tooltip = "Swaps the sparkle for another small effect from the game's files." },
		{ kind = "choice", key = "devOutlineMode", label = "Outline Mode Test", default = 0, values = OUTLINE_VALUES,
			onChange = function() outlined = nil; ns.Refresh() end,
			tooltip = "Sets the game's Outline Mode only while a herb, ore vein or chest is picked." },
	} }
end

-- At each screenshot, what sizes the sparkle: the plate's scale (the game shrinks plates with distance)
-- and the camera zoom. Nameplates are restricted, so their screen position cannot be read; the plate's
-- and the object's places are read off the screenshot (docs/development.md, "Positioning").
function handlers.SCREENSHOT_SUCCEEDED()
	local plate = C_NamePlate.GetNamePlateForUnit("softinteract")
	local _, id = GUIDFields(UnitGUID("softinteract"))
	local sparkleFrame = ns.SparkleFrame()
	Log("SHOT", "id=" .. Text(id), "plateScale=" .. Text(plate and plate:GetEffectiveScale()),
		"sparkleScale=" .. Text(sparkleFrame and sparkleFrame:GetScale()), "zoom=" .. Text(GetCameraZoom()),
		"screen=" .. table.concat({ GetPhysicalScreenSize() }, "x"))
end

-- Started by Core once the saved data and the options are ready.
function ns.StartWorkingLog()
	ns.db.devObjects = ns.db.devObjects or {}
	toolkit:StartLog(ns.module, ns.db, handlers)
end
--@end-debug@
