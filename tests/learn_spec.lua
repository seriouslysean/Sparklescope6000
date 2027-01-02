-- The sparkle and chest learning, against the addon's real files on the kit's stand-in client. Run by
-- scripts/check (busted). Bugs guarded:
-- 1. The sparkle errored before it first showed: it called actor:SetScript, which model scene actors lack
--    in this client.
-- 2. Loot from a bag item opened while the Interact Key had a chair picked taught the chair as a chest, so
--    chairs sparkled.
-- 3. A quest crate (Flintfire's Shipment), whose loot is only quest items, was learned as a chest, so
--    quest objects sparkled.
-- 4. Retired.
-- 5. Quest loot from another source, opened while a learned chest was the pick, erased that chest.
-- 6. Retired.
-- 7. A quest object that drops ordinary loot beside its quest item (Mathystra Relic) was learned and announced as a
--    chest, so it sparkled for players not on its quest, who cannot open it.
-- 8. Opening an object left no line in a beta's log that said what it dropped and what that meant.
-- 9. A kind sparkles with its checkbox off (guarded for herbs and chests, each its own branch in Sparkles.lua Kind).
-- 10. The Interact Key line was said once ever, so a player who missed it saw no sparkle on keyboard and no reason
--     (Mac, 2026-12-08).
-- 11. Zooming close, the game removes the pick's plate and adds it again; the sparkle went straight back onto the
--     plate being removed and jumped (Mac, 2026-12-08).
-- 12. Zoomed close to a near object, the sparkle kept growing and spread and climbed over it (Mac, 2026-12-08).
-- 13. With the camera zoom unreadable, the sparkle drew at scale 1, half the approved look.
-- 14. Another addon's RemoveTempCVar of object plates raises no event, so on keyboard plates stayed off and
--     nothing sparkled until the next login or setting change.
-- 15. After a reload, plates held before it stayed on with every kind turned off: the value outlived the
--     addon's note that it held it.
-- 16. A chest on the shipped list was saved as found, though every copy ships the list.
-- 17. Each event of a burst (the soft target's two for one change, a plate added for each player streaming in)
--     read the picked object's cursor again.
-- 18. In a city, with a mailbox or chair picked, every plate added read the pick's cursor again, though only a pick
--     waiting for its plate can gain one.
-- 19. On the gamepad interface, each Interact Key change the game makes at a target change or in a fight read the
--     pick, though a pick that changes raises its own event.
-- 20. The sparkle's model scene was made shown at world entry and stayed shown, empty, until the first sparkle.
-- 22. A held zoom key steps the zoom only on key up, so the sparkle kept its old size while the key was held.
-- 23. A sparkle shown, or put back on a re-added plate, while the camera still eased kept the size of the zoom
--     it read once.
-- 24. Each SKILL_LINES_CHANGED (three at login) read the pick at once.
-- 25. Retired.
-- 26. With Chests off, opening a new chest still said the line that promises its sparkle.
-- 27. A beta's log kept a line, with the spot, for every herb and ore gathered, which cannot grow the
--     chest list.
-- 28. While a pick waited for its plate, each other unit's plate added read the pick again.
-- 29. With Herbs and Ore and Chests both off, or no gathering profession and an object on no chest list, each pick
--     still read the object's cursor.
-- 30. Retired.
-- 31. Where a plate's comparison with the pick returned nothing or was secret, a pick waiting for its plate was
--     never read again.
-- 32. Retired.
-- 33. Where a plate's comparison with the pick was unreadable, each plate added read a waiting pick's cursor again,
--     though the pick still had no plate.
-- 34. In a dungeon the game hides the pick's GUID, so no herb or ore sparkled there (Deck, 2026-12-13).
-- 35. In a dungeon no chest sparkled, and nothing told the player why (Deck, 2026-12-13).
-- 36. A quest crate taken for a chest kept sparkling after the player's own loot showed what it was.
-- 37. A beta's log could not say why an object did not sparkle.
-- 38. Putting a fishing pole away let go of the Interact Key value Tackletron shared with this addon, so sparkles stopped
--     on keyboard with Auto Enable Interact Key still checked.
-- 39. Only the size-64 cursor names were known, so with another Cursor Size nothing sparkled.
-- 40. A library book, found once and holding one Reagent class item, was learned and announced as a chest (Mac,
--     2026-12-18).
-- 41. Loot that arrived after the pick had moved on was judged by the new pick, so a wrong chest stayed known and
--     sparkled again, and the log named the wrong object as holding the loot (Deck, 2026-12-19).
-- 42. Books and quest crates learned before those fixes stayed saved, and kept sparkling.
-- 43. Moving the options to the account reset them, or let each later character's old ones replace them.
-- 44. A herb or ore beside the player did not sparkle on keyboard until faced (Mac, 2026-12-11).
-- 45. A character with its own options still followed the account's, or changed them.
-- 46. A kind of food or drink on no list was learned when one was taken from a table, so the rest of them sparkled.
local it, describe, assert = it, describe, assert
setfenv(1, getfenv(0))

local ADDON = "Sparklescope6000"
local CHEST_GUID = "GameObject-0-1-0-0-2852-0000000001" -- Solid Chest, seen in game
local BAG_ITEM_GUID = "Item-0-0-0-0-0-0000000002"
local INTERACT_CURSOR = "Cursor Crosshair_Interact_64"
local HERB_GUID = "GameObject-0-1-0-0-1618-0000000003" -- Peacebloom
local HERB_CURSOR = "Cursor Crosshair_GatherHerbs_64"
local MUG_GUID = "GameObject-0-1-0-0-180905-0000000005" -- Festive Mug, on the shipped list
local MAILBOX_GUID = "GameObject-0-1-0-0-142075-0000000004" -- the plain interact cursor, on no chest list
local HERBALISM_LINE = 182
local HIDDEN_GUID = "hidden" -- stands in for a secret value
local FILES = { "Libs/LibStub/LibStub.lua", "Libs/AceLocale-3.0/AceLocale-3.0.lua",
	"Libs/JigBoltgripToolkit/JigBoltgripToolkit.lua", "Libs/JigBoltgripToolkit/Work.lua",
	"Locales/enUS.lua", "Core.lua", "Voice.lua", "Data/Chests.lua", "Finds.lua", "Sparkles.lua", "Settings.lua" }

-- One fresh client and addon per case, with the picked object, its cursor and the loot's source.
local function Load(state)
	-- A fresh save per case, unless the case brings the account's, its options or the character's.
	if state.options then
		state.account = state.account or { schema = 9 }
		for key, value in pairs(state.options) do state.account[key] = value end
	end
	rawset(_G, ADDON .. "DB", state.account)
	rawset(_G, ADDON .. "CharDB", state.character)
	-- The libraries stay loaded through their first copy, whose frames belong to an earlier case's client.
	rawset(_G, "LibStub", nil)
	local client = dofile("Libs/JigBoltgripToolkit/tests/stubs.lua")
	client.unset[ADDON .. "DB"], client.unset[ADDON .. "CharDB"] = state.account == nil, state.character == nil
	UnitGUID = function(unit) return unit == "softinteract" and state.picked or nil end
	UnitIsGameObject = function(unit)
		local guid = UnitGUID(unit)
		return guid ~= nil and (guid == HIDDEN_GUID or guid:find("^GameObject") ~= nil)
	end
	GetLootSourceInfo = function() return state.source end
	-- The pick's own plate unit, when a case adds plates.
	UnitIsUnit = function(a, b) return a == b or (b == "softinteract" and a == state.pickPlate) end
	GetNumLootItems = function() return #(state.loot or { false }) end
	GetLootSlotInfo = function(slot)
		return nil, nil, 1, nil, 1, false, (state.loot or { false })[slot], nil, nil, false
	end
	GetLootSlotLink = function(slot) return "|Hitem:" .. (2588 + slot) .. "::::::::|h[Item]|h" end
	-- Item class 15 is Miscellaneous; a case names the items of another class.
	C_Item = { GetItemInfoInstant = function(link)
		local id = tonumber(link:match("item:(%d+)"))
		return id, nil, nil, nil, nil, (state.classes or {})[id] or 15
	end }
	rawset(Enum, "ItemClass", { Reagent = 5 }) -- Blizzard_APIDocumentationGenerated/ItemConstantsDocumentation.lua
	local metadata = C_AddOns.GetAddOnMetadata
	C_AddOns.GetAddOnMetadata = function(addon, field)
		if field == "Version" then return state.version end
		return metadata(addon, field)
	end
	-- Runs at once when the game's settings are loaded, else once they are (Blizzard_SharedXML/EventUtil.lua).
	EventUtil.ContinueOnVariablesLoaded = function(callback)
		if state.settingsLate then client.settingsLoaded = callback else callback() end
	end
	-- What the addon listens to in Blizzard's own settings, by variable.
	client.settingChanged = {}
	Settings.SetOnValueChangedCallback = function(variable, callback) client.settingChanged[variable] = callback end
	client.cursorReads = 0
	-- Each global function the addon hooks, by name.
	client.hooks = {}
	hooksecurefunc = function(name, hook)
		if type(name) == "string" then client.hooks[name] = hook end
	end
	SetUnitCursorTexture = function(texture)
		client.cursorReads = client.cursorReads + 1
		rawset(texture, "GetTexture", function() return state.cursor end)
		return true
	end
	-- Next-frame work waits for client.NextFrame; later timers never run.
	local queued, timers = {}, C_Timer
	C_Timer = setmetatable({ After = function(delay, fn)
		if delay == 0 then queued[#queued + 1] = fn end
	end }, { __index = timers })
	-- A frame of the game: its timers, then each shown frame's OnUpdate, where the kit runs coalesced work.
	local drawn = {}
	function client.NextFrame()
		local now = queued
		queued = {}
		for _, fn in ipairs(now) do fn() end
		for _, frame in ipairs(drawn) do
			if frame.shown and frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame, 0.02) end
		end
	end
	GetCameraZoom = function() return 15 end -- the size follows a number, not a stand-in table
	GetProfessions = function() return 1 end
	GetProfessionInfo = function() return nil, nil, nil, nil, nil, nil, HERBALISM_LINE end
	local plate = CreateFrame("Frame")
	C_NamePlate = { GetNamePlateForUnit = function(unit) return unit == "softinteract" and state.picked and plate or nil end }
	-- Every frame is made shown. The sparkle is the only model scene; its Show and Hide are what the player sees.
	local made = CreateFrame
	CreateFrame = function(kind, ...)
		local frame = made(kind, ...)
		drawn[#drawn + 1] = frame
		frame.shown = true
		function frame:Show() self.shown = true end
		function frame:Hide() self.shown = false end
		if kind == "ModelScene" then
			client.sparkle = frame
			function frame:GetCameraForward() return 1, 0, 0 end
		end
		return frame
	end
	local ns = {}
	for _, file in ipairs(FILES) do assert(loadfile(file))(ADDON, ns) end
	for _, waiting in ipairs(client.loaded or {}) do
		if waiting.name == ADDON then waiting.callback() end
	end
	return client, ns
end

describe("chest learning", function()
	local cases = {
		{ name = "loot from the picked chest teaches it", fromItem = false, source = CHEST_GUID, learned = true },
		{ name = "loot from the picked chest teaches it without a word with Chests off", fromItem = false,
			source = CHEST_GUID, learned = true, said = false, options = { chests = false } },
		{ name = "loot from a bag item teaches nothing", fromItem = true, source = CHEST_GUID, learned = false },
		{ name = "loot whose source is not the pick teaches nothing", fromItem = false, source = BAG_ITEM_GUID,
			learned = false },
		{ name = "loot of only quest items teaches nothing", fromItem = false, source = CHEST_GUID,
			loot = { true, true }, learned = false },
		{ name = "a quest item beside other loot marks a quest object, which teaches nothing", fromItem = false,
			source = CHEST_GUID, loot = { true, false }, learned = false },
		{ name = "loot of only a book teaches nothing", fromItem = false, source = CHEST_GUID, loot = { false },
			classes = { [2589] = 5 }, learned = false },
		{ name = "a book beside other loot still teaches the chest", fromItem = false, source = CHEST_GUID,
			loot = { false, false }, classes = { [2589] = 5 }, learned = true },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client, ns = Load({ picked = CHEST_GUID, cursor = INTERACT_CURSOR, source = case.source, loot = case.loot,
				classes = case.classes, account = { schema = 9, found = { chests = {} } }, options = case.options })
			ns.chestList[2852] = nil -- on no list, so learning it is news

			client.Fire("LOOT_OPENED", false, case.fromItem)
			assert.are.same({}, client.errors)
			assert.are.equal(case.learned, ns.db.found.chests[2852] ~= nil)
			local said = case.said
			if said == nil then said = case.learned end
			assert.are.equal(said, table.concat(client.chat, "\n"):find("Container of unknown origin", 1, true) ~= nil)
		end)
	end

	-- Auto loot can raise LOOT_READY with no LOOT_OPENED (kit docs/game.md, "Names, loot and places").
	local windows = {
		{ name = "auto loot with no loot opened teaches the chest", events = { "LOOT_READY" }, said = 1 },
		{ name = "loot ready then loot opened teaches the chest once", events = { "LOOT_READY", "LOOT_OPENED" }, said = 1 },
	}
	for _, case in ipairs(windows) do
		it(case.name, function()
			local client, ns = Load({ picked = CHEST_GUID, cursor = INTERACT_CURSOR, source = CHEST_GUID,
				account = { schema = 9, found = { chests = {} } } })
			ns.chestList[2852] = nil -- on no list, so learning it is news
			for _, event in ipairs(case.events) do client.Fire(event, false, false) end
			assert.are.same({}, client.errors)
			assert.is_truthy(ns.db.found.chests[2852])
			local _, said = table.concat(client.chat, "\n"):gsub("Container of unknown origin", "")
			assert.are.equal(case.said, said)
		end)
	end

	-- What the player's file holds after a logout.
	local function SavedLog(client, ns)
		client.Fire("PLAYER_LOGOUT")
		return table.concat(ns.db.log or {}, "\n")
	end
	local logged = {
		{ name = "logs what a looted object dropped and what it meant in a beta",
			picked = CHEST_GUID, cursor = INTERACT_CURSOR, loot = { true, false },
			kept = { "object looted", "outcome=quest_object", "loot=2589q,2590" } },
		{ name = "logs the looted object, not the one picked since", picked = MAILBOX_GUID, source = CHEST_GUID,
			cursor = INTERACT_CURSOR, kept = { "id=2852", "object_name=?", "outcome=source_mismatch" } },
		{ name = "keeps no line for a gathered herb in a beta", picked = HERB_GUID, cursor = HERB_CURSOR },
		{ name = "keeps no line for a herb gathered where the game hides the pick's ID", picked = HIDDEN_GUID,
			source = HERB_GUID, cursor = HERB_CURSOR },
	}
	for _, case in ipairs(logged) do
		it(case.name, function()
			local client, ns = Load({ picked = case.picked, cursor = case.cursor, source = case.source or case.picked, loot = case.loot,
				version = "v0.1.0-beta.1" })
			issecretvalue = function(value) return value == HIDDEN_GUID end
			client.Fire("LOOT_OPENED", false, false)
			assert.are.same({}, client.errors)
			local line = SavedLog(client, ns):match("%a+ looted[^\n]*")
			if not case.kept then return assert.is_nil(line) end
			for _, part in ipairs(case.kept) do assert.is_truthy(line and line:find(part, 1, true), part) end
		end)
	end

	local versions = { { name = "once in a beta", version = "v0.1.0-beta.1", lines = 1 },
		{ name = "never in a release", version = "v0.1.0", lines = 0 } }
	for _, case in ipairs(versions) do
		it("logs why a picked object does not sparkle " .. case.name, function()
			local client, ns = Load({ picked = MAILBOX_GUID, cursor = INTERACT_CURSOR, version = case.version })
			for _ = 1, 2 do
				client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
				client.NextFrame()
			end
			assert.are.same({}, client.errors)
			local _, lines = SavedLog(client, ns):gsub("sparkle withheld[^\n]*142075[^\n]*reason=other_cursor", "")
			assert.are.equal(case.lines, lines)
		end)
	end
end)

describe("chest forgetting", function()
	local function Opened(source, classes)
		local state = { picked = CHEST_GUID, cursor = INTERACT_CURSOR, source = CHEST_GUID }
		local client, ns = Load(state)
		ns.chestList[2852] = nil -- on no list, so opening it saves it
		client.Fire("LOOT_OPENED", false, false)
		client.Fire("LOOT_CLOSED")
		state.source, state.loot = source, classes and { false } or { true }
		state.classes = classes
		client.Fire("LOOT_OPENED", false, false)
		assert.are.same({}, client.errors)
		return ns
	end
	it("keeps a learned chest when quest loot comes from another source", function()
		assert.is_truthy(Opened(BAG_ITEM_GUID).db.found.chests[2852])
	end)
	it("forgets a chest whose own loot is only a book", function()
		assert.is_nil(Opened(CHEST_GUID, { [2589] = 5 }).db.found.chests[2852])
	end)
	-- The game can pick another object, or nothing, before the loot arrives.
	for _, moved in ipairs({ { name = "another object", picked = MAILBOX_GUID }, { name = "nothing" } }) do
		it("forgets a book's chest though the pick has moved to " .. moved.name, function()
			local client, ns = Load({ picked = moved.picked, cursor = INTERACT_CURSOR, source = CHEST_GUID,
				classes = { [2589] = 5 }, account = { schema = 9, found = { chests = { [2852] = true } } } })
			client.Fire("LOOT_READY", false)
			assert.are.same({}, client.errors)
			assert.is_nil(ns.db.found.chests[2852])
		end)
	end
	it("forgets a chest whose own loot is only quest items", function()
		assert.is_nil(Opened(CHEST_GUID).db.found.chests[2852])
	end)

	it("stops the sparkle on a found chest whose loot is a quest item", function()
		local client, ns = Load({ picked = CHEST_GUID, cursor = INTERACT_CURSOR, source = CHEST_GUID, loot = { true } })
		ns.chestList[2852] = nil -- on no list, so only the find makes it known
		ns.FoundChest(2852)
		client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
		client.NextFrame()
		assert.is_true(client.sparkle.shown)
		client.Fire("LOOT_OPENED", false, false)
		assert.are.same({}, client.errors)
		assert.is_false(client.sparkle.shown)
	end)
end)

describe("a chest on the shipped list", function()
	it("is not saved when opened", function()
		local client, ns = Load({ picked = CHEST_GUID, cursor = INTERACT_CURSOR, source = CHEST_GUID })
		assert.is_true(ns.chestList[2852])
		client.Fire("LOOT_OPENED", false, false)
		assert.are.same({}, client.errors)
		assert.is_nil(ns.db.found.chests[2852])
	end)
end)

-- A mug off the list would be learned by the first drink, and sparkle again.
describe("a mug set out on a table", function()
	it("is not learned when taken", function()
		local client, ns = Load({ picked = MUG_GUID, cursor = INTERACT_CURSOR, source = MUG_GUID })
		ns.chestList[180905] = nil
		client.Fire("LOOT_OPENED", false, false)
		assert.are.same({}, client.errors)
		assert.are.same({}, ns.db.found.chests)
	end)
end)

-- 6477 is the client's Opening spell for its "Open Tinkering" lock, and 3365 the one chests open with (Deck, 2026-12-31).
describe("an object on no list", function()
	local cases = {
		{ name = "opened with Tinkering is not learned", casts = { { 6477, CHEST_GUID } }, kept = false },
		{ name = "opened with Tinkering is forgotten if it was learned before", casts = { { 6477, CHEST_GUID } }, before = true, kept = false },
		{ name = "opened with Tinkering is forgotten though the pick has moved", casts = { { 6477, CHEST_GUID } }, before = true,
			moved = MAILBOX_GUID, kept = false },
		{ name = "opened with Tinkering is not learned though another spell came before its loot",
			casts = { { 6477, CHEST_GUID }, { 8907, CHEST_GUID } }, kept = false },
		{ name = "opened as a chest right after something opened with Tinkering is learned",
			casts = { { 6477, MUG_GUID }, { 3365, CHEST_GUID } }, kept = true },
		{ name = "is not judged by another object's Tinkering", casts = { { 6477, MUG_GUID } }, before = true, kept = true },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local state = { cursor = INTERACT_CURSOR, source = CHEST_GUID,
				account = { schema = 9, found = { chests = { [2852] = case.before } } } }
			local client, ns = Load(state)
			ns.chestList[2852] = nil
			for _, cast in ipairs(case.casts) do
				state.picked = cast[2]
				client.Fire("UNIT_SPELLCAST_SENT", "player", "", "Cast-1", cast[1])
			end
			state.picked = case.moved or CHEST_GUID
			client.Fire("LOOT_READY", false)
			assert.are.same({}, client.errors)
			assert.are.equal(case.kept, ns.db.found.chests[2852] ~= nil)
		end)
	end
end)

describe("the sparkle", function()
	local cases = {
		{ name = "shows on a picked herb for a herbalist", picked = HERB_GUID, cursor = HERB_CURSOR, shown = true },
		{ name = "stays off a herb with Herbs and Ore off", picked = HERB_GUID, cursor = HERB_CURSOR, off = "nodes" },
		{ name = "shows on a known chest", picked = CHEST_GUID, cursor = INTERACT_CURSOR, shown = true },
		{ name = "stays off a mug set out on a table", picked = MUG_GUID, cursor = INTERACT_CURSOR },
		{ name = "stays off a known chest with Chests off", picked = CHEST_GUID, cursor = INTERACT_CURSOR, off = "chests" },
		{ name = "shows on a herb whose ID the game hides, as in a dungeon", picked = HIDDEN_GUID, cursor = HERB_CURSOR,
			shown = true },
		{ name = "stays off an unknown object with the plain interact cursor", picked = HIDDEN_GUID,
			cursor = INTERACT_CURSOR },
		{ name = "shows on a herb with the small cursor", picked = HERB_GUID, cursor = "Cursor Crosshair_GatherHerbs_32",
			shown = true },
		{ name = "shows on a known chest with the largest cursor", picked = CHEST_GUID,
			cursor = "Cursor Crosshair_Interact_128", shown = true },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client = Load({ picked = case.picked, cursor = case.cursor, options = case.off and { [case.off] = false } })
			issecretvalue = function(value) return value == HIDDEN_GUID end
			client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
			client.NextFrame()
			assert.are.same({}, client.errors)
			assert.are.same({}, client.standInLimits)
			assert.are.equal(case.shown == true, client.sparkle ~= nil and client.sparkle.shown == true)
		end)
	end
end)

describe("the sparkle shown", function()
	it("goes off when the pick is gone", function()
		local state = { picked = HERB_GUID, cursor = HERB_CURSOR }
		local client = Load(state)
		client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
		client.NextFrame()
		assert.is_true(client.sparkle.shown)
		state.picked = nil
		client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
		client.NextFrame()
		assert.are.same({}, client.errors)
		assert.is_false(client.sparkle.shown)
	end)
end)

describe("saved finds from before layout 8", function()
	it("are cleared with what sharing kept, and the once-only flags stay", function()
		local _, ns = Load({ account = { schema = 7, found = { chests = { [463214] = { rev = 1 } } },
			shared = { chests = { [2853] = true } }, exchange = { rev = 1 }, platesTold = true } })
		assert.are.same({ chests = {} }, ns.db.found)
		assert.is_nil(ns.db.shared)
		assert.is_nil(ns.db.exchange)
		assert.is_true(ns.db.platesTold)
	end)
end)

describe("saved options", function()
	local cases = {
		{ name = "move from the first character to the account", character = { schema = 7, chests = false }, chests = false },
		{ name = "that a character had none of come from the account's old ones", newCharacter = { chests = false },
			chests = false },
		{ name = "a character changed win over the account's old ones", character = { schema = 7, chests = true },
			newCharacter = { chests = false }, chests = true },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local _, ns = Load({ account = { schema = 7, newCharacter = case.newCharacter }, character = case.character })
			assert.are.equal(case.chests, ns.db.chests)
		end)
	end

	it("of a later character leave the account's alone", function()
		local _, ns = Load({ account = { schema = 9, chests = true }, character = { schema = 7, chests = false } })
		assert.is_true(ns.db.chests)
	end)
end)

-- The client refuses an addon's change to these in combat (docs/design.md, "Game settings").
local SECURE = { SoftTargetInteract = true, SoftTargetInteractRange = true }

-- Keyboard and mouse, with the game settings in cvars: a temporary value replaces it, a removal brings back own.
local function Keyboard(cvars, own)
	InputUtil = { IsGamepadUIEnabled = function() return false end }
	GetCVar = function(name) return cvars[name] end
	C_CVar = { SetTempCVar = function(name, value) cvars[name] = value end,
		RemoveTempCVar = function(name) cvars[name] = (own or {})[name] end,
		GetCVar = function(name) return cvars[name] end,
		GetCVarInfo = function(name) return cvars[name], nil, nil, nil, nil, SECURE[name] == true end }
end

describe("a character's own options", function()
	-- Each option the other way round from the account's, so one read from the wrong set shows.
	local ACCOUNT = { nodes = true, chests = true, bobber = true, holdInteract = false, announceChests = true }
	local OWN = { nodes = false, chests = false, bobber = false, holdInteract = true, announceChests = false }
	local function Saved(on)
		local account, settings = { schema = 9 }, {}
		for key, value in pairs(ACCOUNT) do account[key], settings[key] = value, OWN[key] end
		return { account = account, character = { schema = 9, characterSettings = on, settings = settings } }
	end

	for _, case in ipairs({ { name = "decide in place of the account's", on = true, uses = OWN },
		{ name = "wait while the account's are in use", on = false, uses = ACCOUNT } }) do
		it(case.name, function()
			local state = Saved(case.on)
			state.picked, state.cursor = HERB_GUID, HERB_CURSOR
			local client, ns = Load(state)
			client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
			client.NextFrame()
			assert.are.same({}, client.errors)
			assert.are.equal(case.uses.nodes, client.sparkle ~= nil and client.sparkle.shown == true)
			local report = {}
			local words = { ns.module.state() }
			for i = 1, #words, 2 do report[words[i]] = words[i + 1] end
			assert.are.same({ case.uses.nodes, case.uses.chests, case.uses.bobber, case.uses.holdInteract, case.uses.announceChests },
				{ report.nodes, report.chests, report.bobber, report.hold_interact, report.announce })
		end)
	end

	it("take over at once when Character Specific Settings is checked, and give way when it is unchecked", function()
		-- Herbs and Ore is the one kind on and the one difference, so nothing else can start the change.
		local state = Saved(false)
		state.account.chests, state.account.bobber = false, false
		state.character.settings = { nodes = false, chests = false, bobber = false, holdInteract = false, announceChests = true }
		state.picked, state.cursor = HERB_GUID, HERB_CURSOR
		local client, ns = Load(state)
		local own = { SoftTargetInteract = "3", SoftTargetIconGameObject = "0", SoftTargetInteractRange = "10",
			SoftTargetInteractArc = "0" }
		local held = { SoftTargetInteract = "3", SoftTargetIconGameObject = "1", SoftTargetInteractRange = "20",
			SoftTargetInteractArc = "2" }
		local cvars = {}
		for name, value in pairs(own) do cvars[name] = value end
		Keyboard(cvars, own)
		InCombatLockdown = function() return false end
		client.Fire("PLAYER_ENTERING_WORLD", true, false)
		for _, step in ipairs({ { shown = true, cvars = held }, { check = true, shown = false, cvars = own },
			{ check = false, shown = true, cvars = held } }) do
			if step.check ~= nil then ns.settings.characterSettings:SetValue(step.check) end
			assert.are.same({}, client.errors)
			assert.are.equal(step.shown, client.sparkle.shown)
			assert.are.same(step.cvars, cvars)
		end
	end)

	for _, case in ipairs({ { name = "off", account = false }, { name = "on", account = true } }) do
		it("lose the held Interact Key to an untick of Blizzard's box, with the account's left " .. case.name, function()
			local state = Saved(true)
			state.character.settings.nodes = true
			state.account.holdInteract = case.account
			local client = Load(state)
			local cvars = { SoftTargetInteract = "1" }
			Keyboard(cvars, { SoftTargetInteract = "1" })
			InCombatLockdown = function() return false end
			client.Fire("PLAYER_ENTERING_WORLD", true, false)
			assert.are.equal("3", cvars.SoftTargetInteract)
			client.settingChanged.PROXY_ENABLE_INTERACT(nil, nil, false)
			assert.are.same({}, client.errors)
			assert.is_false(state.character.settings.holdInteract)
			assert.are.equal(case.account, state.account.holdInteract)
			assert.are.equal("1", cvars.SoftTargetInteract)
		end)
	end
end)

describe("the Interact Key line", function()
	local OFF = "Lens array offline"
	local cases = {
		{ name = "is said at login with the key off", interact = "0", login = true, said = true },
		{ name = "is not said at a reload", interact = "0", login = false, said = false },
		{ name = "is not said with the key on for keyboard", interact = "3", login = true, said = false },
		{ name = "is not said with every kind off", interact = "0", login = true, said = false,
			options = { nodes = false, chests = false, bobber = false } },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client = Load({ options = case.options })
			Keyboard({ SoftTargetInteract = case.interact })
			client.Fire("PLAYER_ENTERING_WORLD", case.login, not case.login)
			assert.are.same({}, client.errors)
			local chat = table.concat(client.chat, "\n")
			assert.are.equal(case.said, chat:find(OFF, 1, true) ~= nil)
			local _, reasons = chat:gsub("must be enabled to see sparkles", "")
			assert.are.equal(case.said and 1 or 0, reasons)
		end)
	end
end)

describe("the Interact Key line when the game loads its settings after world entry", function()
	local cases = {
		{ name = "is not said with the player's own key on", before = "1", own = "3", said = false },
		{ name = "is said with the player's own key off", before = "3", own = "1", said = true },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client = Load({ settingsLate = true })
			local cvars = { SoftTargetInteract = case.before }
			Keyboard(cvars)
			client.Fire("PLAYER_ENTERING_WORLD", true, false)
			cvars.SoftTargetInteract = case.own
			client.settingsLoaded()
			assert.are.same({}, client.errors)
			assert.are.equal(case.said, table.concat(client.chat, "\n"):find("Lens array offline", 1, true) ~= nil)
		end)
	end
end)

describe("the line that chests do not sparkle in a dungeon", function()
	local cases = {
		{ name = "is said once, at the first dungeon", place = "party", said = 1 },
		{ name = "is not said in the open world", place = "none", said = 0 },
		{ name = "is not said with Chests off", place = "party", said = 0, options = { chests = false } },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client = Load({ options = case.options })
			Keyboard({ SoftTargetInteract = "3" })
			IsInInstance = function() return case.place ~= "none", case.place end
			for _ = 1, 2 do client.Fire("PLAYER_ENTERING_WORLD", false, false) end
			assert.are.same({}, client.errors)
			local _, said = table.concat(client.chat, "\n"):gsub("Dungeon interference detected", "")
			assert.are.equal(case.said, said)
		end)
	end
end)

describe("object plates", function()
	local cases = {
		{ name = "are held again when another addon removes them while a herb is picked", picked = HERB_GUID,
			cursor = HERB_CURSOR, plates = "1" },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client = Load({ picked = case.picked, cursor = case.cursor })
			local own = { SoftTargetInteract = "3", SoftTargetIconGameObject = "0" }
			local cvars = { SoftTargetInteract = "3", SoftTargetIconGameObject = "0" }
			Keyboard(cvars, own)
			client.Fire("PLAYER_ENTERING_WORLD", true, false)
			assert.are.equal("1", cvars.SoftTargetIconGameObject)
			-- The other addon's removal, which raises no event; the picked herb has no plate until plates are on.
			C_CVar.RemoveTempCVar("SoftTargetIconGameObject")
			C_NamePlate.GetNamePlateForUnit = function() return nil end
			client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
			client.NextFrame()
			assert.are.same({}, client.errors)
			assert.are.equal(case.plates, cvars.SoftTargetIconGameObject)
		end)
	end

	local logout = {
		{ name = "held are let go at logout, which a reload fires", own = "0" },
		{ name = "the player keeps on are left on at logout", own = "1" },
	}
	for _, case in ipairs(logout) do
		it(case.name, function()
			local client = Load({})
			local own = { SoftTargetInteract = "3", SoftTargetIconGameObject = case.own }
			local cvars = { SoftTargetInteract = "3", SoftTargetIconGameObject = case.own }
			Keyboard(cvars, own)
			client.Fire("PLAYER_ENTERING_WORLD", true, false)
			assert.are.equal("1", cvars.SoftTargetIconGameObject)
			client.Fire("PLAYER_LOGOUT")
			assert.are.same({}, client.errors)
			assert.are.equal(case.own, cvars.SoftTargetIconGameObject)
		end)
	end
end)

describe("the Interact Key and range in combat", function()
	local cases = {
		{ name = "are held once it ends, after a login in it", option = true, login = true, start = "1", startRange = "10",
			during = "1", after = "3", afterRange = "20" },
		{ name = "are let go once it ends, after the option goes off in it", option = true, entered = true, off = true,
			login = true, start = "1", startRange = "10", during = "3", after = "1", afterRange = "10" },
		{ name = "are let go once it ends, after a reload in it kept them", option = true, entered = true, off = true,
			reload = true, login = true, start = "1", startRange = "10", during = "3", after = "1", afterRange = "10" },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client, ns = Load({ options = { holdInteract = case.option } })
			local cvars = { SoftTargetInteract = case.start, SoftTargetInteractRange = case.startRange }
			Keyboard(cvars, { SoftTargetInteract = "1", SoftTargetInteractRange = "10" })
			local combat = not case.entered
			InCombatLockdown = function() return combat end
			for _, name in ipairs({ "SetTempCVar", "RemoveTempCVar" }) do
				local change = C_CVar[name]
				C_CVar[name] = function(cvar, value)
					assert(not (combat and SECURE[cvar]), "refused in combat")
					change(cvar, value)
				end
			end
			client.Fire("PLAYER_ENTERING_WORLD", case.login, not case.login)
			combat = true
			if case.reload then
				client.Fire("PLAYER_LOGOUT")
				client.Fire("PLAYER_ENTERING_WORLD", false, true)
			end
			if case.off then
				ns.db.holdInteract = false
				ns.Refresh()
			end
			assert.are.equal(case.during, cvars.SoftTargetInteract)
			assert.is_nil(table.concat(client.chat, "\n"):find("Lens array offline", 1, true))
			combat = false
			client.Fire("PLAYER_REGEN_ENABLED")
			client.NextFrame()
			assert.are.same({}, client.errors)
			assert.are.equal(case.after, cvars.SoftTargetInteract)
			assert.are.equal(case.afterRange, cvars.SoftTargetInteractRange)
		end)
	end
end)

describe("the Interact Key value another of the toolkit's addons holds too", function()
	it("stays when the other addon lets go, and goes when the option does", function()
		local client, ns = Load({ options = { holdInteract = true } })
		local cvars = { SoftTargetInteract = "1" }
		Keyboard(cvars, { SoftTargetInteract = "1" })
		InCombatLockdown = function() return false end
		local other = { addon = "Tackletron" }
		ns.toolkit:HoldCVar(other, "SoftTargetInteract", 3)
		client.Fire("PLAYER_ENTERING_WORLD", true, false)
		ns.toolkit:ReleaseCVar(other, "SoftTargetInteract")
		assert.are.same({}, client.errors)
		assert.are.equal("3", cvars.SoftTargetInteract)
		ns.db.holdInteract = false
		ns.Refresh()
		assert.are.equal("1", cvars.SoftTargetInteract)
	end)
end)

describe("unchecking Blizzard's Enable Interact Key", function()
	local cases = {
		{ name = "turns the option off and leaves the key off while held", own = "1" },
		{ name = "turns the option off and leaves the key off with the player's own key on", own = "3" },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client, ns = Load({ options = { holdInteract = true } })
			local cvars, own = { SoftTargetInteract = case.own }, { SoftTargetInteract = case.own }
			Keyboard(cvars, own)
			InCombatLockdown = function() return false end
			client.Fire("PLAYER_ENTERING_WORLD", true, false)
			assert.are.equal("3", cvars.SoftTargetInteract)
			-- The box saves 1. Only with no temporary value over it does the setting itself read 1 at once.
			own.SoftTargetInteract = "1"
			if case.own == "3" then cvars.SoftTargetInteract = "1" end
			client.settingChanged.PROXY_ENABLE_INTERACT(nil, nil, false)
			client.Fire("CVAR_UPDATE", "softTargetInteract", "1")
			client.NextFrame()
			assert.are.same({}, client.errors)
			assert.is_false(ns.db.holdInteract)
			assert.are.equal("1", cvars.SoftTargetInteract)
		end)
	end
end)

describe("a burst of events", function()
	local function Fire(event)
		return function(client, fire) client.Fire(event, "nameplate" .. fire) end
	end
	local cases = {
		{ name = "reads the pick once for the soft target's two fires", burst = Fire("PLAYER_SOFT_INTERACT_CHANGED"),
			fires = 2, picked = HERB_GUID, cursor = HERB_CURSOR, shown = true },
		{ name = "reads the pick once for the skill changes at login", burst = Fire("SKILL_LINES_CHANGED"),
			fires = 3, picked = HERB_GUID, cursor = HERB_CURSOR, shown = true },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client, ns = Load({ picked = case.picked, cursor = case.cursor })
			for fire = 1, case.fires do case.burst(client, fire, ns) end
			client.NextFrame()
			assert.are.same({}, client.errors)
			assert.are.equal(1, client.cursorReads)
			assert.are.equal(case.shown, client.sparkle ~= nil and client.sparkle.shown == true)
		end)
	end
end)

describe("a pick", function()
	local cases = {
		{ name = "reads no cursor with Herbs and Ore and Chests off", options = { nodes = false, chests = false },
			reads = 0 },
		{ name = "reads the cursor with Chests still on", options = { nodes = false }, reads = 1 },
		{ name = "reads no cursor for an object no known chest is, with no gathering profession", picked = MAILBOX_GUID,
			noProfession = true, reads = 0 },
		{ name = "reads the cursor of a known chest with no gathering profession", noProfession = true, reads = 1 },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client = Load({ picked = case.picked or CHEST_GUID, cursor = INTERACT_CURSOR, options = case.options })
			if case.noProfession then GetProfessions = function() end end
			client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
			client.NextFrame()
			assert.are.same({}, client.errors)
			assert.are.equal(case.reads, client.cursorReads)
		end)
	end
end)

describe("Interact Key changes on the gamepad interface", function()
	local cases = {
		{ name = "read no pick", events = { "CVAR_UPDATE", "CVAR_UPDATE",
			"CVAR_UPDATE" } },
		{ name = "read no pick beside an input switch", events = { "CVAR_UPDATE",
			"INPUT_DEVICE_INTERFACE_TRANSITION" } },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client = Load({ picked = HERB_GUID, cursor = HERB_CURSOR })
			Keyboard({ SoftTargetInteract = "3", SoftTargetIconGameObject = "1" })
			InputUtil = { IsGamepadUIEnabled = function() return true end }
			for _, event in ipairs(case.events) do client.Fire(event, "softTargetInteract", "1") end
			client.NextFrame()
			assert.are.same({}, client.errors)
			assert.are.equal(0, client.cursorReads)
		end)
	end
end)

describe("after world entry", function()
	local cases = {
		{ name = "the sparkle is hidden until a pick sparkles", key = "shown", want = false },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local state = { cursor = INTERACT_CURSOR }
			local client = Load(state)
			Keyboard({ SoftTargetInteract = "3", SoftTargetIconGameObject = "1" })
			client.Fire("PLAYER_ENTERING_WORLD", true, false)
			-- A first pick that does not sparkle.
			state.picked = MAILBOX_GUID
			client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
			client.NextFrame()
			assert.are.same({}, client.errors)
			local seen = { shown = client.sparkle.shown }
			assert.are.equal(case.want, seen[case.key])
		end)
	end
end)

describe("plates added after the pick is read", function()
	local cases = {
		{ name = "read a pick waiting for its plate again when its plate is added, and show it", picked = HERB_GUID,
			cursor = HERB_CURSOR, plateLate = true, pickPlate = "nameplate2", reads = 1, shown = true },
		{ name = "do not read a waiting pick again for other units' plates", picked = HERB_GUID, cursor = HERB_CURSOR,
			plateLate = true, reads = 0, shown = false },
		{ name = "do not read a pick that does not sparkle again", picked = MAILBOX_GUID, cursor = INTERACT_CURSOR,
			reads = 1, shown = false },
		-- UnitIsUnit returns nothing for tokens it will not compare (SecretPredicatesDocumentation.lua,
		-- RequiresComparableUnitTokens).
		{ name = "read a waiting pick again when the comparison returns nothing", picked = HERB_GUID,
			cursor = HERB_CURSOR, plateLate = true, compare = function() end, reads = 1, shown = true },
		-- Secret on an addon-restricted map (SecretPredicatesDocumentation.lua, SecretWhenUnitComparisonRestricted).
		{ name = "read a waiting pick again when the comparison is secret", picked = HERB_GUID, cursor = HERB_CURSOR,
			plateLate = true, secret = true, reads = 1, shown = true },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client = Load({ picked = case.picked, cursor = case.cursor, pickPlate = case.pickPlate })
			Keyboard({ SoftTargetInteract = "3", SoftTargetIconGameObject = "1" })
			if case.compare then UnitIsUnit = case.compare end
			if case.secret then
				-- Stand-in: a value the old raw test reads as false; how the client treats a boolean test on a secret is not in the source.
				UnitIsUnit = function() return false end
				issecretvalue = function(value) return value == false end
			end
			local plateFor = C_NamePlate.GetNamePlateForUnit
			if case.plateLate then C_NamePlate.GetNamePlateForUnit = function() return nil end end
			client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
			client.NextFrame()
			C_NamePlate.GetNamePlateForUnit = plateFor
			for unit = 1, 3 do client.Fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. unit) end
			client.NextFrame()
			assert.are.same({}, client.errors)
			assert.are.equal(case.reads, client.cursorReads)
			assert.are.equal(case.shown, client.sparkle ~= nil and client.sparkle.shown == true)
		end)
	end
end)

describe("the pick's plate removed", function()
	local cases = {
		{ name = "leaves the sparkle off until the next frame", frames = 0, plateBack = true, shown = false },
		{ name = "puts the sparkle back on the next frame if the plate is back", frames = 1, plateBack = true,
			shown = true },
		{ name = "leaves it off on the next frame while the plate is gone", frames = 1, plateBack = false, shown = false },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client = Load({ picked = HERB_GUID, cursor = HERB_CURSOR })
			client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
			client.NextFrame()
			assert.is_true(client.sparkle.shown)
			-- The pick's plate is nameplate1; while the removal runs the game still gives it back, for both units.
			local plateFor = C_NamePlate.GetNamePlateForUnit
			C_NamePlate.GetNamePlateForUnit = function(unit) return plateFor(unit == "nameplate1" and "softinteract" or unit) end
			client.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
			if not case.plateBack then C_NamePlate.GetNamePlateForUnit = function() return nil end end
			for _ = 1, case.frames do client.NextFrame() end
			assert.are.same({}, client.errors)
			assert.are.equal(case.shown, client.sparkle.shown == true)
		end)
	end
end)

describe("the sparkle's size", function()
	local cases = {
		{ name = "holds at its zoom-5 size closer in", zoom = 2, scale = 2.0 * 11.55 / 11 },
		{ name = "is the approved look when the zoom cannot be read", zoom = nil, scale = 2.0 },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client = Load({ picked = HERB_GUID, cursor = HERB_CURSOR })
			GetCameraZoom = function() return case.zoom end
			local scale
			local made = CreateFrame
			CreateFrame = function(...)
				local frame = made(...)
				function frame:SetScale(value) scale = value end
				return frame
			end
			client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
			client.NextFrame()
			CreateFrame = made
			assert.are.same({}, client.errors)
			assert.is_true(math.abs(scale - case.scale) < 1e-6, ("scale %s, want %s"):format(tostring(scale), case.scale))
		end)
	end
end)

describe("the sparkle's size while zooming", function()
	local cases = {
		{ name = "follows a zoom-in key from key down", hook = "MoveViewInStart" },
		{ name = "follows a zoom-out key from key down", hook = "MoveViewOutStart" },
		{ name = "follows a camera still easing when the sparkle shows" },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client = Load({ picked = HERB_GUID, cursor = HERB_CURSOR })
			local follower
			for _, frame in ipairs(client.frames) do
				if frame.scripts.OnUpdate then follower = frame end
			end
			function follower:Show() self.running = true end
			client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
			client.NextFrame()
			local scale
			function client.sparkle:SetScale(value) scale = value end
			-- The camera moves on after the sparkle shows; a hook case starts from a follower at rest.
			GetCameraZoom = function() return 5.55 end
			if case.hook then
				follower.running = false
				assert.is_function(client.hooks[case.hook])
				client.hooks[case.hook]()
			end
			if follower.running then follower.scripts.OnUpdate(follower, 0.02) end
			assert.are.same({}, client.errors)
			assert.is_true(scale ~= nil and math.abs(scale - 2.0) < 1e-6, ("scale %s, want 2"):format(tostring(scale)))
		end)
	end

	-- A zoom out held from close in stopped being followed while the size was still held, and the sparkle stayed too big.
	it("follows a zoom that starts where the size is held", function()
		local client = Load({ picked = HERB_GUID, cursor = HERB_CURSOR })
		local follower
		for _, frame in ipairs(client.frames) do
			if frame.scripts.OnUpdate then follower = frame end
		end
		function follower:Show() self.running = true end
		function follower:Hide() self.running = false end
		local zoom = 0
		GetCameraZoom = function() return zoom end
		client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
		client.NextFrame()
		local scale
		function client.sparkle:SetScale(value) scale = value end
		client.hooks.MoveViewOutStart()
		while zoom < 10 do
			zoom = zoom + 0.5
			if follower.running then follower.scripts.OnUpdate(follower, 0.05) end
		end
		assert.are.same({}, client.errors)
		assert.is_true(scale ~= nil and math.abs(scale - 2.0 * 11.55 / 16) < 1e-6, ("scale %s"):format(tostring(scale)))
	end)
end)

describe("settings the game loads after world entry", function()
	-- Blizzard's keyboard setup then removes every temporary value, which raises no event (Blizzard_Gamepad/Core.lua).
	it("leave the sparkle's settings held", function()
		local client = Load({ options = { holdInteract = true } })
		local mine = { SoftTargetInteract = "1", SoftTargetIconGameObject = "0", SoftTargetInteractRange = "10",
			SoftTargetInteractArc = "0" }
		local cvars = {}
		for name, value in pairs(mine) do cvars[name] = value end
		Keyboard(cvars, mine)
		InCombatLockdown = function() return false end
		client.Fire("PLAYER_ENTERING_WORLD", true, false)
		client.NextFrame()
		for name in pairs(mine) do C_CVar.RemoveTempCVar(name) end
		client.Fire("VARIABLES_LOADED")
		client.NextFrame()
		assert.are.same({}, client.errors)
		assert.are.same({ SoftTargetInteract = "3", SoftTargetIconGameObject = "1", SoftTargetInteractRange = "20",
			SoftTargetInteractArc = "2" }, cvars)
	end)
end)
