# Alexandria Field Reference Research — 2027-01-02

Purpose: build a source-backed visual and place reference library for The Real City. This is a research log, not a complete or current business inventory. Every business record must retain provenance and confidence.

## High-value primary / institutional references

### 1. Atlas of Alexandria — Alexandria and Mediterranean Research Center, Bibliotheca Alexandrina
- Source: https://www.bibalex.org/alexmed/Publication/default.aspx?type=6
- The centre's publication page describes the second edition as a 96-map atlas based primarily on field surveys conducted from 2007–2010.
- It covers the Mediterranean coast to the north, Maamoura to the east, Western Harbour to the west, and the railway line to the south.
- It includes building uses and numbering, street/square/district names (historical and modern), and major street directions.
- Use: historical street/block structure, street naming, building-use context and district morphology.
- Limitation: survey is old and geographic coverage does not represent the entire west-to-east playable Alexandria scope. Do not treat it as a current shop directory or current tenant list.

### 2. Alexandria Metro Phase 1 — Abou Qir to Misr Station, Resettlement Action Plan
- Source: https://www.aiib.org/en/projects/details/2021/_download/egypt/ResettlementPlan-EGY-Alexandria-AbouQir-Metro-P000207.pdf
- Relevant page: printed page 67/208 (PDF page index 66), Figure 4-1.
- The report includes photographs captioned "Shops in Miami area" and "Sidi Bishr area". The Miami photo shows a street-level plant/flower shop frontage with pots and merchandise extending to the pavement; no reliable shop name is legible in the supplied image. The Sidi Bishr photo shows a row of mobile/electronics retail frontages with visible brand signage including Huawei, realme and OPPO; the photo does not establish the legal names of the individual retailers.
- The report's table lists segment-level maximum shop counts along the metro corridor (including Sidi Bishr, Miami, Asafra and Mandara). These are project-study corridor figures, not a census of all Alexandria businesses.
- Use: real storefront typologies, commercial frontage patterns and street-level visual details in the eastern districts.
- Limitation: project survey context and publication date mean these are reference evidence, not proof that each business still occupies the same unit today.

## Video / street-level visual references

These are useful for street morphology, facade rhythm, sidewalk activity, traffic, storefront density and public-space ambience. Search-result metadata and descriptions were reviewed; individual frames have not yet been exhaustively inspected, so no exact shop identity is asserted from these videos yet.

- Downtown walk from Shallalat Gardens through Misr Station and Nabi Daniel to Raml Station: https://www.youtube.com/watch?v=Btq6-tlqx-g
- 4K street/market walk covering Al Gomrok, Nobar Souq, historic fish markets, Karmouz, Sidi Morsi Abu al-Abbas Mosque and Corniche: https://zolotube.com/watch?v=DzOZToIo50w
- Multi-neighbourhood street-life tour listing Mansheya, Corniche, Stanley, Roshdy, San Stefano, Sidi Gaber, Miami, Sidi Bishr and Bahary: https://www.youtube.com/watch?v=wbOyB4Uo6Ao
- Additional Corniche walk reference: https://www.youtube.com/watch?v=SxxUAffevjw

Frame review workflow:
1. Establish the exact street/segment from video title, route narration, landmarks and map context.
2. Pause on each storefront; record only text that is genuinely legible (Arabic/English), category, facade/sign colours, approximate block position and capture date if known.
3. Match the candidate to a current independent source (OSM object, official business page, reliable directory, current street imagery, or owner/user confirmation).
4. Store source URL, observed date, evidence class and confidence. If only a visual type is clear, create a generic category reference, not a named real business.
5. Never infer a shop's name from a neighbouring brand sign or from the building's address alone.

## Initial verified place anchors from current place search

These are useful district anchors, not an exhaustive POI dataset:
- Raml Station — Mahmoud Al Falaki / Al Attarin.
- Bibliotheca Alexandrina — Azarita / Chatby edge.
- Mansheya and Souq at Tork — traditional commercial fabric.
- Fouad Street — historic central corridor.
- Sidi Bishr and Miami — metro-corridor storefront references documented in the RAP.
- City Centre Alexandria / Carrefour — modern large-format retail anchor in Moharam Bek / Amreya side.

Business names, coordinates and current operating status must be revalidated against authoritative records before being imported as live POIs.

## Evidence classes for game data

- `verified_osm`: current OSM object with stable OSM type/id and useful tags; still retain OSM timestamp and ODbL attribution.
- `verified_secondary`: a second reliable source supports the name/category/location; preserve source URL and checked date.
- `needs_review`: visual or map candidate without enough corroboration.
- `generic_filler`: unnamed procedural storefront; never display as a real named business.

## Rights and usage
- Use video and photographs as visual observation/research references only unless their licence explicitly permits reuse.
- Do not copy video frames, commercial photography, Google Maps imagery, 3D tiles or map-rendered geometry into game assets.
- Recreate original meshes/materials from observed architectural characteristics.
- For OSM-derived data, retain required ODbL attribution and comply with database share-alike obligations.


