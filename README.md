# God Powers for Defilade

[Download on Nexus Mods](https://www.nexusmods.com/defilade/mods/314) · [Changelog](CHANGELOG.md) · [Contribute](CONTRIBUTING.md) · [Report a bug](https://github.com/insecurefarm/defilade-god-powers/issues/new)

<img align="right" width="274" src="docs/god-powers-menu.png" alt="God Powers panel with six conventional blasts and Tactical Nuke selected">

**God Powers** gives you seven strikes in a movable **F7** panel. Breach a wall, bring down a building or call in Defilade’s Sandbox tactical nuke. You can strike anywhere inside the battlefield, including ground hidden by fog of war. No construction, unit selection or supplies are required.

**Single-player only.** The panel and hotkey switch off in multiplayer, including LAN and co-op. Version 0.4.0 was tested in Frontline, Battle Sandbox and RTS.

## Quick controls

- **F7** or **Mods → God Powers** opens the panel.
- Choose a power and **left-click** the battlefield. Aim at a roof or wall to hit a building.
- Click again when the bar refills. Drag the title bar to move the panel.
- **Right-click** to stop aiming. **F7** or **×** closes the panel.

<br clear="right">

## Install

1. Install [Defilade Script Extender and Mod Menu (DefiladeSE)](https://www.nexusmods.com/defilade/mods/3) **v1.3.0 or newer with API v4** for Defilade on Windows. This is the only required mod. Confirm **F9** opens the mod menu, then close the game.
2. Extract the [God Powers mod ZIP](https://www.nexusmods.com/defilade/mods/314?tab=files) beside `Defilade.exe`. To install from this repository, copy just [`mods/defilade_god_power`](mods/defilade_god_power) into the game's `mods` folder. The manifest should end up at `Defilade/mods/defilade_god_power/mod.json`.
3. Launch Defilade, press **F9** and enable **God Powers**. Leave the solo battle process on **Auto** or **One**. Start a solo battle and press **F7**.

To update manually, replace the existing `defilade_god_power` folder with the new one while the game is closed. To uninstall, disable God Powers in **F9** or remove that folder.

## Powers

| Power | Effect |
| --- | --- |
| Precision Blast | Focuses damage within 18 m and can breach a wall. |
| Huge Blast | Deals heavy structural damage within 75 m. |
| Barrage | Hits the cursor first, then four nearby points. Each blast has a 30 m radius. |
| Mega Blast | Covers 135 m and can collapse sections of apartment blocks. |
| Concussive Blast | Causes lighter injuries within 32 m. |
| Shrapnel Blast | Causes heavier injuries within 20 m. |
| Tactical Nuke | Calls Defilade’s native nuclear strike. Allow time for delivery. |

**Friendly fire applies to every power.** Concussive and Shrapnel can kill wounded soldiers. Once Defilade accepts a nuke request, closing the panel won’t recall it.

## Contributing

Bug reports, documentation fixes, tests and code contributions are welcome. For a targeting bug, include the game mode, fog setting, where you clicked and the exact warning. See [CONTRIBUTING.md](CONTRIBUTING.md) for setup, test commands and the pull request checklist.

## Credits and license

Thanks to the Defilade developers, the DefiladeSE team and the players who report issues. The mod is available under the [MIT License](LICENSE). Defilade and DefiladeSE are separate projects.
