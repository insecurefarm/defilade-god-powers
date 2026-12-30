# God Powers for Defilade

[Download on Nexus Mods](https://www.nexusmods.com/defilade/mods/314) · [Changelog](CHANGELOG.md) · [Contribute](CONTRIBUTING.md) · [Report a bug](https://github.com/insecurefarm/defilade-god-powers/issues/new)

<img align="right" width="274" src="docs/god-powers-menu.png" alt="F7 panel with nine powers including Arty Barrage and Warthog Gun Run">

**God Powers** gives you nine strikes in a movable **F7** panel. You can strike anywhere inside the battlefield, including ground hidden by fog of war. No construction, unit selection or supplies are required.

**New in 0.6.0** · Drop three volleys of heavy artillery or send an A-10 Warthog on a cannon pass. Zoom out to follow the aircraft as it approaches from your team’s side.

**Single-player only.** The panel and hotkey switch off in multiplayer, including LAN and co-op. All nine powers were tested in a solo RTS battle with Defilade v0.1.283 and DefiladeSE v1.3.2.

## Quick controls

- **F7** or **Mods → God Powers** opens the panel.
- Choose a power and **left-click** the battlefield. Aim at a roof or wall to hit a building.
- Click again immediately for another conventional strike. Drag the title bar to move the panel.
- **Right-click** to stop aiming. **F7** or **×** closes the panel.

<br clear="right">

## Install

1. Install [Defilade Script Extender and Mod Menu (DefiladeSE)](https://www.nexusmods.com/defilade/mods/3) **v1.3.0 or newer with API v4** for Defilade on Windows. This is the only required mod. Confirm **F9** opens the mod menu, then close the game.
2. Extract the [God Powers mod ZIP](https://www.nexusmods.com/defilade/mods/314?tab=files) beside `Defilade.exe`. To install from this repository, copy just [`mods/defilade_god_power`](mods/defilade_god_power) into the game's `mods` folder. The manifest should end up at `Defilade/mods/defilade_god_power/mod.json`.
3. Launch Defilade, press **F9** and enable **God Powers**. Leave the solo battle process on **Auto** or **One**. Start a solo battle and press **F7**.

To update manually, save a copy of any customized `settings.cfg`, replace the existing `defilade_god_power` folder while the game is closed, then reapply your settings. To uninstall, disable God Powers in **F9** or remove that folder.

## Click, hold and nuclear flight

Edit [`mods/defilade_god_power/settings.cfg`](mods/defilade_god_power/settings.cfg) in your game folder. Save the file, then use **Reload Mods** in **F9** or restart Defilade.

| Setting | Default | How to change it |
| --- | --- | --- |
| `activation` | `"click"` | Set to `"hold"` to repeat any of the first six powers until you release the mouse button. |
| `repeat_ms` | `150` | Set the interval between shots in hold mode from 50 to 2,000 milliseconds. Each Barrage fires a full salvo. |
| `flight_seconds` | `7.0` | Choose 5 to 10 seconds of game time from click to airburst. Set to `0` for Defilade’s original delivery. |
| `launch_distance` | `220.0` | Set the preferred distance in metres. Small maps can shorten the approach. |

**Arty Barrage, Warthog Gun Run and Tactical Nuke each take one click per request**, even in hold mode. Closing the panel won’t recall a strike.

The tactical missile launches immediately with no countdown. You can call another after the burst. Game builds without the required missile support use the original delivery.

## Powers

| Power | Effect |
| --- | --- |
| Precision Blast | Focuses damage within 18 m and can breach a wall. |
| Huge Blast | Deals heavy structural damage within 75 m. |
| Barrage | Hits the cursor first, then four nearby points. Each blast has a 30 m radius. |
| Mega Blast | Covers 135 m and can collapse sections of apartment blocks. |
| Concussive Blast | Causes lighter injuries within 32 m. |
| Shrapnel Blast | Causes heavier injuries within 20 m. |
| Arty Barrage | Fires three volleys of four heavy shells. The first aims at the cursor, the rest spread up to 40 m around it. Off-map targets are skipped. |
| Warthog Gun Run | Calls an A-10 for either faction. It uses its cannon even against armour. Air defences can engage it. |
| Tactical Nuke | Launches Defilade’s native missile for an airburst over the target. |

**Friendly fire applies to every power.** Concussive and Shrapnel can kill wounded soldiers.

The first six powers explode on impact. Each missile or finned bomb takes 0.23 to 0.52 seconds to reach its target. The original five-hit Barrage launches its rounds 0.10 seconds apart.

![The six conventional projectiles and their flight times](docs/projectiles.png)

## Contributing

Bug reports, documentation fixes, tests and code contributions are welcome. For a targeting bug, include the game mode, fog setting, where you clicked and the exact warning. See [CONTRIBUTING.md](CONTRIBUTING.md) for setup, test commands and the pull request checklist.

## Credits and license

Thanks to **Apollocreed123** for the original hold-to-fire feature and falling missile animation, and to **GhostWarrior670** for reporting the Frontline targeting issue. Thanks also to the Defilade developers, the DefiladeSE team and everyone who reports issues.

God Powers is available under the [MIT License](LICENSE). Defilade and DefiladeSE are separate projects.