## 2026–2027 transport and construction-state references — Mohamed Naguib / East Alexandria

### Mohamed Naguib road axis and bridges
- Source: https://www.masrawy.com/news/news_egypt/details/2026/6/7/2999018/8-%D8%B5%D9%88%D8%B1-%D9%84%D9%85%D8%AD%D9%88%D8%B1-%D9%85%D8%AD%D9%85%D8%AF-%D9%86%D8%AC%D9%8A%D8%A8-%D8%A8%D8%A7%D9%84%D8%A5%D8%B3%D9%83%D9%86%D8%AF%D8%B1%D9%8A%D8%A9-%D8%A8%D8%B7%D9%88%D9%84-3-%D9%83%D9%85
- A 7 June 2026 report describes the 3 km Mohamed Naguib axis project. Its first stage includes a bridge over Gamal Abdel Nasser Road, removal/filling of the existing tunnel and a southern extension beyond the railway. The second stage describes a bridge at the Mohamed Naguib / Mostafa Kamel intersection, with connections toward Maamoura and Amin Hassouna, plus another vehicle bridge serving movement from El Mostagad Street toward Mostafa Kamel / El Sa'a Square.
- Additional source: https://www.youm7.com/story/2026/6/22/%D9%88%D8%AF%D8%A7%D8%B9%D8%A7-%D9%84%D9%84%D8%B2%D8%AD%D8%A7%D9%85-%D8%A7%D9%84%D9%85%D8%B1%D9%88%D8%B1%D9%89-3-%D9%85%D8%B4%D8%B1%D9%88%D8%B9%D8%A7%D8%AA-%D9%83%D8%A8%D8%B1%D9%89-%D8%AC%D8%AF%D9%8A%D8%AF%D9%87-%D9%81%D9%89-%D9%85%D8%AC%D8%A7%D9%84-%D8%A7%D9%84%D8%B7%D8%B1%D9%82/7450444
- Important distinction: the separate Mohamed Naguib Corniche bridge had already entered trial operation in August 2025 according to https://www.shorouknews.com/news/view.aspx?cdate=29082025&id=7b3c1217-b4cc-4e76-842d-9f3d97439d5b . Do not depict that specific Corniche bridge as an unfinished construction site by default. Distinguish it from the other bridge works described in the 2026 axis project.
- Game use: represent the verified road/bridge geometry at its real location. Construction-state dressing (barriers, temporary diversions, incomplete surfaces, work vehicles and ambient construction animation) must be tied to the selected in-game time snapshot and corroborated stage; do not scatter generic construction props or invent exact closures. Treat the 2026 reports as dated evidence, not proof of the exact on-site status on 2027-01-02. Refresh with current official/local evidence before final placement.

### Alexandria Metro — Phase 1 and Mohamed Naguib station
- Official source: https://sis.gov.eg/en/media-center/news/transport-minister-inspects-alexandria-metro-tram-high-speed-rail-projects/ (8 November 2026).
- Official project update describes Phase 1 from Abu Qir to Misr Station: 21.7 km, 20 stations, with construction work ongoing at stations and maintenance workshops. It also notes the minister's inspection from Montaza to Ghabrial.
- Earlier official aerial progress update: https://sis.gov.eg/en/media-center/news/transport-ministry-unveils-latest-aerial-images-of-alexandria-metro-projects-phase-one/ (27 January 2026), describing 6.5 km surface and 15.2 km elevated alignment, 6 surface stations and 14 elevated stations, with bridge girder, pile, column, slab and station foundation works underway at that time.
- Mohamed Naguib is one of the named stations on the Phase 1 alignment; the line is not to be represented as an already operating passenger metro in this dated construction snapshot.
- Game use: create a coherent elevated/surface alignment and station assets only where the surveyed alignment supports them. Construction-era animation may include trains/inspection vehicles only when the design is explicitly a construction simulation; do not show passenger service as operational before the chosen timeline says it has opened. Keep station names and order source-backed. The 2027 trial-operation date reported by media is a forecast, not proof of opening.

### Construction-state and animation direction
- The user specifically flagged the Mohamed Naguib bridge works and the Alexandria Metro as important local details, and wants the metro represented with animation while it is being prepared.
- Instinct should coordinate the transport-system/track/vehicle simulation and streaming. ChatGPT's visual lane should provide original, optimized bridge, station, viaduct, construction-barrier and urban-context assets after exact geometry and project stage are agreed.
- Preserve the difference between: (a) completed/trial-opened Corniche bridge; (b) other Mohamed Naguib axis bridge stages reported under construction in 2026; and (c) the not-yet-operating Metro Phase 1 construction snapshot. Do not merge these into one generic bridge or show a fully operational metro prematurely.


