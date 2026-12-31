# Geographic scale and continuity contract

Status: mandatory design constraint for the full Alexandria world.

## Non-negotiable world scale

- One game-world metre must represent one real-world metre in the selected projected coordinate reference system.
- Do not scale the city down, compress neighbourhoods, shorten road lengths, move landmarks closer together, remove intervening streets, or teleport between districts to conceal missing coverage.
- Streaming, culling, LOD, mesh simplification and asset instancing may reduce rendering or memory cost. They must never change geographic coordinates or gameplay travel distance.
- A 1,024 m tile is an implementation partition only. Crossing a tile boundary must not create a gap, overlap, coordinate reset, road discontinuity or change in scale.
- The intended Alexandria footprint must remain its real geographic footprint from the western edge through the eastern edge and the agreed southern boundary.

## Geographic anchor and section transform

For an OSM district, local geometry coordinate (0, 0) is its exact projected WGS84 anchor. The index stores that anchor as `origin_m`.

Each streamed section is centred on its world tile centre. Its offset is:

`section_offset = tile_centre - district_origin`

The section builder is translated by the negative offset. Therefore:

`chunk_tile_centre - section_offset + local_geometry_position`

must equal the same world coordinate as:

`district_origin + local_geometry_position`

for every section. This identity is the core no-shift/no-seam invariant.

The authored Corniche blockout is a temporary exception because its geometry was authored around its tile centre rather than generated from georeferenced footprints. It must not be used as evidence that the real Corniche geography is aligned.

## Current projection limitation — do not hide it

The current global projection is equirectangular with its longitude scale fixed at latitude 26.8°N. Alexandria is around 31.2°N. At that latitude, the current east-west scale is approximately 4.35% longer than local ground distance. One world unit is nominally one metre, but the current projection is therefore not yet accurate enough to claim strict 1:1 east-west distances in Alexandria.

Before the full-city map is declared geographically 1:1, migrate the playable Alexandria coordinate frame to a suitable local metric projection (prefer a city-centred Transverse Mercator near 30.0°E, 31.2°N, or another independently validated projection). Keep all inputs in WGS84 and convert them through one shared implementation. Rebuild all derived OSM district geometry and tile indices after the projection change. Do not mix old-projection and new-projection district files.

The country overview can use a separate low-detail overview representation if needed, but the playable Alexandria region, player coordinates, district geometry, roads, POIs and navigation must all share the same validated local metric frame.

## Acceptance tests

1. Forward/inverse projection round-trip for sample points across west, centre, east and south Alexandria.
2. Compare multiple real-world point-to-point geodesic distances with projected game-world distances. Target error: no more than 0.1% across the playable Alexandria footprint.
3. For every streamed section, assert that tile-centre minus section-offset equals the district's stored geographic origin within 1 cm.
4. Run `scenes/single_tile_anchor_test.tscn`: a single-tile OSM district whose anchor is deliberately not at the tile centre must build without an offset error, place its district origin at (600, 600), and keep its tile ground centred at (512, 512).
5. Walk continuously across every district/tile seam in both west-east and north-south directions. Check ground, roads, collision and POI continuity.
6. Verify that LOD transitions and section unload/reload never alter player world coordinates, route length or saved POI positions.
7. Run the same tests after regenerating the entire Alexandria dataset; record the projection identifier, source timestamps, test output and exit codes.

## Coverage language

Use “partial imported coverage” until the verified dataset connects the agreed western, central, eastern and southern limits. Do not describe a district index or a collection of separate extracts as the whole city. No area is considered complete merely because its bounding rectangle exists.
