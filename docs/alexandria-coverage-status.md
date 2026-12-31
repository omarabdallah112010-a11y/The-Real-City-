# Alexandria geographic coverage status

Snapshot: 2026-12-31, branch `main`.

This document distinguishes imported OSM data from authored demo geometry and from the full intended Alexandria footprint. A district file existing in the repository does not mean the whole surrounding neighbourhood or city is covered.

## Current district inventory

| District | Builder | Approximate extent | Buildings | Road ways | Streamed sections/tiles in index | Data snapshot |
|---|---|---:|---:|---:|---:|---|
| Corniche | Authored builder | 1.0 × 1.0 km | Authored scene geometry; not counted as OSM footprints | Authored scene geometry | 1 | Original authored sample |
| Central Alexandria | OSM | 6.03 × 6.36 km | 5,983 | 6,584 | 48 | 2026-12-31 15:45:38 UTC |
| Sidi Gaber + Cleopatra | OSM | 1.93 × 0.695 km | 1,016 | 426 | 3 | 2026-12-31 15:46:36 UTC |

Sources of the counts: `world/districts/alexandria_central.json`, `world/districts/alexandria_sidigaber.json`, and the generated `world/districts/index.json`. Both OSM district files record the Overpass endpoint, query-file path, ODbL 1.0 and © OpenStreetMap contributors attribution.

## What this proves

- The project has moved beyond the original single Corniche sample.
- Real OSM building footprints and road ways are now imported for a central Alexandria extract and a separate Sidi Gaber/Cleopatra extract.
- The district index represents the central extract across 48 streamed sections and Sidi Gaber/Cleopatra across 3 sections.
- The coordination log records passing headless checks for the index, registry, section streaming, OSM collision and Corniche collision at the time those checks were run.

## What it does not prove

- It does not prove full Alexandria coverage from Agami/Dekheila through Abu Qir, nor the southern urban edge around Lake Mariout.
- The three district entries are separate authored/data patches, not yet a verified continuous city-wide road and pedestrian route.
- The current OSM counts are not a count of all buildings or roads in Alexandria.
- It does not establish that every mapped building has an authored facade, a usable entrance, or an interior.
- It does not establish that every named shop or business is current or accurately mapped.
- It does not establish Android performance. The latest recorded test results are desktop/headless; no Android hardware validation is recorded.
- The authored Corniche district still has temporary precedence over overlapping real geography, as recorded in the coordination log; this must be resolved deliberately when the real-data coverage is ready.

## Next geographic milestones

1. Add verified OSM districts that close the gaps between the central core, Sidi Gaber/Stanley, Sidi Bishr/Miami, Mandara/Montaza and Abu Qir.
2. Add the western corridor through Wardian, Dekheila and Agami.
3. Add the southern edge and the Lake Mariout/Mahmoudia interface using explicitly sourced boundaries and water geometry.
4. Run automated overlap/gap checks on district extents and tile ownership, then validate connected roads at every district seam.
5. Produce one west-to-east and one north-to-south continuous traversal test before describing the city shell as geographically continuous.
6. Only after geographic coverage is stable, expand authored facade placement, enterable interiors, transport and local business gameplay.

## Required reporting language

Use “imported OSM extract” for a district with source metadata and geometry. Use “streamed and tested” only when the corresponding tests actually ran. Reserve “full Alexandria coverage” for a verified boundary and connected dataset covering the agreed western, central, eastern and southern extents.
