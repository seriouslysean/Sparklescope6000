-- Lint for the client's Lua 5.1; embedded libraries are linted by their own authors.
-- `globals` lists the only globals the addon sets; add each game global it reads to `read_globals`.
std = "lua51"
exclude_files = { "Libs/JigBoltgripToolkit", "Libs/AceLocale-3.0", "Libs/AceComm-3.0", "Libs/CallbackHandler-1.0", "Libs/LibStub" }
globals = { "Sparklescope6000DB", "SlashCmdList", "SLASH_BOLTGRIP1", "BINDING_HEADER_JIGBOLTGRIPTOOLKIT" }
max_line_length = false
ignore = { "21./self", "212" }
read_globals = {
	"C_QuestLog", "UnitIsInInteractRange", "UnitIsInteractable", "UnitHasMouseoverHighlight", "UnitWidgetSet",
	"UnitSelectionType", "UnitClassification", "UnitCreatureType", "UnitLevel", "UnitReaction", "IsUnitModelReadyForUI",
	"bit", "ENABLE_INTERACT_TEXT", "HERBALISM", "MINING", "C_Timer", "GetPhysicalScreenSize", "GetCameraZoom", "UnitPosition", "UnitDistanceSquared", "GetServerTime", "C_WorldLootObject", "CanLootUnit", "GetLootSourceInfo", "GetCVar", "UIParent",
	"C_AddOns", "C_CVar", "C_Map", "C_Minimap", "C_NamePlate", "C_Spell", "C_TooltipInfo", "C_VignetteInfo", "CreateFrame",
	"debugprofilestop", "EventUtil", "GENERAL", "GetProfessionInfo", "GetProfessions", "InCombatLockdown", "InputUtil", "IsResting", "issecretvalue", "LibStub",
	"RunNextFrame", "SetUnitCursorTexture", "Settings", "strsplit", "UnitCanAttack", "UnitExists", "UnitGUID", "UnitIsDead",
	"UnitIsGameObject", "UnitIsPlayer", "UnitIsUnit", "UnitName",
}
files["tests"] = { std = "+busted", ignore = { "111", "112", "113", "121", "122", "142", "143", "211" } }
