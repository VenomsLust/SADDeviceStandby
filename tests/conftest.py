"""Loads the mod into the game's own Lua (read from the installed game's
ModTools/Src, never copied here), the way the game does: game classes defined,
mod code run in a mod sandbox, classes built. Set SAD_GAME_SRC if the game is
installed elsewhere; without the game the tests are skipped."""

import os
from pathlib import Path

import pytest

lupa = pytest.importorskip("lupa.lua54")

HERE = Path(__file__).resolve().parent
MOD = HERE.parent / "mod" / "DeviceStandby"
SRC = Path(os.environ.get(
    "SAD_GAME_SRC",
    r"C:\Program Files (x86)\Steam\steamapps\common\Stranded Alien Dawn\ModTools\Src"))

CAMP = "CommonLua/Libs/Camp/"
GAME_FILES = [
    "CommonLua/Libs/Sim/Holder.lua",
    "CommonLua/Libs/Sim/SimBuilding.lua",
    "CommonLua/Classes/FluidGrid.lua",
    CAMP + "PowerGrid.lua",
    CAMP + "Buildings/PowerComponent.lua",
    CAMP + "Buildings/ProductionDeviceComponent.lua",
    CAMP + "Buildings/RelaxationDeviceComponent.lua",
    CAMP + "Buildings/SensorComponent.lua",
    CAMP + "Buildings/Elevator.lua",
    CAMP + "Research.lua",
    "Lua/Buildings/CombatBuilding.lua",
    "Lua/Buildings/BaseSearchLight.lua",
    "Lua/Buildings/RobotStationBase.lua",
    "Lua/Quadcopter.lua",
    "Lua/UnitComponents/UnitMedicalBed.lua",
    "DLC/Robots/Code/HumanoidRobot.lua",
]
DEVICES = ["Lua/BuildingCompositeDef/" + d for d in (
    "Printer3D", "CookStove_Electric", "AdvancedResearchDesk", "ArcadeGame", "Elevator_Carbon",
    "Turret_MachineGun", "Turret_Laser", "Turret_MissileLauncher", "SearchLight", "Fridge", "AirConditioner",
    "WallLamp_Electric", "InfraredDetector", "RobotStationDeliveryDrone",
)] + ["DLC/Robots/Code/BuildingCompositeDef/" + d for d in ("Bed_Medical", "RobotStationChef")]

# Like CommonLua/Classes/Mod.lua LuaModEnv: undefined globals are errors.
SANDBOX = """
function make_mod_env()
  local G, env = _G, {}
  env._G = env
  env.rawget = function(t, k)
    local v = rawget(t, k)
    if rawequal(t, env) and v == nil then return rawget(G, k) end
    return v
  end
  env.CurrentModOptions = { Turrets = true, RobotStations = true }
  local hidden = { math = true, io = true, load = true, debug = true }
  return setmetatable(env, {
    __index = function(_, k)
      local v = not hidden[k] and rawget(G, k) or nil
      if v == nil then error("undefined global " .. tostring(k), 2) end
      return v
    end,
    __newindex = function(_, k, v) error("new global " .. tostring(k), 2) end,
  })
end
"""

# Building, minus everything that needs a map.
BUILDING = """
define_base_classes()
DefineClass.Building = { __parents = { "TestDevice", "SimBuilding" } }
DefineClass.BaseBed = { __parents = { "Building" } }
DefineClass.AnimatedTextureBuilding = { __parents = { "Building" } }
DefineClass.AirConditionerBase = { __parents = { "Building" } }
function BaseBed:GetOccupant() return self.occupant end
"""

# Side effects that need a map, units or resources, and have no say in power.
NO_MAP = """
FluidGrid.UpdateVisuals = empty_func
ProductionDeviceComponent.TrySelectRecipe = empty_func
ProductionDeviceComponent.TryInterrupt = empty_func
ProductionDeviceComponent.InterruptProduction = empty_func
ResearchTerminalBase.ConnectToResearchCenter = empty_func
ResearchTerminalBase.InterruptResearch = empty_func
for _, name in ipairs{ "UpdateTunnel", "TrySetCommand", "SetDefaultOrientation", "SetAngles",
    "TryIssueRebuildWorkerOrder", "PerformSensorCheck", "UpdateResPolicies" } do
  TestDevice[name] = empty_func
end
RobotStationBase.TryIssueRebuildWorkerOrder = empty_func
SensorComponent.UpdateIndicatorState = empty_func
MedicalBed.GetResAvailable = function() return 1000 end   -- stocked with medicine
"""

WORLD = """
Loading = false
-- A grid with `supply` power (whole units), and devices connected to it.
function new_grid(supply)
  local grid = PowerGrid:new()
  local source = TestDevice:new()
  source.OnProduce = empty_func
  source.SetConsumption = empty_func
  grid:AddElement(NewFluidProducer(source, supply * 1000))
  grid.source = grid.producers[1]
  return grid
end
Players = { { labels = { PowerComponents = {} } } }
function place(class, grid)
  local d = g_Classes[class]:new{ player = Players[1], power_log = {} }
  d:UpdatePowerElement()
  grid:AddElement(d.power_element)
  table.insert(Players[1].labels.PowerComponents, d)
  d:UpdateWorking()
  advance(100)
  return d
end
function asks(d) return d.power_element.consumption / 1000 end
function gets(d) return d.power_element.current_consumption / 1000 end
"""


@pytest.fixture
def game():
    """game(with_mod=True) -> the Lua runtime with every class built."""
    if not SRC.is_dir():
        pytest.skip("game sources not found; set SAD_GAME_SRC")

    def start(with_mod=True):
        rt = lupa.LuaRuntime(unpack_returned_tuples=True)
        load = rt.eval("""function(code, name, env)
          local f, err = load(code, '@' .. name, 't', env or _G)
          if not f then error(err) end
          return f()
        end""")

        def game_file(rel):
            load((SRC / rel).read_text(encoding="utf-8-sig"), rel)

        rt.execute((HERE / "engine.lua").read_text(encoding="utf-8"))
        rt.execute(SANDBOX)
        rt.execute("use_holes()")
        game_file("CommonLua/Core/classes.lua")
        rt.execute(BUILDING)
        for f in GAME_FILES:
            game_file(f)
        rt.execute(NO_MAP)
        for f in DEVICES:
            game_file(f + ".generated.lua")
        rt.execute("stop_holes()")
        if with_mod:
            env = rt.eval("make_mod_env()")
            load((MOD / "Code/DeviceStandby.lua").read_text(encoding="utf-8"), "DeviceStandby.lua", env)
            rt.globals().DS = env.DeviceStandby
        rt.execute("use_holes(); Msg('Autorun'); stop_holes()")
        rt.execute(WORLD)
        return rt

    return start
