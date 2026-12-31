# world/ — country data and region definitions

Everything here is plain data. No scenes, no baked resources, so two people can
edit the world without touching the same file.

```
world/
  data/egypt_outline.json     Egypt's landmass as lon/lat rings (source + licence inside)
  regions/index.json          region order (priority) — the first match wins
  regions/<id>.json           one file per region
  build_egypt_boundary.py     rebuilds egypt_outline.json from a public source
```

## Egypt outline

* **Source:** geoBoundaries `gbOpen` EGY ADM0 (simplified), snapshot
  `64c2d8ec…/gbOpen/EGY/ADM0/geoBoundaries-EGY-ADM0_simplified.geojson`.
* **Upstream:** U.S. Department of State, Office of the Geographer and Global
  Issues, Large Scale International Boundaries (LSIB) v11.4, 2025.
* **Licence:** public domain.
* **Attribution to keep in any credits screen:** "Boundary data: geoBoundaries
  (gbOpen) / U.S. Department of State LSIB v11.4".
* **What was kept:** the two outer rings that make up the country — the
  mainland and Sinai, which the source already splits at the Suez Canal — plus
  Sinai's own outline. 465 points after simplification.
* **What was dropped:** offshore islands smaller than those two rings, and
  interior lake holes. Revisit if a Red Sea island ever matters.
* **Simplification:** Douglas-Peucker in projected metres, 1.2 km tolerance.
  Result: 1,004,026 km² against the real ~1,001,450 km².
* **Disputed corners:** the Hala'ib Triangle at 22°N is included, as the source
  has it. This is a data choice, not a political statement.

Rebuild:

```bash
curl -o /tmp/egy.geojson "<simplified geometry URL from the geoBoundaries API>"
python3 world/build_egypt_boundary.py /tmp/egy.geojson world/data/egypt_outline.json 1200
```

The script prints the point count, area and bounding box for each ring, so a
change in the source is visible immediately.

## Regions

Each region file:

```json
{
  "id": "greater_cairo",
  "name": "Greater Cairo",
  "priority": 10,
  "bounds_lonlat": {"min_lon": 30.85, "min_lat": 29.85, "max_lon": 31.65, "max_lat": 30.35},
  "anchor_lonlat": {"lon": 31.2357, "lat": 30.0444},
  "biome": "urban",
  "color": "#b6ae9f",
  "terrain_amplitude_m": 2.0,
  "building_density": 1.0,
  "detail_tier": "high",
  "notes": "…"
}
```

* `bounds_lonlat` is a rectangle for now. Real governorate polygons are a later
  data swap; nothing in the code assumes a rectangle beyond the containment
  test in `scripts/world/region_data.gd`.
* `color` is the ground colour and the far-land plate colour for that region.
* `terrain_amplitude_m` drives the fine noise; `building_density` (0–1) drives
  how many buildings a tile gets.
* Order matters: the first region in `index.json` whose rectangle contains the
  point wins, so put small specific regions before the big catch-alls.
* Adding a region: drop the file in, add its id to `index.json`. Done.

## Export note

These JSON files are read at runtime with `FileAccess`, not imported as
resources. Whatever builds the Android APK must include `world/**/*.json` in the
export's non-resource file filter, or the game will start with no boundary and
no regions.
