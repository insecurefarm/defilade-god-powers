GOD POWERS                                                     v0.6.0
Defilade  |  Single-player  |  Windows

REQUIREMENTS
Defilade and Defilade Script Extender and Mod Menu (DefiladeSE).
Requires DefiladeSE v1.3.0 or later (API v4). No other mods are required.
https://www.nexusmods.com/defilade/mods/3

QUICK START
In a solo battle, press F7 or choose Mods > God Powers. Pick a blast and
left-click the battlefield. Each press fires once by default. Right-click
to stop targeting. Drag the title bar to move the panel. Press F7 or click
X to close it. No construction, unit selection, supplies or friendly-unit
line of sight are needed. Frontline mode supports clicks through fog of war
when the click is inside the active battlefield.

CLICK OR HOLD
Edit mods/defilade_god_power/settings.cfg in a text editor. Save it, then
use Reload Mods in F9 or restart Defilade.

  activation="click"    Fire once per press. No wait between clicks.
  activation="hold"     Fire immediately and repeat at the cursor.
  repeat_ms=150         Time between repeats in milliseconds (50 to 2000).

Keep one activation line. If the file or mode is invalid, click is used.
In hold mode, release the left button to stop firing. A Barrage is one
five-shot salvo per activation. Increase repeat_ms if salvos overlap too
much. Arty Barrage, Warthog Gun Run and Tactical Nuke always take one
click per request. Disarming the cursor does not recall a strike.

BLASTS
  Precision Blast     18 m    Localized impact and wall damage
  Huge Blast          75 m    Heavy structural damage
  Barrage           5 hits    Five 30 m blasts, starting at the cursor
  Mega Blast         135 m    Wide-area destruction
  Concussive Blast    32 m    Lighter injuries across a wider area
  Shrapnel Blast      20 m    Stronger injuries at closer range
  Arty Barrage   12 shells    Three volleys of heavy artillery
  Warthog Gun Run     A-10    One cannon pass over the selected point
  Tactical Nuke    Missile    Defilade's own nuclear strike

The first six powers each have a distinct projectile. Precision, Barrage
and Mega use powered missiles. Huge, Concussive and Shrapnel drop finned
bombs. Flight takes 0.23 to 0.52 seconds. Barrage launches successive
rounds 0.10 seconds apart, skipping targets outside the battlefield.

Aim at a roof or wall to strike a building. Huge and Mega can bring down
houses and sections of apartment blocks. Concussive and Shrapnel can kill
wounded units. All nine options can hit your own side.

ARTILLERY AND AIR SUPPORT
Arty Barrage drops four heavy shells per volley. The first aims at the
cursor, then the rest spread up to 40 m around it. Shells aimed off the
map are skipped. Defilade handles the flight, impact and blast damage.
The original five-hit Barrage is still available separately.

Warthog Gun Run calls in an A-10 for your team, regardless of faction.
Click the centre of the target area. The pilot chooses an approach and
strafes with the cannon, even if armour is present. Allow time for the
aircraft to arrive. Zoom out to see the pass. Air defences can engage it.
Regular airstrike orders are unchanged.

Both powers use the game's own units and weapons from Defilade v0.1.283.
If a required game script is missing, the affected power is unavailable.

TACTICAL NUKE
The native missile launches immediately, without a silo countdown. Its
flight to the airburst takes 7 seconds of game time by default. Defilade
controls the climb, final dive, sound, blast and damage. Zoom out to see
the launch. Edit the [nuke] section of settings.cfg to change the approach.

  flight_seconds=7.0     Set 5 to 10 seconds, or 0 for stock delivery.
  launch_distance=220.0  Preferred launch distance in map metres.

The launch point stays inside the map. The target stays where you clicked.
The mod allows another request after the burst. Defilade may still decline
an active strike. Closing the panel cannot recall a missile. On builds
without native missile support, the game uses its normal sandbox timing.

INSTALL OR UPDATE
1. Install DefiladeSE manually beside Defilade.exe. Confirm that F9 opens
   its menu, then close the game.
2. Install God Powers with Vortex, enable it and click Deploy Mods.
   For manual installation, extract this ZIP beside Defilade.exe. When
   updating, save your settings.cfg before replacing the old
   defilade_god_power folder. Restore your settings afterwards.
3. Check that mods/defilade_god_power contains mod.json, main.gd, panel.gd,
   missile.gd, structures.gd, warthog.gd, settings.cfg and README.txt.
4. Launch Defilade and check F9. Enable God Powers and keep the solo
   battle process set to Auto or One.

God Powers automatically disables itself in multiplayer, including LAN
and co-op. Other mods keep their settings.

To uninstall, disable God Powers in F9 or close Defilade and remove only
the mods/defilade_god_power folder. Removal does not undo battle damage.
Logs are in mods/DefiladeSE/defiladese_runtime.log.

CREDITS
God Powers by insecurefarm. See LICENSE.
Thanks to Apollocreed123 for the original rapid fire on mouse hold
and the falling missile animation.
