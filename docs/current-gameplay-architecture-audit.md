# Current gameplay architecture audit — 2026-12-31

## Scope and evidence
Read-only audit of `main` at commit `54994efa7761625e85f4f15efc0f94d72330e6c5`.
Inspected:
- `scripts/main.gd`
- `scripts/player.gd`
- `scripts/npc/city_npc.gd`
- `scripts/npc/npc_population.gd`
- `scripts/world/world_clock.gd`
- `scripts/world/world_streamer.gd`
- `scenes/main.tscn`
- `docs/npc-system.md`

This is a source inspection only. No Godot import, runtime, performance or Android test was run.

## Verified current structure
- `scenes/main.tscn` delegates startup to `scripts/main.gd`.
- `main.gd` creates `WorldRoot`, creates the Player, attaches the player to the world root, then creates `WorldClock`.
- Player currently builds its own temporary capsule visual, camera, mobile HUD, water sensor and smartphone UI.
- `WorldClock` is created as a sibling of `WorldRoot` and exposes time/day signals and getters.
- `WorldStreamer` owns streamed world chunks and distance-based LOD/queue processing.
- NPC foundations exist as `CityNPC` and `NPCPopulation`, but `main.gd` does not currently instance `scenes/npc/npc_population.tscn`. The NPC documentation also explicitly labels it not attached to the live main scene.

## Safe next implementation slice
Integrate the existing NPC population scene without creating a second NPC framework:
1. Before editing, re-check latest `main` and any active Instinct changes.
2. Confirm the NPC scene's exported player path and the live node hierarchy.
3. Instance `res://scenes/npc/npc_population.tscn` under the appropriate world/root node and set its player reference explicitly after Player creation if necessary.
4. Keep the current active population cap conservative (default eight); do not raise it without Android profiling.
5. Check spawn ground height against the current streamed district geometry. The present director uses a fixed `spawn_ground_offset`; do not assume that is valid across slopes, roads or building footprints.
6. Verify collision masks and ensure spawn checks do not repeatedly fail at the player's current location.
7. Test NPC spawn, movement, collision avoidance, despawn and no-spawn-on-buildings in Godot 4.3; then profile on a real Android device.

## Integration risks to resolve before claiming completion
- NPC movement currently uses local random roaming, not road/sidewalk navigation.
- No navmesh/path graph, daily schedule, dialogue, persistence or traffic awareness is implemented in this NPC foundation.
- The player visual remains a capsule in `scripts/player.gd`; final human character art/rig/animations are not present in this inspected code.
- Population integration should not be called a finished intelligent city population until those missing behaviours are implemented and tested.

## Ownership and shared-file caution
The integration likely touches `scripts/main.gd` or the live world setup. Treat these as shared files: inspect current diffs and coordinate with Instinct before editing. Do not overwrite another agent's work.
