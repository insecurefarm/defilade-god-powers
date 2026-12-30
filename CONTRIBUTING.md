# Contributing to God Powers

To report a bug, [open an issue](https://github.com/insecurefarm/defilade-god-powers/issues/new) with the steps to reproduce it, what you expected and what happened. Include the Defilade, DefiladeSE and God Powers versions, the solo mode, and whether the solo battle process was set to Auto or One.

For targeting issues, mention fog of war, the selected power and whether the cursor was on open ground, a roof or a wall. If useful, copy the relevant `[defilade_god_power]` lines from `mods/DefiladeSE/defiladese_runtime.log`. Remove personal paths and account details before posting.

## Start a change

1. Fork the repository and clone your fork. Create a focused branch from `main`.
2. Edit the source in [`mods/defilade_god_power/`](mods/defilade_god_power). The root [Godot project](project.godot) runs the tests. The game loads the mod through DefiladeSE.
3. Add a regression test for a bug fix when possible. If you change a control, power or requirement, update the [player instructions](mods/defilade_god_power/README.txt) and [README](README.md).

| File | Responsibility |
| --- | --- |
| [main.gd](mods/defilade_god_power/main.gd) | Power settings, input, solo checks, targeting and battle actions |
| [panel.gd](mods/defilade_god_power/panel.gd) | Movable panel, selection, input hints and reticle |
| [missile.gd](mods/defilade_god_power/missile.gd) | Conventional projectile models, flight and exhaust |
| [warthog.gd](mods/defilade_god_power/warthog.gd) | Defilade strike jet subclass that selects the A-10 and cannon for this pass |
| [settings.cfg](mods/defilade_god_power/settings.cfg) | Default controls, repeat interval and nuclear delivery |
| [structures.gd](mods/defilade_god_power/structures.gd) | Roof and wall intersections, interior hits and building damage |
| [mod.json](mods/defilade_god_power/mod.json) | DefiladeSE manifest, entry point and battle process |

## Run the tests

Run these PowerShell commands from the repository root. The tests were last run with Godot 4.7.1. Set `$godot` to your Godot console executable if it has a different name or is outside your PATH.

```powershell
$godot = 'Godot_v4.7.1-stable_mono_win64_console.exe'
& $godot --headless --path . --script res://tests/test_buildings.gd
& $godot --headless --path . --script res://tests/test_blast.gd
& $godot --headless --path . --script res://tests/test_delivery.gd
```

These three tests use mock game objects. They exercise building hits, blast effects, nuke inventory and delivery, fog targeting, map boundaries, interrupted barrages and hold-to-fire. Keep the default settings in the mod folder. The delivery test loads [hold.cfg](tests/hold.cfg) for its hold-mode checks.

For the loader test, point `$core` at your installed DefiladeSE folder containing `DefiladeSE.gd` and `DefiladeAPI.gd`. It loads those scripts into a simulated battle and checks the panel, input, multiplayer lockout and reload behavior.

```powershell
$core = 'C:\Games\Defilade\mods\DefiladeSE\core'
& $godot --headless --path . --script res://tests/test_loader.gd -- $core
```

Each test should print `PASS`, return exit code 0 and produce no script errors. The loader test deliberately attempts off-map strikes and an unavailable gun run. Stock Godot lacks Defilade’s native jet and heavy shell scripts, so the tests use stand-ins. Confirm actual flight and impacts in the game.

## Build and try the mod

```powershell
.\package.ps1
```

The script writes `dist/God-Powers-<version>.zip` using the version in `mod.json` and verifies each packaged file against its source. If you add a runtime file, update the file list in [package.ps1](package.ps1) as well.

For panel changes, you can render the menu after packaging. Run `& $godot --path . --script res://tests/preview.gd` in a graphical session. It writes `dist/God-Powers-Menu.png`. Check the preview before updating [the README image](docs/god-powers-menu.png).

Install the ZIP using the [manual installation steps](README.md#install). For gameplay changes, try the relevant cases in a fresh solo battle.

- **Targeting** — In Frontline, strike a point hidden by fog. Check that a target beyond the border is rejected and a roof inside the border is still hittable.
- **Controls** — Press F7, drag the panel and fire twice in quick succession. Try hold mode and check that releasing the button stops new shots. Right-click to disarm and close the panel with ×.
- **Battle actions** — Check that conventional blasts wait for impact and a barrage stops when the battle ends. Verify that Tactical Nuke launches once per click, even in hold mode, and preserves the original supply count.
- **Artillery and air support** — Check that Arty Barrage fires three volleys of four shells on open ground away from the edge. For each faction, confirm an A-10 strafes the target with its cannon and pulls away. Check that holding the mouse button calls each power only once.
- **Nuclear flight** — Try a large map at normal and wide zoom. Watch for a distant launch, no countdown and an airburst after the configured flight time. Check that another launch works after the burst. Try `flight_seconds=0` to check the original delivery.

## Before opening a pull request

- Keep God Powers single-player only. Guard both local input and battle actions, including delayed impacts. Leave multiplayer controls and other mods alone.
- Keep the change focused. Leave out generated ZIPs, logs, local settings, game assets and copies of DefiladeSE.
- Explain what changed, link any relevant issue and list the tests and game modes you tried. Mention any checks you couldn't run. Include a screenshot for visible UI changes.

Open the pull request against [`insecurefarm/defilade-god-powers` on `main`](https://github.com/insecurefarm/defilade-god-powers/pulls).
