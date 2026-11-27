-- Development captures (docs/development.md): what the client does around the Interact Key's target, in
-- the toolkit's working-build log and a capture of every object met. Stripped from releases.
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

local handlers = {}

-- Test: every untested reading that might tell a chest from a chair before it is opened (Fable's and
-- Astra's lists, 2026-11-27), one SIGNALS line per pick, compared across chests, chairs, doors and quest
-- objects. Each call is guarded: a missing or refusing function logs as an error, not a stop.
local function Try(f, ...)
	if type(f) ~= "function" then return "<none>" end
	local results = { pcall(f, ...) }
	if not results[1] then return "<error>" end
	local parts = {}
	for index = 2, math.max(#results, 2) do parts[#parts + 1] = Text(results[index]) end
	return table.concat(parts, ",")
end

local signalTexture
local function Cursors(unit)
	signalTexture = signalTexture or CreateFrame("Frame"):CreateTexture()
	local parts = {}
	for _, lowPriority in ipairs({ false, true }) do
		for _, style in ipairs({ 0, 1 }) do
			local ok, has = pcall(SetUnitCursorTexture, signalTexture, unit, style, lowPriority, false)
			local texture = ok and Is(has) and signalTexture:GetTexture() or nil
			parts[#parts + 1] = ("low%s/s%d=%s:%s"):format(lowPriority and 1 or 0, style, Text(ok and has),
				Text(texture and texture:gsub("^Cursor Crosshair_", "") or nil))
		end
	end
	return table.concat(parts, " ")
end

-- The model by another widget path than the actor's (which returned nothing).
local probeModel
local function ModelProbe(unit)
	probeModel = probeModel or CreateFrame("PlayerModel")
	probeModel:SetSize(1, 1)
	probeModel:SetAlpha(0)
	local can = Try(probeModel.CanSetUnit, probeModel, unit)
	pcall(probeModel.SetUnit, probeModel, unit)
	C_Timer.After(1, function()
		Log("MODEL", "can=" .. can, "file=" .. Try(probeModel.GetModelFileID, probeModel),
			"display=" .. Try(probeModel.GetDisplayInfo, probeModel))
	end)
end

local function Signals(unit)
	local guid = UnitGUID(unit)
	Log("SIGNALS", "cursor:", Cursors(unit),
		"canLoot=" .. Try(CanLootUnit, guid),
		"quest=" .. Try(C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest, unit),
		"inRange=" .. Try(UnitIsInInteractRange, unit), "interactable=" .. Try(UnitIsInteractable, unit),
		"dist2=" .. Try(UnitDistanceSquared, unit), "highlight=" .. Try(UnitHasMouseoverHighlight, unit),
		"widgets=" .. Try(UnitWidgetSet, unit), "selection=" .. Try(UnitSelectionType, unit),
		"class=" .. Try(UnitClassification, unit), "creature=" .. Try(UnitCreatureType, unit),
		"level=" .. Try(UnitLevel, unit), "reaction=" .. Try(UnitReaction, "player", unit),
		"modelReady=" .. Try(IsUnitModelReadyForUI, unit),
		"selectionExt=" .. Try(UnitSelectionType, unit, true),
		"linkTip=" .. Try(function()
			local data = C_TooltipInfo.GetHyperlink("unit:" .. guid)
			if not data then return nil end
			local types = {}
			for _, line in ipairs(data.lines or {}) do types[#types + 1] = tostring(line.type) end
			return tostring(data.type) .. "/" .. table.concat(types, "+")
		end),
		"worldTip=" .. Try(function()
			local data = C_TooltipInfo.GetWorldCursor()
			if not data then return nil end
			local types = {}
			for _, line in ipairs(data.lines or {}) do types[#types + 1] = tostring(line.type) end
			return tostring(data.type) .. "/" .. table.concat(types, "+")
		end))
end

function handlers.PLAYER_SOFT_INTERACT_CHANGED()
	local started = debugprofilestop()
	Log("SOFT", Describe("softinteract"))
	if Is(UnitIsGameObject("softinteract")) then
		Signals("softinteract")
		ModelProbe("softinteract")
	end
	toolkit:Time(ns.module, "soft target read", started)
end

function handlers.NAME_PLATE_UNIT_ADDED(unit)
	Log("PLATE+", unit, "isSoft=" .. Text(UnitIsUnit(unit, "softinteract")), Describe(unit))
end

function handlers.NAME_PLATE_UNIT_REMOVED(unit)
	Log("PLATE-", unit)
end

-- After Interact: loot state, errors and interaction windows, each with the pick, to tell an opening
-- (cast, lock failure) from a chair or a mailbox.
function handlers.UNIT_LOOT(guid, hasLoot)
	Log("UNIT_LOOT", Text(guid), "hasLoot=" .. Text(hasLoot), "pick=" .. Text(UnitGUID("softinteract")))
end

function handlers.UI_ERROR_MESSAGE(errorType, message)
	Log("ERROR", "type=" .. Text(errorType), Text(message), "pick=" .. Text(UnitGUID("softinteract")))
end

function handlers.PLAYER_INTERACTION_MANAGER_FRAME_SHOW(kind)
	Log("WINDOW", "type=" .. Text(kind), "pick=" .. Text(UnitGUID("softinteract")))
end

function handlers.UNIT_SPELLCAST_START(unit, _, spellID)
	if unit ~= "player" then return end
	Log("CAST_START", "spell=" .. Text(spellID), "name=" .. Text(C_Spell.GetSpellName(spellID)),
		"pick=" .. Text(UnitGUID("softinteract")))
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
end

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

-- Test: other small, colored 3D effects like the fireflies, each confirmed as a model file in the Forever
-- build (docs/development.md, "Effects").
local EFFECTS = {
	{ value = 190731, label = "Fireflies" }, -- world/critter/fireflies/fireflies01.m2
	{ value = 532916, label = "Four Winds fireflies" }, -- expansion04 valleyoffourwinds vfw_fireflys_01
	{ value = 1019313, label = "Shadowmoon fireflies" }, -- 6sm_fireflies01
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
	ns.db.devObjects, ns.db.devObjectCount = nil, nil
	toolkit:StartLog(ns.module, ns.db, handlers)
end
--@end-debug@
