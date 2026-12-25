return {
PlaceObj('ModItemCode', {
	'name', "DeviceStandby",
	'CodeFileName', "Code/DeviceStandby.lua",
}),
PlaceObj('ModItemOptionToggle', {
	'name', "Turrets",
	'DisplayName', "Turrets use standby",
	'Help', "Turrets draw standby power until they have a target. They all go to full power when an attack comes, so keep enough batteries or generators for that. Turn off to keep turrets at full power.",
	'DefaultValue', true,
}),
PlaceObj('ModItemOptionToggle', {
	'name', "RobotStations",
	'DisplayName', "Robot stations use standby",
	'Help', "Robot and drone stations draw standby power while their robot is parked in the station.",
	'DefaultValue', true,
}),
}
