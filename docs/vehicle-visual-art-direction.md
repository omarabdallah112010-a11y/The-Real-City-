# Vehicle Visual Art Direction — The Real City

Status: approved production target; the first fully authored hero vehicle is still pending.

## Visual target

Vehicles must read as convincing modern Egyptian street traffic at gameplay distance, with original designs and no copied GTA or manufacturer CAD assets. Use physically plausible proportions, panel gaps, wheel placement, glazing, trim, lights, mirrors, handles, wipers, tyres, rims, brake discs, cabin, seats, dashboard, steering wheel, and underbody where visible. Different classes must have distinct silhouettes and suspension/ride heights.

## High-poly source policy

A cinematic/master vehicle may exceed **2.5 million triangles** when the detail justifies it. This is permitted for the source asset, close-up inspection, baking, and promotional renders. It is not a target for the Android runtime mesh.

The production pipeline should preserve the master and derive:
- a close gameplay LOD with the full silhouette, wheel arches, lights, glass, mirrors, and major panel definition;
- a medium LOD with baked normal/roughness detail and simplified hidden geometry;
- a far LOD with simplified body, wheels, windows and lights;
- an optional impostor/billboard for distant traffic if profiling shows it is useful.

Bake high-poly surface detail into normal, ambient-occlusion and roughness maps where supported. Do not remove visible silhouette features merely to hit a triangle count. Keep materials and draw calls controlled, use shared materials/atlases where practical, and use simple collision proxies rather than high-poly collision.

## Vehicle families

1. **Compact / hatchback:** short wheelbase, practical cabin, compact boot, smaller wheels.
2. **Sedan:** longer three-box profile, rear passenger space, clear trunk volume.
3. **SUV:** taller ride height, larger wheel arches, roofline and cargo volume.
4. **Pickup / utility:** open cargo bed, stronger rear suspension silhouette, utility trim.
5. **Taxi / service variants:** visually distinct paint, roof sign or fleet markings, without relying on real company trademarks.
6. **Motorcycles / scooters:** correct frame geometry, fork, swingarm, brake discs, chain/belt or enclosed drive, exhaust, lights, mirrors, seat and controls.
7. **Bicycles:** frame tubes, fork, spokes or believable wheel discs at distance, chain, crank, pedals, brake levers and cables.

## Materials and wear

Use layered automotive paint with clearcoat, metal/paint separation, rubber, glass with controlled tint, brushed or chrome metal, textured plastic, fabric/leather cabin materials, and realistic light lenses. Add restrained dust, road grime, fine scratches and local wear through material masks; avoid uniform dirt overlays. Paint colours should be varied across traffic.

## Rigging and interaction

Wheels must rotate; front wheels steer; suspension should respond to terrain and braking; doors, mirrors and lights may be animated when the interaction system supports them. Driver/passenger seats, entry points and camera positions must be authored per vehicle. Keep animation pivots and collision independent of render topology.

## Acceptance checks

- Inspect the master in close-up for panel continuity, shading, normals, UVs and material separation.
- Verify every derived LOD for silhouette stability and no visible popping at transitions.
- Verify wheel rotation, steering, suspension clearance and collision proxy placement in Godot.
- Profile draw calls, GPU memory, texture memory and frame time on a representative Android phone before setting final budgets.
- Never claim Android performance from a desktop/headless test alone.
