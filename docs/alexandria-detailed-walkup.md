# Detailed Alexandrian walk-up — visual prototype

## Purpose
A first authored, non-blockout residential-over-retail building intended to replace the visual language of plain OSM extruded masses in close-up street corridors. It is an original generic Alexandria typology, not a reconstruction of a named private property.

## Geometry
- Stepped main mass with an offset side volume and a partial upper-floor setback.
- Separate shopfront glazing and residential entrance treatment.
- Deep window surrounds, contrasting lintels/sills, vertical pilasters and floor bands.
- Projecting balconies with slab edges, top rails and individual balusters.
- External AC condensers, service conduit, rooftop stair headhouse, water tanks and roof rails.
- Material groups for plaster, stone, reveal shadow, glazing, metal, timber, sign fascia and roof services.
- Perimeter collision keeps the two street-level openings clear.

## Files
- `scripts/district/alexandria_detailed_walkup.gd`
- `scenes/alexandria_detailed_walkup.tscn`
- `scripts/district/alexandria_detailed_walkup_test.gd`

## Validation status
The source and regression test are committed. The test checks that all expected mesh groups are non-empty and that a collision body exists. Godot 4.3 import/headless execution and rendered visual review are pending; this is not yet approved as the final city-wide building kit. The CI workflow now runs this regression on future relevant pushes.

## Next integration gate
Review a street-level render under daylight and evening lighting. Compare silhouette, proportions, openings, material response and detail density against contemporary Alexandria references. Then integrate through the OSM per-building emission seam without altering footprint coordinates, geographic scale, tile ownership or collision continuity. Do not substitute this single model for every neighbourhood: choose among district-aware families and deterministic variations.
