# Changelog

## 0.6.0

- Added **Arty Barrage** to F7. Three volleys of four native heavy shells spread up to 40 m around the target. Off-map rounds are skipped. The original five-hit Barrage is still available.
- Added **Warthog Gun Run**. Both factions can call an A-10 for a cannon pass without changing regular airstrike orders.
- Both new powers take one click per request, even in hold mode.

Verified all nine powers in solo RTS on Defilade v0.1.283 with DefiladeSE v1.3.2. Both factions’ A-10s completed cannon passes without firing missiles.

## 0.5.0

- Added six distinct missiles and finned bombs. Conventional blasts now trigger on impact. Barrage launches five rounds 0.10 seconds apart.
- Removed the cooldown between conventional shots. Click once per strike by default, or enable hold-to-fire in `settings.cfg`. The repeat interval defaults to 150 ms.
- Tactical Nuke launches immediately without a countdown. Its native missile takes 7 seconds to reach the target by default. Choose 5–10 seconds in `settings.cfg` or set `flight_seconds=0` for the original delivery.
- The missile approaches from across the battlefield, starting 220 m away when the map allows. Adjust `launch_distance` to change the approach.
- A nuke always requires a separate click. You can launch another after the airburst while the first cloud is still visible.

Thanks to **Apollocreed123** for the original hold-to-fire feature and falling missile animation.

Tested in solo RTS battles with Defilade v0.1.277 and DefiladeSE v1.3.2.

## 0.4.0

- Added Tactical Nuke to the F7 panel. It calls Defilade’s Sandbox nuclear strike and preserves the team’s supply count.
- Fixed the “Aim inside the playable map” warning on valid Frontline targets. All seven powers can strike through fog of war without revealing the map.
- Fixed missed roof and wall hits near the map edge when the ground behind the building was outside the battlefield.
- Rejected off-map clicks no longer start a cooldown.
- Added clearer messages for map loading, camera aim and failed strike requests.

Tested in Frontline, Battle Sandbox and RTS.

## 0.3.0

Initial public release with six conventional blasts, building targeting and a movable F7 panel for solo play.
