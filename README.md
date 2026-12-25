# SAD Device Standby

**Device Standby**, a *Stranded: Alien Dawn* mod. Powered devices with nothing to do
draw 1/10 of their normal power (rounded to whole power, at least 1), and return to full
power the moment they start working.

## What goes into standby

| Device | Full power while | Normal → standby |
|---|---|---|
| Electric stove, soldering workbench | a recipe is under way | 10 → 1 |
| Electric furnace, material fabricator | a recipe is under way | 30 → 3 |
| 3D printer, food fabricator | a recipe is under way | 20 → 2 |
| Advanced research desk | someone is researching | 20 → 2 |
| Arcade game, VR set | in use | 5 → 1 |
| Elevator | moving | 10 → 1 |
| Turrets: laser / machine gun / missile, flak | they have a target | 50 → 5 / 40 → 4 / 30 → 3 |
| Medical bed (Robots DLC) | treating someone | 25 → 3 |
| Robot and drone stations | the robot is out of the station | 10 → 1, 20 → 2 |

Devices whose job never pauses always draw full power: lights, searchlights, fridges and
freezers, heaters, fans and air conditioners, force fields, motion sensors, sirens,
hydroponics, orbital radio and antennas, and the military wonder.

A device in standby still works normally: survivors use it and turrets spot enemies as
usual. Its info panel shows the draw as, for example, 2/20.

**Plan for the peak.** When an attack comes, every turret with a target goes to full power
at once. As in the unmodded game, a grid that can't supply its demand shuts down.

## Mod options

| Option | Default |
|---|---|
| Turrets use standby | on |
| Robot stations use standby | on |

## Install

Copy `mod/DeviceStandby` into the game's Mods folder, then enable **Device Standby** in the
in-game Mod Manager. It's safe to add to or remove from an existing save.

```powershell
Copy-Item -Recurse -Force "mod\DeviceStandby" "$env:APPDATA\Stranded - Alien Dawn\Mods\"
```

The Workshop preview is `mod/DeviceStandby/Images/Preview.jpg` (1024×1024, under Steam's
1 MB limit). Its full-size source is `art/preview-source.png`, which is not shipped.

## How it works

The game already tracks whether a device is `active` (doing its job) as well as `working`
(on and powered), and recalculates its draw when either changes. `Code/DeviceStandby.lua`
wraps `PowerComponent:CalcPowerConsumption` to return the standby draw for idle devices.
Medical beds and robot stations don't report being idle that way, so the mod also
refreshes them when a treatment or the robot starts or stops. There is no polling loop.

## Tests

The tests run the mod inside the game's own Lua (class builder, power grid, device
classes), read from the installed game's `ModTools/Src`. If it's not in the default Steam
folder, set `SAD_GAME_SRC`. Without the game they are skipped.

```powershell
python -m venv .venv
.venv\Scripts\pip install -e .[dev]
.venv\Scripts\python -m pytest
```

## License

MIT. See [LICENSE](LICENSE).
