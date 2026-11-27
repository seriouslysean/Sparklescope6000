local addonName, ns = ...
local L = ns.L

-- One table drives the chat help and the Commands rows.
ns.commands = {
	{ action = "", description = L["Open the options"], run = function()
		ns.toolkit:OpenOptions(ns.module) -- Settings.OpenToCategory taints the Gamepad UI (docs/standards.md, "Gamepad UI")
	end },
}

function ns.InitSettings()
	local toolkit = ns.toolkit
	local module = toolkit:RegisterModule(addonName, ns.device.class)
	ns.module = module
	toolkit:BuildOptions(module, ns.db, {
		{ heading = L["Sparkles"], place = "features", rows = {
			{ kind = "checkbox", key = "herbs", label = L["Herbs"], default = true, onChange = ns.Refresh,
				tooltip = L["Sparkles on herbs while you know Herbalism."],
				note = L["Sparkles show on what the Interact Key picks, so it needs Enable Interact Key on."] },
			{ kind = "checkbox", key = "ore", label = L["Ore"], default = true, onChange = ns.Refresh,
				tooltip = L["Sparkles on ore while you know Mining."] },
			{ kind = "checkbox", key = "chests", label = L["Chests"], default = true, onChange = ns.Refresh,
				tooltip = L["Sparkles on chests and crates of a kind you have opened before."] },
			{ kind = "checkbox", key = "bobber", label = L["Fishing Bobber"], default = true, onChange = ns.Refresh,
				tooltip = L["Sparkles on your fishing bobber."] },
		} },
	})
	toolkit:RegisterCommands(module, "sparklescope", ns.commands)
	toolkit:FinishModule(module)
end
