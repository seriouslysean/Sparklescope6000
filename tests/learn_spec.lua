-- The sparkle and chest learning, against the addon's real files on the kit's stand-in client. Run by
-- scripts/check (busted). Bugs guarded:
-- 1. The sparkle errored before it first showed: it called actor:SetScript, which model scene actors lack
--    in this client.
-- 3. A quest crate (Flintfire's Shipment), whose loot is only quest items, was learned as a chest, so
--    quest objects sparkled.
-- 2. Loot from a bag item opened while the Interact Key had a chair picked taught the chair as a chest, so
--    chairs sparkled (fixed by reading isFromItem and the loot's own source).
-- 4. Options were saved for the account, so turning Chests off on one character turned it off on all of them
--    (toolkit decision 0090).
-- 6. Share My Finds off in the new character's start turned the account's off at each new character's login (0103).
local it, describe, assert = it, describe, assert
setfenv(1, getfenv(0))

local ADDON = "Sparklescope6000"
local CHEST_GUID = "GameObject-0-1-0-0-2852-0000000001" -- Solid Chest, seen in game
local BAG_ITEM_GUID = "Item-0-0-0-0-0-0000000002"
local INTERACT = "Cursor Crosshair_Interact_64"
local HERB_GUID = "GameObject-0-1-0-0-1618-0000000003" -- Peacebloom
local HERB_CURSOR = "Cursor Crosshair_GatherHerbs_64"
local HERBALISM = 182
local FILES = { "Libs/LibStub/LibStub.lua", "Libs/CallbackHandler-1.0/CallbackHandler-1.0.lua",
	"Libs/AceComm-3.0/ChatThrottleLib.lua", "Libs/AceComm-3.0/AceComm-3.0.lua", "Libs/AceLocale-3.0/AceLocale-3.0.lua",
	"Libs/JigBoltgripToolkit/JigBoltgripToolkit.lua", "Libs/JigBoltgripToolkit/Work.lua",
	"Locales/enUS.lua", "Core.lua", "Voice.lua", "Data/Chests.lua", "Finds.lua", "Sparkles.lua", "Settings.lua" }

-- One fresh client and addon per case, with the picked object, its cursor and the loot's source.
local function Load(state)
	-- A fresh save per case, as for a new player, unless the case brings the account's or the character's.
	rawset(_G, ADDON .. "DB", state.account)
	rawset(_G, ADDON .. "CharDB", state.character)
	local client = dofile("Libs/JigBoltgripToolkit/tests/stubs.lua")
	client.unset[ADDON .. "DB"], client.unset[ADDON .. "CharDB"] = state.account == nil, state.character == nil
	client.unset.ChatThrottleLib = true
	UnitGUID = function(unit) return unit == "softinteract" and state.picked or nil end
	GetLootSourceInfo = function() return state.source end
	GetNumLootItems = function() return #(state.loot or { false }) end
	GetLootSlotInfo = function(slot)
		return nil, nil, 1, nil, 1, false, (state.loot or { false })[slot]
	end
	SetUnitCursorTexture = function(texture)
		rawset(texture, "GetTexture", function() return state.cursor end)
		return true
	end
	GetCameraZoom = function() return 15 end -- the size follows a number, not a stand-in table
	GetProfessions = function() return 1 end
	GetProfessionInfo = function() return nil, nil, nil, nil, nil, nil, HERBALISM end
	local plate = CreateFrame("Frame")
	C_NamePlate = { GetNamePlateForUnit = function(unit) return unit == "softinteract" and state.picked and plate or nil end }
	-- The sparkle is the only model scene; its Show is what the player sees.
	local made = CreateFrame
	CreateFrame = function(kind, ...)
		local frame = made(kind, ...)
		if kind == "ModelScene" then
			client.sparkle = frame
			function frame:Show() self.shown = true end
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
		{ name = "loot from a bag item teaches nothing", fromItem = true, source = CHEST_GUID, learned = false },
		{ name = "loot whose source is not the pick teaches nothing", fromItem = false, source = BAG_ITEM_GUID,
			learned = false },
		{ name = "loot of only quest items teaches nothing", fromItem = false, source = CHEST_GUID,
			loot = { true, true }, learned = false },
		{ name = "a quest item beside other loot still teaches the chest", fromItem = false, source = CHEST_GUID,
			loot = { true, false }, learned = true },
	}
	for _, case in ipairs(cases) do
		it(case.name, function()
			local client, ns = Load({ picked = CHEST_GUID, cursor = INTERACT, source = case.source, loot = case.loot })
			client.Fire("LOOT_OPENED", false, case.fromItem)
			assert.are.same({}, client.errors)
			assert.are.equal(case.learned, ns.account.found.chests[2852] ~= nil)
		end)
	end
end)

-- 5. Quest loot from another source, opened while a learned chest was the pick, erased that chest, and a chest
--    forgotten for holding only quest items was still sent to peers until the next login.
describe("chest forgetting", function()
	local function Opened(source)
		local state = { picked = CHEST_GUID, cursor = INTERACT, source = CHEST_GUID }
		local client, ns = Load(state)
		client.Fire("LOOT_OPENED", false, false)
		state.source, state.loot = source, { true }
		client.Fire("LOOT_OPENED", false, false)
		assert.are.same({}, client.errors)
		return ns
	end
	it("keeps a learned chest when quest loot comes from another source", function()
		assert.is_truthy(Opened(BAG_ITEM_GUID).account.found.chests[2852])
	end)
	it("forgets a chest whose own loot is only quest items, and stops sending it", function()
		local ns = Opened(CHEST_GUID)
		assert.is_nil(ns.account.found.chests[2852])
		assert.are.same({}, (ns.share:Since(0, 64)))
	end)
end)

describe("the sparkle", function()
	it("shows on a picked herb for a herbalist", function()
		local client = Load({ picked = HERB_GUID, cursor = HERB_CURSOR })
		client.Fire("PLAYER_SOFT_INTERACT_CHANGED")
		assert.are.same({}, client.errors)
		assert.are.same({}, client.standInLimits)
		assert.is_true(client.sparkle and client.sparkle.shown)
	end)
end)

describe("saved options", function()
	local function oldAccount()
		return { schema = 3, chests = false, shareFinds = false, found = { chests = { [2852] = { t = 1 } } },
			platesTold = true }
	end

	it("start a new character from the account's options and leave the data on the account", function()
		local account = oldAccount()
		local _, ns = Load({ account = account })
		assert.is_false(ns.db.chests)
		assert.is_false(account.shareFinds)
		assert.is_nil(account.chests)
		assert.is_not_nil(ns.account.found.chests[2852])
		assert.is_true(ns.account.platesTold)
	end)

	it("keep a character's own options apart from the account's", function()
		local _, ns = Load({ account = oldAccount(), character = { schema = 4, chests = true } })
		assert.is_true(ns.db.chests)
	end)

	it("do not turn Share My Finds off again at a new character's first login", function()
		local account = { schema = 5, newCharacter = { chests = false, shareFinds = false } }
		local _, ns = Load({ account = account })
		assert.is_false(ns.toolkit:SharesFinds(ns.module))
		account.shareFinds = true
		_, ns = Load({ account = account })
		assert.is_true(ns.toolkit:SharesFinds(ns.module))
	end)
end)
