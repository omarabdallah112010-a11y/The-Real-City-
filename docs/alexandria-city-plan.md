# Alexandria — city-scale build plan

**Owner milestone:** Alexandria is the first fully represented Egyptian city in The Real City.

## Geographic scope

Treat Alexandria as a real metropolitan footprint, not as the existing 1 km² Corniche demonstration. A 2024 metropolitan-transport study reports an Alexandria metropolitan area of about 1,661 km² and describes the city as a linear coastal metropolis structured around the Corniche Road, Abu Qir Road and the Mahmoudia corridor. This is a useful planning reference, **not** a substitute for an authoritative administrative boundary. The exact import boundary must come from a licensed boundary dataset and be recorded with its source and date.

The intended city coverage is the connected urban area from the western districts around Agami/El Dekheila through the historic centre and eastern districts toward Montaza/Abu Qir, plus the relevant southern urban edge and Lake Mariout interface. Do not silently equate the metropolitan study area, governorate boundary and built-up footprint; store them as separate geometries if the sources distinguish them.

## Reference data and licensing

- OpenStreetMap is the preferred source for road centre-lines, building footprints, railways, waterways, land use and mapped points of interest.
- Geofabrik's public Egypt extract is a practical reproducible source for OSM data. Fetch the current public extract during the data-import task; do not commit the entire country PBF into the game repository.
- Required attribution: **"© OpenStreetMap contributors"** and a link to https://www.openstreetmap.org/copyright. Keep the ODbL 1.0 licence notice and follow its attribution/share-alike requirements for a derived database.
- Google Maps may be consulted as a visual reference subject to Google's terms. Do not scrape or redistribute Google Maps imagery, satellite imagery, 3D tiles, or map-rendered geometry as game assets.
- Build original game meshes, facade materials, signage, props, traffic and landmarks. Record all third-party asset sources and licences in the repository.

## City structure to represent

The geographic dataset should preserve the real relationship between:
- the Mediterranean coastline, harbour and waterfront;
- the Corniche and the inland east-west road corridors;
- the historic central street grid and major squares;
- the tram/rail corridors and stations;
- Lake Mariout, canals and southern road links;
- neighbourhood boundaries, parks, beaches, public facilities and major landmarks.

The authored rollout should cover, at minimum, the following connected areas. Names are a planning checklist, not a claim that every boundary has already been surveyed:

1. **Central/western core:** Mansheya, Anfoushi, Ras El Tin, Kom El-Dikka, Attarin, Raml Station, Saad Zaghloul Square, Nabi Daniel Street and Fouad Street.
2. **Central/eastern waterfront:** Shatby, Sporting, Camp Caesar, Stanley, Gleem and the Corniche.
3. **Eastern residential/coastal corridor:** Sidi Bishr, Miami, Mandara, Montaza and Abu Qir.
4. **Western expansion:** Wardian, Dekheila, Agami and connected western neighbourhoods.
5. **Southern interface:** the urban edge toward Lake Mariout and the Mahmoudia corridor.

## Runtime architecture

- Preserve real geographic coordinates and metre-based world projection. Do not shrink the real city footprint merely to make it fit on screen.
- Stream city data in 1 km world tiles with finer walkable subtiles. Keep detailed meshes only near the player; use progressively cheaper LODs farther away.
- Keep roads, building footprints, terrain, water, rail and district metadata in data files separate from scene scripts.
- Make tile generation deterministic and seam-safe. Avoid duplicate roads/buildings at tile borders.
- Add collision only for the active detailed area and essential traffic/navigation surfaces.
- Use original facade kits and typologies by neighbourhood; do not stamp one building template across the whole city.
- The current Corniche tile is the quality benchmark and first authored sample, not the finished city.
- Full city coverage means geographically coherent roads, blocks, coastline and district identity across the footprint. It does not mean every building interior or high-poly mesh is resident at once.

## Delivery stages

### Stage 1 — authoritative base map
- Obtain and document the city/metropolitan boundary and OSM extract date.
- Extract road classes and connectivity, building footprints, rail/tram, waterways, land use and named POIs.
- Produce validation reports for coordinate bounds, empty geometries, disconnected roads, invalid polygons and tile-edge seams.
- Deliver a city tile manifest and a reproducible import script.

### Stage 2 — walkable city shell
- Generate terrain, coast, water edges, connected streets, pavements, intersections, blocks and building footprints.
- Add correct collision and navigation-ready road geometry.
- Verify continuous traversal across multiple tiles without holes or abrupt tile seams.

### Stage 3 — recognisable authored districts
- Upgrade the central core, Corniche/Stanley and Sidi Bishr/Montaza/Abu Qir, then western and southern districts.
- Add neighbourhood-specific building heights, balconies, facade details, Arabic shop signs, street furniture, trees, beaches and landmarks.
- Keep an explicit list of which landmarks are original interpretations and which are based on verified public geometry.

### Stage 4 — city life
- Add traffic lanes, parked cars, pedestrian routes and population density by district.
- Add tram/rail/public transport routes and stations based on verified public data.
- Add selected enterable buildings and interiors after the exterior city shell is stable.

### Stage 5 — quality and performance gate
- Run import validation and Godot headless tests.
- Run a rendered traversal and capture screenshots across west/centre/east/south.
- Measure frame time, draw calls, triangles, memory and streaming stalls.
- Test on a representative Android phone before claiming the 30 FPS target is met.

## Sources

- Metropolitan structure and reported study-area figure: M. A. et al., *Unveiling transportation disparities: investigating accessibility gaps in metropolitan cities using GIS—a case study of Alexandria, Egypt*, Frontiers in Sustainable Cities (2024): https://www.frontiersin.org/journals/sustainable-cities/articles/10.3389/frsc.2024.1372918/full
- Public Egypt OSM extract: https://download.geofabrik.de/africa/egypt/
- OSM copyright and ODbL attribution guidance: https://www.openstreetmap.org/copyright

## Status

- Existing authored sample: Alexandria Corniche, approximately 1 km², implemented in `world/districts/alexandria_corniche.json`.
- City-wide authoritative geometry: not yet imported.
- Full city road/building coverage: not yet implemented.
- Android performance for the full Alexandria footprint: not yet measured.
