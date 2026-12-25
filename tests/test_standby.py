import pytest


def draw(rt, dev):
    """(what the device asks for, what it gets), in power."""
    rt.execute("advance(100)")
    g = rt.globals()
    return g.asks(g[dev]), g.gets(g[dev])


def world(rt, supply=1000, **devices):
    rt.execute(f"grid = new_grid({supply})")
    for name, cls in devices.items():
        rt.execute(f"{name} = place('{cls}', grid)")


@pytest.mark.parametrize("normal, standby", [
    (100, 10), (50, 5), (30, 3), (25, 3), (16, 2), (10, 1), (5, 1), (2, 1), (1, 1)])
def test_standby_draw(game, normal, standby):
    rt = game()
    assert rt.eval(f"DS.standby_draw({normal * 1000})") == standby * 1000


# device, how it starts working, how it stops, normal, standby
CASES = [
    ("Printer3D", "d.working_on_recipe = true d:UpdateWorking()",
     "d.working_on_recipe = nil d:UpdateWorking()", 20, 2),
    ("CookStove_Electric", "d.working_on_recipe = true d:UpdateWorking()",
     "d.working_on_recipe = nil d:UpdateWorking()", 10, 1),
    ("AdvancedResearchDesk", "d.assigned_unit = {} d:UpdateWorking()",
     "d.assigned_unit = nil d:UpdateWorking()", 20, 2),
    ("Elevator_Carbon", "d.lifting = true d:UpdateWorking()",
     "d.lifting = nil d:UpdateWorking()", 10, 1),
    ("Turret_MachineGun", "d.attack_target = {} d:UpdateWorking()",
     "d.attack_target = nil d:UpdateWorking()", 40, 4),
    ("Turret_Laser", "d.attack_target = {} d:UpdateWorking()",
     "d.attack_target = nil d:UpdateWorking()", 50, 5),
]


@pytest.mark.parametrize("cls, start, stop, normal, standby", CASES, ids=[c[0] for c in CASES])
def test_standby_until_working(game, cls, start, stop, normal, standby):
    rt = game()
    world(rt, d=cls)
    assert draw(rt, "d") == (standby, standby)
    assert rt.eval("d.working") is True       # still usable
    rt.execute(start)
    assert draw(rt, "d") == (normal, normal)
    rt.execute(stop)
    assert draw(rt, "d") == (standby, standby)


def test_arcade_game_in_use(game):
    rt = game()
    world(rt, d="ArcadeGame")
    assert draw(rt, "d") == (1, 1)
    rt.execute("""
      d.GetAssociatedRelaxationRoutines = function() return { { id = "Play" } } end
      d.units = { { relaxation_routine = "Play", TrySetCommand = empty_func } }
      d:OnRelaxationStart()""")
    assert draw(rt, "d") == (5, 5)


@pytest.mark.parametrize("cls, normal", [
    ("SearchLight", 6), ("Fridge", 8), ("AirConditioner", 16), ("WallLamp_Electric", 1), ("InfraredDetector", 6)])
def test_always_on_devices_keep_full_power(game, cls, normal):
    rt = game()
    world(rt, d=cls)
    assert draw(rt, "d") == (normal, normal)


def test_medical_bed_works_only_while_treating(game):
    rt = game()
    world(rt, d="Bed_Medical")
    assert draw(rt, "d") == (3, 3)
    rt.execute("""
      patient = { IsInBed = return_true, IsBeingHealed = empty_func }
      d.HealPatient = function() Sleep(20000) end
      d:TryStartHealingUnit(patient)""")
    assert draw(rt, "d") == (25, 25)
    rt.execute("advance(20000)")              # the treatment runs its course
    rt.execute("d:OnObjUpdate()")             # the game calls this every 5 s
    assert draw(rt, "d") == (3, 3)
    # An interrupted treatment ends at once.
    rt.execute("d.healing_unit_thread = nil d:TryStartHealingUnit(patient)")
    assert draw(rt, "d") == (25, 25)
    rt.execute("d.FinalizeHealPatient = empty_func d:StopHealingUnit(patient)")
    assert draw(rt, "d") == (3, 3)


@pytest.mark.parametrize("cls", ["RobotStationDeliveryDrone", "RobotStationChef"])
def test_robot_station_works_while_robot_is_out(game, cls):
    rt = game()
    world(rt, d=cls)
    assert draw(rt, "d") == (1, 1)            # no robot yet
    rt.execute("""
      robot = setmetatable({ __valid = true }, { __index = function() return empty_func end })
      robot.under_construction = false
      d:SetRobot(robot)""")
    assert draw(rt, "d") == (10, 10)
    rt.execute("d:OnEnterHolder(robot)")
    assert draw(rt, "d") == (1, 1)
    rt.execute("d:OnExitHolder(robot)")
    assert draw(rt, "d") == (10, 10)


def test_switched_off_device_draws_nothing(game):
    rt = game()
    world(rt, d="Printer3D")
    rt.execute("d.on = false d:OnTurnOnOff(false)")
    assert draw(rt, "d")[0] == 0


def test_options_apply_at_once(game):
    rt = game()
    world(rt, turret="Turret_Laser", station="RobotStationChef", printer="Printer3D")
    rt.execute("DS.Config.turrets = false DS.refresh_all()")
    assert draw(rt, "turret") == (50, 50)
    assert draw(rt, "printer") == (2, 2)
    # The game re-reads the player's options and says so.
    rt.execute("Msg('ApplyModOptions', 'DeviceStandby')")
    assert draw(rt, "turret") == (5, 5)


def test_loading_a_save_made_without_the_mod(game):
    rt = game()
    world(rt, d="Printer3D")
    rt.execute("d.power_element:SetConsumption(20000)")
    assert draw(rt, "d") == (20, 20)
    rt.execute("Msg('LoadGame')")
    assert draw(rt, "d") == (2, 2)


def test_grid_carries_more_devices_in_standby(game):
    """Three 20-power printers on a 30-power grid."""
    printers = {"a": "Printer3D", "b": "Printer3D", "c": "Printer3D"}
    vanilla = game(with_mod=False)
    world(vanilla, supply=30, **printers)
    assert draw(vanilla, "a") == (20, 0)      # overloaded: everything is off
    rt = game()
    world(rt, supply=30, **printers)
    assert [draw(rt, p) for p in "abc"] == [(2, 2)] * 3
    rt.execute("a.working_on_recipe = true a:UpdateWorking()")
    assert [draw(rt, p) for p in "abc"] == [(20, 20), (2, 2), (2, 2)]


def test_overload_shuts_down_then_recovers(game):
    """Too many turrets firing trips the grid; it comes back when they stop."""
    rt = game()
    world(rt, supply=60, a="Turret_Laser", b="Turret_Laser")
    rt.execute("a.attack_target = {} a:UpdateWorking()")
    assert draw(rt, "a") == (50, 50)
    rt.execute("b.attack_target = {} b:UpdateWorking()")
    assert draw(rt, "a")[1] == 0 and draw(rt, "b")[1] == 0
    rt.execute("a.attack_target = nil b.attack_target = nil a:UpdateWorking() b:UpdateWorking()")
    rt.execute("advance(25000)")
    assert draw(rt, "a") == (5, 5) and draw(rt, "b") == (5, 5)
