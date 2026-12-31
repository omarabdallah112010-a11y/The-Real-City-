# Pedestrian NPC foundation

Status: reusable first-pass system; not yet attached to the live main scene.

## Files

- `scripts/npc/city_npc.gd`: one pedestrian's finite-state behaviour.
- `scenes/npc/city_npc.tscn`: lightweight collision body and temporary capsule/sphere silhouette.
- `scripts/npc/npc_population.gd`: distance-based population director with a configurable active cap.
- `scenes/npc/npc_population.tscn`: director scene ready to instance under the city root.

## Behaviour

Each pedestrian pauses, chooses a deterministic local roaming destination, walks toward it, and pauses again. Horizontal collisions trigger a new destination rather than allowing the NPC to push continuously into an obstacle. NPCs expose `configure(role, seed)`, `set_home_position(position)`, and `react_to_player(position)`.

The director discovers a node at `../Player` by default (or a node in the `player` group), spawns pedestrians around the player, checks candidate spawn capsules against physics bodies, and removes pedestrians beyond the despawn radius. The active population is capped and updates are throttled.

## Integration

Instance `res://scenes/npc/npc_population.tscn` as a child of the city root. Its default player path is `../Player`. The director retries player discovery, so it can also work when the main script creates Player during its own `_ready()`.

Do not increase the active cap without profiling on the target Android device. The initial default is eight active pedestrians.

## Current limitations

This is an isolated gameplay foundation, not a finished crowd simulation. The capsule/sphere appearance is a temporary technical silhouette; it does not claim final character art or animation. There is no navigation mesh, traffic integration, dialogue, persistence, or global day schedule yet. The director relies on the current project's world collision layer 1 and a mostly level pedestrian surface. Integrate and profile it in the active world before enabling it in a release build.
