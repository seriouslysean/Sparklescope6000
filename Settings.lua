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
		{ heading = GENERAL, place = "features", rows = {
			{ kind = "checkbox", key = "enabled", label = L["Enable Sparklescope 6000"], default = true,
				tooltip = L["Turns Sparklescope 6000 on or off."] },
		} },
	})
	toolkit:RegisterCommands(module, "sparklescope", ns.commands)
	toolkit:FinishModule(module)
end
