-- Device Standby: powered devices draw 1/10 of their power (at least 1) while
-- they have nothing to do, and full power again the moment they start working.
--
-- Game facts this relies on (ModTools/Src):
--   CommonLua/Libs/Camp/Buildings/PowerComponent.lua
--     device:CalcPowerConsumption()  what the device asks of the grid; 0 when off
--     device:UpdatePowerElement()    asks again; the game calls it whenever
--                                    `working` or `active` changes
--     Power is in thousandths (1000 = 1 power).
--   CommonLua/Libs/Sim/SimBuilding.lua
--     device.working  on, powered, not broken
--     device.active   working and CanActivate(): a recipe under way, a
--                     researcher at the desk, a turret with a target, ...
--   CommonLua/Core/autorun.lua, classes.lua
--     Mod code runs after the game's classes are defined but before they are
--     built, so PowerComponent etc. are still definitions here. Patching them
--     reaches every powered building. A Lua reload defines them afresh, so
--     nothing gets patched twice.
--
-- A device in standby is still `working`: it can be used, ordered and
-- targeted as usual. Only its draw changes.
--
-- None of the functions added here may Sleep: a save made meanwhile would try
-- to store them.

local DS = rawget(_G, "DeviceStandby")
if not DS then DS = {}; rawset(_G, "DeviceStandby", DS) end

DS.Version = "0.1.0"

DS.Config = DS.Config or {
	divisor = 10,         -- standby draw = normal draw / divisor ...
	min_draw = 1000,      -- ... but at least this (1 power)
	turrets = true,       -- turrets stand by while they have no target
	robot_stations = true, -- robot stations stand by while the robot is parked
}

local POWER = 1000

---------------------------------------------------------------- the rule

-- Is the station's robot out of its station? (SimUnit:SetHolder calls
-- OnExitHolder before it clears robot.holder, so look at the station's list.)
local function robot_out(station)
	local robot = station.robot
	return IsValid(robot) and not robot.under_construction
		and not table.find(station.units or empty_table, robot)
end

-- Does this device have nothing to do right now? Devices whose job never
-- pauses (lights, fridges, heating and cooling, force fields, sensors, sirens,
-- radios, antennas, hydroponics) are never idle.
function DS.is_idle(device)
	if device.IsPowerSwitch then return false end            -- always sensing
	if IsKindOf(device, "FortificationTurret") then
		-- A searchlight is a "turret" that lights the area without a target.
		if IsKindOf(device, "BaseSearchLight") then return false end
		return DS.Config.turrets and not device.active
	end
	if IsKindOf(device, "MedicalBed") then
		-- `active` only means stocked with medicine.
		return not IsValidThread(device.healing_unit_thread)
	end
	if IsKindOf(device, "RobotStationBase") then
		return DS.Config.robot_stations and not robot_out(device)
	end
	-- For the rest `active` means in use. An unpowered device is not active
	-- either, so after a power cut it asks only for standby power, which lets
	-- the grid come back sooner.
	if IsKindOf(device, "ProductionDeviceComponent") and device.off_when_idle
	or IsKindOf(device, "RelaxationDeviceComponent") and device.ManageActiveState
	or IsKindOf(device, "ResearchTerminalBase")
	or IsKindOf(device, "ElevatorBuilding") then
		return not device.active
	end
	return false
end

-- Standby draw for a normal draw, in whole power like the rest of the game's
-- UI, and never more than the normal draw.
function DS.standby_draw(normal)
	local cfg = DS.Config
	local draw = MulDivRound(normal, 1, cfg.divisor * POWER) * POWER
	return Min(normal, Max(cfg.min_draw, draw))
end

---------------------------------------------------------------- patches

local calc_consumption = PowerComponent.CalcPowerConsumption
function PowerComponent:CalcPowerConsumption(...)
	local normal = calc_consumption(self, ...)
	if normal > 0 and DS.is_idle(self) then
		return DS.standby_draw(normal)
	end
	return normal
end

-- Ask the grid again. Does nothing if the draw hasn't changed.
function DS.refresh(device)
	if IsValid(device) and device.IsPowerConsumer and device.power_element then
		device:UpdatePowerElement()
	end
end

-- Medical beds and robot stations don't change `active` when they start or
-- stop working, so refresh them after the methods that do it.
local function refresh_after(class, method)
	local original = class[method]
	class[method] = function(self, ...)
		local result = original(self, ...)
		DS.refresh(self)
		return result
	end
end

refresh_after(MedicalBed, "TryStartHealingUnit")
refresh_after(MedicalBed, "StopHealingUnit")
refresh_after(MedicalBed, "OnObjUpdate")   -- every 5 s: a treatment that ran its course
refresh_after(RobotStationBase, "SetRobot")
refresh_after(RobotStationBase, "CompleteRobotConstruction")

-- Inherited from Holder, so call the parent's (built by the time these run).
function RobotStationBase:OnEnterHolder(unit)
	Building.OnEnterHolder(self, unit)
	DS.refresh(self)
end

function RobotStationBase:OnExitHolder(unit)
	Building.OnExitHolder(self, unit)
	DS.refresh(self)
end

---------------------------------------------------------------- options, saves

function DS.read_options()
	local options = rawget(_G, "CurrentModOptions")
	if type(options) ~= "table" then return end
	if options.Turrets ~= nil then DS.Config.turrets = options.Turrets end
	if options.RobotStations ~= nil then DS.Config.robot_stations = options.RobotStations end
end

function DS.refresh_all()
	for _, player in ipairs(rawget(_G, "Players") or empty_table) do
		for _, device in ipairs(player.labels.PowerComponents or empty_table) do
			DS.refresh(device)
		end
	end
end

-- A save stores each device's draw, so apply standby to a save made without
-- the mod (and when the mod is switched on in a running game).
function OnMsg.LoadGame() DS.refresh_all() end

function OnMsg.ModsReloaded()
	DS.read_options()
	DS.refresh_all()
end

function OnMsg.ApplyModOptions(id)
	if id == "DeviceStandby" then
		DS.read_options()
		DS.refresh_all()
	end
end
