# Alexandria architecture and street art direction

Status: approved production design layer for The Real City — Alexandria.
Scope: original game art built over verified geographic footprints and the current streamed district architecture. This document does not claim that the listed assets or interiors are already implemented.

## 1. Visual identity

Target: contemporary Alexandrian stylized realism. The city must read as Alexandria through its street proportions, coastal light, building silhouettes, balconies, shopfronts, signage, roof clutter and district transitions—not through generic Mediterranean decoration.

Use physically plausible proportions, layered materials and readable silhouettes. Keep geometry crisp at player distance, with authored bevels and facade relief where they affect the silhouette or cast useful shadows. Avoid excessive grime, oversaturated cyan, uniform orange plaster, and repeated identical buildings.

The art direction is original. Do not copy GTA artwork, proprietary game assets, Google Maps 3D geometry or copyrighted storefront designs.

## 2. District-specific building typologies

### Historic centre: Mansheya, Attarin, Raml, Nabi Daniel, Fouad, Kom El-Dikka, Anfoushi and Ras El-Tin
- Mid-rise attached street blocks with narrow plots, continuous street walls and varied floor heights.
- Mix older stone/plaster facades, restrained classical details, arcades or colonnades only where the actual street context supports them.
- Tall vertical window proportions, deep reveals, wrought-metal balconies/rails, shutters, cornice bands, shopfront shutters and signboards.
- Ground floors are mostly active commercial/service frontages on mapped commercial streets; upper floors residential, offices or storage according to building-use evidence.
- Preserve landmark silhouettes as bespoke assets; do not scatter heritage motifs into unrelated neighbourhoods.

### Corniche and central/eastern waterfront: Shatby, Sporting, Stanley, Gleem and nearby coast
- Contemporary apartment blocks and hotels with varied setbacks, balcony depth, glazing, painted plaster and stone cladding.
- Coastal-facing facades get stronger balcony rhythm and larger openings; inland faces may be plainer.
- Use sea-facing terraces, parapets, rooftop service rooms and AC units where plausible.
- Keep the Corniche road edge, seawall, beach access and building line tied to actual geography; do not invent a continuous beach where the real coast is built or rocky.

### Sidi Bishr, Miami, Mandara and Montaza
- Dense contemporary residential blocks, mixed-use ground floors and apartment buildings with varied balconies, bay windows, tiled entrance surrounds, metal gates and rooftop tanks.
- Vary plot widths, floor counts, balcony patterns, facade colours and ground-floor uses; no copy-paste rows.
- Include newer retail strips and larger residential compounds only where the real urban form supports them.

### Western districts: Wardian, Dekheila, Agami and connected areas
- Use local evidence to choose between dense mixed-use blocks, industrial/port-adjacent buildings, lower-rise housing and coastal villas.
- Industrial areas use robust sheds, loading bays, service yards, corrugated metal and concrete—not residential balcony kits.
- Agami/coastal residential areas may use lower-rise villas and apartment blocks with terraces and boundary walls, varying by actual locality.

### Southern edge and Mahmoudia/Lake Mariout interface
- Building heights and density transition according to mapped urban fabric.
- Include workshops, warehouses, logistics yards, small residential blocks and agricultural/open edges only where source data supports them.
- Respect canals, lake margins, embankments and road alignments.

## 3. Facade construction rules

Every reusable building module should be assembled from distinct authored parts:
1. structural mass and floor slab rhythm;
2. ground-floor base/plinth;
3. window/door openings with depth and interior darkness or glazing;
4. balcony slab, rail and supports where appropriate;
5. facade finish and trim;
6. roof/parapet and service clutter;
7. signage, awnings, AC units, cables and grilles as separate reusable props.

Required variation axes: plot width, floor count, floor-to-floor height, balcony presence/depth, window type, entrance position, shopfront width, roof profile, facade material and colour family. Randomisation must be deterministic per building ID and constrained by district typology so it creates coherent variety rather than visual noise.

Avoid obvious repeated instances: do not place the same facade seed adjacent to itself; rotate only where the street orientation and building footprint permit it. Use a weighted kit per district rather than one global kit.

### Material palette
- Painted plaster: warm off-white, muted cream, sand, pale grey, faded pastel and selected local accent colours.
- Stone: limestone-like pale beige/grey and darker weathered stone for appropriate older facades.
- Concrete: subtle aggregate and weathering, not uniform flat grey.
- Metal: painted balcony rails, shutters, gates and shop grilles with restrained roughness variation.
- Glass: moderate reflectivity, visible frame depth and interior darkness; avoid mirror-like blue glass on every building.
- Roofs: concrete, waterproofing patches, tanks, dishes, solar heaters and service enclosures in varied but believable layouts.

Use real CC0/PBR assets with a per-pack SOURCE record where appropriate. Procedural materials remain acceptable for original art, but should be visually checked in a rendered scene before being promoted.

## 4. Street cross-sections

Street geometry must follow the actual road footprint and OSM/verified width where available. The following are design archetypes, not permission to widen or narrow real roads:

