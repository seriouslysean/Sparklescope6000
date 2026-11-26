-- Development captures for the design (docs/development.md): what the client does around the Interact
-- Key's target, in the toolkit's working-build log and a capture of every object met. Stripped from releases.
local addonName, ns = ...

--@debug@
local HELD = { -- the temporary values the module would hold all session
	SoftTargetIconGameObject = "1",
	SoftTargetInteractArc = "2",
}
local INTERACT = "SoftTargetInteract"
local KBM = 2 -- Enum.SoftTargetEnableFlags.Kbm
local GUID_KIND, GUID_ID = 1, 6 -- fields of a unit GUID
local OBJECT_LIMIT = 3000 -- objects kept in the capture
local WATCHED = {
	"SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetInteractArc", "SoftTargetInteractOnlyInRange",
	"SoftTargetIconGameObject", "SoftTargetIconInteract", "SoftTargetLowPriorityIcons",
	"SoftTargetNameplateInteract", "SoftTargetNameplateSize", "SoftTargetWorldtextSize",
	"SoftTargetFriend", "SoftTargetEnemy", "SoftTargetForce", "autoSelfCast", "autoInteract",
	"Outline", "outlineModeShowLootEffectWhenDisabled", "nameplateGameObjectMaxDistance",
}
local watched = {}
for _, name in ipairs(WATCHED) do watched[name:lower()] = true end

local toolkit = ns.toolkit
local device
local cvarEvents = 0

-- A value the client hides cannot be tested, so it counts as false.
local function Is(value)
	return not issecretvalue(value) and value and true or false
end

local function Text(value)
	if issecretvalue(value) then return "<secret>" end
	return tostring(value)
end

local function Log(...)
	local parts = {}
	for index = 1, select("#", ...) do parts[index] = Text((select(index, ...))) end
	toolkit:Log(device, table.concat(parts, " "))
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

-- nil removes the temporary value, so the player's own setting shows again.
local function Temp(name, value)
	local before, events = CVar(name), cvarEvents
	local ok, problem
	if value == nil then
		ok, problem = pcall(C_CVar.RemoveTempCVar, name)
	else
		ok, problem = pcall(C_CVar.SetTempCVar, name, value)
	end
	Log("TEMP", name, "want=" .. Text(value), "before=" .. Text(before), "after=" .. Text(CVar(name)),
		"ok=" .. Text(ok), "problem=" .. Text(problem), "cvarEvents=" .. (cvarEvents - events),
		"combat=" .. Text(InCombatLockdown()), "resting=" .. Text(IsResting()))
end

-- The keyboard part of the Interact Key is off in a fight and in towns, where a friendly spell with no
-- target could land on the picked NPC; the gamepad part stays, since a controller talks to NPCs with it.
local interactOff, own, held
local function UpdateInteract(inCombat)
	local off = inCombat or IsResting()
	if off == interactOff then return end
	interactOff = off
	ns.db.interactOff = off
	Temp(INTERACT, off and tostring(bit.band(own, bit.bnot(KBM))) or nil)
end

local function Release()
	if not held then return end
	for name in pairs(HELD) do Temp(name, nil) end
	Temp(INTERACT, nil)
	held, interactOff, own = false, nil, nil
end

-- With the gamepad interface on, the game holds these same temporaries itself (Blizzard_Gamepad_Core.lua,
-- SetupCVarsForInputMode; TargetLogic.lua, UpdateSoftTargetInteract), and a temporary has one slot, so
-- nothing is held then; leaving gamepad mode removes them all, so they are set again.
local function Apply()
	if InputUtil.IsGamepadUIEnabled() then
		held, interactOff, own = false, nil, nil
		Log("GAMEPAD", "nothing held")
		return
	end
	if ns.db.enabled == false then return Release() end
	if not held then
		held = true
		own = tonumber(CVar(INTERACT)) or 0
		for name, value in pairs(HELD) do Temp(name, value) end
	end
	interactOff = nil
	UpdateInteract(InCombatLockdown())
end

local function GUIDFields(guid)
	if issecretvalue(guid) then return "<secret>", "?" end
	if type(guid) ~= "string" then return "?", "?" end
	local fields = { strsplit("-", guid) }
	return fields[GUID_KIND], fields[GUID_ID] or "?"
end

local cursorTexture
local function Cursor(unit)
	cursorTexture = cursorTexture or CreateFrame("Frame"):CreateTexture()
	local ok, hasCursor = pcall(SetUnitCursorTexture, cursorTexture, unit, nil, true, true)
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

