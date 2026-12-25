return PlaceObj('ModDef', {
	'title', "Device Standby",
	'description', "Powered devices go into standby when they have nothing to do, drawing 1/10 of their normal power (at least 1). They return to full power the moment they start working.\n\nStandby applies to: stoves, furnaces, workbenches, 3D printers and fabricators with no recipe under way; research desks with nobody at them; arcade games and VR sets not in use; elevators not moving; medical beds not treating anyone; turrets with no target; robot and drone stations whose robot is parked.\n\nDevices that work all the time are unchanged: lights, fridges, heating and cooling, force fields, sensors, sirens, hydroponics, radios and antennas.\n\nPlan for the peak: when an attack comes, all turrets that find a target go to full power together, and if the grid can't supply that it shuts down as usual. Standby for turrets and robot stations can be turned off in the mod options.\n\nSafe to add to or remove from an existing save. No other mods needed.",
	'image', "Mod/DeviceStandby/Images/Preview.jpg",
	'last_changes', "v0.1: First version.",
	'id', "DeviceStandby",
	'author', "VenomsLust",
	'version_minor', 1,
	'version', 1,
	'lua_revision', 233360,
	'saved_with_revision', 373414,
	'code', {
		"Code/DeviceStandby.lua",
	},
	'has_options', true,
	'TagGameplay', true,
})
