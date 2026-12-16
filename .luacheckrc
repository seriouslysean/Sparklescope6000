-- Lint for the client's Lua 5.1; embedded libraries are linted by their own authors.
-- `globals` lists the only globals the addon sets; add each game global it reads to `read_globals`.
std = "lua51"
exclude_files = { ".claude", "Libs/JigBoltgripToolkit", "Libs/AceLocale-3.0", "Libs/AceComm-3.0", "Libs/CallbackHandler-1.0", "Libs/LibStub" }
globals = { "Sparklescope6000DB", "Sparklescope6000CharDB" }
max_line_length = false
ignore = { "21./self", "212" }
read_globals = {
	"Settings",
	"ENABLE_INTERACT_TEXT", "HERBALISM", "MINING", "C_Timer", "GetPhysicalScreenSize", "GetCameraZoom", "GetPlayerFacing", "hooksecurefunc", "GetLootSourceInfo", "GetNumLootItems", "GetLootSlotInfo", "GetLootSlotLink", "GetCVar", "UIParent",
	"C_CVar", "C_Item", "C_NamePlate", "CreateFrame",
	"debugprofilestop", "Enum", "EventUtil", "GetProfessionInfo", "GetProfessions", "InCombatLockdown", "LibStub",
	"SetUnitCursorTexture", "UnitCanAttack", "UnitExists", "UnitGUID", "UnitIsDead",
	"UnitIsGameObject", "UnitIsPlayer", "UnitIsUnit", "UnitName", "UnitIsInteractable", "UnitHasMouseoverHighlight", "UnitNameplateShowsWidgetsOnly", "UnitWidgetSet", "IsInInstance", "IsMounted", "IsFlying", "UnitOnTaxi",
}
files["tests"] = { std = "+busted", ignore = { "111", "112", "113", "121", "122", "142", "143", "211" } }

-- Natives the client's documentation and Blizzard's own code do not name (toolkit rules, "Tests").
-- undocumented: GetCameraZoom, the camera zoom is read from it in play (Sparkles.lua; the "camera zoomed" log lines)
-- undocumented: GetLootSourceInfo, an opened loot window's source is read from it in play (Sparkles.lua, which learns a chest only from its own loot; Troubleshooting.lua, the "loot opened" log lines)
