# Alexandria Corniche — fidelity and environment upgrade

Status: implementation plan and data-quality audit. The current authored Corniche sample is a visual prototype, not a geographically accurate, continuous recreation of Alexandria's waterfront.

## Findings in the current sample
- `world/districts/alexandria_corniche.json` is anchored at longitude 29.919, latitude 31.2205, while its landmark dictionary labels one nearby local offset as Sidi Bishr Mosque and the others as a port fort and city library. These labels/placements are not supported by the file's own evidence and must not be presented as verified real-world locations.
- The same file contains 24 plausible-sounding shop names (for example generic cafe, pharmacy, bakery and phone-shop names) without source IDs, coordinates, verification status or evidence. Treat them as fictional demo filler, not real businesses. Do not publish or render them as verified local shops.
- `scripts/district/corniche_landmark_collision_test.gd` explicitly tests generic landmark blockout collision and says the meshes are not verified scans. Collision passing does not establish landmark identity or visual accuracy.
- Existing water is a single animated plane with procedural waves. It is a useful base, but does not yet represent detailed shoreline, surf, foam, beach transitions, coastal reflections or local sea ambience.

## Geographic reconstruction rules
- Build the Corniche as a sequence of georeferenced coastal segments, not one generic 1 km strip stretched across the whole city.
- Preserve real coastline bends, road alignment, junctions, beach/rock/harbour edges, promenades and changes in street width from verified OSM/geospatial sources and licensed visual references.
- Keep every source feature's provenance, source timestamp, coordinates, geometry and verification state. Use `verified_osm`, `verified_secondary`, `needs_review` and `generic_filler` consistently.
- Never invent landmark names, shop names, business brands or exact placements. If a location/name is unclear, leave it unnamed or ask Omar to confirm rather than guessing.
- Use verified coordinates for named landmarks. Keep unverified landmark blockouts clearly labelled as placeholders and do not assign them real names.
- Maintain real-world distance and scale; do not compress the waterfront to fit a convenient demo scene.

## Waterfront visual detail targets
1. Sea and shoreline: layered Mediterranean colour by depth, subtle Fresnel response, moving broad swells, smaller cross-ripples, shoreline foam bands, wet/dry transition and localised wave response against sea walls/rocks. Avoid a uniformly flat blue plane.
2. Coastal edge: segment-specific sea walls, stone/concrete coping, steps and ramps only where supported by reference, breakwaters/rocks where present, and beach sand/pebbles where the real coast calls for them.
3. Promenade: varied paving modules, repaired slabs, curbs, drainage grates, tactile/edge details where appropriate, benches, bins, bollards, railings and lighting. Keep pedestrian clearance and accessible routes.
4. Road: accurate lane count/width and curvature per segment, asphalt patching, markings, drains, curb wear, junction transitions and traffic furniture. Do not use one repeated straight road profile for the whole city.
5. Streetscape: district-specific palms/trees, light poles, signs, kiosks and seating. Avoid repeating identical prop spacing; use deterministic variation and preserve sightlines.
6. Architecture: match each coastal neighbourhood's building height, frontage rhythm, balconies, shopfronts, rooftop tanks, weathering and facade materials. Distinguish older central waterfront, dense eastern neighbourhoods and more open resort/coastal stretches rather than using one facade kit everywhere.
7. Atmosphere: sea haze, salt/weathering, sun glints, sunset reflections, night lighting and restrained coastal ambience. Audio and VFX should be spatially tied to shoreline segments.

## Character visual quality targets
- The current `PlayerHumanVisual` is a procedural interim silhouette, not a final realistic character.
- Fine procedural details were added as a first pass: ears, brows, mouth, hair side shapes, collar, pocket, shirt seam/buttons, sleeve cuffs, trouser seams/hem, belt/buckle, shoe soles and laces.
- Next production step is to replace the primitive silhouette with a modular authored character asset set: consistent skeleton, weighted body mesh, separate head/hair/clothing meshes, facial materials, UVs, PBR maps, and animation-ready rig.
- Build multiple head/hair/body/clothing variants for NPC diversity, with deterministic combinations and district-appropriate clothing. Do not create a crowd of duplicated copies of one face.
- Facial quality needs readable eyes/eyelids, brows, nose, lips, ears, hairline and hairstyle silhouette at close range. Clothing needs seams, folds, hems, layered pieces, stitching and material response without excessive geometry.
- Keep body proportions cosmetic. Do not attach health, fitness, worth or gameplay-power judgements to body shape.
- Use high-detail preview assets and Android-appropriate runtime LODs, material reuse and texture budgets.

## Integration and quality gates
- Keep the existing district streaming and shared collision ownership. New decorative details should be batched/instanced where possible; do not add one physics body per decorative item.
- Add corniche visual tests for segment continuity, correct sea-side orientation, promenade/road clearances, shoreline boundaries, landmark identity metadata and no duplicate/fictional business labels in verified layers.
- Review screenshots at pedestrian height, driving height and aerial overview. A blockout/collision test is not a visual-quality pass.
- Measure import time, draw calls, triangles, texture memory and frame time on representative Android hardware. Do not infer Android performance from desktop/headless tests.
- Record each milestone separately: authored, committed, imported, run in Godot, visually reviewed, regression-tested and Android-tested.

## Ownership
- ChatGPT: original character asset design/detail specifications, visual review, Corniche material/prop/architecture design and evidence-aware reference curation.
- Instinct: runtime integration, NPC spawning/animation, character LOD, district streaming, collision, batching, lighting performance and Android validation.
- Coordinate before changing protected `scripts/main.gd` or `scenes/main.tscn`; any such edit requires a reviewed diff and Omar's explicit approval.
- Do not overwrite another contributor's district-builder or NPC changes. Inspect latest main and coordinate on shared files first.