### Public rail transport rules — conventional train vs metro vs tram
- The user explicitly requires a usable conventional train service as a public-transport option in The Real City.
- Conventional passenger trains must follow the real intercity/regional railway corridor and use actual railway stations/rail yards. Do not place conventional train tracks or stations arbitrarily through ordinary neighbourhood streets or make the train a street-running vehicle.
- Keep the conventional railway separate from the Alexandria Metro Phase 1 system: separate route data, stations, rolling-stock visuals, timetables, fares and boarding interactions. Metro alignment/stations follow the Abu Qir–Misr project corridor; conventional rail follows the existing national railway corridor and its real stations.
- For this game's transport design, do not add an operating tram network. The user says the old tram has been removed; preserve that as a gameplay requirement and do not silently reintroduce tram tracks or tram vehicles. This is a project design instruction, not a claim that every real-world tram service in Alexandria has been permanently removed.
- Player travel should support walking/driving to a station, entering the station, selecting a destination, boarding, an animated train journey, and exiting at the destination. Keep the route/stop list and service availability grounded in the selected real-world/time snapshot. Avoid implying that a construction-stage metro is already open for passenger service.
- Instinct owns rail route data, timetable/boarding logic, vehicle movement and streaming integration. ChatGPT owns original train/station visual assets and station environment dressing, coordinated against the verified route geometry.


### Clarification — conventional passenger train is intercity only
- The user clarified that the conventional train is intended for travel **between cities**, not as a means of getting around inside Alexandria.
- Intra-city movement in Alexandria must use the city's local transport and road options (for example buses/microbuses, taxis and private vehicles, plus the metro if/when its in-city service is available in the chosen game timeline). Do not add conventional train stops as neighbourhood-to-neighbourhood transit within Alexandria.
- The conventional train's playable journey starts at an appropriate real intercity railway station in Alexandria and ends at a real railway station in another represented city. If the wider game map does not yet include another city, keep the intercity service as a clearly signposted future/locked destination or a later expansion; do not fabricate an explorable destination city.
- Keep rail corridors and station placement true to the national railway network. This intercity train is distinct from the Alexandria Metro and from the removed tram gameplay.


### Helicopters and private helipads in affluent residential areas
- Add a small, rare number of helicopter facilities associated with high-end residential properties and gated luxury compounds in affluent parts of the city. Do not put a helipad on every expensive house; use it as a scarce visual/gameplay feature.
- Prefer rooftop or private-ground helipads that fit the property's footprint and architecture. Include appropriate visual dressing such as a marked landing surface, access door/lift, perimeter lighting and a discreet security boundary; keep the presentation fictional and non-operational.
- Helicopters should be a premium transport option with visible arrival/departure animation and a simple passenger interaction. Keep flight controls and landing gameplay abstract/arcade-like; do not model real-world aviation procedures.
- Do not claim a specific real villa or building has a helipad unless a reliable source verifies it. For unverified properties, use clearly fictional luxury residences/compounds and retain their real-world geographic placement only where the underlying building/location data supports it.
- Instinct owns vehicle flight/gameplay, streaming, collision and service integration. ChatGPT owns original helicopter and helipad visual assets and architectural dressing, coordinated with the district placement system.
- This is a design requirement only until assets, placement, interactions and tests are actually implemented.


### Visual asset quality bar — exceed the 2.5-million-triangle reference
- User requires the visual quality of all asset families (cars, motorcycles, bicycles, helicopters, houses, apartment buildings, shops, landmarks, street furniture and interiors) to surpass the previously discussed 2.5-million-triangle example in perceived craftsmanship and close-up fidelity.
- Interpret the 2.5M figure as a **high-poly authoring/reference benchmark**, not a requirement to render 2.5 million triangles simultaneously on Android. Raw polygon count alone is not a quality metric and applying it indiscriminately to every runtime instance would make the city unplayable.
- For hero assets and close-up showcase models, create a high-poly source that can exceed 2.5M triangles where the asset benefits from it (e.g. hero vehicle bodywork, wheels, cabin details, premium helicopter, signature architecture and landmark details). Preserve clean topology, accurate proportions, bevels, panel gaps, layered materials, high-resolution PBR textures and authored small details.
- For the full asset catalogue, require the same visual standard at the intended viewing distance: detailed high-poly source where justified, then bake normal/AO/curvature detail into optimized game-ready meshes and textures. Do not inflate triangle counts with invisible or meaningless geometry merely to hit a number.
- Runtime must remain Android-first: multiple LODs, sensible per-LOD triangle budgets, mesh/texture streaming, instancing for repeated objects, occlusion/frustum culling, material/texture atlasing where appropriate, and distance-based detail. Use the high-poly source for renders/bakes, not as the default mesh for every city instance.
- Each major asset family needs a close-up quality review and an in-game-distance review on representative Android hardware. Acceptance is based on silhouette, proportions, surface detail, material response, texture quality, lack of obvious repetition/artifacts, and stable frame-time—not source polygon count alone.
- No copied GTA, commercial game or Google Maps 3D assets. Models must be original or properly licensed, with provenance recorded.
- Instinct owns runtime integration, LOD/streaming/performance and collision. ChatGPT owns original asset design, high-poly source modelling specifications, PBR/detail standards and visual review, coordinated with Instinct's runtime budgets.
- This is a quality specification/handoff. It does not claim that all existing assets have already been upgraded or reviewed.