- **Corniche / major arterial:** multiple traffic lanes where mapped, median or separators only where present, clear kerb and pavement, lighting, barriers and coastal edge treatment matched to the real segment.
- **Primary urban avenue:** broad carriageway, lane markings, junction pockets, sidewalks, bus stops and shopfront activity where appropriate.
- **Mixed-use commercial street:** narrower carriageway, continuous shopfronts, frequent doors, awnings, signs, curbside parking/loading where observed, pedestrian clutter kept outside the clear walking strip.
- **Historic narrow street:** tight building line, smaller sidewalks or shared pedestrian/vehicle surface where the real street supports it; no invented wide boulevard.
- **Residential local street:** modest carriageway, parked cars, entrance gates, utility poles/cables, balconies and irregular curbside details.
- **Industrial/port road:** heavy-vehicle geometry, service gates, loading yards, robust pavement and sparse residential props.

For every street, preserve a clear walkable pedestrian path, continuous collision, kerb transitions and accessible crossings where the source geometry supports them. Do not place street props inside the player clearance envelope or block shop doors.

## 5. Egyptian/Alexandrian street dressing

Use district-aware prop sets:
- street lamps, bins, benches and planters;
- utility poles, overhead cables, junction boxes and transformers;
- rooftop water tanks, satellite dishes, laundry lines and AC condensers;
- Arabic-first shop signs with mixed English only when appropriate;
- metal roller shutters, awnings, display windows, kiosks and small vendor counters;
- road signs, painted curbs, lane markings, bus-stop furniture and parking details;
- palms, coastal planting and ordinary street trees placed according to actual street context.

Do not distribute every prop uniformly. Density and prop families must follow street class, land use and neighbourhood character. Shop names and exact business locations must come from verified, dated POI data; otherwise use generic category signage without inventing a real business.

## 6. Interior design system

Interiors are fixed authored layouts selected by building-use archetype. The player does not freely redesign rooms or move furniture. Exterior building coverage and enterable-interior coverage must be tracked separately.

### Residential
- **Popular/compact flat:** small entrance, practical living room, compact kitchen, one or two bedrooms, bathroom, tiled floors, simple plaster walls and modest furniture.
- **Middle-income flat:** larger living/dining area, separate kitchen, bedrooms, balcony access, mixed tile/wood finishes and more storage.
- **Higher-end apartment/villa:** larger circulation, more glazing, multiple bathrooms, upgraded kitchen and finish quality.
Each archetype is a fixed layout variant; do not imply it is the real floor plan of a specific private home.

### Commercial
- **Grocery/supermarket:** entrance, aisles/shelves, chilled display, checkout and stock/back room.
- **Bakery:** counter/display, preparation zone, oven area represented safely, storage and checkout.
- **Clothing/phone/electronics shop:** display walls, counters, fitting/service zone as relevant, stock room and clear purchase interaction point.
- **Cafe/restaurant:** entrance, seating, service counter, kitchen/service-only zone and toilets where scale allows.
- **Workshop:** vehicle bay, lift/pit only when physically plausible, tool benches, parts shelves and a customer desk.

### Public/service
- **Clinic:** reception, waiting, consultation room and restricted staff area.
- **Office:** reception, workstations, meeting room and service area.
- **Hotel:** lobby, reception, lounge, corridor and reusable guest-room modules.
- **Station/public facility:** entrance hall, ticket/service counter, waiting zone and clearly marked circulation.

## 7. Interior interaction and technical requirements

- Every enterable entrance must load an actual interior scene with collision, doors, lighting, navigation and usable interactions.
- Stream the interior on entry and unload or cache it on exit; preserve the player's position and door direction.
- Use modular room kits and shared materials; unique layouts only for major landmarks or selected high-value locations.
- Interior doors, stairs and elevators must connect to real traversable geometry. Do not use a teleport-only transition as the final implementation.
- Support mobile interaction prompts and controls with readable Arabic UI.
- Save persistent shop/work/home state through the existing save architecture; do not invent a parallel save format.
- Keep interiors out of memory when distant. Apply occlusion, LOD and collision activation based on player proximity.
- Provide accessible fallback routes if an interior stair is not traversable; do not strand the player.

## 8. Production order

1. Finalise and visually inspect the existing Corniche street module as the reference quality bar.
2. Build three residential facade families (historic attached, contemporary mid-rise, coastal apartment) and one commercial ground-floor kit.
3. Build a small set of district-aware street cross-sections and props.
4. Create one complete enterable residential interior and one complete shop interior, including door transitions and save-safe state.
5. Add cafe/workshop/public-service interior archetypes.
6. Expand district kits using verified footprints and POIs; keep one-off landmarks bespoke.
7. Capture matching street-level and interior screenshots at identical camera/lighting settings for regression review.

## 9. Acceptance gates

- Adjacent buildings are visibly non-identical while retaining coherent district character.
- Every facade opening has plausible depth and collision/occlusion behaviour; no floating balcony, sign or roof props.
- Street cross-sections align with mapped road footprints and remain seam-safe across tiles.
- The player can walk from sidewalk through a real door into a furnished, collision-valid interior and back out without losing position.
- Shops expose working purchase/interaction points; a visual shelf alone is not a playable shop.
- Interior loads do not cause unacceptable frame spikes; measure on target Android hardware.
- Screenshots are captured from actual Godot scenes. Concept art must be labelled as concept art, never presented as in-game footage.
- Record Godot import/runtime checks separately from Android hardware tests.

## 10. Explicit non-goals

- No freeform house construction or furniture-moving mode.
- No copied GTA assets, logos, UI or proprietary map imagery.
- No one-template citywide building repetition.
- No claim that every real shop or every building interior is available at launch before verified implementation.
- No geographic compression to make the city fit the device.
