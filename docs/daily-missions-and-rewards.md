# Daily Missions and Rewards

Status: implementation contract; this document does not claim the gameplay system is already wired into the launch scene.

## Player-facing loop

- The player receives a refreshed set of daily activities at the in-game day rollover, using the authoritative world clock. The refresh must not happen every time the player reloads a save.
- Show a compact mission panel with title, short instructions, destination/contact, progress, reward, and state: available, active, completed, or claimed.
- The player may accept or ignore optional tasks. Limit the active daily list to a small curated set (initial target: 3–5) to avoid clutter.
- Award money only after the objective is actually completed and validated. Claiming is idempotent: repeated button presses, reloads, or duplicate signals must never pay twice.
- Persist the daily date/seed, mission IDs, progress, completion/claim state, and reward ledger in the existing save system. If save integration is not yet available, keep the mission service isolated and report the blocker rather than inventing a second incompatible save format.

## Initial mission catalogue

1. Delivery: collect an order and deliver it to a marked NPC/shop.
2. Passenger transport: take an NPC to a destination using a supported vehicle/job loop.
3. Shop shift: complete a timed cashier/shop work session.
4. Workshop task: complete a vehicle inspection/repair interaction.
5. Errand: purchase a requested item and deliver it to the requesting NPC.
6. City visit: reach a named landmark or district POI.
7. Fitness activity: complete a gym session; reward consistency and participation, not body size or weight change.

Only expose missions whose required gameplay systems and destination data are present in the current build. Do not list a mission as playable if its job, shop, vehicle, gym, or POI interaction is still a placeholder.

## Reward and anti-exploit rules

- Keep reward values in a central configurable balance table; do not hardcode amounts into UI widgets.
- Scale payouts by objective complexity and expected in-game time, and show the amount before acceptance.
- Use unique mission instance IDs and a persistent claimed-reward ledger to prevent duplicate payouts.
- Validate distance, required interaction, and completion conditions in the mission service; do not accept a client-side UI flag as proof.
- No real-money purchases, gambling, loot boxes, or pay-to-win mechanics.
- No punitive streak loss. Daily tasks are optional and missed days do not remove previously earned money or progress.

## UI and accessibility

- Arabic RTL-ready labels with clear icons and text (not icons alone).
- Show remaining in-game time only when a deadline exists; clarify that the daily reset follows the in-game calendar.
- Provide accessible touch targets and readable contrast on Android.
- Allow the player to track one mission on the map/minimap without forcing a mission.

## Acceptance tests

- Daily missions remain unchanged after save/reload on the same in-game day.
- A day rollover refreshes the list exactly once.
- Completing a task updates progress and grants its configured reward once.
- Repeated completion events, repeated claim taps, and reload after claim do not duplicate money.
- An unavailable gameplay system does not generate an impossible mission.
- Ignoring all missions does not block free-roam or other gameplay.
- Mission progress and reward ledger survive save/reload.

## Integration note

Use the project's existing clock, player money/economy, POI, job, interaction, and save services. Before editing shared runtime files, inspect latest main and coordinate ownership. Do not change protected launch files without showing Omar the diff and receiving approval.