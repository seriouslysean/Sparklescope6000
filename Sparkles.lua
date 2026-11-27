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
-- Motes falling from the plate past the object: the game gives only the plate, at the object's top, so
-- a column reaching down meets the object at any distance without knowing where its base is.
local MOTE_TEXTURE = 219371 -- world/skillactivated/containers/sparkle.blp, the game's own container sparkle
local MOTES = 8
local MOTE_SIZE = 18
local COLUMN_WIDTH, COLUMN_HEIGHT = 36, 200
local FALL_SECONDS = 1.6
local FADE_IN, FADE_OUT = 0.2, 0.6 -- shares of the fall

local sparkle, cursorTexture, plateHeld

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

-- The kind to sparkle for the picked object, with the reason, or nil.
local function Kind(unit)
	local id = ObjectID(unit)
	if not id then return nil, "not an object" end
	if id == BOBBER_ID then return ns.db.bobber ~= false and "bobber" or nil, "bobber" end
	local kind = CURSOR_KIND[Cursor(unit) or ""]
	if kind == "herbs" then
		if ns.db.herbs == false then return nil, "herbs off" end
		return Knows(HERBALISM) and "herbs" or nil, "herbs need Herbalism"
	elseif kind == "ore" then
		if ns.db.ore == false then return nil, "ore off" end
		return Knows(MINING) and "ore" or nil, "ore needs Mining"
	elseif kind == "interact" and ns.KnownChest(id) then
		return ns.db.chests ~= false and "chest" or nil, "chest " .. id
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

local function Hide()
	if sparkle then
		sparkle:Hide()
		sparkle:ClearAllPoints()
	end
end

-- One mote: a fall from the column's top with a fade in and out, started a step after the one before
-- so the column is never empty. The game's animation system moves it; no code runs per frame.
local function AddMote(index)
	local mote = sparkle:CreateTexture(nil, "OVERLAY")
	mote:SetTexture(MOTE_TEXTURE)
	mote:SetBlendMode("ADD")
	mote:SetSize(MOTE_SIZE, MOTE_SIZE)
	local x = ((index - 1) / (MOTES - 1) - 0.5) * COLUMN_WIDTH
	mote:SetPoint("CENTER", sparkle, "TOP", x, 0)
	mote:SetAlpha(0)
	local fall = mote:CreateAnimationGroup()
	fall:SetLooping("REPEAT")
	local move = fall:CreateAnimation("Translation")
	move:SetOffset(0, -COLUMN_HEIGHT)
	move:SetDuration(FALL_SECONDS)
	local appear = fall:CreateAnimation("Alpha")
	appear:SetFromAlpha(0)
	appear:SetToAlpha(1)
	appear:SetDuration(FALL_SECONDS * FADE_IN)
	local vanish = fall:CreateAnimation("Alpha")
	vanish:SetFromAlpha(1)
	vanish:SetToAlpha(0)
	vanish:SetStartDelay(FALL_SECONDS * (1 - FADE_OUT))
	vanish:SetDuration(FALL_SECONDS * FADE_OUT)
	-- Motes in a shuffled order across the column, so the stream does not read as a sweep.
	local order = (index * 3) % MOTES
	C_Timer.After(order * FALL_SECONDS / MOTES, function() fall:Play() end)
end

local function Show(plate)
	if not sparkle then
		sparkle = CreateFrame("Frame", nil, UIParent)
		sparkle:SetSize(COLUMN_WIDTH, COLUMN_HEIGHT)
		for index = 1, MOTES do AddMote(index) end
	end
	sparkle:ClearAllPoints()
	sparkle:SetPoint("TOP", plate, "CENTER")
	sparkle:Show()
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
	if kind and plate then
		Show(plate)
		ns.Trace(("sparkle %s (%s)"):format(kind, why))
	else
		Hide()
		ns.Trace(("no sparkle: %s"):format(kind and "no plate yet" or tostring(why)))
	end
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
