# Alexandria — city-scale build plan

**Current release scope:** The Real City launches with Alexandria, Egypt as its only playable city. The project is intentionally designed to be extensible so other Egyptian cities or regions may be added in future releases; this is a future option, not current implementation scope or a delivery promise.

## Project scope and future extensibility

- **Now:** focus all world-building and gameplay production on completing Alexandria's real geographic footprint, districts, streets, buildings, people, transport, interiors and city-specific activities.
- **Later (optional):** preserve a clean path for adding other Egyptian cities/regions as separate region packs or world-data modules, without rebuilding shared gameplay systems.
- Keep shared systems (player, vehicles, pedestrians, economy, jobs, weather, time, save data and interaction framework) separate from city-specific data and assets wherever practical.
- Organise city content by region/district with clear manifests, coordinate reference, asset provenance/licences and versioning. Avoid hard-coding Alexandria-only assumptions into shared systems.
- Future regions must have their own verified geography, architecture, transport patterns, points of interest and cultural details. Do not copy Alexandria's layout or genericise all cities.
- Do not divert current development effort to Cairo, Giza or other cities until Alexandria's agreed milestone is complete and the user explicitly chooses to expand.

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

## Geographic scale lock

The city is not to be scaled down or compressed. Streaming divides rendering work only; it must preserve the real distances between streets, neighbourhoods and landmarks. See `docs/geographic-scale-and-continuity-contract.md` for the required anchor/section transform, projection-accuracy gate and continuous traversal tests. The current legacy projection still has an approximately 4.35% east-west scale error at Alexandria, so strict 1:1 distance accuracy remains a required engineering task, not a completed claim.

## Status

Snapshot: 2026-12-31. The project now contains more than the original Corniche sample:

- Authored Corniche sample: approximately 1 km², implemented in `world/districts/alexandria_corniche.json`.
- Central Alexandria OSM extract: approximately 6.03 × 6.36 km, 5,983 buildings and 6,584 road ways, represented by 48 streamed sections in `world/districts/index.json`.
- Sidi Gaber/Cleopatra OSM extract: approximately 1.93 × 0.695 km, 1,016 buildings and 426 road ways, represented by 3 streamed sections.
- The two OSM extracts record their source query, capture timestamp and ODbL attribution in their district JSON files.
- Full Alexandria coverage from the western districts through Abu Qir and the southern Lake Mariout edge: **not yet implemented or verified**. The current districts are separate patches; continuous city-wide connectivity is not established.
- Android performance for the complete Alexandria footprint: not yet measured.

See `docs/alexandria-coverage-status.md` for the verified inventory, limitations and next geographic milestones.


## Verified local places, shops and everyday commerce

- Treat mapped, named places as real POIs with their real geographic position and name. The POI inventory should include landmarks, squares, stations, beaches, parks, schools, hospitals, clinics, pharmacies, supermarkets, groceries, bakeries, produce shops, fish markets, clothing/shoe shops, phone shops, workshops, cafés, restaurants, hotels, malls, banks, fuel/service stations and government/service buildings where the source data supports them.
- Build the commercial street pattern from verified road/POI data, not from invented shop clusters. Important central shopping references include Raml Station, Saad Zaghloul/Safeya Zaghloul streets, Nabi Daniel, Fouad Street, Attarin Market, Zan'et El Settat, Souq El Kheit, Souq El Turk and Mansheya/France Market. Eastern commercial references include Khaled Ibn El Waleed and Gamal Abdel Nasser streets around Miami/Sidi Bishr, plus verified retail centres such as San Stefano Grand Plaza, Green Plaza and City Centre Alexandria. These are anchors for research and validation, not a complete or permanently current store directory.
- Store POI source, capture date, name, category and confidence. Shop tenants and opening status change; refresh the source before claiming a named business is still present. Use OpenStreetMap under ODbL with attribution for imported OSM data. Other business directories may guide manual verification, but do not bulk-copy proprietary listings or Google Maps data into the game.
- Where an exact business is not reliably mapped, create a plausible generic Egyptian shop of the verified category and street context, without falsely assigning a real brand/name.

## Egyptian transport and street character

- The street population and traffic mix should be district-specific and grounded in observed local patterns: private cars, black-and-white/local taxis where appropriate, tuk-tuks in areas where they are actually present, microbuses, minibuses, public buses, delivery motorcycles/bicycles, trucks, and service vehicles.
- Do not place tuk-tuks uniformly across central/eastern/western Alexandria. Record where the vehicle type is observed or supported by reliable local data; otherwise keep it out of that district's default traffic mix.
- Represent the real public-transport network and its changing state carefully: tram/rail corridors, stations and replacement/upgrade works, buses, and the Abu Qir metro project only to the extent verified for the selected data snapshot. Never present a planned or under-construction service as already operating.
- Add Egyptian street details: Arabic shop signs, mixed Arabic/English typography, kiosks, awnings, balconies, rooftop water tanks, AC units, utility cables, pavement vendors, local road markings, bus stops and realistic parking/traffic behaviour. Keep the look contemporary; preserve older architecture only in the real locations where it exists.

## Work, jobs and local economy gameplay

- Add an in-game job system connected to actual districts and workplaces. Initial job families: shop assistant/cashier, café or restaurant worker, delivery courier, taxi driver, tuk-tuk driver only in appropriate districts, microbus/bus driver, mechanic/workshop assistant, construction/maintenance worker, hotel worker, fishing/port logistics and general service roles.
- Every job needs a workplace or dispatch point, shift/time rules, tasks, skill progression, pay rules, reputation and clear completion feedback. Job availability and NPC density should vary by district and time of day.
- Let players apply/start work at relevant locations, receive tasks, travel to destinations, interact with customers/NPCs, complete the work and receive in-game payment. Keep the economy balanced and save job, level, reputation and earnings in player progress.
- Start with a small number of fully playable job loops (for example delivery, mechanic and taxi) before expanding the catalogue. Do not mark a job complete until its full loop is playable and saved/reloaded successfully.

## Enterable places and interiors

- The design goal is that the player can enter buildings and meaningful public/commercial places throughout the city, not hit decorative locked doors everywhere.
- Use building-use classification to select an appropriate interior archetype (home, shop, café, office, clinic, school, workshop, hotel, public facility). Populate ordinary buildings with modular, reusable interiors; give major landmarks and selected businesses bespoke layouts.
- Every entrance must lead to a real interior space with collision, lighting, navigation, doors and usable interactions. Do not use an empty room or a teleport-only placeholder as the final implementation.
- For scale and Android performance, stream interiors on entry and unload them on exit; use reusable room modules, occlusion and LOD. Track interior coverage separately from exterior building coverage so the team does not claim all interiors are finished prematurely.
