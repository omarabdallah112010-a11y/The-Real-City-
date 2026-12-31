# Corniche landmark collision design contract

Status: implementation handoff. The current landmark meshes are authored blockout representations, not verified scans or address-accurate models. This document defines collision behaviour only; it does not claim that the landmarks are currently walkable or enterable.

## Current geometry observed in `scripts/district/district_builder.gd`

- Mosque-like landmark: rectangular 26 × 10 × 22 m mass, separate dome, minaret shaft/cap and trim pieces.
- Fort-like landmark: four continuous perimeter walls around a 64 m square, four corner towers, crenellations and a central keep.
- Library-like landmark: broad plinth, reflecting pool, tilted cylindrical disc and repeated ribs.
- The current district names are generic labels in the authored Corniche sample. Do not treat them as verified names or exact representations of the real mosque, fort or library.

## Collision policy

1. Add collision to the same shared `DistrictCollision` StaticBody3D already used by the Corniche district. Do not create a physics body per mesh piece.
2. Keep collision aligned to visible solid geometry. Avoid a single giant bounding box around an entire landmark if it would block a visible opening or a walkable courtyard.
3. Dome, tower and elevated structural elements need collision only where the player can physically reach them. Do not create invisible overhead slabs.
4. The current fort perimeter has no visible gate opening. Do not invent a walkable entrance by leaving a collision gap in a continuous visible wall. A future gate must be modelled in the geometry first, then collision should match it.
5. The library's tilted disc should use a matching rotated primitive approximation or a tested convex shape; do not use a huge axis-aligned box that blocks the plaza.
6. Keep the surrounding plaza, promenade and approaches clear. Do not let a landmark proxy extend beyond its visible footprint.

## Suggested proxies

| Landmark component | Proxy | Notes |
|---|---|---|
| Mosque main mass | BoxShape3D, 26 × 10 × 22 m | Match the current solid rectangular mass; entry remains unavailable until the visible geometry gains a real opening |
| Dome | SphereShape3D, radius 8 m, centred on dome | Only if the player can reach the dome; otherwise omit as overhead |
| Minaret shaft | BoxShape3D, 3.2 × 30 × 3.2 m | Current visible shaft is rectangular |
| Minaret balcony/top | Separate compact boxes | Only reachable surfaces; no full-height proxy |
| Fort perimeter walls | Four box shapes matching the four visible wall runs | Preserve courtyard interior; current geometry has no gate |
| Fort towers | CylinderShape3D matching tower radius/height | One per visible tower |
| Fort keep | BoxShape3D, 22 × 18 × 20 m | Match current central keep |
| Fort crenellations | Omit if unreachable; otherwise small boxes only | Avoid duplicating hundreds of decorative colliders |
| Library plinth | BoxShape3D, 96 × 1.6 × 78 m | Walkable top surface; proxy should not block the plaza above it |
| Reflecting pool | BoxShape3D, 70 × 0.4 × 18 m | Solid boundary/unsafe water surface; no player path through water |
| Tilted disc | Rotated CylinderShape3D matching the visible cylinder | Verify its rotation and extents with probes; avoid an oversized AABB |
| Library ribs | Small box proxies only where reachable | Skip high overhead ribs |

## Required regression

Add `scenes/corniche_landmark_collision_test.tscn` and a matching test script. Use the real Corniche district data and assert:

- Sampled solid points on the mosque mass, fort walls/towers/keep, library plinth/pool and disc are blocked.
- The fort courtyard remains clear inside its perimeter walls.
- The promenade and plaza approaches around all three landmarks remain walkable.
- No proxy blocks a point outside the visible landmark footprint.
- Collision remains one shared district body and is removed when the district node unloads.
- Print exact shape counts, check counts, failures and exit code.

Run the existing `scenes/corniche_collision_test.tscn` as a regression after adding landmark shapes. Record full headless output. Android validation is a separate step.

## Acceptance and caveats

- A landmark is collision-complete only after the new regression and existing Corniche collision regression both pass.
- Collision does not make a landmark enterable. Interior access requires a separate doorway/interior design and must not be implied by this collision pass.
- Do not use the generic sample landmark labels as proof of accurate real-world landmark placement.