-- Whether the tooltip marks a chest by line type, in any language.
local function TooltipLines(unit)
	local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
	if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return {} end
	local lines = {}
	for index, line in ipairs(data.lines) do lines[index] = { type = line.type, text = line.leftText } end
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
		local parts = {}
		for index, line in ipairs(lines) do parts[index] = Text(line.type) .. ":" .. Text(line.text) end
		Log("TIP", "id=" .. id, table.concat(parts, " | "))
	end
end

local handlers = {}

function handlers.PLAYER_SOFT_INTERACT_CHANGED()
	local started = debugprofilestop()
	Log("SOFT", Describe("softinteract"))
	NoteObject("softinteract")
	toolkit:Time(device, "soft target read", started)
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
	if not issecretvalue(target) and type(target) == "string" then
		local me = UnitName("player")
		toSelf = tostring(target == me or target:sub(1, #me + 1) == me .. " ")
	end
	Log("CAST", "spell=" .. Text(spellID), "name=" .. Text(C_Spell.GetSpellName(spellID)), "target=" .. Text(target),
		"toSelf=" .. toSelf, "hardTarget=" .. Text(UnitExists("target")), "interactOff=" .. Text(interactOff),
		"soft:", Describe("softinteract"))
end

function handlers.CVAR_UPDATE(name, value)
	cvarEvents = cvarEvents + 1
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
function handlers.LOOT_OPENED()
	Log("LOOT", "soft:", Describe("softinteract"))
	local kind, id = GUIDFields(UnitGUID("softinteract"))
	if kind == "GameObject" then
		local entry = ObjectEntry(id)
		if entry then entry.looted = entry.looted + 1 end
	end
end

function handlers.PLAYER_ENTERING_WORLD(isLogin, isReload)
	Log("WORLD", "login=" .. Text(isLogin), "reload=" .. Text(isReload), "interactOffBefore=" .. Text(ns.db.interactOff))
	Snapshot("world")
end

-- The capture, one line per object, in the log window.
local function Objects()
	local ids = {}
	for id in pairs(ns.db.devObjects) do ids[#ids + 1] = id end
	table.sort(ids, function(a, b) return (tonumber(a) or 0) < (tonumber(b) or 0) end)
	for _, id in ipairs(ids) do
		local entry = ns.db.devObjects[id]
		local cursors, types = {}, {}
		for cursor, count in pairs(entry.cursors) do cursors[#cursors + 1] = cursor .. "x" .. count end
		for lineType in pairs(entry.tipTypes) do types[#types + 1] = lineType end
		Log("OBJECT", id, entry.name, "seen=" .. entry.seen, "looted=" .. entry.looted, "plate=" .. Text(entry.plate),
			"vignette=" .. Text(entry.vignette), "map=" .. Text(entry.map), "cursors=" .. table.concat(cursors, ","),
			"tipTypes=" .. table.concat(types, ","))
	end
	toolkit:Print(("%s: %d objects, in the log."):format(device.title, #ids))
end

-- The rule runs on its own events, so pausing the watch never leaves the Interact Key off.
local rule = {
	PLAYER_REGEN_DISABLED = function() if held then UpdateInteract(true) end end,
	PLAYER_REGEN_ENABLED = function() if held then UpdateInteract(false) end end,
	PLAYER_UPDATE_RESTING = function() if held then UpdateInteract(InCombatLockdown()) end end,
	PLAYER_ENTERING_WORLD = Apply,
	-- After the game's own handler, which sets or removes its gamepad temporaries first.
	INPUT_DEVICE_INTERFACE_TRANSITION = function() RunNextFrame(Apply) end,
}

local ruleFrame = CreateFrame("Frame")
ruleFrame:SetScript("OnEvent", function(_, event) rule[event]() end)

table.insert(ns.commands, { action = "objects", description = "List every object met and what marked it",
	troubleshooting = true, run = function(text) toolkit:LoggedCommand(device, "objects", Objects)(text) end })

-- Started by Core once the saved data and the options are ready.
function ns.StartWorkingLog()
	device = ns.module
	ns.db.devObjects = ns.db.devObjects or {}
	toolkit:EnableWorkingBuild()
	Settings.SetOnValueChangedCallback(addonName .. "_enabled", Apply)
	toolkit:StartLog(device, ns.db, handlers)
	for ruleEvent in pairs(rule) do ruleFrame:RegisterEvent(ruleEvent) end
end
--@end-debug@
