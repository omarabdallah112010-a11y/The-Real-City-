# Street-prop collision design contract

Status: art/design specification for the street-prop collision pass. This does not claim that collision has been implemented or tested.

## Goal

Street furniture must feel solid when touched without turning the pavement into an invisible obstacle course. Keep the existing single static-body-per-street-section batching approach: create primitive shapes under the section's shared `StaticBody3D`, not one physics body per repeated prop.

## Global rules

1. The visible mesh remains the source of truth for prop placement. Collision is a simplified gameplay proxy, not a second visual model.
2. Keep the walking corridor continuous. On each pavement, reserve a clear through-route at least 1.5 m wide wherever the physical pavement width allows it. Do not place a collider across a doorway, curb ramp, crossing, bus stop boarding zone or shop approach.
3. Ground all shapes from the same sampled pavement height used by their visible instance. Avoid hard-coded world Y assumptions when a district can have a non-flat ground surface.
4. Use the smallest primitive that represents the solid part. Never use a full-height box around an entire lamp or palm canopy.
5. Decorative/soft/overhead parts should not collide: palm fronds, lamp heads, wires, signs above head clearance, leaves, chair backs above the body envelope, and awnings.
6. Use consistent collision layers/masks with the player controller. Do not silently change project-wide physics layers in this pass.
7. Deterministic placement: collision transforms must use the exact same seeded placement values as the visible props.
8. Keep the existing one-body-per-section batching; record shape count and collision triangles (or primitive-equivalent budget) in the test output.

## Prop-by-prop proxy

| Prop | Collision proxy | Must remain clear |
|---|---|---|
| Palm | One vertical cylinder around the trunk only; radius follows trunk base (target 0.22–0.32 m), height to the first frond cluster, bottom on pavement | Fronds and canopy; the full canopy footprint |
| Street lamp | Narrow cylinder/capsule around pole only (target radius 0.10–0.16 m); include a base collar only if visibly present | Lamp head and the air around the pole; do not use a 0.5 m square, 6.4 m tall invisible column |
| Bench | Seat slab proxy plus optional narrow support proxies; one compact combined box is acceptable only if it matches the seat footprint | Walking space behind/in front; do not extend the proxy beyond the visible bench |
| Bin | Cylinder/capsule matching the can body; radius based on visible body, roughly 0.20–0.30 m | Lid swing/visual rim need not collide |
| Planter | Box matching the solid planter body, with no foliage collision | Leaves/branches and any clear gap beside it |
| Cafe table/chairs | Separate compact proxies for table pedestal/top and chair seats/legs, or a conservative compact footprint box that does not exceed the set's visible outer bounds | Gaps between furniture and the through-route; no giant box over the entire cafe seating zone |
| Bollard | Narrow cylinder matching its visible shaft/base | Space between bollards must remain passable for pedestrians and mobility devices |
| Parked vehicle | Existing body proxy can remain, but align dimensions and orientation to the visible car; never overlap the pavement through-route | Kerb ramps, crossing approaches and sidewalk |

## Required regression scene

Add a deterministic `street_prop_collision_test.tscn` that builds the real street builder with a fixed seed and checks:

- Each prop family produces the expected collision proxy count (including palm trunks and bollards if present).
- Probe at the solid centre of each sampled prop is blocked.
- Probe immediately beside each prop is clear, with tolerance that avoids adjacent geometry.
- Probe at representative points along the reserved pedestrian corridor is clear.
- Lamp-head height, palm canopy and overhead decorative parts do not create invisible collision.
- A shopfront approach and crossing remain walkable.
- The shared section body is freed when its parent section unloads.
- Print exact counts, build time, checks, failures and process exit code.

Do not assert a prop test passes from source inspection alone. Run headless Godot and capture the complete output. Desktop Godot results and Android hardware profiling are separate verification states.

## Known source-level issues to address

- `asset_street.gd::_build_props()` currently gives a lamp a `0.5 × 6.4 × 0.5 m` box collider. That blocks much more space than the pole and extends to the lamp head.
- The palm MultiMesh currently has no trunk collision.
- Bollards are visible but have no collision.
- Bench, bin, planter and cafe-set proxies are broad boxes and need comparison against their actual imported model bounds before being accepted.
- The road/pavement collision plates are intentionally broad floor supports; prop regression probes must be positioned above the floor so they test props rather than the pavement plate.

## Handoff boundary

This is a design contract for the street builder/physics owner. Keep visual prop meshes, material baking and district streaming unchanged unless a collision fix requires a narrowly scoped adjustment. Report the exact commit, Godot command, full test output, and whether Android was tested.
